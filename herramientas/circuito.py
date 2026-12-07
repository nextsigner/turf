# Genera el circuito de la carrera de autos, con la forma del Autódromo Óscar y Juan Gálvez
# (trazado a mano sobre un plano del autódromo, con las horquillas un poco más abiertas para
# que entren los 5 carriles):
#   circuito.js               línea central cada 20 unidades (posición y dirección) y el minimapa
#   pista/*.mesh              asfalto, líneas de carriles, pianos, llegada, gradas y techo
#   pista/asfalto.jpg, piano.png, cuadros.png
#   gradas/publico_autos.xml  el público (FileInstancing)
#   auto/numero1..10.png      los carteles con los números de los autos
# Uso (desde la raíz del repo): python3 herramientas/circuito.py
import numpy as np, os, sys, random, json
from scipy.interpolate import splprep, splev
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malla import guardar

ESC = 12                  # unidades por píxel del plano
ANCHO = 250               # ancho del asfalto (5 carriles de 50)
CARRIL = 50
PIANO = 12
RMIN = 205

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

def radios(Q, k=3):
    a, b, c = np.roll(Q, k, 0), Q, np.roll(Q, -k, 0)
    ab, bc, ca = np.linalg.norm(a - b, axis=1), np.linalg.norm(b - c, axis=1), np.linalg.norm(c - a, axis=1)
    u, v = b - a, c - a; ar = np.abs(u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]) / 2
    return ab * bc * ca / np.maximum(4 * ar, 1e-9)

# alisado local donde la curva es más cerrada que RMIN (abre las horquillas)
for it in range(4000):
    m = radios(Q) < RMIN
    if not m.any(): break
    m = m | np.roll(m, 1) | np.roll(m, -1) | np.roll(m, 2) | np.roll(m, -2)
    mid = (np.roll(Q, 1, 0) + np.roll(Q, -1, 0)) / 2
    Q[m] += 0.4 * (mid[m] - Q[m])
tck, _ = splprep([Q[:, 0], Q[:, 1]], s=len(Q) * 4.0, per=True)

# muestreo fino y reparametrización por longitud
uu = np.linspace(0, 1, 40000, endpoint=False)
x, z = splev(uu, tck)
seg = np.hypot(np.diff(np.r_[x, x[0]]), np.diff(np.r_[z, z[0]]))
s = np.r_[0, np.cumsum(seg)]; L = s[-1]
cx, cz = (x.min() + x.max()) / 2, (z.min() + z.max()) / 2
x -= cx; z -= cz

def muestrear(paso):
    n = int(round(L / paso)); paso = L / n
    sv = np.arange(n) * paso
    xs = np.interp(sv, s, np.r_[x, x[0]]); zs = np.interp(sv, s, np.r_[z, z[0]])
    tx = np.roll(xs, -1) - np.roll(xs, 1); tz = np.roll(zs, -1) - np.roll(zs, 1)
    nt = np.hypot(tx, tz); return sv, xs, zs, tx / nt, tz / nt, paso

# ---- circuito.js ----
sv, X, Z, TX, TZ, paso = muestrear(20)
f = lambda a: ','.join('%.1f' % v for v in a)
g = lambda a: ','.join('%.4f' % v for v in a)
mm = muestrear(L / 300)
mx0, mx1, mz0, mz1 = X.min(), X.max(), Z.min(), Z.max(); lado = max(mx1 - mx0, mz1 - mz0)
open('circuito.js', 'w').write(
    '// Generado por herramientas/circuito.py: circuito con la forma del Autódromo Gálvez.\n'
    '// Línea central cada "paso" unidades: posición (X, Z) y dirección (TX, TZ).\n'
    '.pragma library\n'
    'var largo = %.2f\nvar paso = %.6f\n' % (L, paso) +
    'var X = [%s]\nvar Z = [%s]\nvar TX = [%s]\nvar TZ = [%s]\n' % (f(X), f(Z), g(TX), g(TZ)) +
    '// minimapa: 300 puntos entre 0 y 1 (norte arriba)\n'
    'var MX = [%s]\nvar MY = [%s]\n' % (g((mm[1] - mx0) / lado), g((mm[2] - mz0) / lado)) +
    'var ancho = %.4f\nvar alto = %.4f\n' % ((mx1 - mx0) / lado, (mz1 - mz0) / lado) +
    '// para pasar de (X, Z) al minimapa: ((X - mx0) / lado, (Z - mz0) / lado)\n'
    'var mx0 = %.2f\nvar mz0 = %.2f\nvar lado = %.2f\n' % (mx0, mz0, lado))

