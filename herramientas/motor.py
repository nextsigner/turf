# Ruido de motores para la carrera (síntesis propia): varios motores a fondo, en un loop de 3 s.
# (ya no se usa: ver herramientas/motores.py)
# Uso: python3 herramientas/motor.py sonidos/motor.wav
import numpy as np, wave, sys
from scipy.signal import butter, lfilter
SR = 22050; D = 3.0; n = int(D * SR); t = np.arange(n) / SR
rng = np.random.default_rng(5)
def filtro(x, fc, tipo): b, a = butter(2, np.array(fc) / (SR / 2), tipo); return lfilter(b, a, x)
x = np.zeros(n)
# 5 motores con frecuencias que entran justo en el loop (número entero de ciclos en 3 s)
for f0, vib, fase in ((92, 0.9, 0.0), (101, 1.3, 1.1), (110, 0.7, 2.0), (118, 1.1, 0.4), (127, 1.7, 2.8)):
    fv = 1 / D * round(vib * D)
    fi = f0 * t + 1.5 / (2 * np.pi * fv) * np.sin(2 * np.pi * fv * t + fase)
    ph = 2 * np.pi * fi
    s = sum(np.sin(k * ph) / k ** 0.8 for k in range(1, 14))       # diente de sierra suave
    s *= 0.75 + 0.25 * np.sin(ph / 2)                                 # explosiones de los cilindros
    x += s
x = filtro(x, 1800, 'low')
ruido = filtro(rng.standard_normal(n), [300, 3000], 'band') * 0.6
x = x / np.abs(x).max() + ruido / np.abs(ruido).max() * 0.25
k = int(0.05 * SR); x[:k] = x[:k] * np.linspace(0, 1, k) + x[-k:] * np.linspace(1, 0, k)   # unión del loop
x = np.tanh(x * 1.4); x /= np.abs(x).max() * 1.05
with wave.open(sys.argv[1], 'wb') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
