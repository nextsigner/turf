# Sonidos de la carrera de autos (síntesis propia, sin grabaciones):
#   sonidos/motor1.wav .. motor5.wav   un motor distinto por carril, a vueltas fijas, en loop de 2 s.
#                                      El juego lo acelera/frena (playbackRate, sin compensar el tono)
#                                      según las vueltas de la marcha en que va cada auto.
#   sonidos/corte1.wav .. corte5.wav   el mismo motor "al corte" (wantatatata) para el semáforo:
#                                      cada uno rebota contra el limitador a otro ritmo, con un
#                                      petardo en cada corte (el juego tira la llamarada a la par)
#   sonidos/gomas.wav                  chirrido de neumáticos patinando, en loop
#   sonidos/petardo1..3.wav            petardeos del escape (al rebajar)
#   sonidos/choque.wav                 vuelco: golpes contra el piso y chapa que se arruga
#   sonidos/fuego.wav                  fuego crepitando, en loop
#   sonidos/rodadura.wav               rodadura de las gomas, viento y silbido de la caja, en loop
#                                      (el juego lo acelera según la velocidad del auto más cercano)
# Uso, desde la raíz del repo:  python3 herramientas/motores.py
#
# Cada motor: explosiones de los cilindros (un pulso por explosión, con frecuencia según las
# vueltas) que pasan por las resonancias del escape, más ruido de admisión. Las vueltas suben
# en cada marcha y caen al cambiar. Cada uno tiene otra cantidad de cilindros, otro escape y
# otro largo de loop, así nunca suenan todos iguales ni a la vez.
import numpy as np, wave
from scipy.signal import butter, lfilter, iirpeak
SR = 22050
rng = np.random.default_rng(11)


