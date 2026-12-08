# Genera los circuitos de la carrera de autos (en cada carrera sale uno al azar):
#   galvez  con la forma del Autódromo Óscar y Juan Gálvez (trazado a mano sobre un plano, con las
#           horquillas un poco más abiertas para que entren los 5 carriles), a 2 vueltas
#   ovalo   dos rectas y dos curvas amplias, a 2 vueltas
#   recta   una recta larga, abierta, de una sola pasada: el ganador llega a los 30 segundos
# Salida:
#   circuito.js                     var pistas = [galvez, ovalo, recta]: línea central cada 20 unidades
#                                   (posición y dirección), velocidad según la curva, cámara, minimapa…
#   pista/<nombre>/*.mesh           asfalto, líneas de carriles, pianos, llegada, gradas y techo
#   gradas/autos_<nombre>_*.xml     el público (FileInstancing)
#   fondo/autos_<nombre>_*.xml      los árboles del fondo
#   pista/asfalto.jpg, piano.png, cuadros.png, auto/numero1..12.png
# Uso (desde la raíz del repo): python3 herramientas/circuito.py
import numpy as np, os, sys, random, json
from scipy.interpolate import splprep, splev
from scipy.ndimage import gaussian_filter1d
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malla import guardar
import personas

ESC = 12                  # unidades por píxel del plano del Gálvez
ANCHO = 250               # ancho del asfalto (5 carriles de 50)
CARRIL = 50
PIANO = 12
RMIN = 205
VELBASE = 810             # velBase de CarreraAutos.qml (unidades por segundo)
ESCM = 109 / 4.6          # unidades por metro (el auto mide 109 unidades y 4,6 m)
h = ANCHO / 2


# ---------------- trazados: posición fina a lo largo del recorrido ----------------
def radios(Q, k=3):
    a, b, c = np.roll(Q, k, 0), Q, np.roll(Q, -k, 0)
    ab, bc, ca = np.linalg.norm(a - b, axis=1), np.linalg.norm(b - c, axis=1), np.linalg.norm(c - a, axis=1)
    u, v = b - a, c - a; ar = np.abs(u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]) / 2
    return ab * bc * ca / np.maximum(4 * ar, 1e-9)


def trazado_galvez():
    # puntos del plano (px), en el sentido de carrera, desde la línea de llegada (recta principal)
    P = [(243,328),(262,300),(280,272),(296,248),
         (306,236),(318,228),(331,229),(340.0,238.0),(342.0,245.5),(347.5,251.0),(355.0,253.0),(362.5,251.0),(368.0,245.5),(370.0,238.0),(368.6,231.7),(368,214),
         (360,194),(346,172),(338,158),(340,146),(350,125),(362,104),(372,90),(384,78),(398,75),(410,84),(414,99),(410,115),
         (406,133),(403,155),(403,178),(404,203),(404,228),(398,254),(386,279),(371,303),(354,327),(337,343),
         (320,352),(302,356),(287,364),(272,381),(259,392),(250,405),(252,416),(264,421),(284,418),(312,407),
         (334,397),(352,378),(370,358),(388,346),(406,348),(420,357),(424,372),(419,391),(410,406),(394,417),
         (360,430),(320,439),(280,446),(240,451),(200,455),(160,458),(120,463),(94,468),(72,466),(58,452),(63,436),(82,427),(102,424),
         (130,420),(160,414),(185,405),(200,392),(212,375),(227,352)]
    P = np.array(P, float) * ESC          # x -> X (este), y de la imagen -> Z (sur)
    tck, _ = splprep([P[:, 0], P[:, 1]], s=len(P) * (0.6 * ESC) ** 2, per=True)
    Q = np.stack(splev(np.linspace(0, 1, 1000, endpoint=False), tck), 1)
    # alisado local donde la curva es más cerrada que RMIN (abre las horquillas)
    for it in range(4000):
        m = radios(Q) < RMIN
        if not m.any(): break
        m = m | np.roll(m, 1) | np.roll(m, -1) | np.roll(m, 2) | np.roll(m, -2)
        mid = (np.roll(Q, 1, 0) + np.roll(Q, -1, 0)) / 2
        Q[m] += 0.4 * (mid[m] - Q[m])
    tck, _ = splprep([Q[:, 0], Q[:, 1]], s=len(Q) * 4.0, per=True)
    x, z = splev(np.linspace(0, 1, 40000, endpoint=False), tck)
    x = np.asarray(x); z = np.asarray(z)
    x -= (x.min() + x.max()) / 2; z -= (z.min() + z.max()) / 2
    return x, z


