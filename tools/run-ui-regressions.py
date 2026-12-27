#!/usr/bin/env python3
"""Run the native XCUITest suite in a disposable project and app container.

Fixtures are generated only in this copy. No account, microphone, motion data,
or personal library is used. Pass --media to exercise nonempty media paths.
"""
import argparse
import pathlib
import shutil
import subprocess
import tempfile
import uuid

from media_fixtures import color_target, ffmpeg, tone


def fixtures(directory):
    target = color_target(directory.parent / "album-target.png")
    for number, (title, album, artist, genre) in enumerate([
        ('First', 'Aster', 'Robin', 'Pop'),
        ('Second', 'Aster', 'Robin', 'Pop'),
        ('Third', 'Beryl', 'Lee', 'Folk'),
        ('First', 'Beryl', 'Lee', 'Folk'),
        ('Episode One', 'Test Show', 'Voice', 'Podcast'),
        ('Episode Two', 'Test Show', 'Voice', 'Podcast'),
        ('A long scrolling track title for the small screen', 'Cedar', 'Robin', 'Folk'),
    ], 1):
        metadata = dict(title=title, artist=artist, album=album, genre=genre, composer='Studio')
        extension = 'mp3'
        if number == 7:
            extension = 'm4a'
            metadata['lyrics'] = '\n'.join(f'Test line {i:02}' for i in range(1, 19))
        tone(directory / f'{number:02}.{extension}', 100, frequency=200 + number * 80,
             art=target if album == 'Aster' else None, metadata=metadata)
    (directory / '08-broken.mp3').write_bytes(b'not audio')
    for i, color in enumerate(('royalblue', 'orange', 'seagreen', 'slateblue', 'coral'), 1):
        ffmpeg('-i', f'color=c={color}:size=300x200', '-frames:v', '1', directory / f'test-{i}.png')
    ffmpeg('-i', 'testsrc2=size=288x216:duration=8', '-vcodec', 'libx264', '-pix_fmt', 'yuv420p',
             directory / 'test-1.mp4')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--device', required=True, help='Simulator UDID')
    parser.add_argument('--media', action='store_true')
    parser.add_argument('--only', help='Single DeviceInteractions test method')
    parser.add_argument('--work', type=pathlib.Path, default=pathlib.Path('work/ui'))
    args = parser.parse_args()
    root = pathlib.Path(__file__).resolve().parents[1]
    work = args.work.resolve()
    work.mkdir(parents=True, exist_ok=True)
    suffix = uuid.uuid4().hex[:10]
    identifier = 'local.ipod.ui.run' + suffix
    test_id = identifier + '.uitests'
    output = work / (('Media-' if args.media else 'Empty-') + suffix + '.xcresult')
    print('Test result:', output, flush=True)
    with tempfile.TemporaryDirectory(prefix='Source-', dir=work) as temp:
        temp = pathlib.Path(temp)
        for name in ('iPod Simulator', 'iPod Simulator.xcodeproj', 'tests/UI'):
            shutil.copytree(root / name, temp / name, ignore=shutil.ignore_patterns('xcuserdata'))
        for name in ('iPod-Simulator-Info.plist', 'MacCatalyst.entitlements'):
            shutil.copyfile(root / name, temp / name)
        project = temp / 'iPod Simulator.xcodeproj'
        pbx = project / 'project.pbxproj'
        text = pbx.read_text()
        if 'name.zherenyang.Pod-Sim' not in text:
            raise SystemExit('Update the isolated simulator bundle identifier in this script.')
        pbx.write_text(text.replace('name.zherenyang.Pod-Sim', identifier)
                      .replace('local.ipod.simulator.uitests', test_id))
        app = temp / 'iPod Simulator'
        if args.media:
            fixtures(app)
        # The synthetic authorization service never enters the production app.
        shutil.copyfile(root / 'tests/LibraryFixtures.swift', app / 'LibraryFixtures.swift')
        entry = app / 'PodSimApp.swift'
        source = entry.read_text()
        initializer = 'private var player = MusicPlayerViewModel()'
        if source.count(initializer) != 1:
            raise SystemExit('The test player injection point has changed.')
        entry.write_text(source.replace(initializer, 'private var player = LibraryFixtures.makePlayer()'))
        command = [
            'xcodebuild', '-project', project, '-scheme', 'Interaction Tests', '-configuration', 'Debug',
            '-destination', f'platform=iOS Simulator,id={args.device}',
            '-derivedDataPath', work / 'DerivedData', '-resultBundlePath', output,
            '-parallel-testing-enabled', 'NO',
            'IPOD_UI_VARIANT=' + ('MEDIA_FIXTURES' if args.media else 'EMPTY_FIXTURES'),
            'COMPILER_INDEX_STORE_ENABLE=NO', 'ONLY_ACTIVE_ARCH=YES', 'test']
        if args.only:
            command.append('-only-testing:UIRegression/DeviceInteractions/' + args.only)
        try:
            subprocess.run(command, cwd=temp, check=True)
        finally:
            # Only the two randomly named bundles from this invocation.
            for app_id in (identifier, test_id + '.xctrunner'):
                subprocess.run(['xcrun', 'simctl', 'uninstall', args.device, app_id],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


if __name__ == '__main__':
    main()
