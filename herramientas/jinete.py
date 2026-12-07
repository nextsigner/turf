# Convierte el jinete del STL (Meshy AI, parado en pose de T) en un jinete agachado sobre el caballo:
# le pone un esqueleto simple (cadera, columna, cabeza, brazos y piernas) y lo dobla en las
# articulaciones con transiciones suaves. La textura es la foto de frente del jinete (la misma con
# la que se hizo el modelo), proyectada de frente sobre la pose de T; de ella salen 10 versiones
# con la chaqueta y el casco de distinto color (el azul de la foto se cambia por otro color).
#   caballo/jinete.mesh          malla en metros, mirando a +Z, con el origen en la cadera
#   caballo/jinete1..10.jpg      texturas (una por número)
# Uso (desde la raíz del repo): python3 herramientas/jinete.py jinete.stl foto.png
import numpy as np, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malla import guardar, simplificar

d = open(sys.argv[1], 'rb').read(); n = int.from_bytes(d[80:84], 'little')
dt = np.dtype([('n', '<f4', 3), ('v', '<f4', (3, 3)), ('a', '<u2')])
V = np.frombuffer(d, dtype=dt, count=n, offset=84)['v'].astype(np.float64)   # z arriba, mira a -y, 75 de alto
ALTO_M = 1.65; K = ALTO_M / 75.0

# ---------- simplificar en la pose de T (así la textura se calcula sobre la pose original) ----------
pos0, _, F0 = simplificar(V, 0.8)
print('malla:', len(pos0), 'vértices', len(F0), 'triángulos')

# ---------- textura: la foto de frente ----------
from PIL import Image
foto = Image.open(sys.argv[2]).convert('RGB')
# en la foto: de punta a punta de los dedos x = 10..1209 px (x del modelo -32,2..32,2) y del casco
# a las suelas y = 630..2050 px (z del modelo 75..0); se recorta esa zona con un margen
X0, X1, Y0, Y1 = 0, foto.width, 600, 2080
ax_, bx_ = (1209 - 10) / 64.4, (1209 + 10) / 2
az_, bz_ = -(2050 - 630) / 75.0, 2050.0
def uvDe(p):
    u = (p[:, 0] * ax_ + bx_ - X0) / (X1 - X0)
    t = (p[:, 2] * az_ + bz_ - Y0) / (Y1 - Y0)
    return np.stack([u, 1 - t], 1)
uv0 = uvDe(pos0)
# la nuca y la parte de atrás del casco: el color del casco (si no, se vería la cara atrás)
atras = (pos0[:, 2] > 63.5) & (np.abs(pos0[:, 0]) < 6) & (pos0[:, 1] > 0.8)
uv0[atras] = uvDe(np.array([[0.0, 0, 74.0]]))[0]
recorte = foto.crop((X0, Y0, X1, Y1))
recorte = recorte.resize((512, round(512 * (Y1 - Y0) / (X1 - X0))), Image.LANCZOS)
# el fondo blanco se rellena con el color del borde más cercano del jinete, así los costados
# (que en la proyección de frente caen justo en el borde de la silueta) no salen blancos
from scipy import ndimage as nd
arr = np.asarray(recorte).astype(np.uint8)
fondo = arr.min(2) > 238
fondo = nd.binary_dilation(fondo, iterations=2) & (arr.min(2) > 200)
_, (iy, ix) = nd.distance_transform_edt(fondo, return_indices=True)
recorte = Image.fromarray(arr[iy, ix])
hsv = np.asarray(recorte.convert('HSV')).astype(float)
rgb = np.asarray(recorte).astype(float)
# el azul de la chaqueta y el casco
H, S_, Vv = hsv[..., 0] * 360 / 255, hsv[..., 1] / 255, hsv[..., 2] / 255
azul = (H > 200) & (H < 255) & (S_ > 0.35) & (Vv > 0.15)
import colorsys
COLORES = [('rojo', 0, 0.9), ('azul', None, None), ('verde', 130, 0.85), ('amarillo', 50, 0.95), ('rosa', 325, 0.6),
           ('blanco', 'blanco', 0), ('naranja', 25, 0.95), ('violeta', 275, 0.8), ('celeste', 195, 0.75), ('bordo', 345, 0.85)]
for k, (nom, hue, sat) in enumerate(COLORES, 1):
    out = rgb.copy()
    if hue is not None:
        hh, vv = H[azul], Vv[azul]
        if hue == 'blanco':
            col = np.stack([0.55 + 0.45 * vv] * 3, 1)
        else:
            lum = np.clip(vv * (1.25 if hue in (50, 195) else 1.0), 0, 1)
            col = np.array([colorsys.hsv_to_rgb(hue / 360, sat, l) for l in lum])
        out[azul] = col * 255
    Image.fromarray(out.astype(np.uint8)).save(f'caballo/jinete{k}.jpg', quality=90)

# ---------- esqueleto (coordenadas del STL) ----------
J = {'cad': np.array([0, 0.5, 40.0]), 'cin': np.array([0, 0.5, 46.0]), 'cue': np.array([0, 0.5, 62.5]),
     'homI': np.array([8.5, 2.5, 58.2]), 'codI': np.array([19.5, 3.2, 58.2]),
     'homD': np.array([-8.5, 2.5, 58.2]), 'codD': np.array([-19.5, 3.2, 58.2]),
     'piI': np.array([4.2, 0.5, 38.0]), 'rodI': np.array([5.0, 1.8, 20.0]),
     'piD': np.array([-4.2, 0.5, 38.0]), 'rodD': np.array([-5.0, 1.8, 20.0])}
