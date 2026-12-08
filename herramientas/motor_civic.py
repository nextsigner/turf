# Motores de carrera a partir de una grabación real de un Honda Civic (interior, en pista)
# subiendo vueltas en una marcha. Se "aplana" el tono (se sigue la frecuencia del motor y se
# acelera o frena la grabación para que quede pareja), y de ahí salen 5 loops de 2 s, cada uno
# de otro tramo y con otro tono: sonidos/motor1..5.wav. El juego los acelera según las vueltas.
# Uso: python3 herramientas/motor_civic.py video_o_audio.mp4
import numpy as np, wave, sys, subprocess
from scipy.signal import stft, resample_poly
SR0, SR = 44100, 22050


def leer(ruta):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', ruta, '-ac', '1', '-ar', str(SR0), '/tmp/_civic.wav'], check=True)
    w = wave.open('/tmp/_civic.wav'); return np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float) / 32768


def guardar(ruta, x):
    x = x / np.abs(x).max() * 0.95
    with wave.open(ruta, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


def aplanar(x, t0, t1, objetivo):
    seg = x[int(t0 * SR0):int(t1 * SR0)]
    f, t, Z = stft(seg, SR0, nperseg=8192, noverlap=8192 - 1024)
    A = np.abs(Z); banda = (f > 190) & (f < 310)
    pk = f[banda][np.argmax(A[banda], axis=0)]
    # curva suave (cuadrática) ignorando saltos raros
    ok = np.abs(pk - np.median(pk)) < 60
    c = np.polyfit(t[ok], pk[ok], 2)
    frec = lambda tau: np.polyval(c, tau)
    # tiempo de entrada para cada muestra de salida: avanza a objetivo / frecuencia
    taus = [0.0]; dt = 1 / SR0
    while taus[-1] < (len(seg) - 2) / SR0:
        taus.append(taus[-1] + dt * objetivo / frec(taus[-1]))
    taus = np.array(taus)
    y = np.interp(taus * SR0, np.arange(len(seg)), seg)
    print('tono de', round(frec(0)), 'a', round(frec(t[-1])), 'Hz ->', objetivo)
    return y


def loop(y, t0, largo=2.0, fundido=0.06):
    a, b, c = int(t0 * SR0), int((t0 + largo) * SR0), int(fundido * SR0)
    z = y[a:b].copy()
    z[:c] = z[:c] * np.linspace(0, 1, c) + y[b:b + c] * np.linspace(1, 0, c)
    return z


def tono(x, factor):
    """remuestrea a 22050 subiendo el tono por factor"""
    return resample_poly(x, 100, int(round(200 * factor)))


if __name__ == '__main__':
    x = leer(sys.argv[1])
    y = aplanar(x, 9.0, 18.4, 255)
    for i, (t0, f) in enumerate(((1.0, 1.0), (3.0, 0.84), (5.0, 0.93), (2.0, 1.08), (6.0, 0.78)), 1):
        guardar(f'sonidos/motor{i}.wav', tono(loop(y, t0), f)); print('motor', i)
