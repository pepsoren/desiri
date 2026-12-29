# Bali's own bones and what follows them; run inside rig.py. The standard bones keep their names and places; extra:
# fingers<s><1..4><a,b,c> and thumb<s><a,b,c> (index to little finger; knuckle, middle, tip: the names the first-person arms have) under fingers<s> and thumb<s>;
# coat* (the skirt, heads at the hip joints), tail1 (ponytail)
HK, HA = 1.17, 1.05; HF = [((.0285, .0865), (.0335, .0720)), ((.0098, .0895), (.0110, .0755)), ((-.0090, .0870), (-.0120, .0725)), ((-.0262, .0805), (-.0340, .0620))]        # as in build/bali.py round_hand: (across, knuckle), (across at the tip, length)
FJ = [[(t0 - .003, a0, .002), (t0 + L * .43, a0 + (a1 - a0) * .6, -.002), (t0 + L * .75, a0 + (a1 - a0) * .95, -.009), (t0 + L, a1, -.019)] for (a0, t0), (a1, L) in HF]; TJ = [(.026, .026, -.006), (.060, .051, -.013), (.087, .058, -.020), (.108, .056, -.028)]
def hpt(t, a=0, n=0, s='R'):
    """a point of the hand as it was modelled, in metres at his side"""
    m = 1 if s == 'R' else -1; SH_, EL_, WR_, d_, s_, n_ = J[s]; w = WR_ - (WR_ - EL_).normalized() * .004; p = w + (d_ * t + s_ * a * HA + n_ * n) * HK; return V((p.x * m, p.y, p.z))
for s, m in (('R', 1), ('L', -1)):
    q = lambda p, s=s: hpt(*p, s); B['hand' + s] = (B['hand' + s][0], q((.0855, 0, .002)), 'forearm' + s); B['fingers' + s] = (q((.0855, 0, .002)), q((.1165, 0, -.002)), 'hand' + s); B['tips' + s] = (q((.1165, 0, -.002)), q((.159, 0, -.018)), 'fingers' + s); B['thumb' + s] = (q(TJ[0]), q(TJ[1]), 'hand' + s)
    for i, A in enumerate(FJ + [TJ]):
        nm = f'fingers{s}{i + 1}' if i < 4 else 'thumb' + s; up_ = 'fingers' + s if i < 4 else 'thumb' + s
        for k in range(3): B[nm + 'abc'[k]] = (q(A[k]), q(A[k + 1]), up_); up_ = nm + 'abc'[k]
    B['coatF' + s] = (V((.094 * m, .0, .93)), V((.125 * m, .125, .80)), 'hips'); B['coatB' + s] = (V((.094 * m, .0, .93)), V((.125 * m, -.125, .80)), 'hips')
B['tail1'] = (V((0, -.090, 1.616)), V((0, -.142, 1.556)), 'head')
def bhand(s):
    """hand and fingers: each joint bends where that finger has its knuckle"""
    m = 1 if s == 'R' else -1; SH_, EL_, WR_, d_, s_, n_ = (np.array(v) for v in J[s]); w = WR_ - (WR_ - EL_) / np.linalg.norm(WR_ - EL_) * .004
    def f(P):
        P = P * np.array((m, 1, 1)); W = zero(P); q = P - w; t, a, n = q @ d_ / HK, q @ s_ / HK / HA, q @ n_ / HK; H = np.stack([t, a, n], 1)
        def seg(p0, p1): p0, p1 = np.array(p0), np.array(p1); e = p1 - p0; u = (H - p0) @ e / (e @ e); return np.linalg.norm(H - p0 - e * np.clip(u, 0, 1)[:, None], axis=1), u
        dT = np.stack([seg((.034, .032, -.0075), TJ[1])[0], seg(TJ[1], TJ[2])[0], seg(TJ[2], TJ[3])[0]]).min(0) - .0110
        dF = np.stack([np.stack([seg(A[k], A[k + 1])[0] for k in range(3)]).min(0) for A in FJ], 1); i = dF.argmin(1); u1 = seg(TJ[0], TJ[1])[1]; th = ss(.005, -.004, dT - np.minimum(dF.min(1) - .0098, 1)) * ss(.10, .85, u1) * ss(.028, .044, a + .25 * (t - .06)); r = 1 - th
        e = ss(-.024, .016, (P - WR_) @ (d_ + (WR_ - EL_) / np.linalg.norm(WR_ - EL_)) / 2); W[:, I['forearm' + s]] = 1 - e; hand = e * r
        def past(A, k, w): u_ = np.array(A[k + 1]) - np.array(A[k]); v_ = np.array(A[k]) - np.array(A[k - 1]) if k else np.array((1, 0, 0)); n = u_ / np.linalg.norm(u_) + v_ / np.linalg.norm(v_); return ss(-w, w, (H - np.array(A[k])) @ (n / np.linalg.norm(n)))
        for q, A in enumerate(FJ):
            g = (i == q) * e * r; f1, f2, f3 = past(A, 0, .0085), past(A, 1, .0062), past(A, 2, .0055); hand = hand - g * f1
            for k, v in zip('abc', (g * f1 * (1 - f2), g * f1 * f2 * (1 - f3), g * f1 * f2 * f3)): W[:, I[f'fingers{s}{q + 1}{k}']] = v
        W[:, I['hand' + s]] = hand; g2, g3 = past(TJ, 1, .0070), past(TJ, 2, .0060)
        for k, v in zip('abc', (e * th * (1 - g2), e * th * g2 * (1 - g3), e * th * g2 * g3)): W[:, I[f'thumb{s}{k}']] = v
        f.finger = np.where(th > .5, 4, i); return W / W.sum(1, keepdims=True)
    return f
