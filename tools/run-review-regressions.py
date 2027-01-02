#!/usr/bin/env python3
"""Run model and layout regression cases against app sources on an iOS simulator or Mac Catalyst.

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

from media_fixtures import color_target, tone


def run(*arguments):
    subprocess.run(arguments, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    target = parser.add_mutually_exclusive_group(required=True)
    target.add_argument('--device', help='Booted simulator UDID, or booted')
    target.add_argument('--mac-catalyst', action='store_true', help='Run on this Apple Silicon Mac')
    args = parser.parse_args()
    root = pathlib.Path(__file__).resolve().parent.parent
    app = root / 'iPod Simulator'
    with tempfile.TemporaryDirectory(prefix='ipod-review-regression-') as temporary:
        temporary = pathlib.Path(temporary)
        package = temporary / 'Regression.app'
        contents = package / 'Contents' if args.mac_catalyst else package
        bundle = contents / 'Resources' if args.mac_catalyst else contents
        executable = (contents / 'MacOS' if args.mac_catalyst else contents) / 'Regression'
        bundle.mkdir(parents=True)
        executable.parent.mkdir(parents=True, exist_ok=True)
        (contents / 'Info.plist').write_bytes(plistlib.dumps({
            'CFBundleExecutable': 'Regression', 'CFBundleIdentifier': 'local.ipod.review-regression',
            'CFBundlePackageType': 'APPL', 'CFBundleName': 'Regression'}))
        (bundle / "broken.mp3").write_bytes(b"invalid mp3")
        font = app / 'Fonts/MyriadPro-Regular.otf'
        (bundle / font.name).write_bytes(font.read_bytes())
        cover = color_target(temporary / 'album-target.png')
        for name, duration in [('first', 15), ('second', 16), ('third', 17)]:
            tone(bundle / f'{name}.mp3', duration, art=cover if name == 'first' else None)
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
        platform = 'macosx' if args.mac_catalyst else 'iphonesimulator'
        triple = 'arm64-apple-ios18.0-' + ('macabi' if args.mac_catalyst else 'simulator')
        sdk = subprocess.check_output(
            ['xcrun', '--sdk', platform, '--show-sdk-path'], text=True).strip()
        sources = [app / f'Models/{name}.swift' for name in [
            'MusicPlayerFunction', 'PlaybackQueue', 'ClassicShuffle', 'MusicQueueIndex', 'PhotosLibrary', 'VolumeObserver', 'MediaLibrary', 'PersonalMusic', 'AlbumGrouping', 'BatteryPalette', 'WheelRotation', 'MarqueeLayout', 'AudioConversion']]
        sources.append(app / 'iPod Classic/ClassicNavigation.swift')
        sources.append(app / 'iPod Classic/Screen/ClassicSlide.swift')
        sources.append(app / 'iPod Classic/Screen/TrackArtwork.swift')
        sources.append(app / 'Fonts/PodFont.swift')
        sources.append(app / 'Models/Interaction.swift')
        sources.extend(app / 'iPod Shuffle 4' / file for file in [
            'ShuffleController.swift', 'SpeechRuns.swift', 'VoiceOver.swift', 'System/SystemSound.swift', 'System/BatteryNotice.swift'])
        sources.extend(app / 'iPod Nano 6' / file for file in [
            'NanoState.swift', 'NanoGeometry.swift', 'NanoServices.swift', 'VoiceMemos.swift'])
        run('ffmpeg', '-hide_banner', '-loglevel', 'error', '-f', 'lavfi', '-i',
            'sine=frequency=640:duration=1.5', '-af', 'volume=0.01', '-c:a', 'aac', str(bundle / 'memo.m4a'))
        for cue in ('sn00', 'sn01', 'sn02', 'sn03', 'sn06', 'sn07', 'en00'):
            (bundle / (cue + '.wav')).write_bytes(
                (app / 'iPod Shuffle 4/System' / (cue + '.wav')).read_bytes())
        paths = []
        if args.mac_catalyst:
            paths = ['-F', sdk + '/System/iOSSupport/System/Library/Frameworks',
                     '-I', sdk + '/System/iOSSupport/usr/include', '-L', sdk + '/System/iOSSupport/usr/lib']
        run('xcrun', '--sdk', platform, 'swiftc', *paths, '-swift-version', '6',
            '-sdk', sdk, '-target', triple, '-parse-as-library',
            '-module-cache-path', str(temporary / 'modules'),
            *map(str, sources),
            *map(str, sorted((root / 'tests').glob('*.swift'))), '-o', str(executable))
        prefix = [] if args.mac_catalyst else ['xcrun', 'simctl', 'spawn', args.device]
        subprocess.run([*prefix, str(executable)], check=True, timeout=120)


if __name__ == '__main__':
    main()
