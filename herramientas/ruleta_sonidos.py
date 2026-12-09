# Sonidos de la ruleta de Preguntas (sintetizados, sin derechos de terceros).
# La ruleta gira siempre exactamente 5 vueltas en 4,5 s (frenando como Easing.OutCubic) y para
# justo entre dos clavijas, así que los "tac" del palito caen siempre en los mismos momentos:
# van ya mezclados dentro del sonido de giro (un solo archivo por girada, sin efectos sueltos,
# que en Android cerraban la app después de muchas giradas).
#   sonidos/ruleta_giro12.wav   ruleta con 12 clavijas (1 a 4 temas, o 6)
#   sonidos/ruleta_giro15.wav   ruleta con 15 clavijas (5 temas)
#   sonidos/ruleta_click.wav    el "tac" solo (de referencia)
# Uso, desde la carpeta del repo: python3 herramientas/ruleta_sonidos.py
import numpy as np, wave
from scipy.signal import butter, lfilter
SR = 44100
rng = np.random.default_rng(7)
def filtro(x, fc, tipo): b, a = butter(2, np.array(fc) / (SR / 2), tipo); return lfilter(b, a, x)
def guardar(nombre, x, pico=0.9):
    x = x / np.abs(x).max() * pico
    with wave.open(nombre, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())

# click: golpe corto de plástico (ruido agudo + resonancia de la lengüeta)
nc = int(0.05 * SR); tc = np.arange(nc) / SR
golpe = filtro(rng.standard_normal(nc), 2000, 'high') * np.exp(-tc / 0.0025)
lengueta = np.sin(2 * np.pi * 2600 * tc) * np.exp(-tc / 0.006) * 0.7 + np.sin(2 * np.pi * 1150 * tc) * np.exp(-tc / 0.01) * 0.35
click = golpe + lengueta
click[:20] *= np.linspace(0, 1, 20)
click /= np.abs(click).max()
guardar('sonidos/ruleta_click.wav', click, 0.95)

T = 4.5; D = 360 * 5
n = int((T + 0.4) * SR); t = np.arange(n) / SR
u = np.clip(t / T, 0, 1)
vel = (1 - u) ** 2
vueltas = 5 * (1 - (1 - u) ** 3)
ruido = filtro(rng.standard_normal(n), [180, 1400], 'band')
silbido = filtro(rng.standard_normal(n), [1500, 4000], 'band') * 0.25
zumbido = (ruido + silbido * vel) * (0.65 + 0.35 * np.sin(2 * np.pi * vueltas * 2)) * (vel ** 0.6)
zumbido /= np.abs(zumbido).max()

for clavijas in (12, 15):
    paso = 360 / clavijas
    x = zumbido * 0.35
    i = 0
    while (i + 0.5) * paso < D:
        f = (i + 0.5) * paso / D                         # parte de las 5 vueltas
        ti = T * (1 - (1 - f) ** (1 / 3))                # inversa de OutCubic: 1 - (1 - t)^3
        k = int(ti * SR)
        m = min(nc, n - k)
        x[k:k + m] += click[:m] * 0.8
        i += 1
    x[:int(0.03 * SR)] *= np.linspace(0, 1, int(0.03 * SR))
    guardar('sonidos/ruleta_giro%d.wav' % clavijas, x, 0.9)
