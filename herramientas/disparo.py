# Disparo de largada sintetizado (sin derechos de terceros): chasquido + golpe grave + eco.
import numpy as np, wave, sys
from scipy.signal import butter, lfilter
SR = 44100; n = int(1.2 * SR); t = np.arange(n) / SR
rng = np.random.default_rng(3)
def filtro(x, fc, tipo): b, a = butter(2, fc / (SR / 2), tipo); return lfilter(b, a, x)
chasquido = filtro(rng.standard_normal(n), 1500, 'high') * np.exp(-t / 0.012)
golpe = filtro(rng.standard_normal(n), 500, 'low') * np.exp(-t / 0.09) * 4.0
grave = np.sin(2 * np.pi * (60 + 80 * np.exp(-t / 0.02)) * t) * np.exp(-t / 0.1) * 0.6
eco = filtro(rng.standard_normal(n), 900, 'low') * np.exp(-t / 0.45) * 0.25
for retardo, g in ((0.09, 0.35), (0.21, 0.2), (0.37, 0.1)):       # rebotes
    k = int(retardo * SR); e = np.zeros(n); e[k:] = (chasquido + golpe)[:n - k] * g; eco += filtro(e, 2500, 'low')
x = chasquido + golpe + grave + eco
x[:int(0.0005 * SR)] *= np.linspace(0, 1, int(0.0005 * SR))
x = np.tanh(x / np.abs(x).max() * 6.0)   # bien saturado: suena fuerte; x /= np.abs(x).max() * 1.02
with wave.open(sys.argv[1], 'wb') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