def guardar(ruta, x):
    x = x / (np.abs(x).max() * 1.05)
    with wave.open(ruta, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


def filtro(x, fc, tipo, orden=2):
    b, a = butter(orden, np.array(fc) / (SR / 2), tipo); return lfilter(b, a, x)


def resonar(x, f, q, g):
    b, a = iirpeak(f / (SR / 2), q); return lfilter(b, a, x) * g


def perfil_rpm(n, marchas, rpm0, rpm1, caida):
    """Vueltas por segundo a lo largo del loop: sube en cada marcha y cae al cambiar.
    Empieza y termina igual (así el loop no salta)."""
    t = np.linspace(0, 1, n, endpoint=False)
    largo = rng.uniform(0.8, 1.2, marchas); largo /= largo.sum()
    bordes = np.concatenate([[0], np.cumsum(largo)])
    rpm = np.zeros(n)
    for k in range(marchas):
        m = (t >= bordes[k]) & (t < bordes[k + 1])
        u = (t[m] - bordes[k]) / (bordes[k + 1] - bordes[k])
        sube = u ** 0.75                                   # sube parejo (al principio un poco más rápido)
        rpm[m] = rpm0 + (rpm1 - rpm0) * sube
        # el cambio: un instante sin aceleración donde cae
        corte = u > 0.97
        rpm[m] = np.where(corte, rpm[m] - (rpm1 - rpm0) * caida * (u - 0.97) / 0.03, rpm[m])
    # suavizado (que no haya escalones)
    k = int(0.04 * SR); rpm = np.convolve(np.concatenate([rpm[-k:], rpm, rpm[:k]]), np.ones(k) / k, 'same')[k:-k]
    return rpm / 60


def motor(segundos, cil, rpm0, rpm1, marchas, resonancias, desparejo, aspereza, silbido=0.0):
    n = int(segundos * SR)
    vps = perfil_rpm(n, marchas, rpm0, rpm1, 0.45)
    fexp = vps * cil / 2                                    # explosiones por segundo (4 tiempos)
    fase = np.cumsum(fexp) / SR
    # pulsos: uno cada vez que la fase pasa un entero; cada cilindro con su fuerza
    idx = np.nonzero(np.diff(np.floor(fase)) > 0)[0] + 1
    pulsos = np.zeros(n)
    fuerza = 1 + desparejo * rng.uniform(-1, 1, cil)
    for j, i in enumerate(idx):
        pulsos[i] = fuerza[j % cil] * (1 + 0.08 * rng.standard_normal())
    # cada explosión: un golpe corto (decae en ~3 ms) que excita el escape
    golpe = np.exp(-np.arange(int(0.004 * SR)) / (0.0012 * SR))
    x = np.convolve(pulsos, golpe)[:n]
    y = sum(resonar(x, f, q, g) for f, q, g in resonancias)
    y += filtro(x, 900, 'low') * 0.8
    # admisión y mecánica: ruido que sigue a las explosiones
    ruido = filtro(rng.standard_normal(n), [500, 4000], 'band') * (0.4 + 0.6 * (vps - vps.min()) / np.ptp(vps))
    y = y / np.abs(y).max() + ruido * aspereza * 0.45
    if silbido:                                              # turbo: silbido agudo que sigue a las vueltas
        y += silbido * np.sin(2 * np.pi * np.cumsum(vps * 38) / SR) * ((vps - vps.min()) / np.ptp(vps)) ** 2
    y = np.tanh(y * 1.6)
    y = filtro(y, 5500, 'low')
    k = int(0.08 * SR)                                       # unión del loop
    y[:k] = y[:k] * np.linspace(0, 1, k) + y[-k:] * np.linspace(1, 0, k)
    return y[:n - k]


def gomas(segundos=2.0):
    """Chirrido: ruido angosto alrededor de 1,1-2,4 kHz que tiembla (las gomas agarran y sueltan)."""
    n = int(segundos * SR); t = np.arange(n) / SR
    y = np.zeros(n)
    for f0, q, g in ((1150, 9, 1.0), (1700, 12, 0.8), (2350, 14, 0.5)):
        mod = f0 * (1 + 0.04 * np.sin(2 * np.pi * 7.3 * t + rng.uniform(0, 6)))
        # banda angosta: ruido modulado por una portadora que sigue a mod
        ph = 2 * np.pi * np.cumsum(mod) / SR
        env = filtro(rng.standard_normal(n), 140, 'low'); env /= np.abs(env).max()
        tono = np.sin(ph) * (0.5 + 0.5 * env)
        banda = resonar(rng.standard_normal(n), f0, q * 2.5, 1.0); banda /= np.abs(banda).max()
        y += g * (0.45 * tono + 0.55 * banda)
    y += filtro(rng.standard_normal(n), [800, 5000], 'band') * 0.2        # roce
    temblor = 0.75 + 0.25 * np.sin(2 * np.pi * 11 * t) * np.sin(2 * np.pi * 2.3 * t)
    y *= temblor
    k = int(0.1 * SR); y[:k] = y[:k] * np.linspace(0, 1, k) + y[-k:] * np.linspace(1, 0, k)
    return np.tanh(y[:n - k] * 1.3)


def motor_fijo(rpm, cil, resonancias, desparejo, aspereza, silbido=0.0, segundos=2.0):
    """Un motor a vueltas fijas, en loop exacto (número entero de explosiones en el loop)."""
    n = int(segundos * SR)
    fexp = round(rpm / 60 * cil / 2 * segundos) / segundos
    per = SR / fexp
    fuerza = 1 + desparejo * rng.uniform(-1, 1, cil)
    total = 3 * n                                            # 3 vueltas del loop: se queda la del medio
    pulsos = np.zeros(total)
    k = 0; pos = 0.0
    while pos < total:
        i = int(round(pos))
        if i < total: pulsos[i] = fuerza[k % cil] * (1 + 0.06 * rng.standard_normal())
        k += 1; pos = k * per
    golpe = np.exp(-np.arange(int(0.004 * SR)) / (0.0012 * SR))
    x = np.convolve(pulsos, golpe)[:total]
    y = sum(resonar(x, f, q, g) for f, q, g in resonancias) + filtro(x, 900, 'low') * 0.8
    y /= np.abs(y).max()
    y += filtro(rng.standard_normal(total), [500, 4000], 'band') * aspereza * 0.35
    if silbido: y += silbido * np.sin(2 * np.pi * round(fexp * 9 * segundos) / segundos * np.arange(total) / SR)
    y = filtro(np.tanh(y * 1.6), 5500, 'low')
    c = int(0.05 * SR)
    # lo que sigue al final del loop es (en lo periódico) igual al principio: se funde ahí
    seg = y[n:2 * n + c]
    y = seg[:n].copy()
    y[:c] = seg[:c] * np.linspace(0, 1, c) + seg[n:n + c] * np.linspace(1, 0, c)
    return y


def corte(rpm, cil, resonancias, desparejo, aspereza, silbido, rebotes, segundos=2.0):
    """Motor contra el limitador: sube hasta el corte, se corta el encendido un instante (cae un
    poco) y vuelve: 'rebotes' veces por segundo (entero de veces en el loop)."""
    n = int(segundos * SR); total = 3 * n
    fr = round(rebotes * segundos) / segundos
    t = np.arange(total) / SR
    u = (t * fr) % 1                                         # posición dentro de cada rebote
    corta = u > 0.62                                         # ~38 % del rebote sin encendido
    rpmt = rpm * np.where(corta, 1 - 0.07 * (u - 0.62) / 0.38, 0.93 + 0.07 * u / 0.62)
    fase = np.cumsum(rpmt / 60 * cil / 2) / SR
    idx = np.nonzero(np.diff(np.floor(fase)) > 0)[0] + 1
    pulsos = np.zeros(total)
    fuerza = 1 + desparejo * rng.uniform(-1, 1, cil)
    for j, i in enumerate(idx):
        if not corta[i]: pulsos[i] = fuerza[j % cil] * (1 + 0.06 * rng.standard_normal())
        elif rng.random() < 0.08: pass                                     # (antes: petardeo al azar)
    golpe = np.exp(-np.arange(int(0.004 * SR)) / (0.0012 * SR))
    x = np.convolve(pulsos, golpe)[:total]
    y = sum(resonar(x, f, q, g) for f, q, g in resonancias) + filtro(x, 900, 'low') * 0.8
    y /= np.abs(y).max()
    # petardo en cada corte ("pa pa pa"): justo cuando se corta el encendido (u = 0,62), que es
    # cuando el juego tira la llamarada
    rp = np.random.default_rng(99 + int(rebotes * 10))
    for k in range(int(round(total / SR * fr)) + 1):
        i = int((k + 0.62) / fr * SR)
        L = int(0.05 * SR)
        if i + L >= total: break
        tt = np.arange(L) / SR
        pop = rp.standard_normal(L) * np.exp(-tt / 0.006) * 1.6 + np.sin(2 * np.pi * rp.uniform(70, 100) * tt) * np.exp(-tt / 0.015) * 2.0
        y[i:i + L] += filtro(pop, [60, 5000], 'band') * rp.uniform(0.7, 1.0)
    env = np.where(corta, 0.35, 1.0); env = np.convolve(env, np.ones(60) / 60, 'same')
    y += filtro(rng.standard_normal(total), [500, 4000], 'band') * aspereza * 0.35 * env
    if silbido: y += silbido * np.sin(2 * np.pi * np.cumsum(rpmt / 60 * 4.5) / SR)
    y = filtro(np.tanh(y * 3.0), 5500, 'low')        # bien saturado: suena más fuerte
    c = int(0.03 * SR)
    seg = y[n:2 * n + c]
    y = seg[:n].copy()
    y[:c] = seg[:c] * np.linspace(0, 1, c) + seg[n:n + c] * np.linspace(1, 0, c)
    return y


def petardo(pops):
    """Unos petardeos del escape: golpes secos con un 'bum' grave, separados 35-110 ms."""
    n = int(0.6 * SR); y = np.zeros(n); pos = int(0.01 * SR)
    for k in range(pops):
        largo = int(rng.uniform(0.012, 0.03) * SR)
        t = np.arange(largo) / SR
        golpe = rng.standard_normal(largo) * np.exp(-t / rng.uniform(0.004, 0.009))
        bum = np.sin(2 * np.pi * rng.uniform(70, 110) * t) * np.exp(-t / 0.012) * 1.5
        g = rng.uniform(0.5, 1.0)
        if pos + largo < n: y[pos:pos + largo] += g * (filtro(golpe, [200, 6000], 'band') + bum)
        pos += int(rng.uniform(0.035, 0.11) * SR)
    y = np.tanh(resonar(y, 160, 3, 1.0) + y * 0.8)
    return y[:min(n, pos + int(0.05 * SR))]


def rodadura(segundos=3.0):
    """Rumor de las gomas en el asfalto (grave), viento (agudo suave) y silbido de la caja (tono)."""
    n = int(segundos * SR); t = np.arange(3 * n) / SR
    ruido = rng.standard_normal(3 * n)
    rumor = filtro(ruido, 600, 'low', 3); rumor /= np.abs(rumor).max()
    viento = filtro(rng.standard_normal(3 * n), [1500, 6000], 'band'); viento /= np.abs(viento).max()
    mod = 0.8 + 0.2 * np.sin(2 * np.pi * 0.7 * t) * np.sin(2 * np.pi * 0.23 * t)
    silbido = np.sin(2 * np.pi * np.cumsum(900 * (1 + 0.004 * np.sin(2 * np.pi * 1.3 * t))) / SR)
    y = rumor * 1.0 + viento * 0.35 * mod + silbido * 0.12
    c = int(0.1 * SR); seg = y[n:2 * n + c]; y = seg[:n].copy()
    y[:c] = seg[:c] * np.linspace(0, 1, c) + seg[n:n + c] * np.linspace(1, 0, c)
    return y


def choque():
    """Un vuelco: golpes graves contra el piso (uno por cada media vuelta), chapa que se arruga
    (resonancias metálicas), vidrios y el auto que se arrastra hasta quedar quieto."""
    n = int(2.6 * SR); y = np.zeros(n)
    for k, (t0, g) in enumerate(((0.05, 1.0), (0.45, 0.9), (0.85, 0.8), (1.25, 0.6))):
        i = int(t0 * SR); L = int(0.35 * SR); t = np.arange(L) / SR
        golpe = np.sin(2 * np.pi * (60 + 30 * rng.random()) * t) * np.exp(-t / 0.05) * 2.2
        ruido = rng.standard_normal(L) * np.exp(-t / 0.03)
        chapa = sum(np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / rng.uniform(0.08, 0.2)) * a
                    for f, a in ((rng.uniform(280, 420), 0.5), (rng.uniform(700, 1100), 0.35), (rng.uniform(1600, 2600), 0.25)))
        vidrio = filtro(rng.standard_normal(L), [3500, 9000], 'band') * np.exp(-t / 0.12) * (0.6 if k == 0 else 0.2)
        y[i:i + L] += g * (golpe + filtro(ruido, [100, 4000], 'band') * 1.2 + chapa + vidrio)
    # arrastre en el pasto/tierra hasta parar
    i = int(1.3 * SR); L = n - i; t = np.arange(L) / SR
    y[i:] += filtro(rng.standard_normal(L), [150, 1500], 'band') * 0.5 * np.clip(1 - t / 1.1, 0, 1) ** 2
    return np.tanh(y * 0.9)


