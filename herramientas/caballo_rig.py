# Arma el "esqueleto" del caballo a partir de las mallas de caballo/ (hechas con stl_a_mesh.py):
#   - parte cada pata en dos (arriba y abajo de la rodilla / el corvejón) para que se doble
#   - separa la cola del cuerpo para que se mueva
# Las mallas originales quedan como están; escribe caballo/<pata>_arriba.mesh, <pata>_abajo.mesh,
# caballo/cuerpo_rig.mesh, caballo/cola.mesh y caballo/cabeza_rig.mesh, e imprime los pivotes.
# Uso (desde la raíz del repo): python3 herramientas/caballo_rig.py
import numpy as np, struct, sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malla import guardar, normales
import personas as pe

def leer(ruta):
    b = open(ruta, 'rb').read(); h = struct.unpack_from('<14I', b, 12); lvb, lib = h[4], h[7]
    i = b.index(b'attr_uv0\0') + 9; i += 4 - i % 4
    vb = np.frombuffer(b, '<f4', lvb // 4, i).reshape(-1, 8).astype(float); i += lvb; i += 4 - i % 4
    return vb, np.frombuffer(b, '<u2', lib // 2, i).reshape(-1, 3).astype(np.int64)

def sub(vb, F, sel, desplazar):
    """submalla con los triángulos sel, movida (pos - desplazar), conservando normales y UV"""
    G = F[sel]; usados = np.unique(G); re = np.full(len(vb), -1); re[usados] = np.arange(len(usados))
    v = vb[usados].copy(); v[:, :3] -= desplazar
    return v, re[G]

def escribir(ruta, v, G): guardar(ruta, v[:, :3], v[:, 3:6], v[:, 6:8], G)

PIV = {'delIzq': (0, 31, 10), 'delDer': (0, 31, 10), 'traIzq': (0, 31, -33), 'traDer': (0, 31, -33)}
CORTE = {'del': 14.0, 'tra': 17.0}      # altura de la rodilla (delanteras) y del corvejón (traseras)
SOLAPA = 1.4                            # las dos mitades se pisan un poco para que no se abra al doblar
info = {}
for p, pv in PIV.items():
    vb, F = leer(f'caballo/{p}.mesh'); pv = np.array(pv, float)
    P = vb[:, :3] + pv; cy = P[F][:, :, 1].mean(1)
    yc = CORTE[p[:3]]
    cerca = P[np.abs(P[:, 1] - yc) < 1.5]
    rod = np.array([0, yc, cerca[:, 2].mean()])                    # pivote de la rodilla (coords del caballo)
    v, G = sub(vb, F, cy > yc - SOLAPA, np.zeros(3)); escribir(f'caballo/{p}_arriba.mesh', v, G)   # relativo a la cadera
    v, G = sub(vb, F, cy < yc + SOLAPA, rod - pv); escribir(f'caballo/{p}_abajo.mesh', v, G)       # relativo a la rodilla
    info[p] = {'cadera': pv.tolist(), 'rodilla_local': (rod - pv).round(2).tolist()}

# cola: la parte del cuerpo que cuelga atrás
vb, F = leer('caballo/cuerpo.mesh'); P = vb[:, :3]; C = P[F].mean(1)
cola = ((C[:, 2] < -45.5) & (C[:, 1] < 46)) | ((C[:, 2] < -41) & (C[:, 1] < 30))
PC = np.array([0, 46.5, -46.5])
v, G = sub(vb, F, cola, PC); escribir('caballo/cola.mesh', v, G)
v, G = sub(vb, F, ~cola, np.zeros(3)); escribir('caballo/cuerpo_rig.mesh', v, G)
info['cola'] = {'pivote': PC.tolist(), 'triangulos': int(cola.sum())}

# cabeza con "cuello de relleno": se le suma el pedazo del cuello que queda detrás del corte
# (dentro del cuerpo). Quieto queda tapado por el cuerpo; cuando la cabeza baja, ese pedazo
# tapa la rendija que se abría arriba del cuello.
PCAB = np.array([0, 52, 22])
vc, Fc = leer('caballo/cabeza.mesh')
rel = (C[:, 2] > 15) & (C[:, 2] < 26.5) & (C[:, 1] > 47.5)
v2, G2 = sub(vb, F, rel, PCAB)
escribir('caballo/cabeza_rig.mesh', np.vstack([vc, v2]), np.vstack([Fc, G2 + len(vc)]))
info['cabeza'] = {'pivote': PCAB.tolist(), 'relleno_triangulos': int(rel.sum())}

# (el jinete sale del STL de Meshy AI: ver herramientas/jinete.py)
print(json.dumps(info, indent=1))
