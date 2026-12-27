#!/usr/bin/env python3
"""Takes the wheels off the cart's model: each axle with its two wheels becomes a node of its own, its middle on
the axle, so the game can turn it. python3 cart_wheels.py cart.glb out.glb"""
import json, math, struct, sys, array

src = open(sys.argv[1], 'rb').read()
n = struct.unpack('<I', src[12:16])[0]
j = json.loads(src[20:20 + n])
data = src[28 + n:]
KIND = {5126: 'f', 5123: 'H', 5125: 'I', 5121: 'B'}
MANY = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
AXLES = {'axle_front': (0.5, -1.45), 'axle_back': (0.6, 1.35)}  # height (= the wheels' radius) and place


def read(i):
    a = j['accessors'][i]
    v = j['bufferViews'][a['bufferView']]
    t, c = KIND[a['componentType']], MANY[a['type']]
    at = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    x = array.array(t)
    x.frombytes(data[at:at + a['count'] * c * struct.calcsize(t)])
    return [tuple(x[k:k + c]) for k in range(0, len(x), c)]


out = bytearray()
views, accs, meshes, nodes = [], [], [], []


def put(rows, like, target):
    a = j['accessors'][like]
    t = 'I' if target == 34963 else KIND[a['componentType']]
    while len(out) % 4:
        out.append(0)
    raw = array.array(t, [c for r in rows for c in r]).tobytes()
    views.append({'buffer': 0, 'byteOffset': len(out), 'byteLength': len(raw), 'target': target})
    out.extend(raw)
    acc = {'bufferView': len(views) - 1, 'componentType': 5125 if t == 'I' else a['componentType'], 'count': len(rows), 'type': a['type']}
    if a.get('normalized'):
        acc['normalized'] = True
    if 'min' in a and target == 34962:
        acc['min'] = [min(r[k] for r in rows) for k in range(len(rows[0]))]
        acc['max'] = [max(r[k] for r in rows) for k in range(len(rows[0]))]
    accs.append(acc)
    return len(accs) - 1


def add(name, prim, columns, faces, at=None):
    used = {}
    index = [(used.setdefault(i, len(used)),) for f in faces for i in f]
    attributes = {}
    for key, rows in columns.items():
        kept = [rows[i] for i in used]
        if key == 'POSITION' and at:
            kept = [(p[0] - at[0], p[1] - at[1], p[2] - at[2]) for p in kept]
        attributes[key] = put(kept, prim['attributes'][key], 34962)
    meshes.append({'name': name, 'primitives': [{'attributes': attributes, 'indices': put(index, prim['indices'], 34963), 'material': prim['material']}]})
    nodes.append({'name': name, 'mesh': len(meshes) - 1, **({'translation': list(at)} if at else {})})


for node in j['nodes']:
    prim = j['meshes'][node['mesh']]['primitives'][0]
    columns = {k: read(i) for k, i in prim['attributes'].items()}
    P = columns['POSITION']
    flat = [r[0] for r in read(prim['indices'])]
    faces = [flat[k:k + 3] for k in range(0, len(flat), 3)]
    if node['name'] != 'cart_paint':
        add(node['name'], prim, columns, faces)
        continue
    # pieces that hang together
    spot = {}
    of = [spot.setdefault(tuple(round(c, 4) for c in p), len(spot)) for p in P]
    up = list(range(len(spot)))

    def root(x):
        while up[x] != x:
            up[x] = up[up[x]]
            x = up[x]
        return x
    for f in faces:
        for i in f[1:]:
            up[root(of[i])] = root(of[f[0]])
    pieces = {}
    for f in faces:
        pieces.setdefault(root(of[f[0]]), []).append(f)
    body, turning = [], {k: [] for k in AXLES}
    for piece in pieces.values():
        ps = [P[i] for f in piece for i in f]
        home = None
        for name, (y, z) in AXLES.items():
            far = max(math.hypot(p[1] - y, p[2] - z) for p in ps)
            rod = max(p[0] for p in ps) > 1.5 and min(p[0] for p in ps) < -1.5 and far < 0.1
            if far < y * 1.02 and (min(abs(p[0]) for p in ps) > 1.46 or rod):
                home = name
        (turning[home] if home else body).extend(piece)
    add('cart_paint', prim, columns, body)
    for name, (y, z) in AXLES.items():
        assert turning[name]
        add(name, prim, columns, turning[name], (0.0, y, z))
    print(len(faces), 'triangles:', len(body), 'stay,', {k: len(v) for k, v in turning.items()})

while len(out) % 4:
    out.append(0)
j.update(nodes=nodes, meshes=meshes, accessors=accs, bufferViews=views, buffers=[{'byteLength': len(out)}])
j['scenes'][0]['nodes'] = list(range(len(nodes)))
text = json.dumps(j, separators=(',', ':')).encode()
text += b' ' * (-len(text) % 4)
with open(sys.argv[2], 'wb') as f:
    f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(text) + len(out)))
    f.write(struct.pack('<II', len(text), 0x4E4F534A) + text + struct.pack('<II', len(out), 0x004E4942) + out)
