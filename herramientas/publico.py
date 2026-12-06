# Genera el público de las gradas y los árboles del fondo de la carrera de caballos
# (gradas/caballos_*.xml y fondo/caballos_*.xml) y las mallas de gente/ y fondo/.
# Uso (desde la raíz del repo): python3 herramientas/publico.py
import random, os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import personas

L = 5100                 # largo de la pista (CarreraCaballos.qml: largo)
ESC = 1 / 0.03           # unidades por metro (el caballo: 1 unidad = 3 cm)
personas.generarMallas()

# asientos: 6 escalones (CarreraCaballos.qml: x0 = 200 + 24 k, alto = 12 + 16 k), mirando a la pista (-X)
lugares = []
paso = 0.55 * ESC
for k in range(6):
    x0 = 200 + 24 * k; alto = 12 + 16 * k
    z = -280.0
    while z < L + 430:
        lugares.append((x0 + 15, alto, z + random.uniform(-2, 2), -90))
        z += paso
n = personas.publico(lugares, ESC, 'gradas/caballos', semilla=11)

# árboles detrás de las gradas y en las puntas de la pista (no del lado de la cámara)
random.seed(3); pts = []
while len(pts) < 420:
    x = random.uniform(420, 1450); z = random.uniform(-1400, L + 1400)
    if random.random() < 0.25:                    # algunos en las puntas
        x = random.uniform(-600, 1450); z = random.choice([random.uniform(-1450, -700), random.uniform(L + 700, L + 1450)])
    if all(math.hypot(x - a, z - b) > 110 for a, b in pts): pts.append((x, z))
t = personas.arboles(pts, ESC, 'fondo/caballos', semilla=4)
print(n, 'personas,', t, 'árboles')