F_ = np.array([0, -1.0, 0]); U_ = np.array([0, 0, 1.0]); X_ = np.array([1.0, 0, 0])
def nz(v): return v / np.linalg.norm(v)
def rot(a, b):
    """rotación mínima que lleva la dirección a a la b"""
    a, b = nz(a), nz(b); v = np.cross(a, b); s = np.linalg.norm(v); cc = a @ b
    if s < 1e-9: return np.eye(3)
    k = v / s; Kx = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
    ang = np.arctan2(s, cc); return np.eye(3) + np.sin(ang) * Kx + (1 - np.cos(ang)) * Kx @ Kx
# pose: hacia dónde apunta cada hueso (adelante = F_, arriba = U_, afuera = X_ * lado)
R = {'cad': np.eye(3), 'col': rot(U_, nz(F_ * np.cos(np.radians(22)) + U_ * np.sin(np.radians(22)))),
     'cab': rot(U_, nz(F_ * 0.45 + U_ * 0.9))}
for s, L in ((1, 'I'), (-1, 'D')):
    R['bra' + L] = rot(X_ * s, nz(X_ * s * 0.3 + F_ * 0.55 - U_ * 0.75))
    R['ant' + L] = rot(X_ * s, nz(X_ * s * 0.02 + F_ * 0.9 - U_ * 0.35))
    R['mus' + L] = rot(-U_, nz(X_ * s * 0.5 + F_ * 0.72 - U_ * 0.42))
    R['pie' + L] = rot(-U_, nz(X_ * s * 0.22 - F_ * 0.35 - U_ * 0.9))
# posiciones nuevas de las articulaciones (cada hueso cuelga de su padre)
N = {'cad': J['cad'], 'cin': J['cin']}
N['cue'] = N['cin'] + R['col'] @ (J['cue'] - J['cin'])
for L in 'ID':
    N['hom' + L] = N['cin'] + R['col'] @ (J['hom' + L] - J['cin'])
    N['cod' + L] = N['hom' + L] + R['bra' + L] @ (J['cod' + L] - J['hom' + L])
    N['pi' + L] = J['pi' + L]
    N['rod' + L] = N['pi' + L] + R['mus' + L] @ (J['rod' + L] - J['pi' + L])
# hueso -> (rotación, articulación en reposo, articulación nueva)
H = {'cad': ('cad', 'cad'), 'col': ('col', 'cin'), 'cab': ('cab', 'cue')}
for L in 'ID':
    H['bra' + L] = ('bra' + L, 'hom' + L); H['ant' + L] = ('ant' + L, 'cod' + L)
    H['mus' + L] = ('mus' + L, 'pi' + L); H['pie' + L] = ('pie' + L, 'rod' + L)
def mover(P, hueso):
    r, j = H[hueso]; return (P - J[j]) @ R[r].T + N[j]
def paso(v, a, b): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ---------- pesos suaves por vértice ----------
P = pos0.copy(); px, py, pz = P[:, 0], P[:, 1], P[:, 2]; pa = np.abs(px)
lado = np.where(px >= 0, 'I', 'D')
out = np.zeros_like(P)
brazo = (pa > 8.6) & (pz > 51)
pierna = (pz < 38.5) & ~brazo
resto = ~brazo & ~pierna
# torso y cabeza: cadera -> columna (cintura) -> cabeza (cuello)
w_col = paso(pz, 43.5, 48.5); w_cab = paso(pz, 61.5, 63.5)
Pt = mover(P, 'cad') * (1 - w_col)[:, None] + mover(P, 'col') * w_col[:, None]
Pt = Pt * (1 - w_cab)[:, None] + mover(P, 'cab') * w_cab[:, None]
out[resto] = Pt[resto]
for L, s in (('I', 1), ('D', -1)):
    m = brazo & (lado == L)
    w1 = paso(pa[m], 8.6, 11.0); w2 = paso(pa[m], 18.5, 20.5)
    Q = mover(P[m], 'col') * (1 - w1)[:, None] + mover(P[m], 'bra' + L) * w1[:, None]
    out[m] = Q * (1 - w2)[:, None] + mover(P[m], 'ant' + L) * w2[:, None]
    m = pierna & (lado == L)
    w1 = 1 - paso(pz[m], 34.0, 38.5); w2 = 1 - paso(pz[m], 18.5, 21.5)
    Q = mover(P[m], 'cad') * (1 - w1)[:, None] + mover(P[m], 'mus' + L) * w1[:, None]
    out[m] = Q * (1 - w2)[:, None] + mover(P[m], 'pie' + L) * w2[:, None]
# a coordenadas de Qt en metros: X = x, Y = z, Z = -y; origen en la cadera
Q = np.empty_like(out); Q[:, 0] = out[:, 0]; Q[:, 1] = out[:, 2] - J['cad'][2]; Q[:, 2] = -(out[:, 1] - J['cad'][1])
Q *= K
from malla import normales
guardar('caballo/jinete.mesh', Q, normales(Q, F0), uv0, F0)
print('caja (m):', Q.min(0).round(2), Q.max(0).round(2))
