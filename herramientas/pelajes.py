# Genera caballo/textura1..10.jpg: 10 pelajes a partir de la textura base (foto de costado),
# con el número de cada caballo pintado en el paño.
import numpy as np, sys
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
base, salida = sys.argv[1], sys.argv[2]
img = Image.open(base).convert('RGB'); a = np.asarray(img).astype(float) / 255; H, W = a.shape[:2]
hsv = np.asarray(img.convert('HSV')).astype(float) / 255; h, s = hsv[..., 0] * 360, hsv[..., 1]
coat = nd.gaussian_filter((((h < 50) | (h > 340)) & (s > 0.25)).astype(float), 1.5)[..., None]
lum = (0.3 * a[..., 0] + 0.59 * a[..., 1] + 0.11 * a[..., 2])[..., None]
def mix(x, m=coat): return a * (1 - m) + np.clip(x, 0, 1) * m
def manchas(semilla, umbral):
    # manchas blancas grandes y suaves (para tobiano / overo), solo sobre el pelaje
    rng = np.random.default_rng(semilla)
    n = nd.gaussian_filter(rng.standard_normal((H // 8, W // 8)), 6)
    n = np.asarray(Image.fromarray(((n - n.min()) / (n.max() - n.min()) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)) / 255
    m = nd.gaussian_filter((n > umbral).astype(float), 2)[..., None]
    return m * coat
blanco = np.clip(lum * 1.4 + 0.45, 0, 1) * np.array([1, 1, 0.98])
pel = {
    1: a,
    2: mix(a * np.array([0.40, 0.27, 0.21])),
    3: mix(lum * 1.9 * np.array([1, 1, 1.03]) + 0.08),
    4: mix(lum * 0.75 * np.array([0.85, 0.9, 1.0])),
    5: mix(lum * np.array([2.2, 1.75, 1.05]) + 0.05),
}
m6 = manchas(6, 0.55); pel[6] = pel[2] * (1 - m6) + blanco * m6                         # Tobiano: zaino con manchas blancas
rng = np.random.default_rng(7); salp = (rng.random((H, W)) > 0.82).astype(float)
salp = nd.gaussian_filter(salp, 0.6)[..., None]
pel[7] = mix(lum * np.array([1.45, 0.95, 0.85]) + 0.45 * salp + 0.05)                     # Rosillo: rojizo con pelos blancos
pel[8] = mix(lum * np.array([2.5, 1.95, 1.1]) + 0.12)                                      # Palomino: dorado claro
pel[9] = mix(lum * np.array([1.35, 1.2, 1.0]) * 0.9 + 0.06)                                # Lobuno: gris pardo
m10 = manchas(10, 0.6); pel[10] = pel[4] * (1 - m10) + blanco * m10                       # Overo: moro con manchas blancas
fuente = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
for n, arr in pel.items():
    im = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8)); d = ImageDraw.Draw(im)
    d.rectangle((376, 252, 464, 382), fill=(224, 224, 222))          # borrar el 7 de la foto
    tam = 130 if n < 10 else 92
    d.text((420, 317), str(n), font=ImageFont.truetype(fuente, tam), fill=(20, 20, 20), anchor='mm')
    im.save(f'{salida}/textura{n}.jpg', quality=88)
