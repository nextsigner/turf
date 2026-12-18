# Sonido de lluvia en bucle (síntesis propia): sonidos/lluvia.wav
# Uso (desde la raíz del repo): python3 herramientas/lluvia.py
import numpy as np, wave
SR = 22050; n = SR * 5; r = np.random.default_rng(4); f = np.fft.rfftfreq(n, 1 / SR)
def banda(a, b): return np.fft.irfft(np.fft.rfft(r.standard_normal(n)) * np.exp(-(a / np.maximum(f, 1)) ** 2) * np.exp(-(f / b) ** 2), n)
x = banda(500, 7000) + 0.8 * banda(90, 420) * 3; g = np.zeros(n)                # (por FFT: empalma justo al repetir)
for k in r.integers(0, n, 900): t = np.arange(220); g[(k + t) % n] += np.sin(t / SR * 2 * np.pi * r.uniform(1800, 5200)) * np.exp(-t / 40) * r.uniform(0.4, 2.6)
x = x / x.std() + g * 0.9; x = np.tanh(x / 4.5) * 0.8
with wave.open('sonidos/lluvia.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
