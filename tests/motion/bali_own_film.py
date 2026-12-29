"""A contact sheet out of the pictures of bali_own_play.gd, every one with what his hands were doing.
bali_own_film.py <folder> <part> <out.jpg> [every=3] [from=0] [to=9999] [cols=5] [crop=x,y,w,h in shares of the picture] [size=480]"""
import os, sys
from PIL import Image, ImageDraw
where, part, out = sys.argv[1:4]
o = dict(every='3', cols='5', crop='0,0,1,1', size='480'); o.update(a.split('=') for a in sys.argv[4:])
said = [l.split(' ', 1) for l in open(f'{where}/{part}.txt').read().splitlines()]
pick = [(int(n), s) for n, s in said if int(o.get('from', 0)) <= int(n) <= int(o.get('to', 9999)) and (int(n) - int(o.get('from', 0))) % int(o['every']) == 0]
pick = [p for p in pick if os.path.exists(f'{where}/{part}_{p[0]:04d}.jpg')]
x, y, w, h = map(float, o['crop'].split(','))
cols, wide = int(o['cols']), int(o['size'])
sheet = None
for i, (n, s) in enumerate(pick):
    p = Image.open(f'{where}/{part}_{n:04d}.jpg')
    p = p.crop((int(x * p.width), int(y * p.height), int((x + w) * p.width), int((y + h) * p.height)))
    p = p.resize((wide, round(p.height * wide / p.width)), Image.LANCZOS)
    ImageDraw.Draw(p).text((5, 3), f'{n} {s}', fill='white', stroke_width=2, stroke_fill='black')
    sheet = sheet or Image.new('RGB', (wide * cols, p.height * -(-len(pick) // cols)))
    sheet.paste(p, (i % cols * wide, i // cols * p.height))
sheet.save(out, quality=88); print(out, len(pick), 'pictures')
