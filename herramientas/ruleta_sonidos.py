# Sonidos de la ruleta de Preguntas (sintetizados, sin derechos de terceros):
#   sonidos/ruleta_click.wav  "tac" del palito señalero al pasar por cada clavija
#   sonidos/ruleta_giro.wav   zumbido de la rueda girando y frenando (4,5 s, como la animación)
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
n = int(0.05 * SR); t = np.arange(n) / SR
golpe = filtro(rng.standard_normal(n), 2000, 'high') * np.exp(-t / 0.0025)
lengueta = np.sin(2 * np.pi * 2600 * t) * np.exp(-t / 0.006) * 0.7 + np.sin(2 * np.pi * 1150 * t) * np.exp(-t / 0.01) * 0.35
x = golpe + lengueta
x[:20] *= np.linspace(0, 1, 20)
guardar('sonidos/ruleta_click.wav', x, 0.95)

# giro: la rueda frena como la animación (OutCubic): velocidad ~ (1 - t/T)^2
T = 4.5; n = int((T + 0.3) * SR); t = np.arange(n) / SR
u = np.clip(t / T, 0, 1)
vel = (1 - u) ** 2
vueltas = 5.3 * (1 - (1 - u) ** 3)                   # vueltas dadas (para el "uuu-uuu" de cada vuelta)
ruido = filtro(rng.standard_normal(n), [180, 1400], 'band')
silbido = filtro(rng.standard_normal(n), [1500, 4000], 'band') * 0.25
modula = 0.65 + 0.35 * np.sin(2 * np.pi * vueltas * 2)
x = (ruido + silbido * vel) * modula * (vel ** 0.6)
x[:int(0.08 * SR)] *= np.linspace(0, 1, int(0.08 * SR))
guardar('sonidos/ruleta_giro.wav', x, 0.6)
