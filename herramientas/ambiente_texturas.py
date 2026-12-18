# Texturas del ambiente de la carrera de autos: asfalto (seco y mojado), pasto, grava, pianos, hojas
# de los árboles, el atlas de carteles y boxes, el brillo de las torres y los cielos anchos.
# Uso (desde la raíz del repo): python3 herramientas/ambiente_texturas.py
import numpy as np, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy import ndimage as nd
NEGRITA = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
rng = np.random.default_rng(12)


def ruido(n, sig, m=None):
    a = nd.gaussian_filter(rng.standard_normal((n, m or n)).astype(np.float32), sig, mode='wrap')
    return (a - a.mean()) / a.std()


def jpg(a, ruta, q=88): Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(ruta, quality=q)


def normales(alto, fuerza):
    """mapa de normales (verde hacia arriba, como en glTF) de un mapa de alturas que se repite"""
    dx = (np.roll(alto, -1, 1) - np.roll(alto, 1, 1)) * fuerza; dy = (np.roll(alto, 1, 0) - np.roll(alto, -1, 0)) * fuerza
    n = np.dstack([-dx, -dy, np.ones_like(dx)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def asfalto(n=1024):
    grano = ruido(n, 0.8); medio = ruido(n, 2.2); manchas = ruido(n, 60); g = 0.375 + 0.035 * grano + 0.02 * medio + 0.010 * manchas
    piedras = np.clip(ruido(n, 1.1) - 1.7, 0, 1); g = g + 0.13 * piedras                     # piedritas claras
    alto = 0.5 * grano + 0.4 * medio + 0.8 * piedras
    # rajaduras selladas con brea: caminos al azar
    im = Image.new('L', (n, n), 0); d = ImageDraw.Draw(im)
    for _ in range(3):
        x, y = rng.uniform(0, n, 2); a = rng.uniform(0, 6.28); pts = []
        for _ in range(int(rng.integers(18, 42))):
            pts.append((x, y)); a += rng.normal(0, 0.13); x += np.cos(a) * 11; y += np.sin(a) * 11
        for ox in (-n, 0, n):
            for oy in (-n, 0, n): d.line([(px + ox, py + oy) for px, py in pts], fill=255, width=4, joint='curve')
    br = np.asarray(im.filter(ImageFilter.GaussianBlur(1.0))) / 255.0
    g = g * (1 - 0.26 * br); alto = alto * (1 - br)
    jpg(np.dstack([g, g * 0.995, g * 1.015]), 'pista/asfalto.jpg'); jpg(normales(alto, 0.16), 'pista/asfalto_n.jpg', 86)
    # mojado: rugosidad (verde). Charcos casi espejo y el resto húmedo
    m = 512; ch = ruido(m, 34) + 0.35 * ruido(m, 10); ch = np.clip((ch - 0.35) / 0.5, 0, 1)
    ru = 0.34 + 0.05 * ruido(m, 1.5); ru = ru * (1 - ch) + 0.05 * ch
    jpg(np.dstack([ru * 0 + 1, ru, ru * 0]), 'pista/asfalto_mojado.jpg', 90)


def pasto():
    a = np.asarray(Image.open('suelo/pasto.jpg').convert('RGB')) / 255.0
    l = a @ np.array([0.3, 0.59, 0.11]); baja = nd.gaussian_filter(l, 40, mode='wrap'); l = l / baja * 0.60
    # casi gris (el color lo pone la malla, vértice por vértice), con un poco del verde de cada hoja
    c = nd.gaussian_filter(a, (40, 40, 0), mode='wrap'); cr = np.clip(a / np.maximum(c, 1e-3), 0.3, 2)
    b = 0.9 * l[..., None] + 0.1 * cr * 0.60
    # que se repita sin costura: mezcla con la misma imagen corrida media baldosa
    n = b.shape[0]; t = np.abs((np.arange(n) + 0.5) / n - 0.5) * 2; t = np.maximum(*np.meshgrid(t, t)); k = np.clip((t - 0.55) / 0.4, 0, 1)[..., None]
    b = b * (1 - k) + np.roll(b, (n // 2, n // 2), (0, 1)) * k
    jpg(b, 'suelo/cesped.jpg', 90); jpg(normales(b.mean(2), 2.6), 'suelo/cesped_n.jpg', 86)


def grava(n=512):
    pts = rng.uniform(0, n, (5200, 2)); r = rng.uniform(2.2, 5.5, len(pts)); to = rng.uniform(0.42, 0.95, len(pts))
    img = np.full((n, n), 0.30); yy, xx = np.mgrid[-7:8, -7:8]
    for (x, y), ra, t in zip(pts, r, to):
        d = np.hypot(xx, yy) / ra; m = d < 1; h = t * (0.75 + 0.35 * np.clip(-(xx + yy) / ra, -1, 1)) ; iy = (int(y) + yy) % n; ix = (int(x) + xx) % n
        img[iy[m], ix[m]] = h[m]
    img = nd.gaussian_filter(img, 0.6, mode='wrap')
    jpg(img[..., None] * np.array([0.98, 0.90, 0.76]), 'suelo/grava.jpg', 88)


def piano():
    """u: de adentro (pista) hacia afuera: 72 % pintado y 28 % hormigón. v: 8 pares rojo y blanco."""
    W, H = 128, 1024; v = (np.arange(H) + 0.5) / H * 16; u = (np.arange(W) + 0.5) / W
    U, V = np.meshgrid(u, v); rojo = (np.floor(V) % 2 == 0)
    a = np.where(rojo[..., None], [0.80, 0.10, 0.09], [0.90, 0.89, 0.86]).astype(float)
    gasto = nd.gaussian_filter(rng.standard_normal((H, W)), (6, 3), mode='wrap'); gasto = gasto / gasto.std() + 0.6 * nd.gaussian_filter(rng.standard_normal((H, W)), 1) / 0.28
    k = np.clip((gasto - 1.5) * 0.9, 0, 0.75)[..., None]; hormigon = 0.56 + 0.05 * rng.standard_normal((H, W, 1)); a = a * (1 - k) + hormigon * [1, 0.98, 0.94] * k
    # dientes: cada bloque sube y cae (sombreado pintado, así no pesa)
    f = V * 2 % 1; a *= (0.80 + 0.30 * np.clip(f * 1.15, 0, 1) - 0.42 * (f > 0.90))[..., None]
    # goma que dejan los autos, sobre todo del lado de la pista
    g = nd.gaussian_filter(rng.standard_normal((H, W)), (70, 3), mode='wrap'); g = np.clip(g / g.std() * 0.5 + 0.55 - 1.0 * U, 0, 0.62)[..., None]; a = a * (1 - g) + 0.10 * g
    borde = (U > 0.72)[..., None]; h = (0.50 + 0.035 * rng.standard_normal((H, W)) - 0.18 * (np.abs(V % 2 - 0.02) < 0.03))[..., None] * [1, 0.98, 0.94]
    a = np.where(borde, h, a); a *= (1 - 0.5 * np.exp(-((U - 0.72) / 0.02) ** 2))[..., None]
    jpg(a, 'pista/piano.jpg', 90)


def hojas(n=512):
    """racimo de hojas con transparencia; el color lo pone cada árbol"""
    for nombre, pino in (('hojas', False), ('agujas', True)):
        S = 2; im = Image.new('RGBA', (n * S, n * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); orden = []
        for _ in range(900 if not pino else 900):
            r = np.sqrt(rng.uniform(0, 1)) * 0.44; a = rng.uniform(0, 6.28); orden.append((r, a))
        orden.sort(key=lambda t: -t[0])
        for r, a in orden:
            x, y = n * S * (0.5 + r * np.cos(a)), n * S * (0.5 + r * np.sin(a)); t = a + rng.normal(0, 0.8); L = n * S * (rng.uniform(0.05, 0.085) if not pino else rng.uniform(0.07, 0.11)); w = L * (0.30 if not pino else 0.07)
            luz = np.clip(0.55 + 0.75 * r + rng.normal(0, 0.11) - 0.18 * np.sin(a), 0.35, 1); c = (int(228 * luz), int(255 * luz), int(170 * luz), 255)
            ux, uy = np.cos(t), np.sin(t); d.polygon([(x, y), (x + ux * L * .5 - uy * w, y + uy * L * .5 + ux * w), (x + ux * L, y + uy * L), (x + ux * L * .5 + uy * w, y + uy * L * .5 - ux * w)], fill=c)
        a = np.asarray(im.resize((n, n), Image.BOX)).astype(float); al = a[..., 3:] / 255; prom = (a[..., :3] * al).sum((0, 1)) / al.sum()
        rgb = np.where(al > 0.02, a[..., :3], prom)
        Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a[..., 3]]).astype(np.uint8)).resize((256, 256), Image.LANCZOS).save(f'fondo/{nombre}.png')


# ---------- atlas de objetos: posiciones en píxeles (x0, y0, x1, y1) de 2048 x 2048 ----------
ATLAS = 2048
REG = {'box': (0, 1024, 512, 1280), 'vidrio': (512, 1024, 1024, 1280), 'techo': (1024, 1024, 2048, 1280), 'chapa': (0, 1280, 512, 1408),
       'goma': (512, 1280, 768, 1408), 'blanco': (800, 1296, 992, 1392), 'arco': (1024, 1280, 2048, 1408), 'tapa': (0, 1408, 128, 1536)}
AVISOS = [('RUNIK', '#0b1d4d', '#ffffff', '#ffd040'), ('MOVETE', '#ffffff', '#d01f2a', '#d01f2a'), ('ZOOL', '#4b1a7a', '#ffffff', '#ffd040'), ('TURF', '#0f6b2f', '#ffffff', '#ffffff'),
          ('ZOOLAR', '#101010', '#ffd040', '#ffffff'), ('HEGEL RADIO', '#b81818', '#ffffff', '#ffffff'), ('LA LECHUZA', '#e9dfc4', '#3a2a14', '#8a5a20'), ('AUDIO MIX', '#0a8aa8', '#ffffff', '#ffffff'),
          ('IM1 FLAUTA', '#f08010', '#101010', '#ffffff'), ('UNIKEY', '#202830', '#60e0a0', '#60e0a0'), ('JUEGOS', '#1d50c8', '#ffffff', '#ffd040'), ('ARISTÓTELES', '#ffffff', '#1a3a7a', '#1a3a7a')]
for i in range(len(AVISOS)): REG[f'aviso{i}'] = (682 * (i % 3), 170 * (i // 3), 682 * (i % 3) + 682, 170 * (i // 3) + 170)


def texto(d, caja, t, color, alto, borde=None):
    x0, y0, x1, y1 = caja; tam = int((y1 - y0) * alto)
    while True:
        f = ImageFont.truetype(NEGRITA, tam); w = d.textlength(t, font=f)
        if w < (x1 - x0) * 0.9: break
        tam -= 2
    d.text(((x0 + x1) / 2, (y0 + y1) / 2), t, font=f, fill=color, anchor='mm', stroke_width=3 if borde else 0, stroke_fill=borde)


def atlas():
    im = Image.new('RGB', (ATLAS, ATLAS), '#b8bcc0'); d = ImageDraw.Draw(im)
    for i, (t, fondo, letra, raya) in enumerate(AVISOS):
        x0, y0, x1, y1 = REG[f'aviso{i}']; d.rectangle((x0, y0, x1, y1), fill=fondo); d.rectangle((x0, y1 - 20, x1, y1), fill=raya); d.rectangle((x0, y0, x1, y0 + 8), fill=raya); texto(d, (x0, y0, x1, y1 - 12), t, letra, 0.72)
    x0, y0, x1, y1 = REG['box']; d.rectangle((x0, y0, x1, y1), fill='#e6e8ea'); d.rectangle((x0 + 36, y0 + 60, x1 - 36, y1), fill='#14171b')
    for k in range(5): d.line((x0 + 36, y0 + 64 + 9 * k, x1 - 36, y0 + 64 + 9 * k), fill='#8a9098', width=5)     # persiana a medio abrir
    d.rectangle((x0 + 60, y1 - 70, x0 + 150, y1), fill='#b02020'); d.rectangle((x0 + 330, y1 - 90, x0 + 450, y1), fill='#505860'); d.rectangle((x0 + 170, y1 - 34, x0 + 300, y1), fill='#303438')
    d.rectangle((x0, y0, x1, y0 + 46), fill='#c01c24'); d.rectangle((x0, y0 + 46, x1, y0 + 52), fill='white'); d.rectangle((x0, y0, x0 + 10, y1), fill='#b0b4b8')
    x0, y0, x1, y1 = REG['vidrio']; d.rectangle((x0, y0, x1, y1), fill='#dfe2e5')
    for k in range(4):
        a = x0 + 12 + k * 126
        for yy in range(170): c = 60 + int(70 * yy / 170); d.line((a, y0 + 44 + yy, a + 110, y0 + 44 + yy), fill=(c // 2, int(c * .75), c + 30))
        d.polygon([(a + 20, y0 + 214), (a + 60, y0 + 44), (a + 80, y0 + 44), (a + 40, y0 + 214)], fill='#8fb0cc')
    x0, y0, x1, y1 = REG['techo']; d.rectangle((x0, y0, x1, y1), fill='#8d949b')
    for k in range(0, 1024, 16): d.line((x0 + k, y0, x0 + k, y1), fill='#7b828a', width=3)
    texto(d, (x0, y0, x1, y1), 'RUNIK', '#ffffff', 0.85)
    x0, y0, x1, y1 = REG['chapa']; H = y1 - y0                                                                # guardarraíl: perfil en W
    for yy in range(H): v = yy / H; c = 0.62 + 0.26 * np.sin(v * 4 * np.pi) - 0.1 * v; d.line((x0, y0 + yy, x1, y0 + yy), fill=tuple(int(255 * c * k) for k in (0.95, 0.98, 1.0)))
    for k in (24, 488): d.ellipse((x0 + k - 6, y0 + 58, x0 + k + 6, y0 + 70), fill='#505558')
    d.line((x1 - 3, y0, x1 - 3, y1), fill='#60666a', width=5)
    x0, y0, x1, y1 = REG['goma']; d.rectangle((x0, y0, x1, y1), fill='#f0f0f0')
    for k in range(4):
        for yy in range(32): c = int(235 - 190 * max(0, (abs(yy - 16) - 9) / 7) ** 1.0); d.line((x0, y0 + 32 * k + yy, x1, y0 + 32 * k + yy), fill=(c, c, c))
    x0, y0, x1, y1 = REG['blanco']; d.rectangle((x0 - 24, y0 - 12, x1 + 24, y1 + 12), fill='white')
    x0, y0, x1, y1 = REG['tapa']; d.rectangle((x0, y0, x1, y1), fill='#404040'); d.ellipse((x0 + 4, y0 + 4, x1 - 4, y1 - 4), fill='#f0f0f0'); d.ellipse((x0 + 38, y0 + 38, x1 - 38, y1 - 38), fill='#202020')
    x0, y0, x1, y1 = REG['arco']; d.rectangle((x0, y0, x1, y1), fill='#c01c24')
    for lado in (x0, x1 - 160):
        for a in range(5):
            for b in range(4): d.rectangle((lado + a * 32, y0 + b * 32, lado + a * 32 + 31, y0 + b * 32 + 31), fill='white' if (a + b) % 2 else 'black')
    texto(d, (x0 + 170, y0, x1 - 170, y1), 'RUNIK · LLEGADA', 'white', 0.75)
    im.crop((0, 0, 2048, 1536)).resize((1024, 768), Image.LANCZOS).save('pista/objetos.jpg', quality=90)
    # cartel del arco aparte (se estira según el ancho de la pista) y bandera
    im.crop(REG['arco']).save('pista/arco.jpg', quality=90)
    b = Image.new('RGB', (192, 128), '#74b8e8'); e = ImageDraw.Draw(b); e.rectangle((0, 43, 192, 85), fill='white'); e.ellipse((84, 52, 108, 76), fill='#f0b020'); b.save('pista/bandera.png')


def halo(n=128):
    y, x = np.mgrid[0:n, 0:n]; r = np.hypot(x - n / 2 + .5, y - n / 2 + .5) / (n / 2); g = np.clip(1 - r, 0, 1); v = 0.9 * g ** 5 + 0.35 * g ** 2
    Image.fromarray((np.clip(v[..., None] * [1, 0.95, 0.82], 0, 1) * 255).astype(np.uint8)).save('pista/halo.png')


# ---------- cielos de la carrera de autos: los de cielo.py más grandes, con nubes más finas y una
# franja de árboles y edificios lejanos en el horizonte, que tapa el corte del pasto ----------
BRUMA = {0: '#b4cbdd', 1: '#d08a5c', 2: '#1c2740', 3: '#b9c0c8', 4: '#79828b'}


def cielos():
    W, H = 2048, 1024; LAT = (0.5 - (np.arange(H) + 0.5) / H) * 180; lat = np.repeat(LAT[:, None], W, 1)
    hx = lambda s: np.array([int(s[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    for n in range(5):
        a = np.asarray(Image.open(f'cielo/cielo{min(n, 3)}.jpg').convert('RGB').resize((W, H), Image.BICUBIC)) / 255.0
        f = nd.gaussian_filter(rng.standard_normal((H, W)), (3, 7), mode='wrap'); f /= f.std(); f2 = nd.gaussian_filter(rng.standard_normal((H, W)), (8, 20), mode='wrap'); f2 /= f2.std()
        if n == 4:                                                              # lluvia: nubes bajas y oscuras
            l = a.mean(2); a = (0.40 + 0.75 * (l - l[: H // 2].mean()) + 0.035 * f2)[..., None] * [0.93, 0.99, 1.06]
        if n != 2: nube = np.clip((a.min(2) - 0.35) * 2, 0, 1); a = a * (1 + (0.035 * f + 0.03 * f2) * nube * (lat > 1))[..., None]
        br = hx(BRUMA[n]); k = np.clip(1 - (lat - 0.5) / 9, 0, 1)[..., None] ** 1.6 * 0.85; a = a * (1 - k) + br * k      # bruma que sube desde el horizonte
        # silueta: árboles y, por partes, edificios
        al = nd.gaussian_filter1d(rng.standard_normal(W), 5, mode='wrap'); al = 0.9 + 0.28 * al / al.std() + 0.3 * np.abs(nd.gaussian_filter1d(rng.standard_normal(W), 1.2, mode='wrap'))
        ciudad = np.zeros(W); x = 0
        while x < W:
            w = int(rng.integers(7, 22)); cerca = np.exp(-((x - 1500) / 260) ** 2) + 0.7 * np.exp(-((x - 500) / 160) ** 2)
            if rng.random() < 0.75 * cerca + 0.02: ciudad[x:x + w] = rng.uniform(1.2, 1.6 + 2.6 * cerca)
            x += w
        ed = (lat < ciudad[None]) & (lat > -6); ar = (lat < al[None]) & (lat > -6)
        a = np.where(ed[..., None], br * 0.86 + 0.0, a)
        if n == 2 or n == 1:                                                    # ventanas prendidas
            v = (rng.random((H // 3 + 1, W // 2)) > 0.72).repeat(3, 0)[:H].repeat(2, 1)[:, :W] & (np.arange(H)[:, None] % 3 == 0); a = np.where((ed & v)[..., None], [0.85, 0.7, 0.4], a)
        a = np.where(ar[..., None], br * 0.62 + np.array([0.02, 0.06, 0.02]) * (0.4 if n == 2 else 1), a)
        p = np.clip((-lat - 0.2) / 2.0, 0, 1)[..., None]; a = np.where((lat < -0.2)[..., None], br * (0.75 + 0.25 * p) , a)
        jpg(a, f'cielo/autos{n}.jpg', 88)


if __name__ == '__main__':
    asfalto(); pasto(); grava(); piano(); hojas(); atlas(); halo(); cielos(); print('listo')
