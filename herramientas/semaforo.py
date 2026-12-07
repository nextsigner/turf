# Sonidos del semáforo de largada (síntesis propia): un pitido para cada luz roja (3, 2, 1)
# y uno más agudo y largo para la verde.
# Uso (desde la raíz del repo): python3 herramientas/semaforo.py
import numpy as np, wave
SR = 44100
def tono(f, dur, archivo, vol=0.9):
    t = np.arange(int(dur * SR)) / SR
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * 2 * f * t) + 0.15 * np.sin(2 * np.pi * 3 * f * t)
    env = np.minimum(1, t / 0.005) * np.minimum(1, (dur - t) / 0.04)
    x = np.tanh(x * env * 1.6); x = x / np.abs(x).max() * vol
    with wave.open(archivo, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
tono(660, 0.28, 'sonidos/rojo.wav')
tono(1320, 0.9, 'sonidos/verde.wav')
