# Entornos para los reflejos de los autos (cielo/reflejo0..4.hdr): día, atardecer, noche, nublado y lluvia.
# Cada uno es el cielo del juego (cielo/cielo<n>.jpg) con lo que el auto refleja alrededor: el
# asfalto y el pasto abajo, y una franja oscura de árboles y gradas en el horizonte, que es la que
# dibuja la línea de luz en la chapa. El sol (o la luna) va más fuerte que el blanco (HDR).
# Los usa Cielo.qml (Texture "entorno") y Auto.qml (lightProbe del material de la pintura).
# Uso (desde la raíz del repo): python3 herramientas/reflejos.py
import numpy as np
from PIL import Image
from scipy import ndimage as nd

W, H = 512, 256
LAT = np.repeat(((0.5 - (np.arange(H) + 0.5) / H) * np.pi)[:, None], W, 1)      # +90° arriba
# nivel general de cada entorno (la luz directa ya la ponen las DirectionalLight), y fuerza del sol
NIVEL = [0.5, 0.5, 3.2, 0.5, 1.1]
CONTRASTE = [0.9, 0.5, 0.2, 0.9, 0.9]
SOL = [10.0, 6.0, 3.0, 0.0, 0.0]
# luz que recibe el piso en cada cielo
PISO = [(1.0, 1.0, 1.0), (0.75, 0.5, 0.4), (0.14, 0.17, 0.28), (0.7, 0.72, 0.75), (0.45, 0.48, 0.52)]


def lineal(a): return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def columnas(a):
    """Pasa de las columnas de la esfera del cielo (#Sphere) a las que usa el lightProbe de Qt
    (u = atan2(z, x) / 2pi + 0.5), para que el auto refleje el lado del cielo que tiene enfrente."""
    u = (np.arange(W) + 0.5) / W
    ang = (u - 0.5) * 2 * np.pi                                    # atan2(z, x) de cada columna
    us = np.mod(SIGNO * ang / (2 * np.pi) + CORRIDO, 1)            # u de #Sphere en esa dirección
    return a[:, np.floor(us * W).astype(int) % W]


# medido en la malla #Sphere de Qt 6.11: u = SIGNO * atan2(z, x) / 2pi + CORRIDO
SIGNO, CORRIDO = -1, 0.75


def guardar_hdr(ruta, a):
    """Radiance .hdr (RGBE con compresión por fila), como lo lee Qt."""
    m = a.max(2); e = np.where(m > 1e-9, np.floor(np.log2(np.maximum(m, 1e-9))) + 1, -128)
    k = np.where(m > 1e-9, 256.0 / 2.0 ** e, 0)
    rgbe = np.dstack([np.clip(a * k[..., None], 0, 255), np.where(m > 1e-9, e + 128, 0)]).astype(np.uint8)
    b = bytearray(b'#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n' % (H, W))
    for fila in rgbe:
        b += bytes([2, 2, W >> 8, W & 255])
        for c in range(4):
            v = fila[:, c].tobytes(); i = 0
            while i < W:
                n = 1
                while i + n < W and n < 127 and v[i + n] == v[i]: n += 1
                if n >= 4: b += bytes([128 + n, v[i]]); i += n; continue
                j = i
                while j < W and j - i < 128 and not (j + 3 < W and v[j] == v[j + 1] == v[j + 2] == v[j + 3]): j += 1
                b += bytes([j - i]) + v[i:j]; i = j
    open(ruta, 'wb').write(b)


def entorno(n):
    jpg = np.asarray(Image.open('cielo/autos4.jpg' if n == 4 else f'cielo/cielo{n}.jpg').convert('RGB').resize((W, H), Image.BOX)) / 255.0
    a = lineal(jpg)
    if n == 2: a = nd.gaussian_filter(a, (5, 5, 0), mode='wrap')      # (sin estrellas: en la chapa parecen manchas)
    # más contraste entre nubes y cielo (si no, la chapa se ve lavada), sin cambiar el color
    l = a @ np.array([0.2126, 0.7152, 0.0722]); m = np.median(l[LAT > 0.15])
    a = a * (np.clip(l / m, 0.15, 6) ** CONTRASTE[n])[..., None]
    # el sol, por encima del blanco
    if SOL[n] > 0:
        # (mismo lugar que el sol dibujado por cielo.py)
        lat0 = {0: 0.9, 1: 0.08, 2: 0.7}[n]; lon0 = {0: 4.2, 1: 4.2, 2: 1.2}[n]
        lon = (np.arange(W) + 0.5) / W * 2 * np.pi
        d = np.arccos(np.clip(np.sin(LAT) * np.sin(lat0) + np.cos(LAT) * np.cos(lat0) * np.cos(lon[None] - lon0), -1, 1))
        color = {0: (1, .95, .82), 1: (1, .62, .3), 2: (.8, .88, 1)}[n]
        a = a + np.array(color) * (np.exp(-(d / 0.05) ** 2) * SOL[n] + np.exp(-(d / 0.22) ** 2) * SOL[n] * 0.05)[..., None]
    if n == 2:                                                     # las torres de luz del autódromo
        lon = (np.arange(W) + 0.5) / W * 2 * np.pi
        for k in range(9):
            lo, la = k * 2 * np.pi / 9 + 0.2, 0.42 + 0.16 * (k % 3); d = np.hypot((lon[None] - lo) * np.cos(la) / 1.6, LAT - la); a = a + np.array([1, .95, .82]) * (np.exp(-(d / 0.035) ** 4) * 2.6)[..., None]
    # el piso: asfalto cerca del auto, pasto más lejos
    luz = np.array(PISO[n])
    asfalto = np.array([0.065, 0.066, 0.07]) * luz; pasto = np.array([0.05, 0.11, 0.035]) * luz
    k = (1 - suave(-0.22, -0.10, LAT))[..., None]
    piso = asfalto * k + pasto * (1 - k)
    # árboles y gradas: alto distinto en cada dirección
    r = np.random.default_rng(7 + n)
    alto = nd.gaussian_filter1d(r.standard_normal(W), 7, mode='wrap'); alto = 0.10 + 0.035 * alto / alto.std()
    fondo = np.array([0.03, 0.045, 0.03]) * luz
    f = (1 - suave(alto - 0.012, alto + 0.012, LAT))[..., None]
    a = a * (1 - f) + fondo * f
    p = (1 - suave(-0.012, 0.012, LAT))[..., None]
    a = a * (1 - p) + piso * p
    return columnas(a) * NIVEL[n]


if __name__ == '__main__':
    for n in range(5):
        guardar_hdr(f'cielo/reflejo{n}.hdr', entorno(n))
    print('listo')