def trazado_ovalo(A=4200, R=950):
    """recta principal abajo (z = +R, del lado de la cámara), corriendo hacia +x; las gradas
    quedan a la izquierda, adentro del óvalo (así no tapan la pista vista desde la cámara)"""
    pts = []
    n1, n2 = 8000, 12000
    for t in np.linspace(0, 1, n1 // 2, endpoint=False): pts.append((-A / 2 * t, R))                       # medio tramo
    for a in np.linspace(np.pi / 2, 3 * np.pi / 2, n2, endpoint=False): pts.append((-A / 2 + R * np.cos(a), R * np.sin(a)))
    for t in np.linspace(0, 1, n1, endpoint=False): pts.append((-A / 2 + A * t, -R))
    for a in np.linspace(-np.pi / 2, np.pi / 2, n2, endpoint=False): pts.append((A / 2 + R * np.cos(a), R * np.sin(a)))
    for t in np.linspace(0, 1, n1 // 2, endpoint=False): pts.append((A / 2 - A / 2 * t, R))
    P = np.roll(np.array(pts)[::-1], 1, axis=0)       # al revés, empezando en (0, R)
    return P[:, 0], P[:, 1]


class Pista:
    """Recorrido con su longitud. Cerrado: s se repite cada L. Abierto: s va de -pre a meta + post."""
    def __init__(self, nombre, x, z, abierta=False, pre=0.0, meta=0.0, post=0.0, vueltas=2):
        self.nombre, self.abierta, self.pre, self.meta, self.post, self.vueltas = nombre, abierta, pre, meta, post, vueltas
        if abierta:
            seg = np.hypot(np.diff(x), np.diff(z)); s = np.r_[0, np.cumsum(seg)] - pre
            self.sf, self.xf, self.zf = s, x, z; self.L = s[-1] + pre
        else:
            seg = np.hypot(np.diff(np.r_[x, x[0]]), np.diff(np.r_[z, z[0]]))
            s = np.r_[0, np.cumsum(seg)]
            self.sf, self.xf, self.zf = s, np.r_[x, x[0]], np.r_[z, z[0]]; self.L = s[-1]
        self.desde = -pre if abierta else 0.0
        self.hasta = meta + post if abierta else self.L

    def pos(self, ss):
        ss = np.asarray(ss, float)
        if not self.abierta: ss = ss % self.L
        return np.interp(ss, self.sf, self.xf), np.interp(ss, self.sf, self.zf)

    def muestrear(self, paso, s0=None, s1=None, cerrar=False):
        """puntos cada 'paso' (ajustado para que entren justo): s, x, z, tx, tz"""
        a = self.desde if s0 is None else s0; b = self.hasta if s1 is None else s1
        n = int(round((b - a) / paso)); paso = (b - a) / n
        sv = a + np.arange(n + (1 if (cerrar or self.abierta or s0 is not None) else 0)) * paso
        x, z = self.pos(sv); xa, za = self.pos(sv - 1); xb, zb = self.pos(sv + 1)
        tx, tz = xb - xa, zb - za; nt = np.hypot(tx, tz) + 1e-12
        return sv, x, z, tx / nt, tz / nt, paso


# ---------------- mallas ----------------
def cinta(p, o0, o1, y, paso=10, s0=None, s1=None, escU=None, escV=None):
    sv, xs, zs, tx, tz, _ = p.muestrear(paso, s0, s1, cerrar=True)
    nx, nz = tz, -tx          # normal izquierda
    Pv, U = [], []
    for o in (o0, o1):
        Pv.append(np.stack([xs + nx * o, np.full(len(sv), y), zs + nz * o], 1))
        U.append(np.stack([np.full(len(sv), (o - o0) / escU if escU else (0 if o == o0 else 1)),
                           (sv - sv[0]) / escV if escV else sv * 0], 1))
    Pv = np.vstack(Pv); U = np.vstack(U); N = np.tile([0, 1, 0], (len(Pv), 1))
    m = len(sv); i = np.arange(m - 1)
    # orden de los vértices: antihorario visto desde el lado de la normal (si no, con NoCulling
    # Qt toma esa cara como la de atrás, da vuelta la normal y la luz no la ilumina)
    F = np.vstack([np.stack([i, i + 1, m + i], 1), np.stack([i + 1, m + i + 1, m + i], 1)])
    return Pv, N, U, F


def pared(p, o, y0, y1, s0, s1, paso=20):
    """pared vertical al costado (offset o), de s0 a s1; la normal mira hacia el circuito"""
    sv, xs, zs, tx, tz, _ = p.muestrear(paso, s0, s1)
    nx, nz = tz, -tx; sg = -np.sign(o)
    Pv = np.vstack([np.stack([xs + nx * o, np.full(len(sv), yy), zs + nz * o], 1) for yy in (y0, y1)])
    N = np.vstack([np.stack([nx * sg, 0 * nx, nz * sg], 1)] * 2)
    m = len(sv); i = np.arange(m - 1)
    # orden de los vértices: antihorario visto desde el lado de la normal (si no, con NoCulling
    # Qt toma esa cara como la de atrás, da vuelta la normal y la luz no la ilumina)
    F = np.vstack([np.stack([i, i + 1, m + i], 1), np.stack([i + 1, m + i + 1, m + i], 1)])
    return Pv, N, np.zeros((len(Pv), 2)), F


def juntar(partes):
    P_, N_, U_, F_, off = [], [], [], [], 0
    for q, n, u, f_ in partes:
        P_.append(q); N_.append(n); U_.append(u); F_.append(f_ + off); off += len(q)
    return np.vstack(P_), np.vstack(N_), np.vstack(U_), np.vstack(F_)


def lineas(p):
    # Gálvez (como el real): solo las líneas blancas de los bordes, sin las que separan carriles
    offs = [-h, h] if p.nombre == 'galvez' else np.arange(-h, h + 1, CARRIL)
    return [cinta(p, o - 1.3, o + 1.3, 0.3, 20) for o in offs]


def pianos(p):
    lados = lambda s0=None, s1=None: [cinta(p, -h - PIANO, -h, 0.2, 10, s0, s1, escU=PIANO, escV=40),
                                      cinta(p, h, h + PIANO, 0.2, 10, s0, s1, escU=PIANO, escV=40)]
    if p.nombre != 'galvez': return lados()
    # Gálvez (como el real): pianos solo en las curvas (donde el radio es menor a 900), con un
    # poco de margen antes y después
    sv, X, Z, TX, TZ, paso = p.muestrear(20)
    ang = np.unwrap(np.arctan2(TZ, TX))
    kap = gaussian_filter1d(np.abs(np.gradient(ang)) / paso, 2, mode='wrap')
    curva = 1 / np.maximum(kap, 1e-6) < 900
    curva = np.convolve(curva.astype(float), np.ones(9), 'same') > 0      # margen: 4 puntos (80) a cada lado
    partes = []; i = 0; n = len(sv)
    while i < n:
        if curva[i]:
            j = i
            while j + 1 < n and curva[j + 1]: j += 1
            if j > i: partes += lados(float(sv[i]), float(sv[j]))
            i = j + 1
        else: i += 1
    return partes


def solo_lineas_y_pianos(nombre):
    """regenera solo lineas.mesh y pianos.mesh de un circuito (sin tocar el resto)"""
    p = {'galvez': lambda: Pista('galvez', *trazado_galvez()), 'ovalo': lambda: Pista('ovalo', *trazado_ovalo())}[nombre]()
    for nom, partes in (('lineas', lineas(p)), ('pianos', pianos(p))):
        P_, N_, U_, F_ = juntar(partes)
        assert len(P_) < 65000, (nombre, nom, len(P_))
        guardar(f'pista/{nombre}/{nom}.mesh', P_, N_, U_, F_)
        print(nombre, nom, len(F_), 'triángulos')


def recta_carriles():
    """La recta con 3 a 10 carriles (uno por auto): asfalto, líneas, pianos y llegada en
    pista/recta/c<N>/. El borde izquierdo (gradas, torres) queda en h; se ensancha a la derecha."""
    meta = (30 - 1) * VELBASE * 1.35
    pre, post = 700, 7000
    xs = np.linspace(-pre, meta + post, 4000) - meta / 2
    p = Pista('recta', xs, np.zeros_like(xs), abierta=True, pre=pre, meta=meta, post=post, vueltas=1)
    for n in range(3, 11):
        izq, der = h, h - n * CARRIL
        carpeta = f'pista/recta/c{n}'; os.makedirs(carpeta, exist_ok=True)
        partes = {
            'asfalto': [cinta(p, der, izq, 0, 20, escU=60, escV=60)],
            'lineas': [cinta(p, o - 1.3, o + 1.3, 0.3, 20) for o in np.arange(der, izq + 1, CARRIL)],
            'pianos': [cinta(p, der - PIANO, der, 0.2, 10, escU=PIANO, escV=40), cinta(p, izq, izq + PIANO, 0.2, 10, escU=PIANO, escV=40)],
            'llegada': [cinta(p, der, izq, 0.5, 4, p.meta - 6, p.meta + 6, escU=(izq - der) / 20, escV=6)],
        }
        for nom, pts in partes.items():
            P_, N_, U_, F_ = juntar(pts)
            assert len(P_) < 65000, (n, nom, len(P_))
            guardar(f'{carpeta}/{nom}.mesh', P_, N_, U_, F_)
        print('recta', n, 'carriles')


def generar(p):
    nom = p.nombre
    carpeta = f'pista/{nom}'
    os.makedirs(carpeta, exist_ok=True)
    for viejo in os.listdir(carpeta):
        if viejo.endswith('.mesh'): os.remove(os.path.join(carpeta, viejo))
    info = {'largo': round(p.L), 'vueltas': p.vueltas}

    # ---- línea central, velocidad, cámara, minimapa ----
    sv, X, Z, TX, TZ, paso = p.muestrear(20)
    ang = np.unwrap(np.arctan2(TZ, TX))
    modo = 'nearest' if p.abierta else 'wrap'
    kap = gaussian_filter1d(np.abs(np.gradient(ang)) / paso, 2, mode=modo)
    R = 1 / np.maximum(kap, 1e-6)
    # 0,4 en la curva más cerrada, 1,35 en recta
    fv = 0.4 + 0.95 * np.clip((R - 150) / 1350, 0, 1)
    # frena antes de la curva y acelera de a poco al salir
    SUBE, BAJA = 0.019, 0.045
    n = len(fv)
    if not p.abierta:
        for _ in range(3):
            for i in range(n): fv[i] = min(fv[i], fv[i - 1] + SUBE)
            for i in range(n - 1, -1, -1): fv[i] = min(fv[i], fv[(i + 1) % n] + BAJA)
    fv = gaussian_filter1d(fv, 2, mode=modo)
    # cuánto más tarda la carrera que a velocidad pareja (en la recta: hasta la llegada)
    tramo = (sv >= 0) & (sv <= p.meta) if p.abierta else np.ones(n, bool)
    tf = float(np.mean(1 / fv[tramo]))
    CX = gaussian_filter1d(X, 15, mode=modo); CZ = gaussian_filter1d(Z, 15, mode=modo)
    kc = gaussian_filter1d(-np.gradient(ang) / paso, 3, mode=modo)
    mm = p.muestrear(p.L / 300)
    mx0, mx1, mz0, mz1 = X.min(), X.max(), Z.min(), Z.max(); lado = max(mx1 - mx0, mz1 - mz0)
    # torres de luz: al costado, donde no molesten a otra parte del circuito ni a las gradas
    G0, G1 = p.meta - 700, p.meta + 900
    C = np.stack([X, Z], 1); torres = []
    for si in np.arange(p.desde + 600, p.hasta, 1100):
        cerca_gradas = G0 - 300 < (si if (p.abierta or si < p.L / 2) else si - p.L) < G1 + 300
        if cerca_gradas: continue
        i = min(int((si - p.desde) / paso), len(X) - 1)
        for lado_ in (1, -1):
            o = lado_ * (h + 110); q = C[i] + o * np.array([TZ[i], -TX[i]])
            if np.min(np.linalg.norm(C - q, axis=1)) > h + 90:
                torres.append([round(float(q[0]), 1), round(float(q[1]), 1)]); break
    ext = max(np.abs(X).max(), np.abs(Z).max())
    suelo = float(max(11000, 2 * ext + 9000))
    f1 = lambda a: '[' + ','.join('%.1f' % v for v in a) + ']'
    f3 = lambda a: '[' + ','.join('%.3f' % v for v in a) + ']'
    f4 = lambda a: '[' + ','.join('%.4f' % v for v in a) + ']'
    f5 = lambda a: '[' + ','.join('%.5f' % v for v in a) + ']'
    js = ('{ nombre: "%s", abierta: %s, vueltas: %d,\n' % (nom, 'true' if p.abierta else 'false', p.vueltas) +
          '  largo: %.2f, paso: %.6f, s0: %.2f, meta: %.2f, suelo: %.0f,\n' % (p.meta if p.abierta else p.L, paso, p.pre, p.meta, suelo) +
          '  X: %s,\n  Z: %s,\n  TX: %s,\n  TZ: %s,\n' % (f1(X), f1(Z), f4(TX), f4(TZ)) +
          '  MX: %s,\n  MY: %s,\n' % (f4((mm[1] - mx0) / lado), f4((mm[2] - mz0) / lado)) +
          '  ancho: %.4f, alto: %.4f, mx0: %.2f, mz0: %.2f, lado: %.2f,\n' % ((mx1 - mx0) / lado, (mz1 - mz0) / lado, mx0, mz0, lado) +
          '  FV: %s,\n  CX: %s,\n  CZ: %s,\n  KC: %s,\n  TF: %.4f,\n  torres: %s }' % (f3(fv), f1(CX), f1(CZ), f5(kc), tf, json.dumps(torres)))
    info.update({'tiempo_s': round(p.vueltas * (p.meta if p.abierta else p.L) * tf / VELBASE + 1, 1),
                 'fv': [round(float(fv.min()), 2), round(float(fv.max()), 2)], 'torres': len(torres)})

    # ---- mallas de la pista ----
    def una(nombre, partes):
        P_, N_, U_, F_ = juntar(partes)
        assert len(P_) < 65000, (nom, nombre, len(P_))
        guardar(f'{carpeta}/{nombre}.mesh', P_, N_, U_, F_)
    # asfalto (UV repetida cada 60 unidades)
    una('asfalto', [cinta(p, -h, h, 0, 20 if p.L > 25000 else 10, escU=60, escV=60)])
    una('lineas', lineas(p))
    una('pianos', pianos(p))
    una('llegada', [cinta(p, -h, h, 0.5, 4, p.meta - 6, p.meta + 6, escU=ANCHO / 20, escV=6)])
    # gradas: a la izquierda de la recta de llegada
    esc = []
    for k in range(6):
        o = h + 60 + 24 * k; alto = 12 + 16 * k
        esc.append(pared(p, o, 0, alto, G0, G1))
        esc.append(cinta(p, o, o + 24, alto, 20, G0, G1))
    OF = h + 60 + 24 * 6
    esc.append(pared(p, OF + 4, 0, 168, G0, G1))
    una('gradas', esc)
    una('techo', [cinta(p, h + 40, OF + 10, 160, 20, G0, G1)])

    # público: personas sentadas en los 6 escalones, mirando a la pista
    sv2, xs2, zs2, tx2, tz2, paso2 = p.muestrear(10, G0, G1)
    lugares = []
    for k in range(6):
        o = h + 60 + 24 * k + 15; alto = 12 + 16 * k
        si = G0 + 12.0
        while si < G1 - 12:
            i = min(int(round((si - G0) / paso2)), len(sv2) - 1); nx, nz = tz2[i], -tx2[i]
            yaw = np.degrees(np.arctan2(-nx, -nz))          # mirando hacia la pista (-normal)
            lugares.append((xs2[i] + nx * o, alto, zs2[i] + nz * o, yaw))
            si += 0.55 * ESCM
    info['personas'] = personas.publico(lugares, ESCM, f'gradas/autos_{nom}', semilla=11)

    # árboles del fondo: lejos del circuito, de las gradas y de las torres
    random.seed(8); arb = []
    iG = np.linspace(G0 - 150, G1 + 150, 45)
    gx, gz = p.pos(iG); _, _, _, gtx, gtz, _ = p.muestrear(40, G0 - 150, G1 + 150)
    gtx = np.interp(np.linspace(0, 1, len(iG)), np.linspace(0, 1, len(gtx)), gtx)
    gtz = np.interp(np.linspace(0, 1, len(iG)), np.linspace(0, 1, len(gtz)), gtz)
    G = np.stack([gx + (h + 160) * gtz, gz - (h + 160) * gtx], 1)
    x0, x1 = X.min() - 4500, X.max() + 4500; z0, z1 = Z.min() - 4500, Z.max() + 4500
    meta_arb = 480 if not p.abierta else 900
    intentos = 0
    while len(arb) < meta_arb and intentos < 80000:
        intentos += 1
        q = np.array([random.uniform(x0, x1), random.uniform(z0, z1)])
        if np.min(np.linalg.norm(C - q, axis=1)) < 420: continue
        if np.min(np.linalg.norm(G - q, axis=1)) < 260: continue
        if torres and min(np.hypot(q[0] - a, q[1] - b) for a, b in torres) < 90: continue
        if all(np.hypot(q[0] - a, q[1] - b) > 130 for a, b in arb): arb.append((float(q[0]), float(q[1])))
    info['arboles'] = personas.arboles(arb, ESCM, f'fondo/autos_{nom}', semilla=6)
    print(nom, json.dumps(info))
    return js


def texturas():
    rng = np.random.default_rng(3)
    from scipy import ndimage as nd
    def ruido(n, sig):
        a = nd.gaussian_filter(rng.standard_normal((n, n)), sig, mode='wrap'); return (a - a.mean()) / a.std()
    gr = 0.36 + 0.035 * ruido(512, 1) + 0.03 * ruido(512, 8) + 0.06 * (rng.random((512, 512)) > 0.97)
    Image.fromarray((np.clip(np.stack([gr, gr, gr * 1.04], 2), 0, 1) * 255).astype(np.uint8)).save('pista/asfalto.jpg', quality=88)
    q = Image.new('RGB', (64, 128), (230, 230, 225)); ImageDraw.Draw(q).rectangle((0, 0, 63, 63), fill=(200, 30, 30)); q.save('pista/piano.png')
    c = Image.new('RGB', (40, 40), 'white'); d = ImageDraw.Draw(c)
    for a in range(2):
        for b in range(2):
            if (a + b) % 2: d.rectangle((a * 20, b * 20, a * 20 + 19, b * 20 + 19), fill='black')
    c.save('pista/cuadros.png')
    fuente = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
    for n in range(1, 13):
        im = Image.new('RGB', (256, 256), (245, 245, 240)); d = ImageDraw.Draw(im)
        d.rectangle((6, 6, 249, 249), outline=(20, 20, 20), width=12)
        d.text((128, 132), str(n), font=ImageFont.truetype(fuente, 184 if n < 10 else 140), fill=(15, 15, 15), anchor='mm')
        im.save(f'auto/numero{n}.png')


if __name__ == '__main__':
    import sys
    if len(sys.argv) > 1 and sys.argv[1] == '--recta-carriles':
        recta_carriles(); sys.exit()
    if len(sys.argv) > 2 and sys.argv[1] == '--lineas-y-pianos':
        solo_lineas_y_pianos(sys.argv[2]); sys.exit()
    os.makedirs('pista', exist_ok=True)
    personas.generarMallas()
    pistas = [Pista('galvez', *trazado_galvez()), Pista('ovalo', *trazado_ovalo())]
    # recta: a velocidad de recta (factor 1,35) el ganador tiene que llegar a los 30 s
    # (tiempo = meta / 1,35 / velBase + 1)
    meta = (30 - 1) * VELBASE * 1.35
    pre, post = 700, 7000
    xs = np.linspace(-pre, meta + post, 4000) - meta / 2
    pistas.append(Pista('recta', xs, np.zeros_like(xs), abierta=True, pre=pre, meta=meta, post=post, vueltas=1))
    partes = [generar(p) for p in pistas]
    open('circuito.js', 'w').write(
        '// Generado por herramientas/circuito.py: los circuitos de la carrera de autos.\n'
        '// Cada uno: línea central cada "paso" unidades (posición X, Z y dirección TX, TZ), factor de\n'
        '// velocidad FV (menos en las curvas), camino de la cámara (CX, CZ), curvatura con signo KC,\n'
        '// minimapa (MX, MY entre 0 y 1; para pasar de X, Z: ((X - mx0) / lado, (Z - mz0) / lado)),\n'
        '// TF (cuánto más tarda que a velocidad pareja), torres de luz y el tamaño del pasto.\n'
        '// Cerrados: s se repite cada "largo" (una vuelta). Abierto (la recta): los puntos empiezan en\n'
        '// s = -s0 y la llegada está en s = meta ("largo" = meta).\n'
        '.pragma library\n'
        'var pistas = [\n' + ',\n'.join(partes) + '\n]\n')
    texturas()
