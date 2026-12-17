#!/usr/bin/env python3
"""Arma sonidos/turf.sf2: todos los sonidos y la música del juego en un solo SoundFont, para
tocarlos con el plugin de FluidSynth de Runik (runik-fluidsynth-plugin). Ver SonidoFluid.qml.

    python3 herramientas/soundfont.py        (necesita numpy y ffmpeg)

Instrumentos (banco 0). Hay que volver a correrlo si cambia algún sonido de sonidos/ o musica/.
  0-4   motor1..5     loop, 8 teclas (60 a 67): mismo tono, cada una empieza en otro octavo
  5-9   corte1..5     ídem
  10 galope  11 rodadura  12 gomas  13 fuego   ídem
  14    efectos de una vez, uno por tecla (EFECTOS)
  15    petardos: teclas 48 (petardo1), 60 (petardo2), 72 (petardo3) y 4 para cada lado (otro tono)
  16-19 música: galope, cabalgata, persecucion, fanfarria (loop, tecla 60)
"""
import os, struct, subprocess
import numpy as np

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GUARDA = 16        # muestras del otro extremo a cada lado del loop, para interpolar sin clic
FASES = 8
EFECTOS = ["rojo", "verde", "choque", "disparo", "gatera", "relincho1", "relincho2", "relincho3",
           "relincho4", "ruleta_giro12", "ruleta_giro15"]           # teclas 60, 61, ...
MUSICA = ["galope", "cabalgata", "persecucion", "fanfarria"]


def leer(ruta):
    ruta = os.path.join(RAIZ, ruta)
    sr = int(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "stream=sample_rate",
                                      "-of", "csv=p=0", ruta]).strip().rstrip(b","))
    crudo = subprocess.check_output(["ffmpeg", "-v", "error", "-i", ruta, "-ac", "1", "-f", "s16le", "-"])
    return sr, np.frombuffer(crudo, dtype="<i2")


datos, muestras, instrumentos = [], [], []
total = 0


def muestra(nombre, ruta, loop):
    """Agrega una muestra y devuelve (índice, largo)."""
    global total
    sr, x = leer(ruta)
    n = len(x)
    y = np.concatenate([x[-GUARDA:], x, x[:GUARDA]]) if loop else x
    ini, fin = total, total + len(y)
    li, lf = (ini + GUARDA, ini + GUARDA + n) if loop else (ini, fin)
    datos.extend([y, np.zeros(46, "<i2")])
    total = fin + 46
    muestras.append((nombre, ini, fin, li, lf, sr))
    return len(muestras) - 1, n


def rango(a, b):
    return ("B", a, b)


def zona(idm, a, b, gens):
    # orden obligatorio: primero el rango de teclas, último la muestra
    return [(43, rango(a, b))] + gens + [(53, idm)]


def loop(nombre, ruta, fases=FASES):
    idm, n = muestra(nombre, ruta, True)
    zs = []
    for k in range(fases):
        ini = GUARDA + n * k // fases
        g = [(0, ini % 32768), (4, ini // 32768),
             (34, -7000),            # ataque de 17 ms: puede empezar en cualquier parte de la onda
             (38, -4000),            # al soltarlo se apaga en 0,1 s
             (54, 1), (56, 0), (58, 60)]      # loop; todas las teclas, el mismo tono
        zs.append(zona(idm, 60 + k, 60 + k, g))
    instrumentos.append((nombre, zs))


for i in range(5): loop(f"motor{i+1}", f"sonidos/motor{i+1}.wav")
for i in range(5): loop(f"corte{i+1}", f"sonidos/corte{i+1}.wav")
for s in ("galope", "rodadura", "gomas", "fuego"): loop(s, f"sonidos/{s}.wav")
zs = []
for k, s in enumerate(EFECTOS):
    idm, _ = muestra(s, f"sonidos/{s}.wav", False)
    zs.append(zona(idm, 60 + k, 60 + k, [(38, -4000), (54, 0), (56, 0), (58, 60)]))
instrumentos.append(("efectos", zs))
zs = []
for k in range(3):
    idm, _ = muestra(f"petardo{k+1}", f"sonidos/petardo{k+1}.wav", False)
    c = 48 + 12 * k
    zs.append(zona(idm, c - 4, c + 4, [(38, -4000), (54, 0), (56, 100), (58, c)]))
instrumentos.append(("petardos", zs))
for m in MUSICA: loop("musica_" + m, f"musica/{m}.ogg", 1)


# ---------- escribir el archivo (formato SoundFont 2.01) ----------
def trozo(tipo, d):
    return tipo + struct.pack("<I", len(d)) + d + (b"\0" if len(d) % 2 else b"")


def lista(tipo, *trozos):
    return trozo(b"LIST", tipo + b"".join(trozos))


def nom(s):
    return s.encode("ascii")[:19].ljust(20, b"\0")


def gen(op, v):
    return struct.pack("<HBB", op, v[1], v[2]) if isinstance(v, tuple) else struct.pack("<Hh", op, v)


phdr = pbag = pgen = inst = ibag = igen = b""
nib = nig = 0
for i, (nombre, zs) in enumerate(instrumentos):
    phdr += nom(nombre) + struct.pack("<HHHIII", i, 0, i, 0, 0, 0)
    pbag += struct.pack("<HH", i, 0)
    pgen += gen(41, i)
    inst += nom(nombre) + struct.pack("<H", nib)
    for z in zs:
        ibag += struct.pack("<HH", nig, 0)
        igen += b"".join(gen(*g) for g in z)
        nib += 1
        nig += len(z)
N = len(instrumentos)
phdr += nom("EOP") + struct.pack("<HHHIII", 0, 0, N, 0, 0, 0)
pbag += struct.pack("<HH", N, 0)
pgen += gen(0, 0)
inst += nom("EOI") + struct.pack("<H", nib)
ibag += struct.pack("<HH", nig, 0)
igen += gen(0, 0)
shdr = b"".join(nom(n) + struct.pack("<IIIIIBbHH", a, b, li, lf, sr, 60, 0, 0, 1)
                for n, a, b, li, lf, sr in muestras)
shdr += nom("EOS") + bytes(26)
mod = bytes(10)

riff = b"sfbk" + lista(b"INFO", trozo(b"ifil", struct.pack("<HH", 2, 1)), trozo(b"isng", b"EMU8000\0"),
                       trozo(b"INAM", b"turf\0\0"))
riff += lista(b"sdta", trozo(b"smpl", np.concatenate(datos).astype("<i2").tobytes()))
riff += lista(b"pdta", trozo(b"phdr", phdr), trozo(b"pbag", pbag), trozo(b"pmod", mod), trozo(b"pgen", pgen),
              trozo(b"inst", inst), trozo(b"ibag", ibag), trozo(b"imod", mod), trozo(b"igen", igen),
              trozo(b"shdr", shdr))
destino = os.path.join(RAIZ, "sonidos", "turf.sf2")
with open(destino, "wb") as f:
    f.write(trozo(b"RIFF", riff))
print(destino, os.path.getsize(destino) // 1024, "KB,", len(muestras), "sonidos,", N, "instrumentos")
