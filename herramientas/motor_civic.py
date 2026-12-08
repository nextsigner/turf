# Motores de carrera a partir de una grabación real de un Honda Civic (interior, en pista)
# subiendo vueltas en una marcha. Se "aplana" el tono (se sigue la frecuencia del motor y se
# acelera o frena la grabación para que quede pareja), y de ahí salen 5 loops de 2 s, cada uno
# de otro tramo y con otro tono: sonidos/motor1..5.wav. El juego los acelera según las vueltas.
# Con un segundo archivo (el Civic Si acelerando en el garaje, grabado desde el escape): los
# motores 1, 3 y 5 salen del tramo parejo a 6000 rpm (sonido de afuera, del escape), y los
# petardos (sonidos/petardo1..3.wav) de los petardeos al soltar el acelerador.
# Uso: python3 herramientas/motor_civic.py video_en_pista.mp4 [video_escape.mp4]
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


def granular(x, t0, t1, largo=6.0, grano=0.11, semilla=1):
    """Textura larga sin repetición a partir de un tramo corto y parejo: granos de ~0,1 s
    tomados al azar del tramo, con ventana suave y superpuestos a la mitad (así no se nota un
    loop que se repite). El final se funde con el principio."""
    r = np.random.default_rng(semilla)
    a, b = int(t0 * SR0), int(t1 * SR0)
    n = int(largo * SR0); g = int(grano * SR0); paso = g // 2
    win = np.hanning(g); y = np.zeros(n + g)
    for i in range(0, n, paso):
        j = r.integers(a, b - g)
        y[i:i + g] += x[j:j + g] * win
    c = int(0.08 * SR0)
    y[:c] = y[:c] * np.linspace(0, 1, c) + y[n:n + c] * np.linspace(1, 0, c)
    return y[:n]


def tono(x, factor):
    """remuestrea a 22050 subiendo el tono por factor"""
    return resample_poly(x, 100, int(round(200 * factor)))


if __name__ == '__main__':
    x = leer(sys.argv[1])
    y = aplanar(x, 9.0, 18.4, 255)
    # loops largos (5 s): con loops cortos se nota la repetición y suena a máquina
    # (entre los segundos 11 y 13 del video hay otra cosa encima del motor: se usa lo de después)
    fin = len(y) / SR0 - 5.2
    adentro = {1: (fin, 1.0), 2: (fin, 0.84), 3: (fin - 0.1, 0.93), 4: (fin - 0.1, 1.08), 5: (fin, 0.78)}
    print('loops de adentro desde el segundo', round(9.0 + fin, 1), 'del video')
    for i, (t0, f) in adentro.items():
        guardar(f'sonidos/motor{i}.wav', tono(loop(y, t0, 5.0, 0.12), f)); print('motor', i, '(adentro)')
    if len(sys.argv) > 2:
        e = leer(sys.argv[2])
        # el tramo parejo a ~6000 rpm dura ~1 s: se arma una textura de 6 s con granos al azar
        for i, f, sem in ((1, 1.2, 1), (3, 1.05, 2), (5, 1.32, 3)):
            guardar(f'sonidos/motor{i}.wav', tono(granular(e, 6.45, 7.35, semilla=sem), f)); print('motor', i, '(escape)')
        for i, (t0, t1) in enumerate(((2.04, 2.35), (3.25, 3.85), (4.49, 4.95)), 1):
            p = e[int(t0 * SR0):int(t1 * SR0)].copy(); c = int(0.01 * SR0)
            p[:c] *= np.linspace(0, 1, c); p[-int(0.05 * SR0):] *= np.linspace(1, 0, int(0.05 * SR0))
            guardar(f'sonidos/petardo{i}.wav', resample_poly(p, 1, 2)); print('petardo', i)
