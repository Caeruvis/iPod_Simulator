#!/usr/bin/env python3
"""Run model and layout regression cases against app sources on an iOS simulator.

Usage: python3 tools/run-review-regressions.py --device SIMULATOR_UDID
Requires Xcode, a booted iOS simulator, Python 3, and ffmpeg for generated audio.
No fixtures or test state are written into the app project.
"""
import argparse
import json
import pathlib
import plistlib
import subprocess
import tempfile


def run(*arguments):
    subprocess.run(arguments, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--device', required=True)
    args = parser.parse_args()
    root = pathlib.Path(__file__).resolve().parent.parent
    app = root / 'iPod Simulator'
    with tempfile.TemporaryDirectory(prefix='ipod-review-regression-') as temporary:
        temporary = pathlib.Path(temporary)
        bundle = temporary / 'Regression.app'
        bundle.mkdir()
        (bundle / 'Info.plist').write_bytes(plistlib.dumps({
            'CFBundleExecutable': 'Regression', 'CFBundleIdentifier': 'local.ipod.review-regression',
            'CFBundlePackageType': 'APPL', 'CFBundleName': 'Regression'}))
        classic = (app / 'iPod Classic/ClassicInterface.swift').read_text()
        # Compile the actual navigation declarations, without the unrelated view hierarchy.
        navigation = classic[:classic.index('struct iPodClassic: View')]
        navigation += classic[classic.index('extension Comparable {'):classic.index('#Preview')]
        support = temporary / 'Navigation.swift'
        support.write_text(navigation)
        battery_source = (app / 'iPod Classic/Screen/Menu/TopBarView.swift').read_text()
        battery = temporary / 'BatteryPalette.swift'
        battery.write_text('import SwiftUI\n' + battery_source[
            battery_source.index('struct BatteryPalette {'):battery_source.index('#Preview')])
        for name, duration in [('first', 15), ('second', 2), ('third', 2)]:
            run('ffmpeg', '-hide_banner', '-loglevel', 'error', '-f', 'lavfi', '-i',
                f'sine=frequency=440:duration={duration}', '-ar', '44100', '-ac', '2',
                str(bundle / f'{name}.mp3'))
        run('ffmpeg', '-hide_banner', '-loglevel', 'error', '-f', 'lavfi', '-i',
            'sine=frequency=440:duration=0.5', '-ar', '44100', '-ac', '2',
            str(bundle / 'fixture.flac'))
        run('ffmpeg', '-hide_banner', '-loglevel', 'error', '-f', 'lavfi', '-i',
            'sine=frequency=440:duration=0.5', '-ar', '44100', '-ac', '2', '-sample_fmt', 's32',
            '-c:a', 'flac', str(bundle / 'fixture24.flac'))
        probe = json.loads(subprocess.check_output([
            'ffprobe', '-v', 'error', '-show_entries', 'stream=bits_per_raw_sample',
            '-of', 'json', str(bundle / 'fixture24.flac')], text=True))
        assert probe['streams'][0]['bits_per_raw_sample'] == '24', 'Invalid 24-bit fixture'
        sdk = subprocess.check_output(
            ['xcrun', '--sdk', 'iphonesimulator', '--show-sdk-path'], text=True).strip()
        sources = [app / f'Models/{name}.swift' for name in [
            'MusicPlayerFunction', 'AlbumGrouping', 'WheelRotation', 'MarqueeLayout', 'AudioConversion']]
        run('xcrun', '--sdk', 'iphonesimulator', 'swiftc', '-swift-version', '5',
            '-sdk', sdk, '-target', 'arm64-apple-ios18.0-simulator', '-parse-as-library',
            '-module-cache-path', str(temporary / 'modules'),
            *map(str, sources), str(support), str(battery),
            str(root / 'tests/ReviewRegression.swift'), '-o', str(bundle / 'Regression'))
        subprocess.run(['xcrun', 'simctl', 'spawn', args.device, str(bundle / 'Regression')],
                       check=True, timeout=60)


if __name__ == '__main__':
    main()
