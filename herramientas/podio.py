# Reflejos de la toma del ganador (cielo/podio_<circuito><cielo>.hdr): lo que se ve alrededor del auto
# parado bajo el arco de llegada (la tribuna con la gente, la pista, los carteles, el cielo), para que
# la chapa refleje el lugar de verdad. La recta usa los del óvalo (la recta principal es igual).
# Uso (desde la raíz del repo, después de ambiente.py y reflejos.py): python3 herramientas/podio.py
import numpy as np, sys, os, cv2
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import escena as e, reflejos as rf
W, H = 768, 384
AVANCE, COSTADO = 150, 50                     # dónde para el ganador (igual que posPodio() en CarreraAutos.qml)


def armar(nom, cielo):
    J = e.JS[nom]; i = int(round((J['meta'] + J['s0'] + AVANCE) / J['paso'])) % len(J['X']); c = np.array([J['X'][i] + J['TZ'][i] * COSTADO, 16.0, J['Z'][i] - J['TX'][i] * COSTADO])
    la = (0.5 - (np.arange(H) + 0.5) / H) * np.pi; th = ((np.arange(W) + 0.5) / W - 0.5) * 2 * np.pi; L, T = np.meshgrid(la, th, indexing='ij'); D = np.dstack([np.cos(L) * np.cos(T), np.sin(L), np.cos(L) * np.sin(T)])
    fondo = cv2.imread(f'cielo/reflejo{cielo}.hdr', cv2.IMREAD_UNCHANGED)[..., ::-1].astype(float); fondo = cv2.resize(fondo, (W, H), interpolation=cv2.INTER_CUBIC).clip(0); sal = fondo.copy(); n = 640
    for d in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1), (0.001, 1, 0), (0.001, -1, 0)):
        d = np.array(d, float); E = e.circuito(nom, J['meta'] + AVANCE, cielo, vista=lambda a, b: (tuple(c), tuple(c + d * 100)), autos=False, W=n, H=n, fov=90.5, gente=True, crudo=True); r, u, f = E.cam[3:6], E.cam[6:9], E.cam[9:12]
        z = D @ f; m = z > 0.5; x = (D @ r) / np.where(m, z, 1) * E.f + E.W / 2 - .5; y = E.H / 2 - (D @ u) / np.where(m, z, 1) * E.f - .5; m &= (x > 0) & (x < E.W - 1) & (y > 0) & (y < E.H - 1)
        luz = -np.log(1 - np.minimum(cv2.GaussianBlur(E.img, (0, 0), 1.6), 0.97)); geo = cv2.GaussianBlur(E.geo.astype(np.float32), (0, 0), 1.2); R = lambda q: cv2.remap(q.astype(np.float32), x.astype(np.float32), y.astype(np.float32), cv2.INTER_LINEAR)
        g = (R(geo) * m)[..., None]; sal = sal * (1 - g) + R(luz) * [0.75, 0.75, 1.3, 0.8, 1.1][cielo] * g
    rf.W, rf.H = W, H; rf.guardar_hdr(f'cielo/podio_{nom}{cielo}.hdr', sal)


if __name__ == '__main__':
    for nom in ('galvez', 'ovalo'):
        for k in range(5): armar(nom, k)
    print('listo')
