# Arma el ambiente de los 3 circuitos de autos: pasto con manchas, franjas de corte y tierra gastada,
# asfalto con goma, frenadas, pianos, leca, guardarraíl, gomas, carteles, boxes, gradas y árboles.
#   pista/<circuito>/dia/ y noche/    las mismas mallas; las de noche tienen "pintada" en el color de
#                                     cada vértice la luz de las torres (no gasta nada al dibujar)
# En la recta (3 a 10 carriles) lo de la derecha va aparte (_der) y el juego lo corre según el ancho;
# asfalto, líneas, pianos y llegada están en c3..c10.
# Las posiciones de torres y árboles salen de circuito.js y fondo/*.xml (herramientas/circuito.py).
# Uso (desde la raíz del repo): python3 herramientas/ambiente.py   (después de ambiente_texturas.py)
import numpy as np, os, re, json, sys, shutil
from scipy.spatial import cKDTree, Delaunay
from scipy import ndimage as nd
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malla import guardar_color
import circuito as C
from ambiente_texturas import REG, AVISOS
h, PIANO = C.h, 17.0
rng = np.random.default_rng(5)

# ---------- ruido suave que se puede leer en cualquier punto ----------
_R = [nd.gaussian_filter(rng.standard_normal((512, 512)), 2.0, mode='wrap') for _ in range(8)]
_R = [a / a.std() for a in _R]
def ruido(x, z, tam, k=0): return nd.map_coordinates(_R[k], [np.asarray(z) / tam * 4, np.asarray(x) / tam * 4], order=1, mode='grid-wrap')
def paso(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


class Malla:
    """junta piezas; cada una con posición, normal, UV y color por vértice"""
    def __init__(s): s.p, s.n, s.u, s.c, s.f, s.k = [], [], [], [], [], 0
    def agregar(s, p, n, u, c, f):
        p = np.asarray(p, float); m = len(p); s.p.append(p); s.n.append(np.broadcast_to(n, (m, 3))); s.u.append(np.broadcast_to(u, (m, 2))); s.c.append(np.broadcast_to(c, (m, 3))); s.f.append(np.asarray(f) + s.k); s.k += m
    def cuad(s, a, b, c, d, reg='blanco', col=(1, 1, 1), alfa=None):
        """cuadrado a (abajo izq), b (abajo der), c (arriba der), d (arriba izq) visto de frente"""
        a, b, c, d = (np.asarray(q, float) for q in (a, b, c, d)); n = np.cross(b - a, d - a); n = n / max(np.linalg.norm(n), 1e-9)
        x0, y0, x1, y1 = REG[reg]; e = 3; x0 += e; x1 -= e; y0 += e; y1 -= e; U = lambda x, y: (x / 2048, 1 - y / 1536)
        s.agregar([a, b, c, d], n, [U(x0, y1), U(x1, y1), U(x1, y0), U(x0, y0)], col, [[0, 1, 2], [0, 2, 3]])
    def caja(s, centro, ejeA, ejeB, la, lb, y0, y1, col=(1, 1, 1), frente=None, tapa=None, partes=1):
        """caja parada: ejeA y ejeB en el piso, medias medidas la y lb; frente = textura de la cara -ejeB"""
        o = np.array([centro[0], 0, centro[1]]); A = np.array([ejeA[0], 0, ejeA[1]]); B = np.array([ejeB[0], 0, ejeB[1]]); Y = np.array([0, 1.0, 0])
        if np.dot(np.cross(A, Y), -B) < 0: A = -A
        P = lambda a, b, y: o + A * a * la + B * b * lb + Y * y
        for i in range(partes):
            a0, a1 = -1 + 2 * i / partes, -1 + 2 * (i + 1) / partes
            s.cuad(P(a0, -1, y0), P(a1, -1, y0), P(a1, -1, y1), P(a0, -1, y1), frente or 'blanco', (1, 1, 1) if frente else col)
        s.cuad(P(1, 1, y0), P(-1, 1, y0), P(-1, 1, y1), P(1, 1, y1), col=col); s.cuad(P(1, -1, y0), P(1, 1, y0), P(1, 1, y1), P(1, -1, y1), col=col); s.cuad(P(-1, 1, y0), P(-1, -1, y0), P(-1, -1, y1), P(-1, 1, y1), col=col)
        return P
    def datos(s): return np.vstack(s.p), np.vstack(s.n), np.vstack(s.u), np.vstack(s.c), np.vstack(s.f)


class Ambiente:
    def __init__(s, p, js):
        s.p = p; s.nom = p.nombre; s.torres = np.array(js['torres']); s.G0, s.G1 = p.meta - 700, p.meta + 900
        s.sv, x, z, tx, tz, s.paso = p.muestrear(10); s.C = np.stack([x, z], 1); s.T = np.stack([tx, tz], 1); s.N = np.stack([tz, -tx], 1)
        ang = np.unwrap(np.arctan2(tz, tx)); s.modo = 'nearest' if p.abierta else 'wrap'
        # curvatura con signo (+ = dobla a la izquierda); la vuelta entera suma 2 pi: se deriva sin el salto
        d = np.angle(np.exp(1j * (np.roll(ang, -1) - np.roll(ang, 1)))) / (2 * s.paso)
        if p.abierta: d[:] = 0
        s.kc = nd.gaussian_filter1d(-d, 4, mode=s.modo); s.arbol = cKDTree(s.C)
        t = open(f'fondo/autos_{s.nom}_troncos.xml').read(); s.arboles = np.array([[float(a), float(b)] for a, b in re.findall(r'position="([-\d.]+) [-\d.]+ ([-\d.]+)"', t)]); s.kArb = cKDTree(s.arboles)
        # luces de noche: las torres y las del techo de las gradas
        lx, lz = p.pos(np.arange(s.G0, s.G1 + 1, 320)); i = s.arbol.query(np.stack([lx, lz], 1))[1]; s.luces = np.vstack([s.torres, s.C[i] + s.N[i] * (h + 40)])
        for c in ('dia', 'noche'): os.makedirs(f'pista/{s.nom}/{c}', exist_ok=True)

    def ubicar(s, P):
        """distancia a la línea central con signo (+ izquierda), índice del punto más cercano"""
        d, i = s.arbol.query(P); lado = np.sign(((P - s.C[i]) * s.N[i]).sum(1)); return d * np.where(lado == 0, 1, lado), i

    def luz(s, P):
        """cuánto ilumina cada torre en el piso de noche (multiplica a la luz de la luna)"""
        r = np.zeros(len(P))
        for q in s.luces: r += np.exp(-((P - q) ** 2).sum(1) / (2 * 230.0 ** 2)) + 0.22 * np.exp(-((P - q) ** 2).sum(1) / (2 * 560.0 ** 2))
        return 0.42 + 1.75 * (1 - np.exp(-1.1 * r))[:, None] * np.array([1.0, 0.93, 0.76])

    def guardar(s, nombre, p, n, u, c, f, tope=None):
        guardar_color(f'pista/{s.nom}/dia/{nombre}.mesh', p, n, u, c, f)
        alfa = c[:, 3:] if c.shape[1] == 4 else np.ones((len(c), 1))
        guardar_color(f'pista/{s.nom}/noche/{nombre}.mesh', p, n, u, np.hstack([c[:, :3] * s.luz(p[:, [0, 2]]), alfa]), f)
        s.info[nombre] = len(f)

    def cinta(s, oo, y, paso_, s0=None, s1=None, vEsc=1.0):
        """tira a lo largo del circuito con varias columnas (offsets oo, de derecha a izquierda)"""
        sv, x, z, tx, tz, _ = s.p.muestrear(paso_, s0, s1, cerrar=True); oo = np.asarray(oo, float); m, k = len(sv), len(oo)
        O = np.tile(oo[None], (m, 1)); Yv = np.broadcast_to(np.asarray(y, float), (m, k)); X = x[:, None] + tz[:, None] * O; Z = z[:, None] - tx[:, None] * O
        P = np.stack([X, Yv, Z], 2).reshape(-1, 3); S = np.repeat(sv, k); a = np.arange(m * k).reshape(m, k)
        i0, i1, j0, j1 = a[:-1, :-1].ravel(), a[1:, :-1].ravel(), a[:-1, 1:].ravel(), a[1:, 1:].ravel()
        return P, S, O.ravel(), np.vstack([np.stack([i0, i1, j0], 1), np.stack([i1, j1, j0], 1)])

    # ---------- dónde entran las cosas a los costados ----------
    def libre(s, lado, o):
        """para cada punto del circuito: ¿el punto a distancia o de ese lado no pisa otra parte de la pista?"""
        q = s.C + s.N * (lado * np.asarray(o))[:, None] if np.ndim(o) else s.C + s.N * lado * o
        d = s.arbol.query(q)[0]; return d > np.abs(o) - 5

    def tramos(s, ok, minimo=20):
        """pedazos seguidos de puntos que sirven: listas de índices (en los cerrados dan la vuelta)"""
        n = len(ok)
        if ok.all(): return [np.r_[np.arange(n), 0]] if not s.p.abierta else [np.arange(n)]
        ini = 0 if s.p.abierta else int(np.argmin(ok)); r, act = [], []
        for k in range(n):
            i = (ini + k) % n
            if ok[i]: act.append(i)
            else:
                if len(act) >= minimo: r.append(np.array(act))
                act = []
        if len(act) >= minimo: r.append(np.array(act))
        return r

    def cerca_gradas(s, margen=0):
        sv = s.sv if s.p.abierta else np.where(s.sv < s.p.L / 2, s.sv, s.sv - s.p.L); return (sv > s.G0 - margen) & (sv < s.G1 + margen)

    def costados(s):
        """offset del guardarraíl de cada lado y dónde hay leca (afuera de las curvas cerradas)"""
        n = len(s.sv); s.rail, s.leca = {}, {}
        for lado in (1, -1):
            curva = np.clip((s.kc * -lado - 1 / 750) / (1 / 420 - 1 / 750), 0, 1)              # afuera: dobla para el otro lado
            fuerza = nd.gaussian_filter1d(nd.maximum_filter1d((curva > 0.3).astype(float), 13, mode=s.modo), 9, mode=s.modo)
            if lado > 0: fuerza = fuerza * (1 - nd.gaussian_filter1d(s.cerca_gradas(250).astype(float), 8, mode=s.modo))
            # si otra parte de la pista está cerca, la leca se achica
            for _ in range(12):
                mal = ~s.libre(lado, h + 95 + 130 * fuerza); fuerza = np.where(mal, fuerza * 0.7, fuerza)
            fuerza = nd.gaussian_filter1d(fuerza, 5, mode=s.modo); s.leca[lado] = fuerza
            o = h + 88 + 125 * fuerza
            if lado > 0: g = nd.gaussian_filter1d(s.cerca_gradas(120).astype(float), 5, mode=s.modo); o = o * (1 - g) + (h + 34) * g
            s.rail[lado] = o

    # ---------- piso ----------
    def color_pasto(s, P, recta_der=False):
        x, z = P[:, 0], P[:, 1]; o, i = s.ubicar(P); d = np.abs(o)
        verde = np.array([0.135, 0.205, 0.050]); oscuro = np.array([0.075, 0.140, 0.032]); seco = np.array([0.27, 0.25, 0.095]); tierra = np.array([0.25, 0.175, 0.105])
        a = paso(-1.2, 1.4, ruido(x, z, 900, 0) + 0.5 * ruido(x, z, 260, 1))[:, None]; c = oscuro * (1 - a) + verde * a
        b = (0.55 * paso(0.5, 2.0, ruido(x, z, 600, 2) + 0.6 * ruido(x, z, 170, 3)))[:, None]; c = c * (1 - b) + seco * b
        # franjas de corte, a lo largo de la pista, cerca del circuito
        fr = np.clip(np.sin((d - h) / 46 * np.pi) * 3, -1, 1) * (1 - paso(330, 560, d)); c = c * (1 + 0.20 * fr)[:, None]
        # tierra gastada junto a los pianos, más afuera de las curvas
        afuera = np.clip(-np.sign(o) * s.kc[i] * 500, 0, 1); ancho = 9 + 11 * ruido(x, z, 150, 4) + 8 * ruido(x, z, 60, 5) + 34 * afuera
        t = (1 - paso(0, 1, (d - h - PIANO - 2) / np.maximum(ancho, 5)))[:, None] * 0.85; c = c * (1 - t) + tierra * t
        # sombra al pie de los árboles, de las gradas y del guardarraíl
        if len(s.arboles): da = s.kArb.query(P)[0]; c = c * (1 - 0.62 * np.exp(-(da / 52) ** 2))[:, None]
        for lado in (1, -1): dr = np.abs(o * lado - s.rail[lado][i]); c = c * (1 - 0.35 * np.exp(-(dr / 14) ** 2) * (o * lado > 0))[:, None]
        g = s.cerca_gradas()[i] & (o > h + 50) & (o < h + 235); c = np.where(g[:, None], c * 0.55, c)
        return c * 1.75                                                                        # (la textura promedia menos de 1)

    def suelo(s):
        C0 = s.C; ext = 9200; pts = []
        # denso cerca de la pista, cada vez más ralo lejos
        for o in (h - 12, h + 8, h + 20, h + 32, h + 46, h + 62, h + 78, h + 100, h + 123, h + 146, h + 180, h + 215, h + 255, h + 300, h + 360):
            k = max(2, int(round((26 if o < h + 70 else 40 if o < h + 200 else 60) / s.paso * (3.2 if s.p.abierta else 1))))
            for lado in (1, -1):
                q = C0[::k] + s.N[::k] * lado * o; pts.append(q[s.arbol.query(q)[0] > o - 6])
        x0, x1 = C0[:, 0].min() - ext, C0[:, 0].max() + ext; z0, z1 = C0[:, 1].min() - ext, C0[:, 1].max() + ext
        for tam, dmin, dmax in ((75 if not s.p.abierta else 170, h + 385, 1150), (210 if not s.p.abierta else 380, 1150, 3300), (800, 3300, 1e9)):
            gx, gz = np.meshgrid(np.arange(x0, x1, tam), np.arange(z0, z1, tam)); q = np.stack([gx.ravel(), gz.ravel()], 1) + rng.uniform(-0.3, 0.3, (gx.size, 2)) * tam; d = s.arbol.query(q)[0]; pts.append(q[(d >= dmin) & (d < dmax)])
        q = s.arboles; pts.append(q); ar = np.linspace(0, 2 * np.pi, 5, endpoint=False)
        for r in (45, 95): pts.append((q[:, None] + r * np.stack([np.cos(ar), np.sin(ar)], 1)[None]).reshape(-1, 2))
        pts.append(np.array([[x0, z0], [x1, z0], [x0, z1], [x1, z1]])); P = np.vstack(pts)
        _, uni = np.unique(np.round(P / 9), axis=0, return_index=True); P = P[uni]
        def hacer(nombre, P):
            F = Delaunay(P).simplices; a, b, c = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]; giro = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
            F[giro > 0] = F[giro > 0][:, ::-1]                                                # cara hacia arriba
            s.guardar(nombre, np.stack([P[:, 0], np.full(len(P), -0.5), P[:, 1]], 1), np.tile([0, 1, 0], (len(P), 1)), P / 110, s.color_pasto(P), F)
        if not s.p.abierta: hacer('suelo', P); return
        # recta: izquierda (hacia -z) hasta el medio de la pista, y derecha desde el borde
        bx = np.arange(x0, x1, 400.0); borde = lambda z: np.stack([bx, np.full(len(bx), z)], 1)
        hacer('suelo', np.vstack([P[P[:, 1] < -h + 13], borde(0.0)])); hacer('suelo_der', np.vstack([P[P[:, 1] > h + 1], borde(h - 2)]))

    def asfalto(s):
        def colorear(P, S, O, carriles):
            xz = P[:, [0, 2]]; i = s.arbol.query(xz)[1]; x, z = xz.T
            c = 1 + 0.05 * ruido(x, z, 700, 5) + 0.022 * ruido(x, z, 170, 6)
            if carriles:                                                                      # recta: dos huellas por carril
                o = (O - h) % 50 - 25; gom = 0.36 * (np.exp(-((o - 11) / 6) ** 2) + np.exp(-((o + 11) / 6) ** 2)) + 0.10
            else:
                k = nd.gaussian_filter1d(s.kc, 9, mode=s.modo); ap = np.tanh(k * 420) * 68; lejos = nd.gaussian_filter1d(ap, 42, mode=s.modo); linea = np.clip(1.45 * ap - 0.95 * lejos, -82, 82); linea = nd.gaussian_filter1d(linea, 6, mode=s.modo)
                f = np.clip(np.abs(nd.gaussian_filter1d(np.abs(s.kc), 16, mode=s.modo)) * 420, 0, 1)[i]
                gom = (0.22 + 0.26 * f) * np.exp(-((O - linea[i]) / 30) ** 2) + 0.15 * np.exp(-(O / 75) ** 2) + 0.07 * np.cos(O / 50 * 2 * np.pi + np.pi)
            largada = np.exp(-((S - (-60)) / 220) ** 2) + (0 if s.p.abierta else np.exp(-((S - s.p.L + 60) / 220) ** 2)); gom = gom + 0.10 * largada
            c = c * (1 - np.clip(gom, 0, 0.62)); col = np.repeat(c[:, None], 3, 1)
            der = (h - 50 * carriles) if carriles else -h; e = np.minimum(h - O, O - der); polvo = (0.65 * np.exp(-(np.maximum(e, 0) / 9) ** 2) * np.clip(0.7 + 0.5 * ruido(x, z, 160, 7), 0, 1.3))[:, None]
            return col * (1 - 0.6 * polvo) + polvo * np.array([1.75, 1.45, 1.05])
        def pista(nombre, der, paso_, carriles):
            oo = np.arange(der, h + 0.1, 12.5 if carriles else 250 / 24); P, S, O, F = s.cinta(oo, 0, paso_); xz = P[:, [0, 2]]
            uv = np.stack([O / 170, S / 170], 1) if carriles else np.stack([O / 170, (S - S.min()) / (S.max() - S.min()) * round((S.max() - S.min()) / 170)], 1)
            s.guardar(nombre, P, np.tile([0, 1, 0], (len(P), 1)), uv, colorear(P, S, O, carriles), F)
        def lineas(nombre, offs, paso_):
            m = Malla()
            for o in offs:
                P, S, O, F = s.cinta([o - 1.5, o + 1.5], 0.3, paso_); g = 0.80 + 0.13 * ruido(P[:, 0], P[:, 2], 90, 2); m.agregar(P, (0, 1, 0), (0, 0), np.clip(g, 0.4, 1)[:, None] * np.array([0.88, 0.88, 0.84]), F)
            s.guardar(nombre, *m.datos())
        def pianos(nombre, tr, der, paso_):
            m = Malla()
            for s0, s1 in tr:
                for lado, b in ((1, h), (-1, -der)):
                    oo = np.array([0, 0.36, 0.72, 1.0]); y = np.array([0.15, 0.7, 0.95, 0.35]); o = b + PIANO * oo
                    if lado > 0: P, S, O, F = s.cinta(o, y, paso_, s0, s1); u = np.tile(oo, len(P) // 4)
                    else: P, S, O, F = s.cinta(-o[::-1], y[::-1], paso_, s0, s1); u = np.tile(oo[::-1], len(P) // 4)
                    m.agregar(P, (0, 1, 0), np.stack([u, (S - S.min()) / 320], 1), (1, 1, 1), F)
            s.guardar(nombre, *m.datos())
        if s.p.abierta:
            for n in range(3, 11):
                for c in ('dia', 'noche'): os.makedirs(f'pista/recta/{c}/c{n}', exist_ok=True)
                der = h - 50 * n; pista(f'c{n}/asfalto', der, 170, n); lineas(f'c{n}/lineas', np.arange(der, h + 1, 50), 200); pianos(f'c{n}/pianos', [(None, None)], der, 160)
        else:
            pista('asfalto', -h, 20, 0); lineas('lineas', [-h, h] if s.nom == 'galvez' else np.arange(-h, h + 1, 50), 20)
            curva = nd.maximum_filter1d((np.abs(s.kc) > 1 / 900).astype(int), 17, mode='wrap') > 0
            if s.nom == 'galvez':                                                             # (como el real) solo en las curvas
                tr = []
                for t in s.tramos(curva, 5): a, b = s.sv[t[0]], s.sv[t[-1]]; tr.append((a, b if b > a else b + s.p.L))
            else: tr = [(None, None)]
            pianos('pianos', tr, -h, 14 if s.nom == 'galvez' else 20)

    def frenadas(s):
        """marcas de goma finas antes y adentro de las curvas, y las de la largada (transparentes)"""
        p_, c_, f_, k = [], [], [], 0; marcas = []
        if not s.p.abierta:
            for t in s.tramos(np.abs(s.kc) > 1 / 600, 8):
                sg = np.sign(s.kc[t].mean()); a = s.sv[t[0]]
                for _ in range(9 if len(t) > 14 else 5): marcas.append((a + rng.uniform(-330, -30), rng.uniform(110, 330), -sg * rng.uniform(-10, 85), sg * rng.uniform(10, 60)))
        carr = [-100, -50, 0, 50, 100] if not s.p.abierta else []
        for o in carr:
            for q in (0, -170, -85): marcas.append((-30 + q, rng.uniform(120, 260), o, rng.uniform(-3, 3)))
        for a, largo, o, deriva in marcas:
            n = max(4, int(largo / 14)); ss = a + np.linspace(0, largo, n); x, z = s.p.pos(ss); xb, zb = s.p.pos(ss + 1); tx, tz = xb - x, zb - z; t = np.linspace(0, 1, n); oo = np.clip(o + deriva * t ** 1.8, -h + 14, h - 14)
            al = rng.uniform(0.35, 0.65) * np.minimum(1, np.minimum(t * 5, (1 - t) * 2.2))
            for rueda in (-9, 9):
                for w in (-2.6, 2.6): q = oo + rueda + w; p_.append(np.stack([x + tz * q, np.full(n, 0.2), z - tx * q], 1)); c_.append(np.stack([al * 0 + 0.012] * 3 + [al], 1))
                i = np.arange(n - 1) + k; f_ += [np.stack([i, i + 1, i + n], 1), np.stack([i + 1, i + n + 1, i + n], 1)]; k += 2 * n
        if p_: P = np.vstack(p_); s.guardar('frenadas', P, np.tile([0, 1, 0], (len(P), 1)), np.zeros((len(P), 2)), np.vstack(c_), np.vstack(f_))

    def grava(s):
        m = Malla()
        for lado in (1, -1):
            for t in s.tramos(s.leca[lado] > 0.22, 8):
                f = s.leca[lado][t]; N = s.N[t] * lado; col = np.linspace(0, 1, 6); L = np.arange(len(t)); e = np.minimum(1, np.minimum(L, L[::-1]) / 7.0)
                a = h + 30 + 5 * ruido(L * 10, 0 * L, 60, 3) + (1 - e) * 45 * f; b = s.rail[lado][t] - 9 + 3 * ruido(L * 10, 0 * L + 40, 50, 4) - (1 - e) * 45 * f; b = np.maximum(b, a + 1)
                O = a[:, None] + (b - a)[:, None] * col; q = s.C[t][:, None] + N[:, None] * O[..., None]; P = np.stack([q[..., 0], np.full(O.shape, -0.15), q[..., 1]], 2).reshape(-1, 3)
                w = len(col); g = np.arange(len(t) * w).reshape(len(t), w); i0, i1, j0, j1 = g[:-1, :-1].ravel(), g[1:, :-1].ravel(), g[:-1, 1:].ravel(), g[1:, 1:].ravel(); F = np.vstack([np.stack([i0, i1, j0], 1), np.stack([i1, j1, j0], 1)])
                if lado < 0: F = F[:, ::-1]
                c = (0.95 + 0.10 * ruido(P[:, 0], P[:, 2], 110, 1))[:, None] * np.ones(3); bor = np.tile(np.array([0.72, 1, 1, 1, 1, 0.72]), len(t)); m.agregar(P, (0, 1, 0), P[:, [0, 2]] / 95, c * bor[:, None], F)
        if m.k: s.guardar('grava', *m.datos())
        s.hay_grava = m.k > 0

    # ---------- objetos: todo en una malla y una sola textura (pista/objetos.jpg) ----------
    def objetos(s):
        fijo, der = Malla(), Malla(); s.n_avisos = 0; s.n_gomas = 0; s.riel = {1: np.zeros(len(s.sv), int), -1: np.zeros(len(s.sv), int)}
        for lado in (1, -1):
            m = der if s.p.abierta and lado < 0 else fijo; o = s.rail[lado]; ok = s.libre(lado, o); cada = 5 if not s.p.abierta else 8
            for t in s.tramos(ok, 30):
                s.riel[lado][t] = np.round(o[t]); q = s.C[t] + s.N[t] * (lado * o[t])[:, None]; N = s.N[t] * lado; idx = np.arange(0, len(t), cada); idx = idx if idx[-1] == len(t) - 1 else np.r_[idx, len(t) - 1]
                for a, b in zip(idx[:-1], idx[1:]):
                    A, B = np.array([q[a][0], 0, q[a][1]]), np.array([q[b][0], 0, q[b][1]]); y0, y1 = np.array([0, 7.5, 0]), np.array([0, 20.0, 0])
                    if np.dot(np.cross(B - A, y1)[[0, 2]], -N[a]) < 0: A, B = B, A
                    m.cuad(A + y0, B + y0, B + y1, A + y1, 'chapa')
                    w = (B - A) / max(np.linalg.norm(B - A), 1e-6) * 1.3; at = np.array([N[a][0], 0, N[a][1]]) * 0.8
                    m.cuad(A - w + at, A + w + at, A + w + at + [0, 19, 0], A - w + at + [0, 19, 0], col=(0.28, 0.29, 0.30))
                # gomas apiladas delante del guardarraíl, afuera de las curvas más cerradas
                ult = -99
                for j in range(len(t)):
                    if s.leca[lado][t[j]] < 0.72 or (j - ult) * s.paso < 15.5: continue
                    ult = j; s.n_gomas += 1
                    for fila, sep in ((0, 10), (1, 25)):
                        c = q[j] - N[j] * sep + s.T[t[j]] * 7.5 * fila; col = (0.85, 0.06, 0.05) if (s.n_gomas // 3) % 2 else (0.92, 0.92, 0.90)
                        if fila == 0: col = (0.10, 0.10, 0.11)
                        s.goma(m, c, 7.6, 25, col)
                # carteles detrás del guardarraíl, donde la cámara (que mira desde el sur) los ve de frente
                j = 12; puesto = 0
                while j + 12 < len(t):
                    if N[j][1] < -0.30 and not (lado > 0 and s.cerca_gradas(200)[t[j]]):
                        c0, c1 = q[j] + N[j] * 12, q[j + 11] + N[j + 11] * 12; A, B = np.array([c0[0], 15, c0[1]]), np.array([c1[0], 15, c1[1]])
                        if np.dot(np.cross(B - A, [0, 1, 0])[[0, 2]], -N[j]) < 0: A, B = B, A
                        Y = np.array([0, 27.0, 0]); m.cuad(A, B, B + Y, A + Y, f'aviso{int(rng.integers(len(AVISOS)))}'); at = np.array([N[j][0], 0, N[j][1]]) * 1.2; m.cuad(B + at, A + at, A + at + Y, B + at + Y, col=(0.35, 0.36, 0.38)); s.n_avisos += 1; puesto += 1
                        j += 12 if puesto % 4 else 34
                    else: j += 4
        s.boxes(der if s.p.abierta else fijo)
        s.guardar('objetos', *fijo.datos())
        if s.p.abierta: s.guardar('objetos_der', *der.datos())

    def goma(s, m, c, r, alto, col):
        k = 7; a = np.linspace(0, 2 * np.pi, k + 1); x0, y0, x1, y1 = REG['goma']; U = np.linspace(x0 + 3, x1 - 3, k + 1) / 2048; ca, sa = np.cos(a), np.sin(a)
        P = np.vstack([np.stack([c[0] + r * ca, np.full(k + 1, yy), c[1] + r * sa], 1) for yy in (0, alto)]); N = np.tile(np.stack([ca, 0 * ca, sa], 1), (2, 1)); uv = np.vstack([np.stack([U, np.full(k + 1, 1 - v / 1536)], 1) for v in (y1 - 2, y0 + 2)])
        i = np.arange(k); m.agregar(P, N, uv, col, np.vstack([np.stack([i, i + k + 1, i + 1], 1), np.stack([i + 1, i + k + 1, i + k + 2], 1)]))
        x0, y0, x1, y1 = REG['tapa']; cx, cy, R = (x0 + x1) / 2, (y0 + y1) / 2, 60; P = np.stack([c[0] + r * ca[:-1], np.full(k, alto), c[1] + r * sa[:-1]], 1)
        m.agregar(P, (0, 1, 0), np.stack([(cx + R * ca[:-1]) / 2048, 1 - (cy + R * sa[:-1]) / 1536], 1), col, [[0, j + 1, j] for j in range(1, k - 1)])

    def boxes(s, m):
        """edificio de boxes enfrente de las gradas, si entra"""
        s.hay_boxes = False; a, b = s.p.meta - 560, s.p.meta + 640
        for o in (h + 150, h + 200):
            x, z = s.p.pos(np.arange(a, b, 20)); i = s.arbol.query(np.stack([x, z], 1))[1]; q = s.C[i] - s.N[i] * (o + 190)
            if s.arbol.query(q)[0].min() > h + 140: break
        else: return
        s.hay_boxes = True; n = 12; L = (b - a) / n; gris = (0.60, 0.61, 0.63)
        for k in range(n):
            x, z = s.p.pos(a + (k + 0.5) * L); i = s.arbol.query([x, z])[1]; T, N = s.T[i], -s.N[i]; c = s.C[i] + N * (o + 75)
            P = m.caja(c, T, N, L / 2 * 1.005, 75, 0, 72, gris, 'box'); P = m.caja(c + N * 14, T, N, L / 2 * 1.005, 60, 72, 118, gris, 'vidrio')
            u = m.caja(c, T, N, L / 2 * 1.005, 78, 70, 74, (0.8, 0.1, 0.1))
        # techo: 3 paños con RUNIK, que se lee desde la cámara
        for k in range(3):
            x, z = s.p.pos(a + (k + 0.5) * L * 4); i = s.arbol.query([x, z])[1]; T, N = s.T[i], -s.N[i]; c = s.C[i] + N * (o + 89); d = np.array([T[0], 0, T[1]]); e = np.array([N[0], 0, N[1]])
            if d[0] < 0: d = -d
            if np.cross(d, e)[1] < 0: e = -e
            q = np.array([c[0], 118.5, c[1]]); m.cuad(q - d * L * 2 - e * 62, q + d * L * 2 - e * 62, q + d * L * 2 + e * 62, q - d * L * 2 + e * 62, 'techo')
        # piso de la calle de boxes
        oo = -np.array([o + 1, h + 112.0]); P, S, O, F = s.cinta(oo, -0.05, 60, a - 60, b + 60); x0, y0, x1, y1 = REG['blanco']; m.agregar(P, (0, 1, 0), ((x0 + x1) / 4096, 1 - (y0 + y1) / 3072), (0.11, 0.11, 0.12), F)

    def gradas(s):
        """escalones de hormigón con butacas por sector, y techo a franjas (mismas medidas que antes: ahí está sentado el público)"""
        m = Malla(); col = [(0.10, 0.30, 0.62), (0.75, 0.77, 0.80), (0.62, 0.08, 0.08)]; corte = np.linspace(s.G0, s.G1, 17)
        x0, y0, x1, y1 = REG['blanco']; uv = ((x0 + x1) / 4096, 1 - (y0 + y1) / 3072); horm = (0.40, 0.40, 0.41)
        def pared(o, a0, a1, s0, s1, c):
            P, S, O, F = s.cinta([o, o], [a1, a0], 100, s0, s1); n = -s.N[s.arbol.query(P[:, [0, 2]])[1]]; m.agregar(P, np.stack([n[:, 0], 0 * n[:, 0], n[:, 1]], 1), uv, c, F[:, ::-1])
        for k in range(6):
            o = h + 60 + 24 * k; alto = 12 + 16 * k; pared(o, 0 if k == 0 else alto - 16, alto, s.G0, s.G1, (0.30, 0.30, 0.31))
            P, S, O, F = s.cinta([o, o + 24], alto, 50, s.G0, s.G1); m.agregar(P, (0, 1, 0), uv, horm, F)
            for i in range(16):
                P, S, O, F = s.cinta([o + 9, o + 21], [alto + 1.2, alto + 1.2], 50, corte[i] + 5, corte[i + 1] - 5); m.agregar(P, (0, 1, 0), uv, col[(i // 2 + (k // 3)) % 3], F); pared(o + 21, alto, alto + 9, corte[i] + 5, corte[i + 1] - 5, np.array(col[(i // 2 + (k // 3)) % 3]) * 0.8)
        OF = h + 60 + 24 * 6; pared(OF + 4, 0, 168, s.G0, s.G1, (0.45, 0.46, 0.48))
        for i in range(32):
            a, b = s.G0 + 50 * i, s.G0 + 50 * (i + 1); P, S, O, F = s.cinta([h + 40, OF + 10], [156, 166], 50, a, b); m.agregar(P, (0, 1, 0), uv, (0.62, 0.10, 0.10) if i % 2 else (0.80, 0.80, 0.80), F)
        pared(h + 40, 146, 158, s.G0, s.G1, (0.70, 0.08, 0.08)); s.guardar('gradas', *m.datos())

    def generar(s):
        s.info = {}; s.costados(); s.suelo(); s.asfalto(); s.frenadas(); s.grava(); s.objetos(); s.gradas(); print(s.nom, json.dumps(s.info), 'avisos', s.n_avisos, 'gomas', s.n_gomas, 'boxes', s.hay_boxes, 'grava', s.hay_grava)


# ---------- piezas sueltas: árboles con hojas, torre, arco, bandera, lluvia ----------
def piezas():
    r = np.random.default_rng(9)
    def copa(ruta, racimos):
        P, N, U, K, F = [], [], [], [], []; centro = np.mean([c for c, _ in racimos], 0)
        for c, t in racimos:
            c = np.array(c, float); n = c - centro * [1, 0.8, 1]; n = n / max(np.linalg.norm(n), 1e-6); cara = n + r.normal(0, 0.45, 3) + [0, 0.25, 0.35]; cara /= np.linalg.norm(cara)
            a = np.cross([0, 1, 0] if abs(cara[1]) < 0.9 else [1, 0, 0], cara); a /= np.linalg.norm(a); b = np.cross(cara, a); k = len(P)
            for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                q = c + (a * x + b * y) * t; nn = q - centro * [1, 0.8, 1]; nn = nn / np.linalg.norm(nn) * 0.8 + cara * 0.5; P.append(q); N.append(nn / np.linalg.norm(nn)); U.append(((x + 1) / 2, (y + 1) / 2)); K.append([0.72 + 0.5 * np.clip((q[1] - centro[1]) / 2.4, -0.7, 0.8)] * 3)
            F += [[k, k + 1, k + 2], [k, k + 2, k + 3]]
        guardar_color(ruta, np.array(P), np.array(N), np.array(U), np.array(K) * 1.5, np.array(F)); return len(F)
    ra = []
    for (cx, cy, cz), R, n in (((0, 4.5, 0), 1.55, 13), ((0.95, 3.8, 0.4), 1.1, 7), ((-0.85, 3.9, -0.5), 1.15, 7), ((0.1, 5.5, -0.2), 0.95, 6)):
        for i in range(n): f = np.arccos(1 - 2 * (i + .5) / n); t = np.pi * (1 + 5 ** .5) * i; ra.append(((cx + R * .72 * np.sin(f) * np.cos(t), cy + R * .72 * np.cos(f), cz + R * .72 * np.sin(f) * np.sin(t)), R * 0.72))
    a = copa('fondo/copa_hojas.mesh', ra); pi = []
    for y, R, n in ((1.9, 1.35, 8), (3.0, 1.15, 7), (4.1, 0.9, 6), (5.1, 0.65, 5), (6.1, 0.4, 3), (6.9, 0.1, 2)):
        for i in range(n): t = i / n * 2 * np.pi + y; pi.append(((R * .62 * np.cos(t), y, R * .62 * np.sin(t)), 0.42 + R * 0.42))
    b = copa('fondo/pino_agujas.mesh', pi)
    # torre de luz (reticulada) y su panel
    def barra(m, p, q, w, c):
        p, q = np.array(p, float), np.array(q, float); d = q - p; d /= np.linalg.norm(d); a = np.cross(d, [0.3, 0.1, 0.95]); a /= np.linalg.norm(a); b_ = np.cross(d, a); e = [a * w + b_ * w, -a * w + b_ * w, -a * w - b_ * w, a * w - b_ * w]
        for i in range(4): j = (i + 1) % 4; m.cuad(p + e[j], p + e[i], q + e[i], q + e[j], col=c)
    def reticulado(m, base, alto, lado, w, c, tramo):
        for sx in (-1, 1):
            for sz in (-1, 1): barra(m, (base[0] + sx * lado, 0, base[1] + sz * lado), (base[0] + sx * lado * .7, alto, base[1] + sz * lado * .7), w, c)
        y = 0; i = 0
        while y < alto - 1:
            y1 = min(alto, y + tramo); s_ = 1 if i % 2 else -1
            for sz in (-1, 1): barra(m, (base[0] - s_ * lado * .9, y, base[1] + sz * lado * .85), (base[0] + s_ * lado * .9, y1, base[1] + sz * lado * .85), w * .6, c)
            for sx in (-1, 1): barra(m, (base[0] + sx * lado * .85, y, base[1] - s_ * lado * .9), (base[0] + sx * lado * .85, y1, base[1] + s_ * lado * .9), w * .6, c)
            y = y1; i += 1
    m = Malla(); g = (0.50, 0.52, 0.54); reticulado(m, (0, 0), 236, 6, 0.9, g, 26); m.caja((0, 0), (1, 0), (0, 1), 26, 2.2, 232, 258, (0.30, 0.31, 0.33)); P, N, U, K, F = m.datos(); guardar_color('pista/torre.mesh', P, N, U, K, F)
    m = Malla()
    for ix in range(6):
        for iy in range(3):
            for z, sg in ((2.6, 1), (-2.6, -1)): cx, cy = -21 + 8.4 * ix, 237.5 + 7.6 * iy; m.cuad((cx - 3.4 * sg, cy - 3, z), (cx + 3.4 * sg, cy - 3, z), (cx + 3.4 * sg, cy + 3, z), (cx - 3.4 * sg, cy + 3, z))
    P, N, U, K, F = m.datos(); guardar_color('pista/focos.mesh', P, N, U, K, F)
    m = Malla(); reticulado(m, (0, 0), 152, 7, 1.1, (0.75, 0.76, 0.78), 18); P, N, U, K, F = m.datos(); guardar_color('pista/arco_pata.mesh', P, N, U, K, F)
    # bandera con ondas (48 x 30, sale del mástil hacia +x)
    nx = 10; x = np.linspace(0, 1, nx); P = []; N = []; U = []
    for v in (0, 1):
        for t in x: P.append((48 * t, 30 * v, 4.5 * t ** .7 * np.sin(t * 7.5))); dz = 4.5 * 7.5 / 48 * np.cos(t * 7.5); q = np.array([-dz, 0, 1]); N.append(q / np.linalg.norm(q)); U.append((t, v))
    i = np.arange(nx - 1); guardar_color('pista/bandera.mesh', P, N, U, np.ones((len(P), 3)), np.vstack([np.stack([i, i + 1, i + nx], 1), np.stack([i + 1, i + nx + 1, i + nx], 1)]))
    # lluvia: gotas largas en una caja alrededor de la cámara; alto 700, se repite al bajar
    P, N, U, K, F = [], [], [], [], []
    for k in range(1500):
        d = 60 + 700 * np.sqrt(r.uniform()); t = r.uniform(0, 2 * np.pi); x0, z0, y0 = d * np.cos(t), d * np.sin(t), r.uniform(0, 700); w = 0.22 + d * 0.0011; L = r.uniform(26, 48); ux, uz = -np.sin(t) * w, np.cos(t) * w; al = r.uniform(0.16, 0.36); j = len(P)
        for a_, b_ in ((-1, 0), (1, 0), (1, 1), (-1, 1)): P.append((x0 + ux * a_ + 5 * b_, y0 + L * b_, z0 + uz * a_)); N.append((0, 1, 0)); U.append((0, 0)); K.append((0.75, 0.82, 0.90, al * (1 - 0.85 * b_)))
        F += [[j, j + 1, j + 2], [j, j + 2, j + 3]]
    guardar_color('pista/lluvia.mesh', P, N, U, K, F); print('copa', a, 'pino', b)


def arboles_recta():
    """en la recta, los árboles de la derecha se alejan 200 para que entre la pista de 10 carriles"""
    for q in ('troncos', 'copas', 'pinos'):
        ruta = f'fondo/autos_recta_{q}.xml'; t = open(ruta).read()
        if 'corrido' in t: return
        t = re.sub(r'position="([-\d.]+) ([-\d.]+) ([-\d.]+)"', lambda m: f'position="{m[1]} {m[2]} {float(m[3]) + (200 if float(m[3]) > 0 else 0):.1f}"', t); open(ruta, 'w').write(t + '<!-- corrido -->\n')


if __name__ == '__main__':
    js = open('circuito.js').read(); D = {}
    for a in re.split(r'\{ nombre: ', js)[1:]: D[re.match(r'"(\w+)"', a)[1]] = {'torres': json.loads(re.search(r'torres: (\[.*\]) \}', a)[1])}
    arboles_recta(); piezas(); rieles = []
    meta = (30 - 1) * C.VELBASE * 1.35; xs = np.linspace(-700, meta + 7000, 4000) - meta / 2
    for p in (C.Pista('galvez', *C.trazado_galvez()), C.Pista('ovalo', *C.trazado_ovalo()), C.Pista('recta', xs, np.zeros_like(xs), abierta=True, pre=700, meta=meta, post=7000, vueltas=1)):
        a = Ambiente(p, D[p.nombre]); a.generar(); f = lambda l: json.dumps([int(v) for v in a.riel[l][::2]], separators=(',', ':')); rieles.append(f'{p.nombre}: {{ izq: {f(1)},\n  der: {f(-1)} }}')
    open('rieles.js', 'w').write('// Generado por herramientas/ambiente.py: a qué distancia de la línea central está el guardarraíl de cada\n// lado, en cada punto de circuito.js (0 = no hay). En la recta, la derecha es para 5 carriles.\n.pragma library\nvar lados = {\n' + ',\n'.join(rieles) + '\n}\n')
