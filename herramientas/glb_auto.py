# Convierte los autos de Meshy AI (GLB con textura) en las mallas y texturas del juego de autos.
#
# Por cada modelo (auto/<modelo>/):
#   carroceria.mesh          todo el auto menos las ruedas (con UV: usa la textura del modelo)
#   rueda0..3.mesh           las 4 ruedas, cada una centrada en su eje (giran en Auto.qml)
#   luces.jpg                solo faros y luces traseras de la textura (lo demás negro): brillan de noche
# Por cada auto (auto/pintura<n>.jpg): la textura del modelo con la carrocería del color del auto.
# auto/modelos.json: ruedas, faros y carteles de cada modelo (los usa Auto.qml).
#
# Uso, desde la raíz del repo:  python3 herramientas/glb_auto.py carpeta_con_los_glb
#   (golf.glb, sedan_blanco.glb, sedan_plateado.glb, jetta.glb)
#
# En el GLB: Y arriba, el frente mira a -X y Z es el ancho. En Qt: Y arriba y el frente mira a +Z.
# Todos se escalan al mismo largo (109 unidades = 4,6 m), con las ruedas apoyadas en y = 0.
import numpy as np, sys, os, json, io, struct
import cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malla import guardar

LARGO = 109.0
TEX = 1024          # lado de las texturas del juego

# radio de rueda y cajas de faros (adelante) y luces (atrás), en coordenadas del GLB:
# x: largo, y: alto, az: |z| (ancho, los dos lados)
MODELOS = {
    'golf':           dict(r=0.143, faro=((-9, -0.82), (-0.065, 0.005), (0.09, 0.34)), luz=((0.80, 9), (-0.03, 0.08), (0.20, 0.34))),
    'sedan_blanco':   dict(r=0.138, faro=((-9, -0.80), (-0.075, 0.005), (0.16, 0.37)), luz=((0.78, 9), (0.015, 0.09), (0.14, 0.34))),
    'sedan_plateado': dict(r=0.152, faro=((-9, -0.80), (-0.075, 0.0), (0.17, 0.36)), luz=((0.80, 9), (-0.035, 0.11), (0.24, 0.36))),
    'jetta':          dict(r=0.152, faro=((-9, -0.82), (-0.11, 0.0), (0.14, 0.36)), luz=((0.80, 9), (-0.04, 0.10), (0.22, 0.38))),
}
ORDEN = ['golf', 'sedan_blanco', 'sedan_plateado', 'jetta']
# los 12 autos: número -> color (el modelo es ORDEN[(n - 1) % 4]); None = color original
COLORES = ['#d01818', '#1848d0', '#18a030', '#f0c800', '#ff5ab4', None,
           '#f07010', '#7a28c0', '#40b8f0', '#8a9098', '#26292c', '#7a1028']


def leer(f):
    d = open(f, 'rb').read(); jl = struct.unpack('<I', d[12:16])[0]; J = json.loads(d[20:20 + jl])
    o = 20 + jl; bl = struct.unpack('<I', d[o:o + 4])[0]; B = d[o + 8:o + 8 + bl]
    def acc(i):
        a = J['accessors'][i]; bv = J['bufferViews'][a['bufferView']]
        n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        dt = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']]
        x = np.frombuffer(B, dtype=dt, count=a['count'] * n, offset=bv.get('byteOffset', 0) + a.get('byteOffset', 0))
        return x.reshape(a['count'], n) if n > 1 else x
    p = J['meshes'][0]['primitives'][0]
    P = acc(p['attributes']['POSITION']).astype(np.float64)
    N = acc(p['attributes']['NORMAL']).astype(np.float64)
    UV = acc(p['attributes']['TEXCOORD_0']).astype(np.float64)
    F = acc(p['indices']).astype(np.int64).reshape(-1, 3)
    m = J['materials'][p['material']]['pbrMetallicRoughness']
    im = J['images'][J['textures'][m['baseColorTexture']['index']]['source']]
    bv = J['bufferViews'][im['bufferView']]; o2 = bv.get('byteOffset', 0)
    tex = Image.open(io.BytesIO(B[o2:o2 + bv['byteLength']])).convert('RGB')
    return P, N, UV, F, tex


def simplificar(P, N, UV, F, celda, celdaUV=1 / 64):
    """Junta vértices cercanos (misma celda de posición y misma zona de la textura)."""
    k = np.hstack([np.floor(P / celda), np.floor(UV / celdaUV)]).astype(np.int64)
    _, inv = np.unique(k, axis=0, return_inverse=True); inv = inv.ravel()
    m = inv.max() + 1; cnt = np.bincount(inv, minlength=m)[:, None]
    pos = np.zeros((m, 3)); np.add.at(pos, inv, P); pos /= cnt
    nor = np.zeros((m, 3)); np.add.at(nor, inv, N); nor /= np.linalg.norm(nor, axis=1, keepdims=True) + 1e-12
    uv = np.zeros((m, 2)); np.add.at(uv, inv, UV); uv /= cnt
    return pos, nor, uv, inv


