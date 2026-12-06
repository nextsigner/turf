# Turf · Carrera de caballos para Runik

Juego de carreras de caballos en 3D hecho en QML (Qt 6) **para jugarlo con
[Runik](https://github.com/nextsigner/runik)**, la app de Android que ejecuta apps QML
directamente desde un repositorio de GitHub. No es una app independiente: se abre desde
Runik, que pone el motor 3D, el sonido, la voz y el servidor HTTP para las apuestas.

De 10 caballos corren 5 en una pista recta de 1700 m. La carrera dura 25 segundos y gana
uno al azar. Los jugadores apuestan desde el navegador de su celular.

## Cómo abrirlo en Runik

1. Instalá Runik en el celular Android.
   > El APK de Runik todavía no está publicado en
   > [Releases](https://github.com/nextsigner/runik/releases). Cuando esté, se descarga de ahí.
   > Mientras tanto hay que compilarlo desde el código del repo
   > [nextsigner/runik](https://github.com/nextsigner/runik).
2. En Runik abrí la dirección del repo: `https://github.com/nextsigner/turf`
3. Runik descarga el juego y lo ejecuta (arranca en `main.qml`).

### Qué necesita de Runik

- **Qt Quick 3D** y **Qt Multimedia** (pista, caballos, música y sonidos).
- **Servidor HTTP** (`import runik.ServidorHttp`, ver HTTP.md en el repo de Runik): sin él no
  se puede apostar desde el navegador.
- **Qt Text to Speech** (opcional): si está, la cuenta, la largada, el relato, el ganador,
  quién perdió y quién ganó el torneo se dicen en voz alta.

Los jugadores tienen que estar en la misma red Wi-Fi que el celular que corre Runik.

## Cómo se juega

1. En el celular, abajo aparece la dirección para apostar (ej. `192.168.1.40:8080`).
2. Cada jugador la abre en su navegador, pone su nombre, toca **Entrar** y apuesta
   (20, 40, 60, 100 o **Todo**) a uno de los 5 caballos que corren.
3. Cuando apostaron todos los conectados hay una pausa de 5 segundos para corregir la apuesta
   (si alguien la cambia, vuelve a 5); después la carrera larga sola (cuenta 3, 2, 1 y disparo).
   Si no hay nadie conectado, se larga con **▶ Largar**.
4. Durante la carrera un cuadro abajo muestra las apuestas y en qué puesto va cada uno.
   Los últimos 2 segundos van en cámara lenta (0,4x) y la cámara se pone horizontal sobre
   la línea de llegada.
5. Al terminar aparece el orden de llegada y cuánto ganó o perdió cada uno.
   La cámara enfoca al ganador y el cuadro de resultados queda a la derecha.
   **Otra carrera (10)** arranca sola a los 10 segundos si nadie la toca.

### Torneo

- Cada jugador empieza con 100 fichas. Si su caballo gana, cobra 5 veces lo apostado;
  si sale 2º, se le devuelve lo apostado.
- Con 0 fichas aparece **"FULANO" PERDIÓ** y queda afuera: ya no hace falta su apuesta para largar.
- Si queda un solo jugador con fichas, ese gana sin llegar a 500.
- El primero que llega a 500 fichas: **"FULANO" GANÓ** y se muestra la tabla de posiciones
  con todos los jugadores en línea y sus fichas. La carrera siguiente empieza un torneo nuevo.

### Caballos

1 Alazán, 2 Zaino, 3 Tordillo, 4 Moro, 5 Bayo, 6 Tobiano, 7 Rosillo, 8 Palomino, 9 Lobuno, 10 Overo.

Hay gradas con público, árboles de fondo y música (botón **♪ Música**, 4 temas originales,
uno distinto en cada carrera). El sonido sale por el Bluetooth o los auriculares si están
conectados. Hay **relato en vivo** con los nombres: quién toma la punta, quién se asoma, quién
pasa al frente, cómo vienen y los últimos 300 metros. Los avisos de voz se ponen en fila:
cada uno espera a que termine el anterior.

Texto grande, en negrita, blanco sobre fondo negro. Los botones funcionan con TalkBack.

### Página de apuestas

Muestra tu apuesta y en qué puesto va durante la carrera, las posiciones en vivo con los
colores, un cartel grande con tu resultado, el torneo con las fichas de todos (con una barra
hasta 500) y la cuenta de la pausa antes de largar. Los montos que no te alcanzan quedan
apagados y el celular vibra al largar y con tu resultado.

## Cómo está hecho

- `main.qml`: lanzador mínimo que carga `CarreraCaballos.qml`; si algo falla, muestra el
  error para copiarlo (también hay un botón **log** para ver el registro de QML).
- `CarreraCaballos.qml`: la pista, la carrera, las apuestas, el torneo, la voz y el servidor
  de apuestas.
- `Caballo.qml`: el caballo en 6 partes que galopan. Las mallas y los 10 pelajes están en
  `caballo/` (hechos con `herramientas/stl_a_mesh.py` y `herramientas/pelajes.py` a partir de
  un modelo STL).
- `suelo/`: texturas de pasto y tierra.
- `gente/`, `fondo/` y `gradas/`: el público de las gradas y los árboles del fondo
  (`herramientas/publico.py`, que usa `herramientas/personas.py` y `herramientas/malla.py`).
- `web/caballos/index.html`: la página de apuestas, generada con `herramientas/paginas.py`.
  La sirve la propia app con `ServidorHttp` en el puerto 8080
  (`GET /api/estado?nombre=…` y `POST /api/apostar`).
- `musica/*.ogg`: 4 temas originales (`herramientas/musica_galope.py`, `herramientas/canciones.py`)
  y `sonidos/disparo.wav` (`herramientas/disparo.py`), todo sin derechos de terceros.

Los scripts de `herramientas/` se corren desde la raíz del repo con `python3`.

Este juego viene del repo [nico2](https://github.com/nextsigner/nico2), que además tiene una
carrera de autos.