# ---- velocidad según la curva y camino suave para la cámara ----
from scipy.ndimage import gaussian_filter1d, minimum_filter1d
ang = np.unwrap(np.arctan2(TZ, TX))
kap = np.abs(np.gradient(ang)) / paso                     # curvatura (1 / radio)
kap = gaussian_filter1d(kap, 2, mode='wrap')
R = 1 / np.maximum(kap, 1e-6)
# 0,4 en la curva más cerrada, 1,35 en recta (sin compensar: la vuelta tarda un poco más)
fv = 0.4 + 0.95 * np.clip((R - 150) / 1350, 0, 1)
# frena antes de la curva y acelera de a poco al salir: cada 20 unidades puede subir como mucho
# SUBE (acelera, unas 1000 unidades de 0,4 a 1,35) y bajar como mucho BAJA (frena más rápido)
SUBE, BAJA = 0.019, 0.045
n = len(fv)
for _ in range(3):
    for i in range(n):                       # acelerar de a poco (hacia adelante)
        fv[i] = min(fv[i], fv[i - 1] + SUBE)
    for i in range(n - 1, -1, -1):           # frenar antes de llegar a la curva (hacia atrás)
        fv[i] = min(fv[i], fv[(i + 1) % n] + BAJA)
fv = gaussian_filter1d(fv, 2, mode='wrap')
tf = float(np.mean(1 / fv))                  # cuánto más tarda la vuelta que a velocidad pareja
CX = gaussian_filter1d(X, 15, mode='wrap'); CZ = gaussian_filter1d(Z, 15, mode='wrap')
# curvatura con signo: positiva si la curva dobla hacia la izquierda (el lado de los desvíos positivos)
kc = gaussian_filter1d(-np.gradient(ang) / paso, 3, mode='wrap')
with open('circuito.js', 'a') as fjs:
    fjs.write('// factor de velocidad en cada punto (menos en las curvas, más en las rectas; el promedio de 1/FV es 1)\n'
              'var FV = [%s]\n' % ','.join('%.3f' % v for v in fv) +
              '// camino de la cámara: la línea central alisada (en las curvas cerradas corta camino, sin tirones)\n'
              'var CX = [%s]\nvar CZ = [%s]\n' % (f(CX), f(CZ)) +
              '// curvatura con signo (1/radio; positiva = dobla a la izquierda): adentro de la curva se gana terreno\n'
              'var KC = [%s]\n' % ','.join('%.5f' % v for v in kc) +
              '// cuánto más tarda una vuelta con FV que a velocidad pareja (para el regulador)\n'
              'var TF = %.4f\n' % tf)
print('factor velocidad: min %.2f max %.2f, la vuelta tarda x%.3f' % (fv.min(), fv.max(), tf))

# ---- cintas a lo largo del circuito ----
def cinta(o0, o1, y, paso=10, s0=None, s1=None, escU=None, escV=None):
    sv, xs, zs, tx, tz, _ = muestrear(paso)
    if s0 is None:
        idx = np.r_[np.arange(len(sv)), 0]; ss = np.r_[sv, L]
    else:
        ss = np.arange(s0, s1 + 1e-6, paso); idx = np.round((ss % L) / (L / len(sv))).astype(int) % len(sv)
    nx, nz = tz[idx], -tx[idx]          # normal izquierda
    Pv, U = [], []
    for o in (o0, o1):
        Pv.append(np.stack([xs[idx] + nx * o, np.full(len(idx), y), zs[idx] + nz * o], 1))
        U.append(np.stack([np.full(len(idx), (o - o0) / escU if escU else (0 if o == o0 else 1)),
                           ss / escV if escV else ss * 0], 1))
    Pv = np.vstack(Pv); U = np.vstack(U); N = np.tile([0, 1, 0], (len(Pv), 1))
    m = len(idx); i = np.arange(m - 1)
    F = np.vstack([np.stack([i, m + i, i + 1], 1), np.stack([i + 1, m + i, m + i + 1], 1)])
    return Pv, N, U, F

