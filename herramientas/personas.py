# Mallas y tablas de instancias para el público de las gradas y los árboles del fondo.
# Las mallas están en metros (gente/*.mesh y fondo/*.mesh); cada juego las escala en la tabla
# de instancias (caballos: 1 unidad = 3 cm; autos: 1 unidad = 4,2 cm).
# Cada persona son 3 modelos con la misma posición: cuerpo (color de la ropa), cabeza (piel)
# y pelo; así cada una sale distinta con FileInstancing.
import numpy as np, os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malla import guardar, normales


# ---------- primitivas (devuelven pos, F) ----------
def cilindro(p0, p1, r0, r1, seg=10, tapas=True):
    p0, p1 = np.array(p0, float), np.array(p1, float)
    eje = p1 - p0; L = np.linalg.norm(eje); e = eje / L
    a = np.cross(e, [0, 0, 1] if abs(e[2]) < 0.9 else [1, 0, 0]); a /= np.linalg.norm(a); b = np.cross(e, a)
    t = np.linspace(0, 2 * np.pi, seg, endpoint=False)
    anillo = lambda c, r: c + r * (np.outer(np.cos(t), a) + np.outer(np.sin(t), b))
    P = np.vstack([anillo(p0, r0), anillo(p1, r1)]); i = np.arange(seg); j = (i + 1) % seg
    F = [np.stack([i, j, seg + i], 1), np.stack([j, seg + j, seg + i], 1)]
    if tapas:
        P = np.vstack([P, p0, p1]); c0, c1 = 2 * seg, 2 * seg + 1
        F += [np.stack([np.full(seg, c0), j, i], 1), np.stack([np.full(seg, c1), seg + i, seg + j], 1)]
    return P, np.vstack(F)


def esfera(c, r, seg=12, anillos=8, esc=(1, 1, 1), media=False):
    c = np.array(c, float)
    th = np.linspace(0, np.pi / 2 if media else np.pi, anillos + 1); ph = np.linspace(0, 2 * np.pi, seg, endpoint=False)
    P = []
    for t in th:
        for p in ph: P.append([np.sin(t) * np.cos(p), np.cos(t), np.sin(t) * np.sin(p)])
    P = np.array(P) * r * np.array(esc) + c
    F = []
    for a in range(anillos):
        for k in range(seg):
            i0 = a * seg + k; i1 = a * seg + (k + 1) % seg; j0 = i0 + seg; j1 = i1 + seg
            F += [[i0, j0, i1], [i1, j0, j1]]
    return P, np.array(F)


def caja(c, tam):
    c = np.array(c, float); h = np.array(tam, float) / 2
    P = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * h + c
    F = np.array([[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1],
                  [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]])
    return P, F


def juntar(partes):
    P, F, off = [], [], 0
    for p, f in partes:
        P.append(p); F.append(f + off); off += len(p)
    return np.vstack(P), np.vstack(F)


def guardarMalla(ruta, partes):
    P, F = juntar(partes)
    # caras sin duplicar vértices: cada triángulo con sus 3 vértices propios -> normales planas suaves
    guardar(ruta, P, normales(P, F), np.zeros((len(P), 2)), F)


# ---------- persona sentada, mirando hacia +Z (en metros; el asiento está en y = 0) ----------
def cuerpo(brazosArriba):
    partes = [cilindro((0, 0.02, 0), (0, 0.55, 0), 0.15, 0.19, 7)]               # torso
    partes[0] = (partes[0][0] * [1, 1, 0.62], partes[0][1])                       # más chato adelante-atrás
    partes.append(esfera((0, 0.53, 0), 0.19, 7, 3, (1, 0.35, 0.62)))            # hombros
    partes.append(cilindro((0, 0.55, 0), (0, 0.62, 0), 0.05, 0.05, 5, False))           # cuello
    for s in (-1, 1):
        partes.append(caja((s * 0.09, 0.05, 0.2), (0.14, 0.12, 0.44)))           # muslos
        partes.append(caja((s * 0.09, -0.2, 0.4), (0.12, 0.45, 0.12)))           # piernas
        if brazosArriba:
            partes.append(cilindro((s * 0.2, 0.5, 0), (s * 0.3, 1.05, 0.06), 0.05, 0.045, 5))
        else:
            partes.append(cilindro((s * 0.2, 0.5, 0), (s * 0.22, 0.22, 0.12), 0.05, 0.045, 5, False))
            partes.append(cilindro((s * 0.22, 0.22, 0.12), (s * 0.12, 0.13, 0.32), 0.045, 0.04, 5))
    return partes


def cuerpoLiviano(brazosArriba):
    """para verlas de lejos (durante la carrera): la quinta parte de triángulos"""
    t = cilindro((0, 0.02, 0), (0, 0.62, 0), 0.15, 0.13, 5); partes = [(t[0] * [1.15, 1, 0.75], t[1]), caja((0, 0.04, 0.2), (0.32, 0.13, 0.46)), caja((0, -0.2, 0.4), (0.3, 0.45, 0.12))]
    if brazosArriba: partes += [cilindro((s * 0.18, 0.5, 0), (s * 0.3, 1.05, 0.06), 0.05, 0.045, 3, False) for s in (-1, 1)]
    return partes


def cabeza():
    return [esfera((0, 0.75, 0.01), 0.11, 8, 5, (0.9, 1.05, 1))]


def pelo():
    return [esfera((0, 0.77, -0.005), 0.118, 8, 3, (0.93, 1.0, 1.02), media=True)]


# ---------- árboles (en metros) ----------
def tronco():
    return [cilindro((0, 0, 0), (0, 3.2, 0), 0.28, 0.18, 5, False)]


