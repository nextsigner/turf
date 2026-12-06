# Tres temas originales más para la carrera (composición y síntesis propias, sin derechos de terceros).
# Uso: python3 canciones.py carpeta_salida
import numpy as np, wave, sys
SR = 44100
def f(m): return 440 * 2 ** ((m - 69) / 12)
rng = np.random.default_rng(7)
def env(n, a=0.005, d=0.08, s=0.6, r=0.05):
    t = np.arange(n) / SR; e = np.minimum(1, t / a); dur = n / SR
    e *= np.where(t < a + d, 1 - (1 - s) * np.clip((t - a) / d, 0, 1), s)
    e *= np.clip((dur - t) / r, 0, 1); return e
def tono(m, dur, arm, amp, **k):
    n = int(dur * SR); t = np.arange(n) / SR; fr = f(m) * (1 + 0.003 * np.sin(2 * np.pi * 5.5 * t))
    ph = 2 * np.pi * np.cumsum(fr) / SR
    return amp * sum(a * np.sin(h * ph) for h, a in arm) * env(n, **k)
BRONCE = [(h, 1 / h) for h in range(1, 9)]
CUADRADA = [(h, 1 / h) for h in (1, 3, 5, 7, 9)]
FLAUTA = [(1, 1), (2, 0.25), (3, 0.08)]
TRIANG = [(1, 1), (3, -1 / 9), (5, 1 / 25)]
def ruido(dur, amp, lp, dec):
    n = int(dur * SR); x = rng.standard_normal(n); y = np.empty(n); acc = 0
    for i in range(n): acc += lp * (x[i] - acc); y[i] = x[i] - acc
    return amp * y * np.exp(-np.arange(n) / SR / dec)
SNARE = ruido(0.12, 0.18, 0.15, 0.04); HAT = ruido(0.04, 0.05, 0.6, 0.01)
def bombo():
    n = int(0.18 * SR); t = np.arange(n) / SR; fr = 50 + 90 * np.exp(-t / 0.03)
    return 0.55 * np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t / 0.09)
KICK = bombo()

def render(c, out):
    BEAT = 60 / c['bpm']; S16 = BEAT / 4
    forma = c['forma']
    compases = sum(len(m) for m, _, _ in forma); N = int(round(compases * 2 * BEAT * SR))
    mix = np.zeros(N)
    def poner(sig, t0):
        i = int(round(t0 * SR)); idx = (np.arange(len(sig)) + i) % N; np.add.at(mix, idx, sig)   # loop sin cortes
    t = 0.0
    for melo, acs, oct in forma:
        for bar, ac in zip(melo, acs):
            raiz, triada = c['acordes'][ac]; quinta = c['quinta'][ac]
            poner(tono(raiz, BEAT * 0.8, TRIANG, 0.35, d=0.1, s=0.5), t)
            poner(tono(quinta, BEAT * 0.8, TRIANG, 0.32, d=0.1, s=0.5), t + BEAT)
            for b in range(2):
                tb = t + b * BEAT
                for m in triada: poner(tono(m, BEAT * 0.35, CUADRADA, 0.045, d=0.05, s=0.3), tb + BEAT / 2)
                poner(KICK, tb); poner(SNARE, tb + BEAT / 2)
                for k in range(4): poner(HAT * (1 if k % 2 == 0 else 0.6), tb + k * S16)
                pos = 0
                for m, n16 in bar[b]:
                    dur = n16 * S16
                    if m:
                        poner(tono(m, dur * 0.92, c['timbre'], c['amp'], d=0.06, s=0.7, r=0.02), tb + pos * S16)
                        if oct: poner(tono(m + oct, dur * 0.92, c['timbre'], c['amp'] * 0.45, d=0.06, s=0.7, r=0.02), tb + pos * S16)
                    pos += n16
                assert pos == 4, (bar, b)
            t += 2 * BEAT
    mix = np.tanh(mix * 1.3); mix /= np.abs(mix).max() * 1.05
    with wave.open(out, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix * 32767).astype('<i2').tobytes())
    print(out, '%.1fs' % (N / SR))

# ---------- 2: Cabalgata (sol mayor, 176) ----------
A2 = [[[(74,1),(74,1),(79,2)],[(78,1),(76,1),(74,2)]], [[(71,2),(74,2)],[(79,4)]],
      [[(78,1),(78,1),(78,2)],[(76,1),(74,1),(72,2)]], [[(74,1),(76,1),(78,2)],[(81,4)]],
      [[(79,1),(79,1),(79,2)],[(83,2),(81,2)]], [[(79,1),(76,1),(72,2)],[(76,2),(79,2)]],
      [[(78,1),(76,1),(74,2)],[(72,1),(71,1),(69,2)]], [[(67,2),(71,2)],[(67,4)]]]
B2 = [[[(76,2),(76,1),(76,1)],[(79,2),(76,2)]], [[(74,2),(74,1),(74,1)],[(79,2),(74,2)]],
      [[(72,1),(74,1),(76,1),(78,1)],[(81,2),(78,2)]], [[(79,2),(74,2)],[(71,2),(74,2)]],
      [[(76,1),(76,1),(79,2)],[(84,2),(79,2)]], [[(74,1),(74,1),(79,2)],[(83,2),(79,2)]],
      [[(81,1),(79,1),(78,1),(76,1)],[(73,2),(76,2)]], [[(78,2),(74,2)],[(72,1),(74,1),(76,1),(78,1)]]]
