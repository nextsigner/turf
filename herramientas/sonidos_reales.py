# Motores y cortes a partir de grabaciones reales (Freesound), en lugar de los sintéticos:
#   fuentes: 146188__sndadv__delorean-dmc-12-rev-and-climb.wav (motor andando, subiendo vueltas)
#            369797__t33kno__subaru-impreza-start-up-idle-launch-limiter.wav (ralentí y limitador)
#   sonidos/motor1..5.wav   tramos parejos del DeLorean, en loop, subidos de tono (cada uno distinto);
#                           el juego los acelera según las vueltas (playbackRate, como antes)
#   sonidos/corte1..5.wav   el limitador del Subaru, en loop, a 5 velocidades distintas
#   sonidos/ralenti.wav     el ralentí del Subaru (los autos quietos en la vista libre)
#   cortes.js               en qué segundos de cada corte suena cada petardo (para las llamaradas)
# Uso: python3 herramientas/sonidos_reales.py carpeta_con_las_grabaciones
import numpy as np, wave, sys, os, json, subprocess
from scipy.signal import resample_poly, butter, lfilter
SR = 22050


def leer(ruta):
    tmp = '/tmp/_snd.wav'
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', ruta, '-ac', '1', '-ar', str(SR), tmp], check=True)
    w = wave.open(tmp); return np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float) / 32768


def guardar(ruta, x, pico=0.95):
    x = x / np.abs(x).max() * pico
    with wave.open(ruta, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


def loop(x, t0, t1, fundido=0.05):
    """tramo [t0, t1) en loop: lo que sigue al final se funde sobre el principio"""
    a, b, c = int(t0 * SR), int(t1 * SR), int(fundido * SR)
    y = x[a:b].copy()
    y[:c] = y[:c] * np.linspace(0, 1, c) + x[b:b + c] * np.linspace(1, 0, c)
    return y


def tono(x, factor):
    """sube el tono (y acorta) por factor, remuestreando (como acelerar la cinta)"""
    num = 100; den = int(round(num * factor))
    return resample_poly(x, num, den)


def picos(x, minimo=0.025):
    """segundos de los golpes del limitador (máximos fuertes de la envolvente cada 5 ms)"""
    h = int(0.005 * SR)
    env = np.array([np.sqrt((x[i:i + h] ** 2).mean()) for i in range(0, len(x) - h, h)])
    umbral = env.mean() + 0.6 * env.std(); res = []
    for i in range(1, len(env) - 1):
        if env[i] > umbral and env[i] >= env[i - 1] and env[i] >= env[i + 1]:
            t = i * 0.005
            if not res or t - res[-1] >= minimo: res.append(round(t, 3))
    return res


if __name__ == '__main__':
    carpeta = sys.argv[1]
    dl = leer(os.path.join(carpeta, '146188__sndadv__delorean-dmc-12-rev-and-climb.wav'))
    sb = leer(os.path.join(carpeta, '369797__t33kno__subaru-impreza-start-up-idle-launch-limiter.wav'))
    b, a = butter(2, 40 / (SR / 2), 'high')
    dl = lfilter(b, a, dl); sb = lfilter(b, a, sb)
    # motores: dos tramos parejos del DeLorean (subiendo despacio), a distintos tonos
    A = loop(dl, 25.6, 27.6); B = loop(dl, 31.3, 32.9)
    # (los motores ahora salen de herramientas/motor_civic.py; con --delorean, los de antes)
    for i, (src, f) in enumerate(((A, 2.0), (B, 1.45), (A, 1.7), (B, 1.75), (A, 2.3)) if '--delorean' in sys.argv else (), 1):
        guardar(f'sonidos/motor{i}.wav', tono(src, f)); print('motor', i)
    # ralentí del Subaru
    guardar('sonidos/ralenti.wav', loop(sb, 2.5, 6.5, 0.1)); print('ralenti')
    # cortes: el limitador del Subaru a 5 velocidades (solo con --subaru: se volvió a los sintéticos)
    if '--subaru' not in sys.argv: sys.exit()
    L = loop(sb, 21.0, 23.0, 0.04)
    tiempos = []
    for i, f in enumerate((1.0, 0.82, 0.92, 1.1, 0.87), 1):
        y = tono(L, f); guardar(f'sonidos/corte{i}.wav', y)
        tiempos.append(picos(y)); print('corte', i, len(tiempos[-1]), 'petardos')
    open('cortes.js', 'w').write('// Generado por herramientas/sonidos_reales.py: segundos de cada petardo en sonidos/corte1..5.wav\n'
                                 '.pragma library\nvar tiempos = ' + json.dumps(tiempos) + '\n')