def reducir(P, N, UV, F, objetivo):
    """Busca la celda que deja unos 'objetivo' triángulos (y menos de 65535 vértices)."""
    u = np.unique(F); ix = np.full(len(P), -1); ix[u] = np.arange(len(u))
    P, N, UV, F = P[u], N[u], UV[u], ix[F]
    lo, hi = 0.05, 6.0
    mejor = None
    for _ in range(18):
        c = (lo * hi) ** 0.5
        pos, nor, uv, inv = simplificar(P, N, UV, F, c)
        G = inv[F]
        G = G[(G[:, 0] != G[:, 1]) & (G[:, 1] != G[:, 2]) & (G[:, 0] != G[:, 2])]
        if len(G) > objetivo or len(pos) >= 65000: lo = c
        else:
            hi = c; mejor = (pos, nor, uv, G)
    if mejor is None:
        pos, nor, uv, inv = simplificar(P, N, UV, F, hi); G = inv[F]
        G = G[(G[:, 0] != G[:, 1]) & (G[:, 1] != G[:, 2]) & (G[:, 0] != G[:, 2])]
        mejor = (pos, nor, uv, G)
    pos, nor, uv, G = mejor
    # sacar vértices sin usar
    usados = np.unique(G); idx = np.full(len(pos), -1); idx[usados] = np.arange(len(usados))
    return pos[usados], nor[usados], uv[usados], idx[G]


def rasterizar(UV, F, tam):
    m = np.zeros((tam, tam), np.uint8)
    if len(F) == 0: return m
    pts = np.round(UV[F] * tam - 0.5).astype(np.int32)       # GLB: v desde arriba (fila de la imagen)
    cv2.fillPoly(m, list(pts), 255)
    return m


