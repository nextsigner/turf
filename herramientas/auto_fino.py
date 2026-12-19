# Afina los 4 autos que deja glb_auto.py (se corre UNA vez, después de glb_auto.py):
#  - pintura: rellena los parches que quedaron sin pintar, saca manchitas y empareja el color
#    (deja las juntas de los paneles), en auto/pintura1..12.jpg
#  - material (auto/<modelo>/mr.jpg): rugosidad y metal propios de la pintura, los vidrios y lo
#    demás; en el canal rojo va la oclusión (cuánto cielo ve cada punto: oscurece los recovecos)
#  - normales de la chapa y los vidrios alisadas, para que los reflejos no se vean "derretidos"
#  - versiones livianas para la carrera: carroceria_medio/_lejos.mesh y rueda_l.mesh, con su propia
#    textura chica (pintura<n>_l.jpg, mr_l.jpg, luces_l.jpg: el auto visto de cada lado)
#  - sombra.png de cada auto: la sombra de contacto en el piso
# Uso (desde la raíz del repo): python3 herramientas/auto_fino.py
import numpy as np, os, sys, struct, subprocess, tempfile, json, cv2
from PIL import Image
from scipy.spatial import cKDTree
from scipy import ndimage as nd
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malla import guardar_tan, guardar
AQUI = os.path.dirname(os.path.abspath(__file__)); T = 2048
nrm = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)


