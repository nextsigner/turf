# Convierte los autos de Meshy AI (GLB con texturas PBR) en las mallas y texturas del juego de autos.
#
# Por cada modelo (auto/<modelo>/):
#   carroceria.mesh     todo el auto menos las ruedas (con normales, UV, tangentes)
#   rueda0..3.mesh      las 4 ruedas, cada una centrada en su eje (giran en Auto.qml)
# Por cada auto (auto/pintura<n>.jpg, 2048): la textura del modelo con la carrocería de su color.
#   normal.jpg          el mapa de normales (1024)
#   mr.jpg              rugosidad (verde) y metal (azul), como en glTF (1024)
#   luces.jpg           solo faros y luces traseras de la textura (lo demás negro): brillan de noche
# auto/modelos.json: ruedas, faros y carteles de cada modelo (los usa Auto.qml).
#
# La reducción de triángulos la hace herramientas/reducir.cpp (se compila solo con g++):
# colapsa aristas sin promediar los UV, así no quedan agujeros ni la textura se corre.
#
# Uso, desde la raíz del repo:  python3 herramientas/glb_auto.py carpeta_con_los_glb
#   (auto1.glb .. auto4.glb)
#
# En el GLB: Y arriba, el frente mira a -X y Z es el ancho. En Qt: Y arriba y el frente mira a +Z.
# Todos se escalan al mismo largo (109 unidades = 4,6 m), con las ruedas apoyadas en y = 0.
import numpy as np, sys, os, json, io, struct, subprocess, tempfile
import cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malla import guardar_tan

AQUI = os.path.dirname(os.path.abspath(__file__))
LARGO = 109.0
TRI_CUERPO = 40000
TRI_RUEDA = 3000

# radio de las ruedas (en unidades del GLB, medido mirando el costado de cada modelo)
MODELOS = {'auto1': dict(r=0.125), 'auto2': dict(r=0.143), 'auto3': dict(r=0.13), 'auto4': dict(r=0.14)}
ORDEN = ['auto1', 'auto2', 'auto3', 'auto4']
# los 12 autos: número -> color (el modelo es ORDEN[(n - 1) % 4]); None = blanco (la textura original).
# Tienen que coincidir con nombres/colores de CarreraAutos.qml.
COLORES = ['#c81414', '#1840c8', '#149028', '#f0c000', '#ff5aac', None,
           '#f06808', '#6a20b8', '#38b0f0', '#8a9098', '#0c0d0f', '#6e0c22']
# cajas de faros (adelante) y luces traseras, en coordenadas del GLB: x largo, y alto, |z| ancho
FARO = ((-9, -0.80), (-0.11, 0.01), (0.09, 0.38))
LUZ = ((0.78, 9), (-0.04, 0.11), (0.14, 0.38))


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
    UV = acc(p['attributes']['TEXCOORD_0']).astype(np.float64)
    F = acc(p['indices']).astype(np.int64).reshape(-1, 3)
    mat = J['materials'][p['material']]
    def imagen(tex):
        im = J['images'][J['textures'][tex['index']]['source']]
        bv = J['bufferViews'][im['bufferView']]; o2 = bv.get('byteOffset', 0)
        return Image.open(io.BytesIO(B[o2:o2 + bv['byteLength']])).convert('RGB')
    pbr = mat['pbrMetallicRoughness']
    base = imagen(pbr['baseColorTexture'])
    mr = imagen(pbr['metallicRoughnessTexture']) if 'metallicRoughnessTexture' in pbr else None
    nor = imagen(mat['normalTexture']) if 'normalTexture' in mat else None
    return P, UV, F, base, mr, nor


def reducir(P, UV, F, objetivo):
    exe = os.path.join(tempfile.gettempdir(), 'turf_reducir')
    src = os.path.join(AQUI, 'reducir.cpp')
    if not os.path.exists(exe) or os.path.getmtime(exe) < os.path.getmtime(src):
        subprocess.run(['g++', '-O2', '-o', exe, src], check=True)
    u = np.unique(F); ix = np.full(len(P), -1); ix[u] = np.arange(len(u)); P, UV, F = P[u], UV[u], ix[F]
    ent, sal = os.path.join(tempfile.gettempdir(), 'red_in.bin'), os.path.join(tempfile.gettempdir(), 'red_out.bin')
    with open(ent, 'wb') as o:
        o.write(np.array([len(P), len(F)], '<u4').tobytes()); o.write(P.astype('<f4').tobytes())
        o.write(UV.astype('<f4').tobytes()); o.write(F.astype('<u4').tobytes())
    subprocess.run([exe, ent, sal, str(objetivo)], check=True)
    d = open(sal, 'rb').read(); nv, nf = struct.unpack('<II', d[:8]); o = 8
    P2 = np.frombuffer(d, '<f4', nv * 3, o).reshape(-1, 3).astype(np.float64); o += nv * 12
    UV2 = np.frombuffer(d, '<f4', nv * 2, o).reshape(-1, 2).astype(np.float64); o += nv * 8
    F2 = np.frombuffer(d, '<u4', nf * 3, o).reshape(-1, 3).astype(np.int64)
    return P2, UV2, F2


