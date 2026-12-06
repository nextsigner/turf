# Turf · Carrera de caballos para Runik

Juego de carreras de caballos en 3D hecho en QML (Qt 6) **para jugarlo con
[Runik](https://github.com/nextsigner/runik)**, la app de Android que ejecuta apps QML
directamente desde un repositorio de GitHub. No es una app independiente: se abre desde
Runik, que pone el motor 3D, el sonido, la voz y la conexión con WhatsApp.

De 10 caballos corren 5 en una pista recta de 1700 m. La carrera dura 25 segundos y gana
uno al azar. La carrera se mira en la pantalla grande (por ejemplo un Smart TV con Roku,
con el celular en Smart Connect) y cada jugador apuesta **desde un grupo de WhatsApp**,
votando en encuestas desde su propio celular.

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
- **wabot**, el puente de WhatsApp que viene dentro del APK de Runik (ver WHATSAPP.md en el
  repo de Runik). Con un APK anterior, el juego avisa que hay que actualizar Runik.
- **Qt Text to Speech** (opcional): si está, la cuenta, la largada, el relato, el ganador,
  quién perdió y quién ganó el torneo se dicen en voz alta.

## Preparar WhatsApp (una sola vez)

1. Conseguí **un número aparte para el bot**, con WhatsApp instalado en algún celular.
   No es la API oficial de WhatsApp: WhatsApp podría bloquear ese número, por eso conviene
   que no sea el tuyo.
2. Abrí el juego en Runik. En el medio de la pantalla aparece un **QR**. En el celular del
   bot: WhatsApp › Dispositivos vinculados › Vincular un dispositivo, y escaneá el QR.
   Si el número del bot está en el mismo celular que Runik, escribí el número en el cuadro
   (con código de país, ej. `5491122334455`), tocá **Pedir código** y escribí el código en
   WhatsApp › Dispositivos vinculados › Vincular con el número de teléfono.
3. Agregá el número del bot al grupo de WhatsApp de los jugadores y escribí **turf** en
   ese grupo. El juego queda usando ese grupo (para cambiarlo, escribí `turf` en otro).

La vinculación y el grupo quedan guardados: la próxima vez arranca directo.
El bot y la pantalla no necesitan estar en la misma red que los jugadores.

## Cómo se juega

1. En cada carrera el bot manda al grupo qué caballos corren y **2 encuestas**:
   **¿A qué caballo apostás?** (los 5 que corren) y **¿Cuántas fichas?** (20, 40, 60, 100 o **Todo**).
2. Cada jugador vota en las dos. Su nombre en el juego es el de su WhatsApp.
   Se puede cambiar el voto hasta la largada. Si no le alcanzan las fichas, el bot le avisa.
3. Cuando apostaron todos los que están jugando hay una pausa de 5 segundos para corregir
   (si alguien cambia su voto, vuelve a 5); después la carrera larga sola (cuenta 3, 2, 1 y disparo).
   Están jugando los que votaron en esta carrera y los que apostaron en la anterior.
   **▶ Largar** (en el celular) larga igual aunque falte alguien: el que no votó no juega esa carrera.
4. Durante la carrera un cuadro abajo muestra las apuestas y en qué puesto va cada uno.
   Los últimos 2 segundos van en cámara lenta (0,4x) y la cámara se pone horizontal sobre
   la línea de llegada.
5. Al terminar aparece en la pantalla el orden de llegada y cuánto ganó o perdió cada uno,
   y el bot lo manda al grupo. **Otra carrera (10)** arranca sola a los 10 segundos.

Escribí **fichas** en el grupo para ver cómo va el torneo.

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

## Cómo está hecho

- `main.qml`: lanzador mínimo que carga `CarreraCaballos.qml`; si algo falla, muestra el
  error para copiarlo (también hay un botón **log** para ver el registro de QML).
- `CarreraCaballos.qml`: la pista, la carrera, las apuestas, el torneo, la voz y los
  mensajes y encuestas del grupo.
- `WhatsApp.qml`: arranca wabot (el puente de WhatsApp de Runik, en `127.0.0.1:8081`),
  muestra el QR, elige el grupo, recibe los votos y manda los mensajes en orden.
- `Caballo.qml`: el caballo en 6 partes que galopan. Las mallas y los 10 pelajes están en
  `caballo/` (hechos con `herramientas/stl_a_mesh.py` y `herramientas/pelajes.py` a partir de
  un modelo STL).
- `suelo/`: texturas de pasto y tierra.
- `gente/`, `fondo/` y `gradas/`: el público de las gradas y los árboles del fondo
  (`herramientas/publico.py`, que usa `herramientas/personas.py` y `herramientas/malla.py`).
- `musica/*.ogg`: 4 temas originales (`herramientas/musica_galope.py`, `herramientas/canciones.py`)
  y `sonidos/disparo.wav` (`herramientas/disparo.py`), todo sin derechos de terceros.

Los scripts de `herramientas/` se corren desde la raíz del repo con `python3`.

Este juego viene del repo [nico2](https://github.com/nextsigner/nico2), que además tiene una
carrera de autos.