def suave(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def pintar(base, ruedas, lamparas, color):
    """Cambia el color de la carrocería (píxeles claros y sin color, parecidos a la pintura del
    modelo) conservando las luces y sombras. Las ruedas no se tocan; en faros y luces, solo se
    pinta lo que es igual a la pintura (el borde de chapa), no la óptica."""
    a = np.asarray(base, np.float64) / 255
    if color is None: return base
    L = a @ np.array([0.299, 0.587, 0.114]); mx = a.max(2); mn = a.min(2)
    S = (mx - mn) / (mx + 1e-6)
    # brillo típico de la pintura del modelo (blanco, plateado o gris)
    Lb = np.median(L[(S < 0.12) & (L > 0.35) & (ruedas < 0.5) & (lamparas < 0.5)])
    w = suave(L, 0.62 * Lb, 0.86 * Lb) * (1 - suave(S, 0.12, 0.30)) * (1 - ruedas)
    optica = lamparas * np.maximum(suave(np.abs(L - Lb), 0.06, 0.14), suave(S, 0.08, 0.16))
    w *= 1 - optica
    t = np.array([int(color[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    k = (L / Lb)[..., None]
    nuevo = np.clip(t * np.minimum(k, 1) + (1 - t) * np.maximum(k - 1, 0) * 0.8, 0, 1)
    out = a * (1 - w[..., None]) + nuevo * w[..., None]
    return Image.fromarray((out * 255).astype(np.uint8))


def caja(c, b):
    (x0, x1), (y0, y1), (z0, z1) = b
    az = np.abs(c[:, 2])
    return (c[:, 0] > x0) & (c[:, 0] < x1) & (c[:, 1] > y0) & (c[:, 1] < y1) & (az > z0) & (az < z1)


def main(carpeta):
    info = {}
    bases = {}
    for mod in ORDEN:
        cfg = MODELOS[mod]
        P, N, UV, F, tex = leer(os.path.join(carpeta, mod + '.glb'))
        y0 = P[:, 1].min(); s = LARGO / (P[:, 0].max() - P[:, 0].min())
        c = P[F].mean(1)
        def aQt(X, trasl=True):
            Q = np.empty_like(X); Q[:, 0] = X[:, 2]; Q[:, 1] = X[:, 1] - (y0 if trasl else 0); Q[:, 2] = -X[:, 0]
            return Q * (s if trasl else 1)
        PQ = aQt(P); NQ = aQt(N, False)
        UVq = np.stack([UV[:, 0], 1 - UV[:, 1]], 1)          # Qt: v desde abajo
        # ruedas: el eje de cada una sale de donde la goma toca el piso
        r = cfg['r']; piso = P[P[:, 1] < y0 + 0.008]
        rueda = np.full(len(F), -1); ejes = []; ejes_glb = []
        for i, (sx, sz) in enumerate([(-1, 1), (-1, -1), (1, 1), (1, -1)]):   # 0,1 adelante; 0,2 lado +z
            q = piso[(np.sign(piso[:, 0]) == sx) & (np.sign(piso[:, 2]) == sz) & (np.abs(piso[:, 2]) > 0.15)]
            xe = np.median(q[:, 0]); zi = np.abs(q[:, 2]).min(); ye = y0 + r
            sel = (np.sign(c[:, 0]) == sx) & (np.sign(c[:, 2]) == sz) & (np.hypot(c[:, 0] - xe, c[:, 1] - ye) < r) \
                  & (np.abs(c[:, 2]) > zi - 0.02) & (rueda < 0)
            rueda[sel] = i
            zc = np.median(np.abs(q[:, 2])) * sz
            ejes_glb.append((xe, ye))
            ejes.append(aQt(np.array([[xe, ye, zc]]))[0])
        faro = caja(c, cfg['faro']) & (rueda < 0)
        luz = caja(c, cfg['luz']) & (rueda < 0)
        # texturas
        base = tex.resize((TEX, TEX), Image.LANCZOS)
        # en la textura: lo que es de las ruedas (llanta y goma) y lo que es de faros y luces
        nucleo = np.zeros(len(F), bool)
        for i, e in enumerate(ejes_glb):
            nucleo |= (rueda == i) & (np.hypot(c[:, 0] - e[0], c[:, 1] - e[1]) < r * 0.93)
        ruedas_t = cv2.dilate(rasterizar(UV, F[nucleo], TEX), np.ones((3, 3), np.uint8)).astype(np.float64) / 255
        lamparas_t = rasterizar(UV, F[faro | luz], TEX).astype(np.float64) / 255
        lam = rasterizar(UV, F[faro | luz], TEX)
        lam = cv2.dilate(lam, np.ones((3, 3), np.uint8)).astype(np.float64)[..., None] / 255
        luces = Image.fromarray((np.asarray(base, np.float64) * lam).astype(np.uint8)).resize((512, 512), Image.LANCZOS)
        os.makedirs(f'auto/{mod}', exist_ok=True)
        luces.save(f'auto/{mod}/luces.jpg', quality=88)
        bases[mod] = (base, ruedas_t, lamparas_t)
        # mallas
        cuerpo = F[rueda < 0]
        pos, nor, uv, G = reducir(PQ, NQ, UVq, cuerpo, 22000)
        guardar(f'auto/{mod}/carroceria.mesh', pos, nor, uv, G)
        if os.environ.get('CONTROL'): np.savez(f"{os.environ['CONTROL']}/{mod}_carroceria.npz", pos=pos, uv=uv, F=G)
        d = {'carroceria': len(G)}
        ruedas = []
        for i in range(4):
            Fi = F[rueda == i]
            if len(Fi) == 0: raise SystemExit(f'{mod}: no se encontró la rueda {i}')
            Pi = PQ - ejes[i]
            pos, nor, uv, G = reducir(Pi, NQ, UVq, Fi, 1800)
            guardar(f'auto/{mod}/rueda{i}.mesh', pos, nor, uv, G)
            if os.environ.get('CONTROL'): np.savez(f"{os.environ['CONTROL']}/{mod}_rueda{i}.npz", pos=pos + ejes[i], uv=uv, F=G)
            ruedas.append([round(float(v), 2) for v in ejes[i]])
            d[f'rueda{i}'] = len(G)
        # carteles: costado de las puertas y techo; faros: altura y punta
        Vc = PQ[np.unique(cuerpo)]
        lado = Vc[(np.abs(Vc[:, 2]) < 5) & (np.abs(Vc[:, 1] - 14) < 1.5)]
        puerta = float(np.percentile(np.abs(lado[:, 0]), 98))
        techo = Vc[(np.abs(Vc[:, 0]) < 4) & (np.abs(Vc[:, 2]) < 8)]
        techoY = float(np.percentile(techo[:, 1], 99))
        cf = PQ[np.unique(F[faro])]
        info[mod] = {'ruedas': ruedas, 'radio': round(r * s, 2), 'puerta': round(puerta + 0.15, 2), 'puertaY': 14,
                     'techo': round(techoY + 0.15, 2), 'faroY': round(float(cf[:, 1].mean()), 2),
                     'punta': round(float(PQ[:, 2].max()), 2), 'triangulos': d}
        print(mod, json.dumps(info[mod]))
    # una textura por auto, con el color de su carrocería
    for n, col in enumerate(COLORES, 1):
        mod = ORDEN[(n - 1) % 4]
        base, ru, la = bases[mod]
        pintar(base, ru, la, col).save(f'auto/pintura{n}.jpg', quality=88)
    json.dump(info, open('auto/modelos.json', 'w'), indent=1)


if __name__ == '__main__':
    main(sys.argv[1])
