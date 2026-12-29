"""Bali's sheets for done/: $PY build/bali_sheets.py  (after the photos)"""
import sys; from PIL import Image, ImageDraw, ImageFont
FT = '/nix/store/2cksf1q8lqpgvcllipn5p56q7njbj9ly-inter-4.1/share/fonts/truetype/InterVariable.ttf'; F = lambda s: ImageFont.truetype(FT, s); R = '../../concepts/round-11/'; BG = (24, 49, 50)
def sheet(out, cols, tiles, size):
    rows = -(-len(tiles) // cols); im = Image.new('RGB', (cols * (size + 4) - 4, rows * (size + 4) - 4), (240, 240, 235))
    for i, (f, t) in enumerate(tiles):
        p = Image.open(f'out/shot-{f}.png').convert('RGB').resize((size, size), Image.LANCZOS); ImageDraw.Draw(p).text((14, size - 38), t, font=F(22), fill=(225, 225, 215)); im.paste(p, (i % cols * (size + 4), i // cols * (size + 4)))
    im.save('done/' + out)
if 'poses' in sys.argv: sheet('bali-poses.png', 4, [(f'p{i + 1}', t) for i, t in enumerate(('idle', 'run', 'thrust', 'overhead', 'planted', 'fist', 'open_guard', 'grip_vault', 'grip_throw', 'jump', 'crouch', 'ready'))], 640)
if 'grips' in sys.argv: sheet('bali-grips.png', 4, [(f'g{i + 1}', t) for i, t in enumerate(sum(([n, n] for n in ('grip_rear', 'grip_lead', 'grip_vault', 'grip_throw', 'fist', 'open_guard')), []))], 640)
if 'arms' in sys.argv: sheet('bali-arms.png', 4, [('o1', 'planted'), ('o3', 'fist'), ('o4', 'open_guard'), ('o9', 'thrust'), ('o5', 'idle, right'), ('o6', 'open_guard, left'), ('o7', 'thrust, both'), ('o8', 'jump, left')], 640)
if 'next' in sys.argv:
    his = Image.open(R + 'bali-turnaround.png').convert('RGB'); w = Image.new('RGB', (3 * 630, 2 * 1020 + 6), (240, 240, 235))
    for i, x in enumerate((20, 458, 910)): w.paste(his.crop((x, 60, x + 420, 740)).resize((630, 1020), Image.LANCZOS), (630 * i, 0)); w.paste(Image.open(f'out/bali-j{i + 1}.png').convert('RGB').resize((630, 1020), Image.LANCZOS), (630 * i, 1026))
    w.save('done/bali-next-to-yours.png'); his = Image.open(R + 'bali-face.png').convert('RGB'); w = Image.new('RGB', (2 * 1040 + 6, 2 * 1400 + 6), (240, 240, 235))
    for i, (k, b) in enumerate((('jf', (76, 56, 596, 756)), ('js', (748, 56, 1268, 756)))):
        for j, p in enumerate((his, Image.open(f'out/bali-{k}.png').convert('RGB'))): w.paste(p.crop(b).resize((1040, 1400), Image.LANCZOS), (1046 * i, 1406 * j))
    w.save('done/bali-face-next-to-yours.png')