def pared(o, y0, y1, s0, s1, paso=20):
    """pared vertical al costado (offset o), de s0 a s1; la normal mira hacia el circuito"""
    sv, xs, zs, tx, tz, _ = muestrear(paso)
    ss = np.arange(s0, s1 + 1e-6, paso); idx = np.round((ss % L) / (L / len(sv))).astype(int) % len(sv)
    nx, nz = tz[idx], -tx[idx]; sg = -np.sign(o)
    Pv = np.vstack([np.stack([xs[idx] + nx * o, np.full(len(idx), yy), zs[idx] + nz * o], 1) for yy in (y0, y1)])
    N = np.vstack([np.stack([nx * sg, 0 * nx, nz * sg], 1)] * 2)
    m = len(idx); i = np.arange(m - 1)
    F = np.vstack([np.stack([i, m + i, i + 1], 1), np.stack([i + 1, m + i, m + i + 1], 1)])
    return Pv, N, np.zeros((len(Pv), 2)), F

def juntar(partes):
    P_, N_, U_, F_, off = [], [], [], [], 0
    for p, n, u, f_ in partes:
        P_.append(p); N_.append(n); U_.append(u); F_.append(f_ + off); off += len(p)
    return np.vstack(P_), np.vstack(N_), np.vstack(U_), np.vstack(F_)

def guardarPartido(nombre, partes):
    """guarda en uno o más .mesh (cada uno con menos de 65535 vértices)"""
    grupos, act, n = [], [], 0
    for p in partes:
        if n + len(p[0]) > 60000 and act: grupos.append(act); act, n = [], 0
        act.append(p); n += len(p[0])
    grupos.append(act)
    for k, gr in enumerate(grupos): guardar(f'pista/{nombre}{k + 1}.mesh', *juntar(gr))
    return len(grupos)

os.makedirs('pista', exist_ok=True)
for viejo in os.listdir('pista'):
    if viejo.endswith('.mesh'): os.remove(os.path.join('pista', viejo))
h = ANCHO / 2
info = {'largo': round(L), 'radio_min': round(radios(np.stack([X, Z], 1), 2).min())}
# asfalto: partido en tramos para no pasar los 65535 vértices
tramos = [cinta(-h, h, 0, 10, a, min(a + 5000, L), escU=60, escV=60) for a in np.arange(0, L, 5000)]
info['asfalto'] = guardarPartido('asfalto', tramos)
info['lineas'] = guardarPartido('lineas', [cinta(o - 1.3, o + 1.3, 0.3, 20) for o in np.arange(-h, h + 1, CARRIL)])
info['pianos'] = guardarPartido('pianos', [cinta(-h - PIANO, -h, 0.2, 10, escU=PIANO, escV=40),
                                          cinta(h, h + PIANO, 0.2, 10, escU=PIANO, escV=40)])
guardar('pista/llegada.mesh', *cinta(-h, h, 0.5, 4, -6, 6, escU=ANCHO / 20, escV=6))

# gradas: a la izquierda de la recta principal (del lado de afuera)
G0, G1 = -700, 900
esc = []
for k in range(6):
    o = h + 60 + 24 * k; alto = 12 + 16 * k
    esc.append(pared(o, 0, alto, G0, G1))
    esc.append(cinta(o, o + 24, alto, 20, G0, G1))
OF = h + 60 + 24 * 6
esc.append(pared(OF + 4, 0, 168, G0, G1))
guardar('pista/gradas.mesh', *juntar(esc))
guardar('pista/techo.mesh', *cinta(h + 40, OF + 10, 160, 20, G0, G1))

