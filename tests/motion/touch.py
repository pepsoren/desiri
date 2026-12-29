#!/usr/bin/env python3
"""The other half of touch.gd: lays the model on the bones and says what the hammer goes through, by how much and when."""
import json, sys
import numpy as np

HAFT = (-0.55, 0.52, 0.026) # from, to, how thick, along the thing's own y
HEAD = (0.70, 0.188, 0.255) # the middle, the discs' half height, half the width
MAY = 0.012 # metres: pressed on armour, not into it


class Body:
    def __init__(self, d):
        self.names = d["bones"]
        self.parts = []
        for p in d["parts"]:
            v = np.array(p["at"]); n = len(v)
            b = np.array(p["bones"], int).reshape(n, -1); w = np.array(p["weights"]).reshape(n, -1)
            bind = np.array([np.vstack([np.array(m).reshape(3, 4), [0, 0, 0, 1]]) for _, m in p["binds"]])
            bone = np.array([k for k, _ in p["binds"]])
            tri = np.array(p["index"], int).reshape(-1, 3)
            main = bone[b[np.arange(n), w.argmax(1)]]
            self.parts.append((np.c_[v, np.ones(n)], b, w, bind, bone, tri, main))

    def at(self, frame):
        """All triangles in this frame: corners, and the bone each belongs to."""
        g = np.array(frame["bones"]).reshape(-1, 3, 4)
        out, who = [], []
        for v, b, w, bind, bone, tri, main in self.parts:
            m = g[bone] @ bind
            q = np.einsum("nk,nkij,nj->ni", w, m[b], v)
            out.append(q[tri]); who.append(main[tri[:, 0]])
        return np.concatenate(out), np.concatenate(who)


def dots(tri, far=0.02):
    """Points all over the triangles, no further apart than `far`."""
    long = np.linalg.norm(tri - np.roll(tri, 1, 1), axis=2).max(1)
    pts, own = [], []
    for n in (1, 2, 4, 8, 16):
        k = np.flatnonzero((long <= far * n) & (long > (far * n / 2 if n > 1 else -1)) | ((n == 16) & (long > far * 16)))
        uv = np.array([(i, j, n - i - j) for i in range(n + 1) for j in range(n + 1 - i)]) / n
        pts.append(np.einsum("pk,tkx->tpx", uv, tri[k]).reshape(-1, 3)); own.append(np.repeat(k, len(uv)))
    return np.concatenate(pts), np.concatenate(own)


def through(tri, a, b):
    """Which triangles the line from a to b goes through, and where along it (0 to 1)."""
    e1, e2, d = tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0], b - a
    h = np.cross(d, e2); det = np.einsum("ij,ij->i", e1, h)
    ok = np.abs(det) > 1e-12; f = 1 / np.where(ok, det, 1)
    s = a - tri[:, 0]; u = f * np.einsum("ij,ij->i", s, h)
    q = np.cross(s, e1); v = f * (q @ d); t = f * np.einsum("ij,ij->i", e2, q)
    hit = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t >= 0) & (t <= 1)
    return hit, t


def main():
    global HAFT
    d = json.load(open(sys.argv[1])); body = Body(d); bad = 0
    HAFT = tuple(d.get("haft", HAFT)); head = d.get("head", HEAD) # a spear is all shaft
    for move, frames in d["moves"].items():
        worst = {}
        for n, f in enumerate(frames):
            tri, who = body.at(f)
            names = np.array(body.names)[who]
            keep = np.array([not x.startswith(("hand", "finger", "thumb", "tips")) for x in names])
            tri, names = tri[keep], names[keep]
            t = np.array(f["thing"]).reshape(3, 4); r, o = t[:, :3], t[:, 3]
            hit, k = through(tri, o + r[:, 1] * HAFT[0], o + r[:, 1] * HAFT[1])
            p, own = dots(tri); q = (p - o) @ r # in the hammer's own axes
            near = (q[:, 1] > HAFT[0]) & (q[:, 1] < HAFT[1])
            deep = np.where(near, HAFT[2] - np.hypot(q[:, 0], q[:, 2]), -1)
            disc = np.minimum(HEAD[1] - np.hypot(q[:, 1] - HEAD[0], q[:, 2]), HEAD[2] - np.abs(q[:, 0]))
            disc = np.where(np.abs(q[:, 0]) > 0.15, disc, np.minimum(disc, 0.10 - np.hypot(q[:, 1] - HEAD[0], q[:, 2])))
            for name in set(names[hit]):
                worst.setdefault(("haft right through", name), []).append((0.05, n))
            for what, much in (("haft into", deep), ("head into", disc)) if head else (("haft into", deep),):
                for i in np.flatnonzero(much > MAY):
                    worst.setdefault((what, names[own[i]]), []).append((much[i], n))
        bad += bool(worst)
        print("  %s  %s" % ("FAIL" if worst else "ok  ", move))
        for (what, name), all_ in sorted(worst.items()):
            when = sorted({n for _, n in all_})
            print("          %-20s %-12s %4.1f cm, %d of %d pictures, %.2f to %.2f s" % (what, name, 100 * max(a for a, _ in all_), len(when), len(frames), frames[when[0]].get("t", when[0] / 20), frames[when[-1]].get("t", when[-1] / 20)) + "".join("  " + frames[k]["by"] for k in (when[0], when[-1]) if "by" in frames[k]))
    print("ALL passed" if not bad else "%d moves fail" % bad)
    return bad > 0


if __name__ == "__main__":
    sys.exit(main())
