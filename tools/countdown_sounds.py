"""The countdown sounds: iron and stone, from real CC0 recordings. Writes sounds/count_*.ogg and adds
their sources to CREDITS.md. Uses the tools of audio/build.py, which lives beside the worktrees.

  . ../../../audio/env.sh; nice -n 19 $PY -I tools/countdown_sounds.py
"""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(HERE)


def find_audio():
    at = GAME
    while at != '/':
        if os.path.exists(os.path.join(at, 'audio', 'build.py')):
            return os.path.join(at, 'audio')
        at = os.path.dirname(at)
    sys.exit('audio/build.py not found')


sys.dont_write_bytecode = True  # -I ignores the variable, and audio/ is not ours
sys.path.insert(0, find_audio())
import numpy as np, soundfile as sf
import build as B


def stone(k, **kw):
    return B.moba('stone_hand_slap', k, **kw)


def tick():
    """10 to 6: a dry iron escapement over stone."""
    a = B.mix(
        B.moba('clock_tick', 3, r=0.55, dur=0.1, lp=6000, fout=0.04),
        B.moba('ui_stone_tick', 6, gain=-4, dur=0.12, fout=0.05),
        B.moba('low_drum', 2, gain=-12, dur=0.1, lp=600, fout=0.05),
    )
    return B.cut_to(B.filt(a, 120, 'high'), 0.14, 0.05)


def near():
    """5 and 4: the same, with a bolt thrown home."""
    a = B.mix(
        B.moba('clock_tick', 3, r=0.5, dur=0.1, lp=5000, fout=0.04),
        B.moba('iron_bolt', 9, gain=-2, dur=0.24, lp=5000, fout=0.12),
        stone(1, gain=-5, dur=0.18, fout=0.08),
        B.moba('low_drum', 3, gain=-6, dur=0.22, lp=500, fout=0.12),
    )
    return B.cut_to(B.filt(a, 60, 'high'), 0.28, 0.12)


def beat(r, drum_r, length, bite):
    """3, 2, 1: a hammer on plate over a deep drum, each struck higher than the last."""
    a = B.mix(
        B.take('anvil', '270589_1', gain=1, r=r, dur=length, lp=11000, fout=length * 0.6),
        B.take('anvil', '270589_1', gain=bite, r=r * 1.5, dur=length * 0.5, hp=1800, fout=length * 0.3),  # the ring of metal
        B.moba('bass_drum', 0, gain=-2, r=drum_r, dur=length, lp=500, fout=length * 0.5),
        stone(2, gain=-6, dur=0.2, fout=0.08),
        B.moba('iron_bolt', 3, gain=-5, dur=0.3, fout=0.14),
    )
    a = np.tanh(B.norm(a) * 1.5)
    return B.cut_to(B.filt(a, 40, 'high'), length, length * 0.5)


def go():
    """The gate is let go: a bell struck, the iron doors grinding open, a drum under it."""
    a = B.mix(
        B.moba('big_bell', 5, r=0.86, dur=2.6, lp=7000, fout=1.6),
        B.moba('bass_drum', 7, gain=2, r=0.7, dur=0.8, lp=400, fout=0.5),
        B.take('anvil', '270589_1', gain=-6, r=0.55, dur=0.8, lp=5000, fout=0.4),
        B.take('gate', '399446_1', gain=-4, at=0.04, dur=1.9, fin=0.02, fout=0.9, trim=0.25),
        B.whole(406197, gain=-13, r=0.75, dur=1.4, lp=800, fout=0.9),  # inside the strike, not a second one
    )
    return B.echo(B.master_hit(np.tanh(B.norm(a) * 1.6), 0.15), 0.12)


def end():
    """Time is up: one toll and the drum."""
    a = B.mix(
        B.moba('big_bell', 0, r=0.72, dur=2.6, lp=5000, fout=1.6),
        B.moba('bass_drum', 4, gain=0, r=0.75, dur=0.6, lp=400, fout=0.4),
        B.take('anvil', '270589_1', gain=-9, r=0.5, dur=0.6, lp=4000, fout=0.3),
    )
    return B.echo(B.master_hit(a, 0.2), 0.1)


def back():
    """A bolt and a latch: up you get."""
    a = B.mix(
        B.moba('iron_bolt', 9, dur=0.24, lp=7000, fout=0.12),
        B.moba('cage_latch', 1, gain=-2, dur=0.3, lp=7000, fout=0.14, trim=0.5),
        stone(1, gain=-4, dur=0.16, fout=0.08),
        B.moba('low_drum', 0, gain=-7, dur=0.2, lp=500, fout=0.1),
    )
    return B.cut_to(B.filt(a, 70, 'high'), 0.32, 0.14)


# name -> (builder, loudness target LUFS, measured over seconds): beside the calls at -15..-18
SOUNDS = {
    'count_tick': (tick, -21, 0.2),
    'count_near': (near, -19, 0.2),
    'count_3': (lambda: beat(0.60, 0.80, 0.55, -8), -16, 0.2),
    'count_2': (lambda: beat(0.72, 0.95, 0.66, -6), -14.5, 0.2),
    'count_1': (lambda: beat(0.88, 1.12, 0.85, -3), -13, 0.2),
    'count_go': (go, -12, 0.4),
    'count_end': (end, -15, 0.4),
    'count_back': (back, -17, 0.2),
}


def main():
    urls = {}
    for name, (make, target, window) in SOUNDS.items():
        B.used.clear()
        a = make()
        nz = np.flatnonzero(np.abs(a) > 0.02 * np.abs(a).max())
        a = B.fade(a[max(0, nz[0] - int(0.001 * B.SR)):], 0.001, 0.008)  # the strike lands with the second
        a = B.level(a, target, window)
        path = os.path.join(GAME, 'sounds', name + '.ogg')
        B.write(path, a)
        for _ in range(3):  # Vorbis can overshoot
            peak = np.abs(sf.read(path)[0]).max()
            if peak <= B.db(-0.8):
                break
            a = a * B.db(-1.0) / peak
            B.write(path, a)
        for url, user in B.used.items():
            urls[url] = user
        d = sf.read(path)[0]
        onset = np.argmax(np.abs(d) > np.abs(d).max() * 0.3) / B.SR * 1000
        print(f'{name:11} {len(d) / B.SR:5.2f}s peak {20 * np.log10(np.abs(d).max()):5.1f} dB {B.loud(d, window):6.1f} LUFS  onset {onset:4.1f} ms')
    credits(urls)


def credits(urls):
    head = '### Countdowns'
    path = os.path.join(GAME, 'CREDITS.md')
    old = open(path).read()
    before, _, after = old.partition('\n' + head)
    rest = ''
    if after and '\n## ' in after:
        rest = '\n## ' + after.split('\n## ', 1)[1]
    elif not after:
        before, mark, tail = old.partition('\n## Interface')
        rest = mark + tail
    lines = [head, '', '`sounds/count_*.ogg` (by `tools/countdown_sounds.py`), all CC0 1.0 Freesound recordings:', '']
    lines += [f'- {url} by {user}' for url, user in sorted(urls.items())]
    open(path, 'w').write(before.rstrip() + '\n\n' + '\n'.join(lines) + '\n' + ('\n' + rest.lstrip('\n') if rest else ''))


if __name__ == '__main__':
    main()
