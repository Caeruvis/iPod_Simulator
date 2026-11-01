#!/usr/bin/env python3
"""Format app sources with kernel layout and Swift-default GeometryReader regions.

Run from any directory: python3 tools/format-swift.py [--check]
Requires Xcode's swiftc, swift-format, SwiftSyntax and SwiftParser.
"""
import argparse
import json
import pathlib
import shutil
import subprocess
import tempfile


def run(*args):
    subprocess.run(args, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Check without editing sources')
    args = parser.parse_args()
    root = pathlib.Path(__file__).resolve().parent.parent
    originals = sorted((root / 'iPod Simulator').rglob('*.swift'))
    swiftc = pathlib.Path(subprocess.check_output(['xcrun', '--find', 'swiftc'], text=True).strip())
    host = swiftc.parent.parent / 'lib' / 'swift' / 'host'
    with tempfile.TemporaryDirectory(prefix='ipod-swift-style-') as temporary:
        temporary = pathlib.Path(temporary)
        binary = temporary / 'kernel-layout'
        run('xcrun', '--sdk', 'macosx', 'swiftc', '-module-cache-path', str(temporary / 'modules'),
            '-I', str(host), '-L', str(host), '-lSwiftSyntax', '-lSwiftParser',
            '-Xlinker', '-rpath', '-Xlinker', str(host),
            str(root / 'tools' / 'KernelLayout.swift'), '-o', str(binary))
        geometry_binary = temporary / 'geometry-layout'
        run('xcrun', '--sdk', 'macosx', 'swiftc', '-module-cache-path', str(temporary / 'modules'),
            '-I', str(host), '-L', str(host), '-lSwiftSyntax', '-lSwiftParser',
            '-Xlinker', '-rpath', '-Xlinker', str(host),
            str(root / 'tools' / 'GeometryLayout.swift'), '-o', str(geometry_binary))
        geometry_config = temporary / 'swift-format.json'
        geometry_config.write_text(subprocess.check_output(
            ['xcrun', 'swift-format', 'dump-configuration'], text=True))
        # Work on copies so a formatter failure never leaves partially edited sources.
        copies = []
        for index, original in enumerate(originals):
            copy = temporary / f'{index}.swift'
            shutil.copyfile(original, copy)
            copies.append(copy)
        paths = [str(path) for path in copies]
        original_regions = [json.loads(line) for line in subprocess.check_output(
            [str(geometry_binary), *paths], text=True).splitlines()]
        original_sources = [copy.read_bytes() for copy in copies]
        run(str(binary), '--expand', *paths)
        run('xcrun', 'swift-format', 'format', '--in-place', '--configuration',
            str(root / '.swift-format'), *paths)
        run(str(binary), '--braces', *paths)
        formatted_regions = [json.loads(line) for line in subprocess.check_output(
            [str(geometry_binary), *paths], text=True).splitlines()]
        for copy, before, after, source in zip(copies, original_regions, formatted_regions, original_sources):
            data = copy.read_bytes()
            assert len(before['regions']) == len(after['regions']), 'GeometryReader structure changed'
            pairs = list(zip(before['regions'], after['regions']))
            for old, new in reversed(pairs):
                fragment = source[old['start']:old['end']]
                # Remove the enclosing indentation before applying the Swift tool's defaults.
                old_line_start = source.rfind(b'\n', 0, old['start']) + 1
                old_prefix = source[old_line_start:old['start']]
                old_indent = old_prefix[:len(old_prefix) - len(old_prefix.lstrip())]
                lines = fragment.splitlines()
                fragment = b'\n'.join([lines[0]] + [
                    line[len(old_indent):] if line.startswith(old_indent) else line
                    for line in lines[1:]])
                formatted = subprocess.check_output(
                    ['xcrun', 'swift-format', 'format', '--configuration', str(geometry_config), '-'],
                    input=fragment).rstrip(b'\n')
                line_start = data.rfind(b'\n', 0, new['start']) + 1
                prefix = data[line_start:new['start']]
                indent = prefix[:len(prefix) - len(prefix.lstrip())]
                lines = formatted.split(b'\n')
                replacement = b'\n'.join([lines[0]] + [indent + line if line else b'' for line in lines[1:]])
                data = data[:new['start']] + replacement + data[new['end']:]
            copy.write_bytes(data)
        changed = [original for original, copy in zip(originals, copies)
                   if original.read_bytes() != copy.read_bytes()]
        if args.check:
            for path in changed:
                print(f'Needs formatting: {path.relative_to(root)}')
            print(f'Checked {len(originals)} Swift files; {len(changed)} need formatting.')
            return bool(changed)
        for original, copy in zip(originals, copies):
            if original in changed:
                original.write_bytes(copy.read_bytes())
        print(f'Formatted {len(changed)} of {len(originals)} Swift files.')
    return False


if __name__ == '__main__':
    raise SystemExit(main())
