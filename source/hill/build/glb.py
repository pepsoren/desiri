"""Smallest useful .glb writer: named meshes with positions, normals, vertex colours and one named material each."""
import numpy as np, json, struct
def write_glb(path, meshes, mats=None):
    buf = bytearray(); views, acc, ms, nodes, names = [], [], [], [], []
    def add(a, target, typ, comp, mm=False):
        while len(buf) % 4: buf.append(0)
        views.append(dict(buffer=0, byteOffset=len(buf), byteLength=a.nbytes, target=target)); d = dict(bufferView=len(views) - 1, componentType=comp, count=a.size if typ == 'SCALAR' else len(a), type=typ)
        if mm: d['min'] = a.min(0).tolist(); d['max'] = a.max(0).tolist()
        if comp == 5121: d['normalized'] = True
        acc.append(d); buf.extend(a.tobytes()); return len(acc) - 1
    for name, (mat, V, N, C, F) in meshes.items():
        if mat not in names: names.append(mat)
        C8 = np.concatenate([np.clip(np.round(np.asarray(C) / 1.6 * 255), 0, 255), np.full((len(C), 1), 255)], 1).astype(np.uint8)     # 1.6 = brightest; the shader multiplies back
        at = dict(POSITION=add(V.astype('<f4'), 34962, 'VEC3', 5126, True), NORMAL=add(N.astype('<f4'), 34962, 'VEC3', 5126), COLOR_0=add(C8, 34962, 'VEC4', 5121))
        ms.append(dict(name=name, primitives=[dict(attributes=at, indices=add(F.astype('<u4').ravel(), 34963, 'SCALAR', 5125), material=names.index(mat))])); nodes.append(dict(name=name, mesh=len(ms) - 1))
    while len(buf) % 4: buf.append(0)
    j = dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=ms, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))],
             materials=[dict(name=n, pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], roughnessFactor=1, metallicFactor=0)) for n in names])
    js = json.dumps(j).encode(); js += b' ' * (-len(js) % 4)
    with open(path, 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(buf))); f.write(struct.pack('<II', len(js), 0x4E4F534A) + js); f.write(struct.pack('<II', len(buf), 0x004E4942) + bytes(buf))