def fuego(segundos=3.0):
    """Fuego: rugido grave (llamas) y crepitar (chasquidos sueltos)."""
    n = int(segundos * SR); total = 3 * n
    rugido = filtro(rng.standard_normal(total), 350, 'low', 3); rugido /= np.abs(rugido).max()
    mod = filtro(rng.standard_normal(total), 3, 'low'); mod = 0.7 + 0.3 * mod / np.abs(mod).max()
    y = rugido * mod * 0.8
    cl = np.zeros(total)
    for i in rng.integers(0, total - 400, int(segundos * 3 * 35)):
        L = int(rng.uniform(40, 300)); cl[i:i + L] += rng.standard_normal(L) * np.exp(-np.arange(L) / (L / 4)) * rng.uniform(0.2, 1)
    y += filtro(cl, [800, 7000], 'band') * 0.8
    c = int(0.1 * SR); seg = y[n:2 * n + c]; y = seg[:n].copy()
    y[:c] = seg[:c] * np.linspace(0, 1, c) + seg[n:n + c] * np.linspace(1, 0, c)
    return np.tanh(y)


if __name__ == '__main__':
    # vueltas de grabación (el juego usa 0,72 de las vueltas máximas = playbackRate 1), cilindros,
    # resonancias del escape, desparejo entre cilindros, aspereza, turbo
    motores = [
        (5600, 4, [(180, 4, 1.0), (520, 6, 0.6), (1400, 8, 0.3)], 0.08, 0.30, 0.0),    # 4 cilindros, agudo
        (4600, 8, [(95, 3, 1.2), (260, 5, 0.7), (700, 6, 0.3)], 0.35, 0.20, 0.0),      # V8 grave, burbujeante
        (5200, 6, [(140, 4, 1.0), (430, 6, 0.6), (1100, 7, 0.3)], 0.10, 0.25, 0.10),   # 6 cilindros turbo
        (6000, 4, [(210, 5, 0.9), (650, 7, 0.7), (1800, 9, 0.35)], 0.15, 0.40, 0.0),   # 4 cilindros chillón
        (5000, 5, [(120, 4, 1.1), (360, 5, 0.6), (950, 7, 0.3)], 0.20, 0.25, 0.05),    # 5 cilindros
    ]
    for i, m in enumerate(motores, 1):
        guardar(f'sonidos/motor{i}.wav', motor_fijo(*m)); print('motor', i)
    # al corte: a 1,3 veces las vueltas de grabación; rebotes por segundo (los 4 cilindros, rápido
    # tipo Civic; el V8 más pausado)
    rebotes = [14, 6.5, 9, 16, 8]
    for i, (m, rb) in enumerate(zip(motores, rebotes), 1):
        rpm, cil, res, desp, asp, sil = m
        guardar(f'sonidos/corte{i}.wav', corte(rpm * 1.3, cil, res, desp, asp, sil, rb)); print('corte', i)
    guardar('sonidos/gomas.wav', gomas()); print('gomas')
    for i, pops in enumerate((3, 4, 2), 1):
        guardar(f'sonidos/petardo{i}.wav', petardo(pops)); print('petardo', i)
    guardar('sonidos/rodadura.wav', rodadura()); print('rodadura')
    guardar('sonidos/choque.wav', choque()); print('choque')
    guardar('sonidos/fuego.wav', fuego()); print('fuego')