def normales_y_tangentes(P, UV, F, pliegue=45):
    """Normales suaves (sin suavizar pliegues de más de 'pliegue' grados, se duplica el vértice)
    y tangentes para el mapa de normales. Devuelve pos, nor, uv, tan, bin, F nuevos."""
    a, b, c = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]
    fn = np.cross(b - a, c - a); area = np.linalg.norm(fn, axis=1); fu = fn / np.maximum(area, 1e-20)[:, None]
    # misma posición => mismo grupo
    _, pid = np.unique(np.round(P, 6), axis=0, return_inverse=True); pid = pid.ravel()
    caras_de = [[] for _ in range(pid.max() + 1)]
    for f in range(len(F)):
        for k in range(3): caras_de[pid[F[f, k]]].append(f)
    cosl = np.cos(np.radians(pliegue))
    nuevos = {}; pos, nor, uv = [], [], []; G = np.zeros_like(F)
    for f in range(len(F)):
        for k in range(3):
            w = F[f, k]; L = caras_de[pid[w]]
            sel = [g for g in L if fu[g] @ fu[f] > cosl]
            n = (fn[sel]).sum(0); n /= max(np.linalg.norm(n), 1e-20)
            lista = nuevos.setdefault(w, [])
            idx = -1
            for (j, nn) in lista:
                if nn @ n > 0.995: idx = j; break
            if idx < 0:
                idx = len(pos); lista.append((idx, n)); pos.append(P[w]); nor.append(n); uv.append(UV[w])
            G[f, k] = idx
    pos, nor, uv = np.array(pos), np.array(nor), np.array(uv)
    # tangentes (por cara, sumadas por vértice)
    p0, p1, p2 = pos[G[:, 0]], pos[G[:, 1]], pos[G[:, 2]]
    t0, t1, t2 = uv[G[:, 0]], uv[G[:, 1]], uv[G[:, 2]]
    e1, e2 = p1 - p0, p2 - p0; d1, d2 = t1 - t0, t2 - t0
    r = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    r = np.where(np.abs(r) < 1e-12, 1e-12, r)
    T = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / r[:, None]
    Bt = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / r[:, None]
    tan = np.zeros_like(pos); bit = np.zeros_like(pos)
    for k in range(3): np.add.at(tan, G[:, k], T); np.add.at(bit, G[:, k], Bt)
    tan -= nor * (tan * nor).sum(1, keepdims=True)
    tn = np.linalg.norm(tan, axis=1, keepdims=True)
    # sin tangente útil: cualquiera perpendicular a la normal
    falta = tn[:, 0] < 1e-12
    alt = np.cross(nor, np.where(np.abs(nor[:, 1:2]) < 0.9, [[0, 1, 0]], [[1, 0, 0]]))
    tan[falta] = alt[falta]; tan /= np.maximum(np.linalg.norm(tan, axis=1, keepdims=True), 1e-20)
    signo = np.sign((np.cross(nor, tan) * bit).sum(1)); signo[signo == 0] = 1
    bin_ = np.cross(nor, tan) * signo[:, None]
    return pos, nor, uv, tan, bin_, G


def rasterizar(UV, F, tam):
    m = np.zeros((tam, tam), np.uint8)
    if len(F) == 0: return m
    pts = np.round(UV[F] * tam - 0.5).astype(np.int32)       # GLB: v desde arriba (fila de la imagen)
    cv2.fillPoly(m, list(pts), 255)
    return m


