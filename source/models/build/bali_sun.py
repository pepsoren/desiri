"""Bali's colours for the game's warm sun: his skin turned salmon in it and his linen pink.
The shape stays as it is, only COLOR_0 changes: python bali_sun.py IN.glb OUT.glb
Run once on a fresh model from bali.py / bali_arms.py (a mark in the file stops a second run)."""
import json, struct, sys, numpy as np
SKIN = np.array([.68, .78, .68])
LINEN = np.array([.96, 1.0, .90])
src, dst = sys.argv[1:3]
b = bytearray(open(src, 'rb').read())
n = struct.unpack('<I', b[12:16])[0]
j = json.loads(bytes(b[20:20 + n]))
assert not j['asset'].get('extras', {}).get('sun'), 'already done'
start = 28 + n
for m in j['meshes']:
    for pr in m['primitives']:
        ac = j['accessors'][pr['attributes']['COLOR_0']]
        bv = j['bufferViews'][ac['bufferView']]
        assert ac['componentType'] == 5126 and bv.get('byteStride', 0) in (0, 12)
        c = np.frombuffer(b, 'f4', ac['count'] * 3, start + bv.get('byteOffset', 0) + ac.get('byteOffset', 0)).reshape(-1, 3)
        s = np.clip(c, 0, 1) ** (1 / 2.2)
        r, g, bl = s.T
        ramp = lambda x, a, z: np.clip((x - a) / (z - a), 0, 1)
        skin = ramp(r, .42, .53) * (1 - ramp(g / np.maximum(r, .01), .78, .84)) * (1 - ramp(bl / np.maximum(r, .01), .68, .76))
        linen = ramp(r, .5, .62) * ramp(g / np.maximum(r, .01), .82, .87) * (1 - ramp(bl / np.maximum(r, .01), .95, 1.0))
        c[:] = c * (1 + skin[:, None] * (SKIN - 1)) * (1 + linen[:, None] * (LINEN - 1))
        print(m['name'], 'skin', int((skin > .5).sum()), 'linen', int((linen > .5).sum()), 'of', len(c))
j['asset'].setdefault('extras', {})['sun'] = 1
t = json.dumps(j, separators=(',', ':')).encode()
t += b' ' * (-len(t) % 4)
body = bytes(b[20 + n:])
open(dst, 'wb').write(struct.pack('<4sIII4s', b'glTF', 2, 20 + len(t) + len(body), len(t), b'JSON') + t + body)
