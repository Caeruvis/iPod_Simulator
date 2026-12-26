"""Procedural test signals and a square color target for ID3 artwork tests."""
import subprocess


def ffmpeg(*args):
    subprocess.run(['ffmpeg', '-nostdin', '-hide_banner', '-loglevel', 'error', '-f', 'lavfi',
                    *map(str, args)], check=True)


def color_target(path):
    ffmpeg('-i', 'gradients=s=360x360:t=spiral:x0=180:y0=185:x1=350:y1=330:'
           'c0=0x152155:c1=0x6C39B8:c2=0xFF5E61:c3=0xFFB943:n=4:seed=4',
           '-frames:v', '1', path)
    return path


def tone(path, seconds, frequency=440, art=None, metadata=None):
    args = ['-i', f'sine=frequency={frequency}:duration={seconds}']
    if art:
        args += ['-i', art, '-map', '0:a', '-map', '1:v', '-c:v', 'copy',
                 '-disposition:v:0', 'attached_pic', '-metadata:s:v', 'comment=Cover (front)',
                 '-id3v2_version', '3']
    for key, value in (metadata or {}).items():
        args.extend(['-metadata', f'{key}={value}'])
    ffmpeg(*args, '-ar', '44100', '-ac', '2', '-af', 'volume=0.01', '-b:a', '64k', path)
