# Tablas de instancias (FileInstancing) para la utilería de la pista de caballos: postes, barandas,
# carteles de distancia, columnas del techo, arco de llegada (cubos) y líneas del piso (rectángulos).
# Antes eran ~170 Model sueltos (uno por poste o cuadro); así son 2 dibujos en total.
# Las medidas son las que tenía CarreraCaballos.qml (largo de la pista = 5100).
# Uso: python3 herramientas/utileria.py   (escribe fondo/caballos_utileria_*.xml)
import os

LARGO = 5100
aqui = os.path.dirname(os.path.abspath(__file__))
salida = os.path.join(aqui, "..", "fondo")


def inst(pos, esc, color, rot=None):
    t = '<Instance position="%g %g %g" scale="%g %g %g"' % (*pos, *esc)
    if rot:
        t += ' eulerRotation="%g %g %g"' % rot
    return t + ' color="%s"/>' % color


def escribir(nombre, filas):
    with open(os.path.join(salida, nombre), "w") as f:
        f.write('<?xml version="1.0" encoding="UTF-8"?>\n<InstanceTable>\n')
        f.write("\n".join(filas))
        f.write("\n</InstanceTable>\n")
    print(nombre, len(filas), "instancias")


# ---------- cubos (#Cube mide 100) ----------
cubos = []
# barandas blancas
for x in (-168, 168):
    cubos.append(inst((x, 22, LARGO / 2), (0.02, 0.025, (LARGO + 800) / 100), "#ffffff"))
# postes de las barandas
for k in range((LARGO + 800) // 150):
    for x in (-168, 168):
        cubos.append(inst((x, 11, -400 + k * 150), (0.025, 0.22, 0.025), "#ffffff"))
# carteles de distancia cada 100 m (postes rojos)
for i in range(LARGO // 300 - 1):
    cubos.append(inst((-182, 30, (i + 1) * 300), (0.06, 0.6, 0.06), "#d03030"))
# columnas del techo de las gradas
for i in range((LARGO + 700) // 400 + 1):
    cubos.append(inst((198, 75, -300 + i * 400), (0.04, 1.5, 0.04), "#ffffff"))
# arco de llegada
cubos.append(inst((-168, 70, LARGO), (0.06, 1.4, 0.06), "#ffffff"))
cubos.append(inst((168, 70, LARGO), (0.06, 1.4, 0.06), "#ffffff"))
cubos.append(inst((0, 140, LARGO), (3.45, 0.18, 0.06), "#d03030"))
escribir("caballos_utileria_cubos.xml", cubos)

# ---------- rectángulos en el piso (#Rectangle mide 100, acostado con -90 en x) ----------
piso = (-90, 0, 0)
planos = []
# líneas de los carriles
for i in range(6):
    planos.append(inst((-131.25 + 52.5 * i, 0.3, LARGO / 2), (0.012, LARGO / 100, 1), "#f0e8d8", piso))
# línea de largada
planos.append(inst((0, 0.4, 0), (2.625, 0.06, 1), "#ffffff", piso))
# línea de llegada a cuadros
for fila in range(2):
    for col in range(21):
        planos.append(inst((-131.25 + 12.5 * col + 6.25, 0.5, LARGO - 3 + fila * 6), (0.125, 0.06, 1),
                           "#ffffff" if (col + fila) % 2 == 0 else "#000000", piso))
escribir("caballos_utileria_planos.xml", planos)