def leer_tan(ruta):
    b = open(ruta, 'rb').read(); h = struct.unpack('<14I', b[12:68]); o = b.index(b'attr_binormal\0') + 14; o += 4 - o % 4
    v = np.frombuffer(b, '<f4', h[4] // 4, o).reshape(-1, 14).astype(float); o += h[4]; o += 4 - o % 4
    return v, np.frombuffer(b, '<u2', h[7] // 2, o).reshape(-1, 3).astype(np.int64)


def compilar(n):
    ex = os.path.join(tempfile.gettempdir(), n); subprocess.run(['g++', '-O2', '-march=native', '-pthread', '-w', '-o', ex, f'{AQUI}/{n}.cpp'], check=True); return ex


def texels(v, F, n):
    """qué triángulo cae en cada texel (a n x n) y sus coordenadas, para pasar datos a la textura"""
    U = np.stack([v[:, 6] * n, (1 - v[:, 7]) * n], 1); tri = np.full((n, n), -1, np.int32); bar = np.zeros((n, n, 3), np.float32)
    for k, (a, b, c) in enumerate(F):
        p, q, r = U[a], U[b], U[c]; x0, x1 = int(max(0, min(p[0], q[0], r[0]) - 1)), int(min(n - 1, max(p[0], q[0], r[0]) + 1)); y0, y1 = int(max(0, min(p[1], q[1], r[1]) - 1)), int(min(n - 1, max(p[1], q[1], r[1]) + 1))
        d = (q[1] - r[1]) * (p[0] - r[0]) + (r[0] - q[0]) * (p[1] - r[1])
        if abs(d) < 1e-9 or x1 < x0 or y1 < y0: continue
        X = np.arange(x0, x1 + 1)[None] + .5; Y = np.arange(y0, y1 + 1)[:, None] + .5
        l0 = ((q[1] - r[1]) * (X - r[0]) + (r[0] - q[0]) * (Y - r[1])) / d; l1 = ((r[1] - p[1]) * (X - r[0]) + (p[0] - r[0]) * (Y - r[1])) / d; l2 = 1 - l0 - l1; m = (l0 > -.02) & (l1 > -.02) & (l2 > -.02)
        tri[y0:y1 + 1, x0:x1 + 1][m] = k; bar[y0:y1 + 1, x0:x1 + 1][m] = np.stack([l0, l1, l2], -1)[m]
    return tri, bar


def estirar(a, m, veces=8):
    """extiende los bordes de cada isla, para que el filtrado no traiga el fondo"""
    i = nd.distance_transform_edt(~m, return_distances=False, return_indices=True); d = nd.distance_transform_edt(~m); r = a.copy(); s = (~m) & (d < veces); r[s] = a[i[0][s], i[1][s]]; return r


def reducir(v, F, objetivo, ex):
    """baja los triángulos sin cuidar la textura; cada vértice se queda con la normal del original"""
    _, pri, s = np.unique(np.round(v[:, :3], 3), axis=0, return_index=True, return_inverse=True); s = s.ravel(); G = s[F]; G = G[(G[:, 0] != G[:, 1]) & (G[:, 1] != G[:, 2]) & (G[:, 0] != G[:, 2])]; P = v[pri, :3]
    N = np.zeros((len(P), 3)); np.add.at(N, s, v[:, 3:6]); N = nrm(N)
    with tempfile.TemporaryDirectory() as d:
        open(f'{d}/a', 'wb').write(struct.pack('<II', len(P), len(G)) + P.astype('<f4').tobytes() + np.zeros((len(P), 2), '<f4').tobytes() + G.astype('<u4').tobytes())
        subprocess.run([ex, f'{d}/a', f'{d}/b', str(objetivo), 'sinuv'], check=True, stderr=subprocess.DEVNULL); b = open(f'{d}/b', 'rb').read()
    nv, nf = struct.unpack('<II', b[:8]); p = np.frombuffer(b, '<f4', nv * 3, 8).reshape(-1, 3).astype(float); H = np.frombuffer(b, '<u4', nf * 3, 8 + nv * 20).reshape(-1, 3).astype(np.int64)
    return p, N[cKDTree(P).query(p)[1]], H


# ---------- textura de las versiones livianas: el auto visto de los 5 lados, en una sola imagen de 1024 ----------
E = 6.85                                                          # píxeles por unidad
# vista: (eje u, signo, eje v, signo, eje que mira, signo, x, y): u y v son píxeles desde (x, y)
VISTAS = {'izq': (2, -1, 1, -1, 0, 1, 2, 2), 'der': (2, 1, 1, -1, 0, -1, 2, 262), 'techo': (2, -1, 0, -1, 1, 1, 2, 522), 'frente': (1, 1, 0, 1, 2, 1, 764, 2), 'atras': (1, 1, 0, 1, 2, -1, 764, 330)}
RUEDA_XY, RUEDA_T, NEGRO = (764, 664), 236, (40, 960)


def proyectar(P, vista):
    a, sa, b, sb, c, sc, x, y = VISTAS[vista]; mn, mx = np.array([-24.0, 0, -55.5]), np.array([24.0, 37.5, 55.5]); f = lambda e, s: (P[:, e] - mn[e]) if s > 0 else (mx[e] - P[:, e])
    return np.stack([x + f(a, sa) * E, y + f(b, sb) * E], 1), P[:, c] * sc


def hornear(v, F, uv2, prof, n=1024):
    """para cada píxel, la UV original del triángulo que queda más adelante"""
    Z = np.full((n, n), -1e9); R = np.zeros((n, n, 2)); hay = np.zeros((n, n), bool)
    for a, b, c in F:
        p, q, r = uv2[a], uv2[b], uv2[c]; x0, x1, y0, y1 = int(min(p[0], q[0], r[0])), int(max(p[0], q[0], r[0])) + 1, int(min(p[1], q[1], r[1])), int(max(p[1], q[1], r[1])) + 1; d = (q[1] - r[1]) * (p[0] - r[0]) + (r[0] - q[0]) * (p[1] - r[1])
        if abs(d) < 1e-9 or x0 < 0 or y0 < 0 or x1 >= n or y1 >= n: continue
        X = np.arange(x0, x1 + 1)[None] + .5; Y = np.arange(y0, y1 + 1)[:, None] + .5; l0 = ((q[1] - r[1]) * (X - r[0]) + (r[0] - q[0]) * (Y - r[1])) / d; l1 = ((r[1] - p[1]) * (X - r[0]) + (p[0] - r[0]) * (Y - r[1])) / d; l2 = 1 - l0 - l1
        z = l0 * prof[a] + l1 * prof[b] + l2 * prof[c]; m = (l0 >= 0) & (l1 >= 0) & (l2 >= 0) & (z > Z[y0:y1 + 1, x0:x1 + 1])
        if m.any(): Z[y0:y1 + 1, x0:x1 + 1][m] = z[m]; R[y0:y1 + 1, x0:x1 + 1][m] = (l0[..., None] * v[a, 6:8] + l1[..., None] * v[b, 6:8] + l2[..., None] * v[c, 6:8])[m]; hay[y0:y1 + 1, x0:x1 + 1][m] = True
    return R, hay


def liviano(mod, M, info, nums, red):
    v, F = M['carroceria']; R = np.zeros((1024, 1024, 2)); H = np.zeros((1024, 1024), bool)
    for vi in VISTAS: q, z = proyectar(v[:, :3], vi); a, h = hornear(v, F, q, z); R[h] = a[h]; H |= h
    w, G = M['rueda0']; k = (RUEDA_T / 2 - 3) / (np.hypot(w[:, 1], w[:, 2]).max()); q = np.stack([RUEDA_XY[0] + RUEDA_T / 2 - w[:, 2] * k, RUEDA_XY[1] + RUEDA_T / 2 - w[:, 1] * k], 1); a, h = hornear(w, G, q, w[:, 0] * 1.0); R[h] = a[h]; H |= h
    def pasar(ruta, sal, n, negro):
        im = np.asarray(Image.open(ruta).convert('RGB')).astype(np.float32); t = im.shape[0]
        # se lee la imagen achicada, para que no titile
        im = cv2.GaussianBlur(im, (0, 0), t / 1024 * 0.45); r = cv2.remap(im, (R[..., 0] * t - .5).astype(np.float32), ((1 - R[..., 1]) * t - .5).astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
        r[~H] = 0; r = estirar(r, H, 14); r[900:, :760] = negro; Image.fromarray(np.clip(r, 0, 255).astype(np.uint8)).resize((n, n), Image.LANCZOS).save(sal, quality=90)
    for n in nums: pasar(f'auto/pintura{n}.jpg', f'auto/pintura{n}_l.jpg', 1024, (14, 14, 15))
    pasar(f'auto/{mod}/mr.jpg', f'auto/{mod}/mr_l.jpg', 1024, (150, 215, 0)); pasar(f'auto/{mod}/luces.jpg', f'auto/{mod}/luces_l.jpg', 512, (0, 0, 0)); tot = {}
    for suf, obj in (('medio', 9000), ('lejos', 2600)):
        p, N, G = reducir(v, F, obj, red); fn = nrm(np.cross(p[G[:, 1]] - p[G[:, 0]], p[G[:, 2]] - p[G[:, 0]])); fn = nrm(fn + 0.6 * nrm(N[G].sum(1)))
        pesos = np.stack([fn[:, 0], -fn[:, 0], fn[:, 1], fn[:, 2] * 1.05, -fn[:, 2] * 1.05, -fn[:, 1]], 1); cual = pesos.argmax(1); P2, N2, U2, F2, o = [], [], [], [], 0
        for i, vi in enumerate(list(VISTAS) + ['abajo']):
            g = G[cual == i]
            if not len(g): continue
            u, g2 = np.unique(g, return_inverse=True); q = proyectar(p[u], vi)[0] if vi != 'abajo' else np.tile(np.array(NEGRO, float), (len(u), 1)); P2.append(p[u]); N2.append(N[u]); U2.append(np.stack([q[:, 0] / 1024, 1 - q[:, 1] / 1024], 1)); F2.append(g2.reshape(-1, 3) + o); o += len(u)
        guardar(f'auto/{mod}/carroceria_{suf}.mesh', np.vstack(P2), np.vstack(N2), np.vstack(U2), np.vstack(F2)); tot[suf] = len(G)
    # rueda: un cilindro con la foto de la rueda de verdad en la cara de afuera (una sola, para las 4)
    n = 20; ra = np.hypot(w[:, 1], w[:, 2]).max() * 0.985; x1 = np.percentile(w[:, 0], 98); x0 = np.percentile(w[:, 0], 2); a = np.linspace(0, 2 * np.pi, n, endpoint=False); P, N, U, G, o = [], [], [], [], 0; neg = (NEGRO[0] / 1024, 1 - NEGRO[1] / 1024)
    for x, sg, foto in ((x1, 1, True), (x0, -1, False)):
        for j in range(n): y, z = ra * np.cos(a[j]), ra * np.sin(a[j]); P.append((x, y, z)); N.append((sg, 0, 0)); U.append(((RUEDA_XY[0] + RUEDA_T / 2 - z * k) / 1024, 1 - (RUEDA_XY[1] + RUEDA_T / 2 - y * k) / 1024) if foto else neg)
        G += [(o, o + j, o + j + 1) if sg > 0 else (o, o + j + 1, o + j) for j in range(1, n - 1)]; o += n
    for x in (x0, x1):
        for j in range(n): P.append((x, ra * np.cos(a[j]), ra * np.sin(a[j]))); N.append((0, np.cos(a[j]), np.sin(a[j]))); U.append(neg)
    for j in range(n): i = (j + 1) % n; G += [(o + j, o + i, o + n + j), (o + i, o + n + i, o + n + j)]
    P, N, G = np.array(P), np.array(N), np.array(G); mal = (np.cross(P[G[:, 1]] - P[G[:, 0]], P[G[:, 2]] - P[G[:, 0]]) * N[G[:, 0]]).sum(1) < 0; G[mal] = G[mal][:, ::-1]; guardar(f'auto/{mod}/rueda_l.mesh', P, N, U, G); return tot


def alisar_normales(v, F, zona, veces):
    """promedia la normal con las vecinas solo si miran casi para el mismo lado (los filos quedan)"""
    _, s = np.unique(np.round(v[:, :3], 3), axis=0, return_inverse=True); s = s.ravel(); m = s.max() + 1
    N = np.zeros((m, 3)); np.add.at(N, s, v[:, 3:6]); N = nrm(N); z = np.zeros(m); np.maximum.at(z, s, zona.astype(float))
    E = np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); E = s[E]; E = np.unique(np.sort(E, 1), axis=0); E = E[E[:, 0] != E[:, 1]]; a, b = np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]]
    P = np.zeros((m, 3)); P[s] = v[:, :3]
    for _ in range(veces):
        w = np.clip(((N[a] * N[b]).sum(1) - 0.90) / 0.08, 0, 1) * np.minimum(z[a], z[b]); S = N * 1.0; np.add.at(S, a, N[b] * w[:, None]); N = nrm(S)
    r = v.copy(); igual = (v[:, 3:6] * N[s]).sum(1) > 0.80; n = np.where(igual[:, None], N[s], v[:, 3:6]); r[:, 3:6] = n
    t = nrm(v[:, 8:11] - n * (v[:, 8:11] * n).sum(1, keepdims=True)); lado = np.sign((np.cross(n, t) * v[:, 11:14]).sum(1)); lado[lado == 0] = 1; r[:, 8:11] = t; r[:, 11:14] = np.cross(n, t) * lado[:, None]; return r


