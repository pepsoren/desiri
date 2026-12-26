"""swapin.py <file>: puts the recipes in the file in the place of those of the same name in heroes.py."""
import re, sys
src = open('heroes.py').read(); blocks = re.split(r'\n\n(?=@cue|def )', open(sys.argv[1]).read().strip())
extra = ''
for b in blocks:
    name = re.search(r'^def (\w+)', b, re.M).group(1)
    m = re.search(r'@cue\([^\n]*\ndef ' + name + r'\(t\):\n(?:    [^\n]*\n)+', src) if b.startswith('@cue') else None
    if not m: extra += b + '\n\n'; print('helper', name); continue
    src = src[:m.start()] + extra + b + '\n' + src[m.end():]; extra = ''; print('swapped', name)
open('heroes.py', 'w').write(src)