# público: personas sentadas en los 6 escalones, mirando a la pista (ver herramientas/personas.py)
import personas
ESCM = 109 / 4.6                  # unidades por metro (el auto mide 109 unidades y 4,6 m)
personas.generarMallas()
sv2, xs2, zs2, tx2, tz2, paso2 = muestrear(10)
lugares = []
for k in range(6):
    o = h + 60 + 24 * k + 15; alto = 12 + 16 * k
    si = G0 + 12.0
    while si < G1 - 12:
        i = int(round((si % L) / paso2)) % len(sv2); nx, nz = tz2[i], -tx2[i]
        yaw = np.degrees(np.arctan2(-nx, -nz))          # mirando hacia la pista (-normal)
        lugares.append((xs2[i] + nx * o, alto, zs2[i] + nz * o, yaw))
        si += 0.55 * ESCM
info['personas'] = personas.publico(lugares, ESCM, 'gradas/autos', semilla=11)

# torres de luz: al costado, donde no molesten a otra parte del circuito ni a las gradas
C = np.stack([X, Z], 1); torres = []
for si in np.arange(600, L, 1100):
    i = int(si / paso) % len(X)
    for lado_ in (1, -1):
        o = lado_ * (h + 110); p = C[i] + o * np.array([TZ[i], -TX[i]])
        if np.min(np.linalg.norm(C - p, axis=1)) > h + 90 and not (G0 - 300 < (si if si < L / 2 else si - L) < G1 + 300):
            torres.append([round(p[0], 1), round(p[1], 1)]); break
with open('circuito.js', 'a') as fjs:
    fjs.write('// torres de luz (X, Z)\nvar torres = %s\n' % json.dumps(torres))
info['torres'] = len(torres)

# árboles del fondo: lejos del circuito, de las gradas y de las torres
random.seed(8); arb = []
Cs = np.stack([X, Z], 1)
iG = [int(((v % L) / paso)) % len(X) for v in np.arange(G0 - 150, G1 + 150, 40)]
G = np.array([Cs[i] + (h + 160) * np.array([TZ[i], -TX[i]]) for i in iG])
intentos = 0
while len(arb) < 480 and intentos < 40000:
    intentos += 1
    p = np.array([random.uniform(-5200, 5200), random.uniform(-5200, 5200)])
    if np.min(np.linalg.norm(Cs - p, axis=1)) < 420: continue
    if np.min(np.linalg.norm(G - p, axis=1)) < 260: continue
    if torres and min(np.hypot(p[0] - a, p[1] - b) for a, b in torres) < 90: continue
    if all(np.hypot(p[0] - a, p[1] - b) > 130 for a, b in arb): arb.append((float(p[0]), float(p[1])))
info['arboles'] = personas.arboles(arb, ESCM, 'fondo/autos', semilla=6)

# ---- texturas ----
rng = np.random.default_rng(3)
from scipy import ndimage as nd
def ruido(n, sig):
    a = nd.gaussian_filter(rng.standard_normal((n, n)), sig, mode='wrap'); return (a - a.mean()) / a.std()
gr = 0.36 + 0.035 * ruido(512, 1) + 0.03 * ruido(512, 8) + 0.06 * (rng.random((512, 512)) > 0.97)
Image.fromarray((np.clip(np.stack([gr, gr, gr * 1.04], 2), 0, 1) * 255).astype(np.uint8)).save('pista/asfalto.jpg', quality=88)
p = Image.new('RGB', (64, 128), (230, 230, 225)); ImageDraw.Draw(p).rectangle((0, 0, 63, 63), fill=(200, 30, 30)); p.save('pista/piano.png')
c = Image.new('RGB', (40, 40), 'white'); d = ImageDraw.Draw(c)
for a in range(2):
    for b in range(2):
        if (a + b) % 2: d.rectangle((a * 20, b * 20, a * 20 + 19, b * 20 + 19), fill='black')
c.save('pista/cuadros.png')
fuente = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
for n in range(1, 11):
    im = Image.new('RGB', (128, 128), (245, 245, 240)); d = ImageDraw.Draw(im)
    d.rectangle((3, 3, 124, 124), outline=(20, 20, 20), width=6)
    d.text((64, 66), str(n), font=ImageFont.truetype(fuente, 92 if n < 10 else 70), fill=(15, 15, 15), anchor='mm')
    im.save(f'auto/numero{n}.png')
print(json.dumps(info))
