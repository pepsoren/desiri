"""Check every shipped sound: CLAP target against wrong descriptions, level, length, start, clipping, loop seam."""
import glob, json, os, sys
sys.path.insert(0, '~/projects/moba-art/audio/clap')
import numpy as np, soundfile as sf
from clap_score import Clap
from build import S, loud, SR, OUT

HERE = os.path.dirname(os.path.abspath(__file__))
BAD = ['a synthesized electronic beep', 'an arcade video game jingle', 'a magical sparkle chime', 'a cartoon sound effect',
       'a video transition swoosh', 'a musical melody']
T = {'shot': 'a gunshot', 'shot_far': 'a gunshot in the distance', 'reload': 'reloading a gun, metal magazine and bolt',
     'empty': 'the dry click of an empty gun', 'hit': 'a short dry knock', 'kill': 'a heavy metal clank and thud',
     'hurt': 'a punch hitting a body', 'step_water': 'a footstep splashing in water', 'step_stone': 'a boot footstep on stone',
     'step_wood': 'a footstep on a wooden plank', 'jump': 'a person jumping, clothes and boot scuff', 'land': 'boots landing with a thud',
     'cart_loop': 'a heavy old cart with creaking wheels rolling', 'capture_loop': 'old machinery gears turning mechanically',
     'captured_us': 'a machine starting up and metal hammer strikes', 'captured_them': 'a heavy iron door slam and a machine dying',
     'stolen_us': 'iron chains and metal impacts', 'stolen_them': 'a metal door slam and creaking metal', 'tunnels': 'a heavy rusty iron gate opening',
     'round_won': 'metal hammer strikes and a deep horn', 'round_lost': 'a deep horn and a heavy metal door slam',
     'round_none': 'a heavy metal door closing', 'match_won': 'a deep horn blast and metal hammer strikes',
     'match_lost': 'a low groaning horn and creaking metal', 'click': 'a soft button click', 'vote': 'a latch clicking shut',
     'ambient': 'quiet wind and water in ruins'}


def key(name):
    return name.rstrip('0123456789').rstrip('_') if name[-1].isdigit() else name


def main():
    c = Clap()
    rows = {}
    print(f"{'sound':15}{'margin':>7}{'target':>7} {'nearest wrong':24}{'secs':>6}{'peak':>6}{'LUFS':>7}{'lead ms':>8}{'clip':>5}  seam")
    for name, (_f, target, window, kind) in S.items():
        path = os.path.join(OUT, name + '.ogg')
        a = sf.read(path)[0]
        s = c.scores([path], [T[key(name)]] + BAD)[0]
        w = 1 + int(np.argmax(s[1:]))
        mono = a if a.ndim == 1 else np.abs(a).max(1)
        pk = np.abs(a).max()
        lead = np.argmax(np.abs(mono) > pk * 10 ** (-30 / 20)) / SR * 1000
        clip = int((np.abs(a) >= 0.999).sum())
        seam = ''
        if kind == 'loop':
            m = a if a.ndim == 1 else a[:, 0]
            step = np.abs(np.diff(m))
            seam = f'jump {abs(m[0] - m[-1]):.4f} (99.9% of steps {np.percentile(step, 99.9):.4f})'
            r = int(0.05 * SR)
            seam += f', rms end/start {20 * np.log10(np.sqrt((m[-r:] ** 2).mean()) / np.sqrt((m[:r] ** 2).mean())):+.1f} dB'
        rows[name] = dict(margin=round(s[0] - s[w], 3), target=round(s[0], 3), wrong=BAD[w - 1], secs=round(len(a) / SR, 2),
                          peak=round(20 * np.log10(pk), 1), lufs=round(loud(a, window), 1), lead_ms=round(float(lead), 1), clip=clip, seam=seam, kind=kind)
        r = rows[name]
        print(f"{name:15}{r['margin']:+7.3f}{r['target']:7.3f} {r['wrong'][:23]:24}{r['secs']:6.2f}{r['peak']:6.1f}{r['lufs']:7.1f}{r['lead_ms']:8.1f}{clip:5}  {seam}")
    json.dump(rows, open(os.path.join(HERE, 'meta', 'check.json'), 'w'), indent=1)


if __name__ == '__main__':
    main()