def luces_de(base, UV, F, faro, luz):
    """Textura de luces (lo demás negro): en las caras de los faros, solo la óptica (no la chapa
    blanca de alrededor), que brilla blanco cálido; en las luces de atrás, solo lo rojo o ámbar."""
    T = base.size[0]
    a = np.asarray(base, np.float64) / 255
    L = a @ np.array([0.299, 0.587, 0.114]); mx = a.max(2); mn = a.min(2); S = (mx - mn) / (mx + 1e-6)
    mf = rasterizar(UV, F[faro], T) > 0
    ml = rasterizar(UV, F[luz], T) > 0
    chapa = (L > 0.74) & (S < 0.14)
    rojo = (a[..., 0] > a[..., 1] * 1.5) & (S > 0.35) & (L > 0.12)
    ambar = (a[..., 0] > 0.5) & (a[..., 1] > a[..., 2] * 1.4) & (S > 0.3)
    optica = mf & ~chapa & (L > 0.22) & ~rojo
    trasera = ml & (rojo | ambar)
    # sin puntitos sueltos: se abre (saca ruido) y se suaviza el borde
    k = np.ones((3, 3), np.uint8)
    optica = cv2.morphologyEx(optica.astype(np.uint8), cv2.MORPH_OPEN, k)
    trasera = cv2.morphologyEx(trasera.astype(np.uint8), cv2.MORPH_OPEN, k)
    o = cv2.GaussianBlur(optica.astype(np.float64), (5, 5), 0)[..., None]
    t = cv2.GaussianBlur(trasera.astype(np.float64), (5, 5), 0)[..., None]
    calido = np.array([1.0, 0.93, 0.78])
    # atrás: siempre rojo (algún modelo trae una luz ámbar y la otra roja: así quedan iguales)
    rojo_luz = np.array([1.0, 0.12, 0.08])
    brillo_t = np.clip(a.max(2, keepdims=True) * 1.3, 0.55, 1)
    out = o * (0.55 * calido + 0.45 * a * calido) + t * rojo_luz * brillo_t
    return (np.clip(out, 0, 1) * 255).astype(np.uint8)