c2 = dict(bpm=176, timbre=BRONCE, amp=0.16,
          acordes={'G':(43,[59,62,67]),'C':(48,[60,64,67]),'D':(50,[62,66,69]),'D7':(50,[60,62,66]),'A7':(45,[61,64,67])},
          quinta={'G':50,'C':43,'D':45,'D7':45,'A7':52},
          forma=[(A2,['G','G','D','D7','G','C','D','G'],0),(B2,['C','G','D','G','C','G','A7','D7'],0),
                 (A2,['G','G','D','D7','G','C','D','G'],12),(B2,['C','G','D','G','C','G','A7','D7'],12)])
# ---------- 3: Persecución (la menor, 160) ----------
A3 = [[[(76,1),(76,1),(76,2)],[(77,1),(76,1),(74,2)]], [[(72,1),(72,1),(72,2)],[(76,2),(81,2)]],
      [[(80,1),(80,1),(80,2)],[(81,1),(80,1),(77,2)]], [[(76,2),(74,2)],[(71,4)]],
      [[(69,1),(72,1),(76,2)],[(81,2),(76,2)]], [[(77,1),(77,1),(77,2)],[(74,2),(77,2)]],
      [[(76,1),(74,1),(72,1),(71,1)],[(72,1),(71,1),(68,2)]], [[(69,2),(76,2)],[(69,4)]]]
B3 = [[[(72,1),(72,1),(77,2)],[(81,2),(77,2)]], [[(74,1),(74,1),(79,2)],[(83,2),(79,2)]],
      [[(76,1),(76,1),(79,2)],[(84,2),(79,2)]], [[(81,1),(79,1),(77,1),(76,1)],[(72,2),(69,2)]],
      [[(74,1),(77,1),(81,2)],[(77,2),(74,2)]], [[(76,1),(72,1),(69,2)],[(72,2),(76,2)]],
      [[(80,1),(80,1),(80,2)],[(83,1),(81,1),(80,2)]], [[(76,1),(77,1),(80,1),(83,1)],[(88,2),(76,2)]]]
c3 = dict(bpm=160, timbre=CUADRADA, amp=0.12,
          acordes={'Am':(45,[60,64,69]),'E':(40,[59,64,68]),'Dm':(50,[62,65,69]),'F':(41,[60,65,69]),'G':(43,[59,62,67]),'C':(48,[60,64,67])},
          quinta={'Am':52,'E':47,'Dm':45,'F':48,'G':50,'C':43},
          forma=[(A3,['Am','Am','E','E','Am','Dm','E','Am'],0),(B3,['F','G','C','Am','Dm','Am','E','E'],0),
                 (A3,['Am','Am','E','E','Am','Dm','E','Am'],-12),(B3,['F','G','C','Am','Dm','Am','E','E'],-12)])
# ---------- 4: Fanfarria (fa mayor, 150) ----------
A4 = [[[(72,3),(72,1)],[(77,2),(72,2)]], [[(69,3),(69,1)],[(72,2),(65,2)]],
      [[(67,1),(69,1),(70,1),(72,1)],[(76,2),(79,2)]], [[(77,3),(76,1)],[(77,4)]],
      [[(81,3),(79,1)],[(77,2),(72,2)]], [[(74,3),(74,1)],[(77,2),(74,2)]],
      [[(72,1),(70,1),(69,1),(67,1)],[(76,2),(72,2)]], [[(77,2),(72,2)],[(65,4)]]]
B4 = [[[(74,1),(74,1),(74,2)],[(77,2),(81,2)]], [[(81,1),(81,1),(81,2)],[(79,2),(77,2)]],
      [[(76,1),(76,1),(76,2)],[(79,2),(76,2)]], [[(72,3),(74,1)],[(77,4)]],
      [[(82,3),(81,1)],[(79,2),(77,2)]], [[(81,3),(77,1)],[(72,2),(69,2)]],
      [[(70,1),(72,1),(74,1),(76,1)],[(79,2),(76,2)]], [[(77,2),(72,2)],[(77,4)]]]
c4 = dict(bpm=150, timbre=BRONCE, amp=0.17,
          acordes={'F':(41,[60,65,69]),'C7':(48,[58,64,67]),'Bb':(46,[62,65,70]),'C':(48,[60,64,67])},
          quinta={'F':48,'C7':43,'Bb':53,'C':43},
          forma=[(A4,['F','F','C7','F','Bb','F','C7','F'],0),(B4,['Bb','F','C','F','Bb','F','C7','F'],0),
                 (A4,['F','F','C7','F','Bb','F','C7','F'],12),(B4,['Bb','F','C','F','Bb','F','C7','F'],12)])
out = sys.argv[1]
render(c2, out + '/cabalgata.wav'); render(c3, out + '/persecucion.wav'); render(c4, out + '/fanfarria.wav')
