# Convierte el STL del sedán (Meshy AI) en las mallas del auto para Qt Quick 3D:
#   auto/carroceria.mesh  (se pinta del color de cada auto)
#   auto/vidrios.mesh     (vidrios y parantes, oscuros)
#   auto/faros.mesh, auto/luces.mesh  (faros delanteros y luces traseras)
#   auto/cubierta.mesh, auto/llanta.mesh  (una rueda, centrada en su eje; se usa 4 veces)
# Uso: python3 stl_auto.py sedan.stl auto 0.45
# En el STL: z hacia arriba, el frente mira a -x. En Qt: Y arriba y el frente mira a +Z.
import numpy as np, sys, json, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malla import guardar, simplificar

src, outdir, k = sys.argv[1], sys.argv[2], float(sys.argv[3])
d = open(src, 'rb').read(); n = int.from_bytes(d[80:84], 'little')
dt = np.dtype([('n', '<f4', 3), ('v', '<f4', (3, 3)), ('a', '<u2')])
V = np.frombuffer(d, dtype=dt, count=n, offset=84)['v'].astype(np.float64)
c = V.mean(1); x, y, z = c[:, 0], c[:, 1], c[:, 2]

# ruedas: centro de cada eje (de los puntos más bajos de la cubierta) y radio
ZC, RC, RLL = 16.8, 16.9, 11.5
P = V.reshape(-1, 3)
ejes = []
for xg in (-72, 60):
    lo = P[(abs(P[:, 0] - xg) < 21) & (P[:, 2] < 1.0) & (abs(P[:, 1]) > 30)]
    ejes.append(lo[:, 0].mean())
rueda = np.zeros(n, bool); cual = np.full(n, -1)
for i, xe in enumerate(ejes):
    m = (np.hypot(x - xe, z - ZC) < RC) & (abs(y) > 31)
    rueda |= m; cual[m] = i

vid = (z > 50) & (x > -52) & (x < 92) & ~((z > 69) & (x > -22) & (x < 62) & (abs(y) < 36)) \
      & ~((x > -48) & (x < -22) & (abs(y) > 40))
faro = (x < -106) & (z > 32) & (z < 46) & (abs(y) > 18)
luz = (x > 104) & (z > 42) & (z < 57) & (abs(y) > 14)
vid &= ~rueda; faro &= ~rueda; luz &= ~rueda
carro = ~(rueda | vid | faro | luz)


def aQt(T):
    Q = np.empty_like(T); Q[..., 0] = -T[..., 1] * k; Q[..., 1] = T[..., 2] * k; Q[..., 2] = -T[..., 0] * k
    return Q


info = {}
def exportar(nombre, T, celda):
    pos, nor, F = simplificar(T, celda)
    kb = guardar(f'{outdir}/{nombre}.mesh', pos, nor, np.zeros((len(pos), 2)), F) // 1024
    info[nombre] = {'vertices': len(pos), 'triangulos': len(F), 'kb': kb,
                    'min': [round(v, 1) for v in pos.min(0)], 'max': [round(v, 1) for v in pos.max(0)]}

exportar('carroceria', aQt(V[carro]), 2.1 * k)
exportar('vidrios', aQt(V[vid]), 1.8 * k)
exportar('faros', aQt(V[faro]), 1.0 * k)
exportar('luces', aQt(V[luz]), 1.0 * k)
# una rueda (la delantera del lado y > 0), centrada en su eje
sel = (cual == 0) & (y > 0)
W = V[sel] - np.array([ejes[0], 0, ZC])
r = np.hypot(c[sel, 0] - ejes[0], c[sel, 2] - ZC)
exportar('llanta', aQt(W[r < RLL]), 1.8 * k)
exportar('cubierta', aQt(W[r >= RLL]), 2.0 * k)
info['ejes_Z'] = [round(-e * k, 2) for e in ejes]
info['eje_Y'] = round(ZC * k, 2)
print(json.dumps(info, indent=1))