def suave(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def pintar(base, P, UV, F, rueda, faro, luz, c, color):
    """La textura del modelo (carrocería blanca) con la carrocería de otro color, conservando las
    sombras. No se tocan ruedas, ópticas, vidrios ni patentes. Los brillos que trae la textura
    se aclaran apenas en el mismo color (no quedan manchas blancas)."""
    if color is None: return base
    T = base.size[0]
    a = np.asarray(base, np.float64) / 255
    L = a @ np.array([0.299, 0.587, 0.114]); mx = a.max(2); mn = a.min(2); S = (mx - mn) / (mx + 1e-6)
    ruedas = cv2.dilate(rasterizar(UV, F[rueda >= 0], T), np.ones((5, 5), np.uint8)) > 0
    lamp = luces_de(base, UV, F, faro, luz).max(2) > 20
    lamp = cv2.dilate(lamp.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0
    # patentes: rectángulo blanco en el medio de la trompa y de la cola
    # (caras planas que miran adelante o atrás, en el centro de la punta, con letras oscuras)
    nf = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    nf /= np.maximum(np.linalg.norm(nf, axis=1, keepdims=True), 1e-20)
    pat = (np.abs(c[:, 0]) > 0.84) & (np.abs(c[:, 2]) < 0.17) & (c[:, 1] < 0.12) & (np.abs(nf[:, 0]) > 0.9)
    patente = rasterizar(UV, F[pat], T) > 0
    # de esas, solo las islas de la textura que tengan letras (píxeles oscuros sobre blanco)
    n, lab = cv2.connectedComponents(patente.astype(np.uint8))
    letras = np.zeros(n, bool)
    for i in range(1, n):
        m = lab == i
        if m.sum() > 200 and (L[m] < 0.35).mean() > 0.04 and (L[m] > 0.7).mean() > 0.4: letras[i] = True
    patente = letras[lab]
    patente = cv2.dilate(patente.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    fuera = ruedas | lamp | patente
    cuerpo = rasterizar(UV, F[rueda < 0], T) > 0
    Lb = np.median(L[cuerpo & ~fuera & (S < 0.12) & (L > 0.5)])
    w = suave(L, 0.6 * Lb, 0.82 * Lb) * (1 - suave(S, 0.12, 0.26)) * ~fuera
    w = cv2.GaussianBlur(w, (3, 3), 0)
    t = np.array([int(color[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    k = np.clip(L / Lb, 0, 1.25)[..., None]
    nuevo = np.clip(t * k + 0.06 * np.maximum(k - 1, 0), 0, 1)
    out = a * (1 - w[..., None]) + nuevo * w[..., None]
    return Image.fromarray((out * 255).astype(np.uint8))


def caja(c, b):
    (x0, x1), (y0, y1), (z0, z1) = b
    az = np.abs(c[:, 2])
    return (c[:, 0] > x0) & (c[:, 0] < x1) & (c[:, 1] > y0) & (c[:, 1] < y1) & (az > z0) & (az < z1)


def colorear(mod, base, P, UV, F, rueda, faro, luz, c):
    for n, col in enumerate(COLORES, 1):
        if ORDEN[(n - 1) % 4] == mod:
            pintar(base, P, UV, F, rueda, faro, luz, c, col).save(f'auto/pintura{n}.jpg', quality=90)


def main(carpeta):
    info = {}
    for mod in ORDEN:
        r = MODELOS[mod]['r']
        P, UV, F, base, mrt, nort = leer(os.path.join(carpeta, mod + '.glb'))
        y0 = P[:, 1].min(); s = LARGO / (P[:, 0].max() - P[:, 0].min())
        c = P[F].mean(1)
        def aQt(X):
            Q = np.empty_like(X); Q[:, 0] = X[:, 2]; Q[:, 1] = X[:, 1] - y0; Q[:, 2] = -X[:, 0]
            return Q * s
        UVq = np.stack([UV[:, 0], 1 - UV[:, 1]], 1)          # Qt: v desde abajo
        # ruedas: el eje de cada una sale de donde la goma toca el piso
        piso = P[P[:, 1] < y0 + 0.008]
        rueda = np.full(len(F), -1); ejes = []
        for i, (sx, sz) in enumerate([(-1, 1), (-1, -1), (1, 1), (1, -1)]):   # 0,1 adelante; 0,2 lado +z
            q = piso[(np.sign(piso[:, 0]) == sx) & (np.sign(piso[:, 2]) == sz) & (np.abs(piso[:, 2]) > 0.15)]
            xe = np.median(q[:, 0]); zi = np.abs(q[:, 2]).min(); ye = y0 + r
            sel = (np.sign(c[:, 0]) == sx) & (np.sign(c[:, 2]) == sz) & (np.hypot(c[:, 0] - xe, c[:, 1] - ye) < r) \
                  & (np.abs(c[:, 2]) > zi - 0.02) & (rueda < 0)
            rueda[sel] = i
            zc = np.median(np.abs(q[:, 2])) * sz
            ejes.append(aQt(np.array([[xe, ye, zc]]))[0])
        faro = caja(c, FARO) & (rueda < 0)
        luz = caja(c, LUZ) & (rueda < 0)
        os.makedirs(f'auto/{mod}', exist_ok=True)
        # texturas
        if nort is not None: nort.resize((1024, 1024), Image.LANCZOS).save(f'auto/{mod}/normal.jpg', quality=92)
        if mrt is not None: mrt.resize((1024, 1024), Image.LANCZOS).save(f'auto/{mod}/mr.jpg', quality=90)
        T = base.size[0]
        Image.fromarray(luces_de(base, UV, F, faro, luz)).resize((512, 512), Image.LANCZOS).save(f'auto/{mod}/luces.jpg', quality=90)
        # mallas
        PQ = aQt(P)
        d = {}
        cuerpo = F[rueda < 0]
        p2, uv2, f2 = reducir(PQ, UVq, cuerpo, TRI_CUERPO)
        pos, nor, uv, tan, bi, G = normales_y_tangentes(p2, uv2, f2)
        guardar_tan(f'auto/{mod}/carroceria.mesh', pos, nor, uv, tan, bi, G)
        if os.environ.get('CONTROL'): np.savez(f"{os.environ['CONTROL']}/{mod}_carroceria.npz", pos=pos, uv=uv, F=G)
        d['carroceria'] = [len(G), len(pos)]
        ruedas = []
        for i in range(4):
            Fi = F[rueda == i]
            if len(Fi) == 0: raise SystemExit(f'{mod}: no se encontró la rueda {i}')
            p2, uv2, f2 = reducir(PQ - ejes[i], UVq, Fi, TRI_RUEDA)
            pos, nor, uv, tan, bi, G = normales_y_tangentes(p2, uv2, f2)
            guardar_tan(f'auto/{mod}/rueda{i}.mesh', pos, nor, uv, tan, bi, G)
            if os.environ.get('CONTROL'): np.savez(f"{os.environ['CONTROL']}/{mod}_rueda{i}.npz", pos=pos + ejes[i], uv=uv, F=G)
            ruedas.append([round(float(v), 2) for v in ejes[i]])
            d[f'rueda{i}'] = [len(G), len(pos)]
        # carteles: costado de las puertas y techo; faros: altura, separación y punta
        Vc = PQ[np.unique(cuerpo)]
        lado = Vc[(np.abs(Vc[:, 2]) < 5) & (np.abs(Vc[:, 1] - 14) < 1.5)]
        puerta = float(np.percentile(np.abs(lado[:, 0]), 98))
        techo = Vc[(np.abs(Vc[:, 0]) < 4) & (np.abs(Vc[:, 2]) < 8)]
        techoY = float(np.percentile(techo[:, 1], 99))
        cf = PQ[np.unique(F[faro])]
        info[mod] = {'ruedas': ruedas, 'radio': round(r * s, 2), 'puerta': round(puerta + 0.15, 2), 'puertaY': 14,
                     'techo': round(techoY + 0.15, 2), 'faroY': round(float(cf[:, 1].mean()), 2),
                     'faroX': round(float(np.abs(cf[:, 0]).mean()), 1),
                     'punta': round(float(PQ[:, 2].max()), 2), 'triangulos_vertices': d}
        print(mod, json.dumps(info[mod]), flush=True)
        colorear(mod, base, P, UV, F, rueda, faro, luz, c)
    json.dump(info, open('auto/modelos.json', 'w'), indent=1)


if __name__ == '__main__':
    main(sys.argv[1])