def btorso(P):
    """skin, tunic and padding: body, neck and the shoulders with the arms growing out of them"""
    W = trunk(P); x, y, z = P.T; X = np.abs(x); n = ss(1.500, 1.565, z)[:, None]; h = ss(1.585, 1.640, z + .25 * np.clip(y, -.05, .1))[:, None]; W = W * (1 - n) + rigid('neck')(P) * n * (1 - h) + rigid('head')(P) * n * h
    sep = .186 + .30 * (1.30 - z); o = np.maximum(ss(-.005, .005, X - sep) * (z < 1.335), ss(.105, .185, X) * np.maximum(ss(1.285, 1.375, z), ss(.188, .222, X)) * ss(1.60, 1.50, z))[:, None]; A = np.where((x > 0)[:, None], barm('R')(P), barm('L')(P)); return W * (1 - o) + A * o
def barm(s, stiff=False):
    m = 1 if s == 'R' else -1; sh, el, wr = (np.array(v) for v in J[s][:3]); u0 = (el - sh) / np.linalg.norm(el - sh); v0 = (wr - el) / np.linalg.norm(wr - el); n0 = u0 + v0; n0 /= np.linalg.norm(n0)
    def f(P):
        P = P * np.array((m, 1, 1)); W = zero(P); e = ss(-.050, .050, (P - el) @ n0); b = (1 - ss(-.085, .070, (P - sh) @ u0 + .35 * (P[:, 0] - sh[0]))) * (1 - e); g = 0 if stiff else ss(-.024, .016, (P - wr) @ v0); W[:, I['chest']] = b; W[:, I['upperarm' + s]] = 1 - e - b; W[:, I['forearm' + s]] = e * (1 - g); W[:, I['hand' + s]] = e * g; return W
    return f
def bsleeve(P):
    """his left shoulder: padding and sleeve go over from the chest to the arm in one soft bend, so the cloth does not crumple when he lifts the arm"""
    x, y, z = P.T; o = (P - np.array((-.208, -.026, 1.412))) @ (np.array((-.90, 0, -.43)) / math.hypot(.90, .43)); w = (ss(-.035, .075, o) * np.maximum(ss(1.30, 1.37, z), ss(.186, .228, -x)))[:, None]; b = trunk(P); n = ss(1.500, 1.565, z)[:, None]; b = b * (1 - n) + rigid('neck')(P) * n; a = barm('L')(P); c = a[:, I['chest']].copy(); a[:, I['upperarmL']] += c; a[:, I['chest']] = 0; return b * (1 - w) + a * w
def bskirt(back):
    def f(P):
        W = zero(P); x, y, z = P.T; fl = 1 - ss(.945, 1.040, z); r = ss(-.075, .075, x); c_ = 'coatB' if back else 'coatF'; W[:, I['hips']] = 1 - fl; W[:, I[c_ + 'R']] = fl * r; W[:, I[c_ + 'L']] = fl * (1 - r); return W
    return f
    return f
def bpony(P): W = zero(P); q = ss(0, .030, (P - np.array(B['tail1'][0])) @ np.array((0, -.65, -.75))); W[:, I['head']] = 1 - q; W[:, I['tail1']] = q; return W
def bali_who(part, base, s):
    if part in ('quilt', 'sleeve'): return bsleeve
    if part in ('body', 'tunic'): return btorso
    if part == 'sash': return trunk
    if part == 'skirt': return bskirt('Back' in base)
    if part == 'legs': return legw
    if part in ('handR', 'handL'): return bhand(part[-1])
    if part == 'bracer': return barm('L', True)
    return bpony if base.startswith('PonyEnd') else rigid('head')
def bali_seat():
    """the weapon bone lies where the shaft's middle is in his closed right hand"""
    import json; p = os.path.join(here, 'bali_grips.json'); c = json.load(open(p))['closed']['shaft'] if os.path.exists(p) else (.086, -.042, .2, 0); SH_, EL_, WR_, d_, s_, n_ = J['R']; h = WR_ - (WR_ - EL_).normalized() * .004 + d_ * c[0] + n_ * c[1]; return (h, h + V((0, .1, 0)), 'handR')
