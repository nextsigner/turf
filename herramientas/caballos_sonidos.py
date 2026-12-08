# Sonidos de la carrera de caballos (síntesis propia):
#   sonidos/galope.wav           galope de un caballo en la pista de tierra, en loop: 8 trancos a
#                                2,08 trancos por segundo (la velocidad de base). El juego lo acelera
#                                o frena (playbackRate) según la velocidad de cada caballo.
#   (los relinchos de sonidos/relincho1..4.wav ya no salen de acá: son grabaciones recortadas de un
#    video; con --relinchos se generan los sintéticos de antes)
# Uso, desde la raíz del repo:  python3 herramientas/caballos_sonidos.py
import numpy as np, wave
from scipy.signal import butter, lfilter, iirpeak
SR = 22050
rng = np.random.default_rng(21)


def guardar(ruta, x):
    x = x / (np.abs(x).max() * 1.05)
    with wave.open(ruta, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


def filtro(x, fc, tipo, orden=2):
    b, a = butter(orden, np.array(fc) / (SR / 2), tipo); return lfilter(b, a, x)


def resonar(x, f, q, g=1.0):
    b, a = iirpeak(f / (SR / 2), q); return lfilter(b, a, x) * g


def casco(fuerza):
    """Un casco contra la tierra: golpe sordo grave + tierra que salta (ruido corto)."""
    L = int(0.12 * SR); t = np.arange(L) / SR
    golpe = np.sin(2 * np.pi * rng.uniform(70, 95) * t) * np.exp(-t / 0.025) * 1.4
    golpe += np.sin(2 * np.pi * rng.uniform(160, 220) * t) * np.exp(-t / 0.012) * 0.6
    tierra = filtro(rng.standard_normal(L), [300, 3500], 'band') * np.exp(-t / rng.uniform(0.02, 0.04)) * 0.7
    return fuerza * (golpe + tierra)


def galope(trancos=8, hz=2.08):
    T = 1 / hz; n = int(trancos * T * SR); y = np.zeros(n + SR)
    # 4 tiempos del galope (como Caballo.qml): TI 0, TD 0,10, DI 0,22, DD 0,32 del ciclo
    for k in range(trancos):
        for off, f in ((0.0, 0.9), (0.10, 1.0), (0.22, 0.85), (0.32, 1.0)):
            t0 = (k + off + rng.normal(0, 0.006)) * T
            i = int(t0 * SR); c = casco(f * rng.uniform(0.8, 1.1))
            y[i:i + len(c)] += c
        # respiración: un resoplido en cada tranco (en el momento en el aire)
        i = int((k + 0.62) * T * SR); L = int(0.16 * SR); t = np.arange(L) / SR
        y[i:i + L] += filtro(rng.standard_normal(L), [400, 2200], 'band') * np.sin(np.pi * t / t[-1]) * 0.18
    # lo que se pasa del final vuelve al principio (loop exacto)
    y[:SR] += y[n:n + SR]; y = y[:n]
    return np.tanh(y * 1.2)


def relincho(semilla, largo=1.5):
    """Relincho: un tono agudo con mucho vibrato que sube y baja (con armónicos y formantes
    nasales), y al final unos resoplidos graves."""
    r = np.random.default_rng(semilla)
    n = int(largo * SR); t = np.arange(n) / SR; u = t / largo
    f0 = r.uniform(520, 680)
    # contorno: sube rápido, se mantiene relinchando y cae
    cont = np.interp(u, [0, 0.08, 0.35, 0.7, 1.0], [0.55, 1.35, 1.25, 0.8, 0.45]) * f0
    vib = 1 + np.interp(u, [0, 0.1, 0.7, 1], [0.0, 0.07, 0.11, 0.05]) * np.sin(2 * np.pi * r.uniform(10, 14) * t)
    fase = 2 * np.pi * np.cumsum(cont * vib) / SR
    voz = sum(np.sin(k * fase) / k ** 1.2 for k in range(1, 9))
    voz = sum(resonar(voz, f, q, g) for f, q, g in ((1100, 4, 1.0), (2400, 6, 0.6), (3600, 8, 0.3))) + voz * 0.2
    env = np.interp(u, [0, 0.04, 0.6, 0.85, 1], [0, 1, 0.9, 0.4, 0])
    aire = filtro(r.standard_normal(n), [1500, 6000], 'band') * 0.12
    y = (voz / np.abs(voz).max() + aire) * env
    # resoplidos al final
    for k in range(r.integers(2, 4)):
        L = int(0.12 * SR); tt = np.arange(L) / SR
        s = filtro(r.standard_normal(L), [150, 900], 'band') * np.sin(np.pi * tt / tt[-1]) * 0.6
        y = np.concatenate([y, np.zeros(int(0.05 * SR)), s])
    return np.tanh(y * 1.5)


if __name__ == '__main__':
    import sys
    guardar('sonidos/galope.wav', galope()); print('galope')
    for i, sem in enumerate((3, 8, 15) if '--relinchos' in sys.argv else (), 1):
        guardar(f'sonidos/relincho{i}.wav', relincho(sem, largo=1.3 + 0.2 * i)); print('relincho', i)