def copa():
    return [esfera((0, 4.4, 0), 1.7, 8, 5), esfera((0.9, 3.8, 0.4), 1.2, 7, 4), esfera((-0.8, 3.9, -0.5), 1.25, 7, 4),
            esfera((0.1, 5.4, -0.2), 1.1, 7, 4)]


def pino():
    return [cilindro((0, 1.6, 0), (0, 4.2, 0), 1.7, 0.6, 7), cilindro((0, 3.4, 0), (0, 5.8, 0), 1.3, 0.35, 7),
            cilindro((0, 5.0, 0), (0, 7.4, 0), 0.9, 0.02, 7)]


def generarMallas():
    os.makedirs('gente', exist_ok=True); os.makedirs('fondo', exist_ok=True)
    guardarMalla('gente/cuerpo_abajo.mesh', cuerpo(False))
    guardarMalla('gente/cuerpo_arriba.mesh', cuerpo(True))
    guardarMalla('gente/cabeza.mesh', cabeza())
    guardarMalla('gente/pelo.mesh', pelo())
    guardarMalla('gente/cuerpo_abajo_l.mesh', cuerpoLiviano(False))
    guardarMalla('gente/cuerpo_arriba_l.mesh', cuerpoLiviano(True))
    guardarMalla('gente/cabeza_l.mesh', [esfera((0, 0.75, 0.01), 0.115, 5, 3, (0.9, 1.05, 1))])
    guardarMalla('gente/pelo_l.mesh', [esfera((0, 0.775, -0.008), 0.125, 5, 2, (0.93, 1.0, 1.02), media=True)])
    guardarMalla('fondo/tronco.mesh', tronco())
    guardarMalla('fondo/copa.mesh', copa())
    guardarMalla('fondo/pino.mesh', pino())


# ---------- tablas de instancias ----------
ROPA = ['#d03030', '#3050d0', '#30a040', '#f0c020', '#f0f0f0', '#202020', '#f07020', '#8040c0', '#40b0e0',
        '#e060a0', '#806040', '#a0a0a0', '#60c0a0', '#c04060', '#2060a0', '#f0e0b0']
PIEL = ['#f2d0b4', '#e8b896', '#d29c78', '#b47a56', '#8c5a3c', '#643c28', '#f6dcc4']
PELO = ['#1a1410', '#2c1e14', '#4a3020', '#6e4a2a', '#a07040', '#d0b070', '#b0b0b0', '#8a3a1a']


def _hex(c, var=0.0):
    r, g, b = (int(c[i:i + 2], 16) for i in (1, 3, 5))
    k = 1 + random.uniform(-var, var)
    return '#%02x%02x%02x' % tuple(max(0, min(255, int(v * k))) for v in (r, g, b))


def _escribir(ruta, filas):
    open(ruta, 'w').write('<?xml version="1.0" encoding="UTF-8"?>\n<InstanceTable>\n' + '\n'.join(filas) + '\n</InstanceTable>\n')


def publico(lugares, escala, prefijo, semilla=7, ocupado=0.55):
    """lugares: lista de (x, y, z, yaw_grados) de cada asiento. Escribe <prefijo>_cuerpos_abajo.xml,
    _cuerpos_arriba.xml, _cabezas.xml y _pelos.xml. escala: unidades por metro."""
    random.seed(semilla)
    ab, ar, ca, pe = [], [], [], []
    for x, y, z, yaw in lugares:
        if random.random() > ocupado: continue
        s = escala * random.uniform(0.9, 1.08)
        yw = yaw + random.uniform(-12, 12)
        base = f'position="{x:.1f} {y:.1f} {z:.1f}" eulerRotation="0 {yw:.0f} 0" scale="{s:.2f} {s:.2f} {s:.2f}"'
        (ar if random.random() < 0.2 else ab).append(f'<Instance {base} color="{_hex(random.choice(ROPA), 0.12)}"/>')
        ca.append(f'<Instance {base} color="{random.choice(PIEL)}"/>')
        colPelo = random.choice(PIEL) if random.random() < 0.08 else random.choice(PELO)    # algunos pelados
        pe.append(f'<Instance {base} color="{colPelo}"/>')
    _escribir(prefijo + '_cuerpos_abajo.xml', ab); _escribir(prefijo + '_cuerpos_arriba.xml', ar)
    _escribir(prefijo + '_cabezas.xml', ca); _escribir(prefijo + '_pelos.xml', pe)
    return len(ca)


def arboles(puntos, escala, prefijo, semilla=5):
    """puntos: lista de (x, z). Escribe <prefijo>_troncos.xml, _copas.xml y _pinos.xml."""
    random.seed(semilla)
    tr, co, pi = [], [], []
    for x, z in puntos:
        s = escala * random.uniform(0.8, 1.35); yw = random.uniform(0, 360)
        base = f'position="{x:.1f} 0 {z:.1f}" eulerRotation="0 {yw:.0f} 0" scale="{s:.2f} {s * random.uniform(0.9, 1.2):.2f} {s:.2f}"'
        tr.append(f'<Instance {base} color="{_hex("#6a4a30", 0.15)}"/>')
        verde = random.choice(['#3c7a30', '#2f6a2a', '#4a8a38', '#5a9a40', '#386830', '#2a5a28'])
        (pi if random.random() < 0.35 else co).append(f'<Instance {base} color="{_hex(verde, 0.12)}"/>')
    _escribir(prefijo + '_troncos.xml', tr); _escribir(prefijo + '_copas.xml', co); _escribir(prefijo + '_pinos.xml', pi)
    return len(tr)
