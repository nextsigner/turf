# Textura del haz de un faro en el piso (pista/luzfaro.png): un abanico que sale angosto del
# faro (arriba de la imagen) y se abre hasta ocupar todo el ancho al final (abajo), más fuerte
# cerca del faro y apagándose de a poco. Dos haces (uno por faro) se juntan adelante del auto.
# Uso, desde la raíz del repo: python3 herramientas/luzfaro.py
import numpy as np
from PIL import Image
W, H = 256, 512
y, x = np.mgrid[0:H, 0:W].astype(float)
t = y / (H - 1)                         # 0 en el faro, 1 al final
u = (x - (W - 1) / 2) / ((W - 1) / 2)   # -1 .. 1 a lo ancho
media = 0.05 + 0.95 * t ** 0.85         # medio ancho del abanico (relativo) a esa distancia
borde = np.clip(1 - np.abs(u) / media, 0, 1)
lateral = borde ** 0.9 * (0.55 + 0.45 * borde)             # bordes suaves
largo = np.clip(t / 0.05, 0, 1) * (1 - t) ** 0.75 * (1 - 0.35 * t)   # sube enseguida y se apaga al final
v = np.clip(lateral * largo * 1.3, 0, 1)
Image.fromarray((np.stack([v, v, v * 0.97], 2) * 255).astype(np.uint8)).save('pista/luzfaro.png')
