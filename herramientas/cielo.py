# Cielos para las carreras (uno al azar en cada carrera): día, atardecer, noche y nublado.
# Imágenes equirrectangulares (arriba = cenit) que se ponen en una esfera grande alrededor de la cámara.
# Uso (desde la raíz del repo): python3 herramientas/cielo.py
import numpy as np
from PIL import Image
from scipy import ndimage as nd
W, H = 1024, 512
rng = np.random.default_rng(4)
lat = (0.5 - (np.arange(H) + 0.5) / H) * np.pi          # +90° arriba, -90° abajo
LAT = np.repeat(lat[:, None], W, 1)
LON = np.repeat(((np.arange(W) + 0.5) / W * 2 * np.pi)[None, :], H, 0)

def ruido(sig, semilla):
    r = np.random.default_rng(semilla).standard_normal((H, W))
    a = nd.gaussian_filter(r, (sig * 0.5, sig), mode='wrap'); return (a - a.mean()) / a.std()

def nubes(densidad, semilla):
    n = ruido(24, semilla) * 0.6 + ruido(9, semilla + 1) * 0.3 + ruido(3, semilla + 2) * 0.1
    c = np.clip((n - (1.0 - densidad)) * 1.6, 0, 1)
    return c * np.clip(LAT / 0.12, 0, 1) * np.clip((1.45 - LAT) / 0.6, 0.25, 1)   # nada bajo el horizonte

def degradado(cenit, horizonte, abajo):
    t = np.clip(LAT / (np.pi / 2), 0, 1) ** 0.6
    cielo = horizonte[None, None] * (1 - t[..., None]) + cenit[None, None] * t[..., None]
    suelo = np.where(LAT[..., None] < 0, abajo[None, None], cielo)
    return suelo

def sol(img, lon0, lat0, color, tam, halo):
    d = np.arccos(np.clip(np.sin(LAT) * np.sin(lat0) + np.cos(LAT) * np.cos(lat0) * np.cos(LON - lon0), -1, 1))
    img += color[None, None] * (np.exp(-(d / tam) ** 2)[..., None] * 1.5 + np.exp(-(d / halo) ** 2)[..., None] * 0.35)
    return img

def guardar(img, nombre):
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(f'cielo/{nombre}.jpg', quality=88)

c = lambda h: np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
# 0 día
img = degradado(c('#2f6fd0'), c('#bcd8f2'), c('#6a7a68'))
img = sol(img, 4.2, 0.9, c('#fff4d8'), 0.03, 0.25)
n = nubes(0.42, 10)[..., None]; img = img * (1 - n) + c('#ffffff') * n * (0.85 + 0.15 * ruido(4, 3)[..., None])
guardar(img, 'cielo0')
# 1 atardecer
img = degradado(c('#3a3a78'), c('#ff9a50'), c('#4a3a38'))
img = sol(img, 4.2, 0.08, c('#ffd090'), 0.04, 0.45)
n = nubes(0.35, 20)[..., None] * 0.9; img = img * (1 - n) + (c('#ff8a60') * 0.9) * n
guardar(img, 'cielo1')
# 2 noche
img = degradado(c('#060a1c'), c('#1c2848'), c('#10141a'))
est = (rng.random((H, W)) > 0.9975) * (LAT > 0.05) * rng.uniform(0.5, 1, (H, W))
est = nd.gaussian_filter(est.astype(float), 0.6) * 4
img += est[..., None]
img = sol(img, 1.2, 0.7, c('#e8eeff'), 0.02, 0.12)                 # luna
guardar(img, 'cielo2')
# 3 nublado
img = degradado(c('#8a96a4'), c('#c8ced6'), c('#5c6460'))
n = nubes(0.85, 30)[..., None]; img = img * (1 - n) + (c('#d8dce2') * (0.8 + 0.2 * ruido(6, 31)[..., None])) * n
guardar(img, 'cielo3')
print('listo')