def main():
    red, ocl = compilar('reducir'), compilar('oclusion'); info = json.load(open('auto/modelos.json'))
    for k in range(4):
        mod = f'auto{k + 1}'; nums = [k + 1, k + 5, k + 9]; img = {n: np.asarray(Image.open(f'auto/pintura{n}.jpg').convert('RGB')).astype(np.float32) / 255 for n in nums}
        piezas = [('carroceria', np.zeros(3))] + [(f'rueda{i}', np.array(info[mod]['ruedas'][i])) for i in range(4)]; M = {n: leer_tan(f'auto/{mod}/{n}.mesh') for n, _ in piezas}
        v, F = M['carroceria']; tri, bar = texels(v, F, T); cub = tri >= 0
        # --- pintado: donde las 3 versiones de color difieren
        A = np.stack([img[n] for n in nums]); dif = (A.max(0) - A.min(0)).max(2); pint = (dif > 0.16) & cub
        prom = A.min(0); sat = prom.max(2) - prom.min(2); lum = prom.mean(2)
        pos = np.zeros((T, T, 3), np.float32); ys, xs = np.nonzero(cub); pos[ys, xs] = (v[F[tri[ys, xs]], :3] * bar[ys, xs][..., None]).sum(1)
        nor = np.zeros((T, T, 3), np.float32); nor[ys, xs] = nrm((v[F[tri[ys, xs]], 3:6] * bar[ys, xs][..., None]).sum(1))
        # qué parte de lo que hay alrededor (en 3D) está pintada: en una grilla de 0,5 unidades
        base = pos[cub].min(0) - 4; med_ = tuple(((pos[cub].max(0) + 4 - base) / 0.5).astype(int) + 1); ix = ((pos[ys, xs] - base) / 0.5).astype(int); cu_ = np.ravel_multi_index(ix.T, med_)
        tot_ = np.bincount(cu_, minlength=np.prod(med_)).reshape(med_).astype(np.float32); pin_ = np.bincount(cu_, weights=pint[ys, xs], minlength=np.prod(med_)).reshape(med_).astype(np.float32)
        def fraccion(mask, r):
            a, b = nd.gaussian_filter(pin_, r), nd.gaussian_filter(tot_, r); g = a / np.maximum(b, 1e-6); c = ((pos[mask] - base) / 0.5 - 0.5).T; return nd.map_coordinates(g, c, order=1)
        cand = cub & ~pint & (sat < 0.16) & (lum > 0.60); fr = np.zeros((T, T), np.float32); fr[cand] = fraccion(cand, 3.0)
        # (atrás todo lo blanco es chapa; adelante puede ser un faro: ahí solo lo rodeado de pintura)
        patente = (np.abs(pos[..., 0]) < 10) & (pos[..., 1] > 11) & (pos[..., 2] < -36); patente &= mod == 'auto3'      # (el único con patente atrás)
        agrega = cand & ~patente & (fr > np.where(pos[..., 2] < -36, 0.30, 0.45))
        man = pint.copy(); f2 = np.ones((T, T), np.float32); f2[man] = fraccion(man, 1.8); optica = (np.abs(pos[..., 0]) > 8) & (pos[..., 2] > 36) & (pos[..., 1] > 10.5); saca = man & (f2 < np.where(optica, 0.52, 0.34))      # (en los faros, más estricto)
        nuevo = (pint | agrega) & ~saca; nuevo = nd.binary_opening(nuevo, iterations=1) | (nuevo & pint & ~saca)
        borde = cv2.GaussianBlur(nuevo.astype(np.float32), (0, 0), 0.9)
        for n in nums:
            a = img[n]; med = np.median(a[pint & ~saca], 0); ref = max(med.max(), 1e-3); g = a.max(2) / ref
            g = np.where(agrega, np.clip(lum / np.median(lum[agrega]) if agrega.any() else 1, 0.75, 1.1), g)
            gs = cv2.bilateralFilter(g.astype(np.float32), 7, 0.12, 3); g2 = np.where(gs < 0.72, gs, 0.72 + (gs - 0.72) * 0.30 + 0.196)     # juntas oscuras quedan; lo demás, parejo
            col = med[None, None] * np.clip(g2, 0, 1.08)[..., None]; gris = np.repeat(a.max(2, keepdims=True) * 0.8, 3, 2); r = a.copy(); r[saca] = gris[saca]
            r = r * (1 - borde[..., None]) + col * borde[..., None]; r[~cub & (nd.distance_transform_edt(~cub) > 8)] = a[~cub & (nd.distance_transform_edt(~cub) > 8)]
            Image.fromarray((np.clip(r, 0, 1) * 255).astype(np.uint8)).save(f'auto/pintura{n}.jpg', quality=92)
        # --- vidrios: oscuros o grises, lisos, en la mitad de arriba y no pintados
        mr = np.asarray(Image.open(f'auto/{mod}/mr.jpg').convert('RGB').resize((T, T), Image.BICUBIC)).astype(np.float32) / 255
        vid = cub & ~nuevo & (pos[..., 1] > 21.5) & (np.abs(pos[..., 2]) < 47) & (mr[..., 1] < 0.40); vid = nd.binary_opening(vid, iterations=3)
        zona = nuevo | vid; ver_z = zona[np.clip(((1 - v[:, 7]) * T).astype(int), 0, T - 1), np.clip((v[:, 6] * T).astype(int), 0, T - 1)]; v = alisar_normales(v, F, ver_z, 45); M['carroceria'] = (v, F)
        # --- oclusión (con las 4 ruedas puestas)
        PP, NN, FF, o, rango = [], [], [], 0, {}
        for nm, off in piezas: w, G = M[nm]; PP.append(w[:, :3] + off); NN.append(w[:, 3:6]); FF.append(G + o); rango[nm] = (o, o + len(w)); o += len(w)
        PP, NN, FF = np.vstack(PP), np.vstack(NN), np.vstack(FF); t = tempfile.gettempdir(); open(t + '/oa', 'wb').write(struct.pack('<ii', len(PP), len(FF)) + PP.astype('<f4').tobytes() + NN.astype('<f4').tobytes() + FF.astype('<i4').tobytes())
        subprocess.run([ocl, t + '/oa', t + '/ob', '160'], check=True); ao = np.fromfile(t + '/ob', '<f4'); n1 = 1024; aot = np.ones((n1, n1), np.float32); cu = np.zeros((n1, n1), bool); rue = np.zeros((n1, n1), bool)
        for nm, _ in piezas:
            w, G = M[nm]; tr, ba = texels(w, G, n1); y, x = np.nonzero(tr >= 0); aot[y, x] = (ao[rango[nm][0]:rango[nm][1]][G[tr[y, x]]] * ba[y, x]).sum(1); cu |= tr >= 0
            if nm != 'carroceria': rue |= tr >= 0
        aot = np.clip(aot * 1.12, 0, 1) ** 1.15; chi = lambda m: cv2.resize(m.astype(np.float32), (n1, n1), interpolation=cv2.INTER_AREA)
        p1, v1 = chi(nuevo), chi(vid); m1 = cv2.resize(mr, (n1, n1), interpolation=cv2.INTER_AREA); ru, me = m1[..., 1].copy(), m1[..., 2].copy(); c1 = chi(img[nums[0]].max(2))
        goma = rue & (c1 < 0.30) & (me < 0.35); ru = np.where(goma, np.maximum(ru, 0.82), ru); me = np.where(goma, 0, me)
        rng = np.random.default_rng(3); escama = rng.normal(0, 1, (n1, n1)).astype(np.float32)                        # pintura metalizada: escamas apenas visibles
        ru = ru * (1 - p1) + (0.26 + 0.008 * escama) * p1; me = me * (1 - p1) + (0.12 + 0.015 * escama) * p1; ru = ru * (1 - v1) + 0.03 * v1; me = me * (1 - v1)
        orm = np.dstack([aot, np.clip(ru, 0.03, 1), np.clip(me, 0, 1)]); orm = estirar(orm, cu); Image.fromarray((orm * 255).astype(np.uint8)).save(f'auto/{mod}/mr.jpg', quality=93, subsampling=0)
        nm_ = np.asarray(Image.open(f'auto/{mod}/normal.jpg').convert('RGB')).astype(np.float32) / 255; plano = np.array([.5, .5, 1], np.float32); s = np.maximum(p1 * 0.80, v1 * 0.97)[..., None]; hondo = np.clip(np.linalg.norm(nm_[..., :2] - .5, axis=2) * 6 - 0.9, 0, 1)[..., None] * p1[..., None]
        s = s * (1 - hondo); Image.fromarray((np.clip(nm_ * (1 - s) + plano * s, 0, 1) * 255).astype(np.uint8)).save(f'auto/{mod}/normal.jpg', quality=93, subsampling=0)
        # --- mallas
        for nm, _ in piezas:
            w, G = M[nm]; guardar_tan(f'auto/{mod}/{nm}.mesh', w[:, :3], w[:, 3:6], w[:, 6:8], w[:, 8:11], w[:, 11:14], G)
        tot = liviano(mod, M, info, nums, red)
        # --- sombra de contacto: qué tan cerca del piso está cada parte (cubre 72 x 144; arriba, la cola)
        H, W = 256, 128; alt = np.full((H, W), 60.0); gx = ((PP[:, 0] / 72 + .5) * W).astype(int); gy = ((PP[:, 2] / 144 + .5) * H).astype(int); np.minimum.at(alt, (np.clip(gy, 0, H - 1), np.clip(gx, 0, W - 1)), PP[:, 1])
        alt = nd.grey_erosion(alt, size=(5, 5)); d = np.exp(-alt / 9.0); so = 0.55 * nd.gaussian_filter((alt < 40).astype(float), 5) + 0.55 * nd.gaussian_filter(d, 2.5); so = np.clip(so, 0, 0.92); Image.fromarray(np.dstack([np.zeros((H, W, 3)), so * 255]).astype(np.uint8)).save(f'auto/{mod}/sombra.png')
        print(mod, 'agrega', int(agrega.sum()), 'saca', int(saca.sum()), 'pintado', int(nuevo.sum()), 'vidrio', int(vid.sum()), tot, flush=True)


if __name__ == '__main__': main()
