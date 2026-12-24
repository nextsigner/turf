# Turf · Carreras de caballos y de autos para Runik

Juego QML (Qt 6) **para jugarlo con [Runik](https://github.com/nextsigner/runik)**, la app de
Android que ejecuta apps QML directamente desde un repositorio de GitHub. No es una app
independiente: se abre desde Runik, que pone el motor 3D, el sonido, la voz y la conexión con
WhatsApp.

La carrera se mira en la pantalla grande (por ejemplo un Smart TV con Roku, con el celular en
Smart Connect) y cada jugador **apuesta desde un grupo de WhatsApp**, votando en 2 encuestas
desde su propio celular. Junta dos carreras con las mismas reglas de apuestas y torneo.
Al iniciar pregunta cuál jugar:

- **🐎 Carrera de caballos** (la de [Nico](https://github.com/nextsigner/Nico)): de 10 caballos
  corren 5 en una pista recta de 1700 m. Dura 25 segundos.
- **🏎 Carrera de autos**: de 12 autos corren 5. En cada carrera sale al azar uno de 3 circuitos:
  - con la forma del **Autódromo Óscar y Juan Gálvez**, a 2 vueltas (alrededor de 1 minuto);
  - un **óvalo**, con dos rectas y dos curvas amplias, a 2 vueltas (unos 32 segundos);
  - una **recta** larga, de una sola pasada (unos 30 segundos, 1,3 km).

En las dos gana uno al azar. El botón **☰ Menú** (abajo, con las apuestas abiertas) vuelve a
la pantalla de elegir.

## Cómo abrirlo en Runik

1. Instalá Runik en el celular Android.
   > El APK de Runik todavía no está publicado en
   > [Releases](https://github.com/nextsigner/runik/releases). Cuando esté, se descarga de ahí.
   > Mientras tanto hay que compilarlo desde el código del repo
   > [nextsigner/runik](https://github.com/nextsigner/runik). Tiene que ser una versión con
   > **wabot**, el puente de WhatsApp (ver WHATSAPP.md en el repo de Runik).
2. En Runik abrí la dirección del repo: `https://github.com/nextsigner/turf`

## Preparar WhatsApp (una sola vez)

1. Elegí la cuenta de WhatsApp del bot: puede ser la tuya (la que creó el grupo, así es
   administradora y puede borrar los mensajes de la carrera anterior) o un número aparte.
   No es la API oficial de WhatsApp: WhatsApp podría bloquear esa cuenta.
2. Abrí el juego en Runik: aparece un **QR grande**. En el celular del bot: WhatsApp ›
   Dispositivos vinculados › Vincular un dispositivo, y escaneá el QR.
   Si el número del bot está en el mismo celular que Runik, escribí el número (con código de
   país, ej. `5491122334455`), tocá **Pedir código** y escribilo en WhatsApp › Dispositivos
   vinculados › Vincular con el número de teléfono.
3. Si el bot es un número aparte, agregalo al grupo como administrador. Después alguien escribe **turf** en el
   grupo. El juego queda usando ese grupo (para cambiarlo, escribí `turf` en otro).

Vincular no es obligatorio: con **Omitir** (debajo de Salir) se sigue sin WhatsApp, sin
apuestas ni votos. La próxima vez que se abre turf, el QR aparece de nuevo.

La vinculación y el grupo quedan guardados: la próxima vez arranca directo. El estado de
WhatsApp se ve en el menú y abajo en cada carrera.

## Cómo se juega

1. Al abrir el juego, el bot manda al grupo **"Esperando participantes, escribí *yo* para
   participar"**. Cada uno que escribe **yo** queda anotado en la tabla de jugadores. Cuando
   están todos, tocá **🏁 Comenzar partida** (abajo, en el celular, donde después aparece
   **▶ Largar**). Recién ahí salen las encuestas, y la primera carrera espera a que apuesten
   todos los anotados. Después se puede sumar gente sobre la marcha (escribiendo yo o votando):
   entra con las fichas del que va último.
2. En cada carrera el bot manda al grupo **2 encuestas**:
   **¿A qué caballo (o auto) apostás?** con los 5 que corren, y **¿Cuántas fichas?**
   (20, 40, 60, 100 o **Todo**). Al empezar la carrera siguiente borra todo lo de la anterior:
   sus encuestas y lo que escribió la gente (textos, fotos, stickers…). En el grupo queda solo
   la carrera en curso. Para borrar lo de los demás, la cuenta del bot tiene que ser
   administradora del grupo (por ejemplo, si el bot está vinculado a la cuenta de quien creó el
   grupo). Esa cuenta también puede jugar: sus votos cuentan con su nombre de WhatsApp.
3. Cada jugador vota en las dos. Su nombre en el juego es el de su WhatsApp (si dos se
   llaman igual, al segundo se le agrega un número). Se puede cambiar el voto hasta la largada.
4. A la izquierda de la pantalla hay una **tabla fija**, con filas y columnas como una
   planilla: **Jugador**, **Fichas** (las que le quedan), **Caballo** (o **Auto**) votado en
   esta carrera, con su color, **Monto** apostado (en gris si lo votó pero la apuesta no vale,
   por ejemplo porque no le alcanzan las fichas; "—" si todavía no votó) y **Puesto**: en qué
   puesto va el votado durante la carrera (en verde si va primero) y el final, al terminar.
   Ordenada de mayor a menor por las fichas que le quedan. La última columna tiene una **✕**
   para sacar a un jugador que se desconectó (deja de esperarse su apuesta y sale del torneo;
   si vuelve a votar, entra como nuevo). Están en la carrera
   los que votaron en ella y los que apostaron en la anterior. Si a alguien no le
   alcanzan las fichas, se avisa arriba en la pantalla.
5. Cuando apostaron todos hay una pausa de 5 segundos para corregir
   (si alguien cambia su voto, vuelve a 5); después la carrera larga sola (cuenta 3, 2, 1 y disparo; en autos, con un semáforo en el
   medio de la pantalla: una roja y dos amarillas con un pitido cada una, y todas verdes para largar).
   **▶ Largar** (en el celular) larga igual aunque falte alguien: el que no votó no juega esa carrera.
6. En la de autos, arriba se ve en qué vuelta va el puntero (se anuncia cada vuelta y la
   **última vuelta**; en la recta, cuántos metros faltan) y a la derecha hay un mapa del circuito
   con los 5 autos.
   Al final hay cámara lenta (0,4x): los últimos 2 segundos en caballos y el último en autos, y la cámara se pone horizontal sobre
   la línea de llegada.
7. Al terminar aparece el orden de llegada y cuánto ganó o perdió cada uno.
   La cámara enfoca al ganador y el cuadro de resultados queda a la derecha.
   **Otra carrera (10)** arranca sola a los 10 segundos si nadie la toca.

### Torneo

- Cada jugador empieza con 100 fichas. El que entra con el torneo ya empezado, entra con las
  mismas fichas que el que va último (de los que todavía tienen).
- Si su caballo o auto gana, cobra lo apostado **x4** si fue el único que le apostó, o **x2,5**
  si le apostaron 2 o más (cada uno). Queda fijo al largar. Si sale 2º, se le devuelve lo
  apostado (no gana ni pierde).
- En el resultado se ve cuánto cobró o perdió cada uno y sus fichas antes y después, por
  ejemplo "cobró 250 (+150) · 100 → 250" (apostó 100 y ganó junto con otro),
  "recuperó 100 (+0, salió 2º) · 100 → 100" o "perdió 100 (−100) · 100 → 0".
- Con 0 fichas aparece **"FULANO" PERDIÓ** y queda afuera: ya no hace falta su apuesta para largar.
- Si queda un solo jugador con fichas, ese gana sin llegar a 500.
- El primero que llega a 500 fichas: **"FULANO" GANÓ** y se muestra la tabla de posiciones
  con todos los jugadores en línea y sus fichas. La carrera siguiente empieza un torneo nuevo.

### Caballos

1 Alazán, 2 Zaino, 3 Tordillo, 4 Moro, 5 Bayo, 6 Tobiano, 7 Rosillo, 8 Palomino, 9 Lobuno, 10 Overo.

### Autos

12 autos de 4 modelos, 3 colores de cada uno:

- Golf: 1 Rojo, 5 Rosa, 9 Celeste.
- Sedán blanco: 2 Azul, 6 Blanco, 10 Gris.
- Sedán plateado: 3 Verde, 7 Naranja, 11 Negro.
- Jetta: 4 Amarillo, 8 Violeta, 12 Bordó.

Cada uno lleva su número en las puertas y en el techo. Los faros y las luces traseras brillan,
más de noche.

Las dos tienen gradas con público y música de fondo (4 temas originales,
uno distinto en cada carrera); la de autos además tiene torres de luz y ruido de motores.
El sonido sale por el Bluetooth o los auriculares si están conectados.

**Ajustes (⚙) › Sonido**, para comparar el rendimiento (con *Mostrar FPS* se ve cuál está sonando):

- **Fluid**: todos los sonidos y la música los mezcla FluidSynth en una sola salida de audio, con
  cada auto o caballo del lado que se ve. Usa el plugin
  [runik-fluidsynth-plugin](https://github.com/nextsigner/runik-fluidsynth-plugin), que se descarga
  solo la primera vez. Mientras baja, o si falla, suena el anterior.
- **Anterior**: un reproductor por cada sonido.
- **No**: sin efectos ni música (la voz se apaga aparte).

Si Runik tiene Qt Text to Speech, la cuenta, la largada, las vueltas, el ganador, quién perdió
y quién ganó el torneo se dicen en voz alta. Texto grande, en negrita, blanco sobre fondo negro.
Los botones funcionan con TalkBack.

### En las dos carreras

- **Cielo**: en autos, al azar en cada carrera (día, atardecer, noche o nublado); en caballos, siempre de día (`Cielo.qml`,
  `herramientas/cielo.py`), con la luz y las **sombras** que corresponden.
- **Cámara a bordo** (autos): una vez por carrera (al terminar la primera vuelta), 5 s a
  bordo del que va último (se ven todos adelante). En caballos, la cámara sigue al grupo en
  perspectiva y al final pasa a la meta.
- Los autos tienen **faros** que iluminan la pista y a los de adelante (más fuertes de noche).
- **Historial** de los últimos ganadores (de esta sesión), arriba en la pantalla.
- Caballos: **gateras** que se abren con un golpe metálico y campana, y **terrones** de tierra
  además del polvo. Autos: **grilla** de largada pintada, **humo** de las gomas en las frenadas
  fuertes y **chispas** al pisar los pianos en las curvas (`HumoAutos.qml`).

Hay **relato en vivo** con los nombres: quién toma la punta, quién se asoma, quién pasa al
frente y cómo vienen (en caballos también avisa los últimos 300 metros).

Los avisos de voz se ponen en fila: cada uno espera a que termine el anterior. Si un jugador
cambia su apuesta antes de que se lea, se lee solo la última. La cuenta, la largada y el
ganador se dicen en el momento.

## Preguntas

Tercera opción del menú (**❓ Preguntas**), debajo de las carreras. En su submenú se tildan o
destildan los temas que salen en la ruleta: Matemática, Cultura general, Música, Cine,
Geografía y Niños (fácil, para chicos de 7 a 9 años, con algunas de youtubers como Fede Vigevani) (queda guardado en el celular).

- Se anotan escribiendo **yo** en el grupo; solo juegan los anotados. Después se toca
  **🏁 Comenzar partida**.
- Gira la ruleta (5 vueltas, con sonido de giro y el "tac" del palito en cada clavija) y sale un tema. La voz lee la pregunta y las 4 respuestas, y el bot manda una
  encuesta con A, B, C, D y **Paso**.
- **Matemática** tiene tiempo límite: 30 segundos para sumas, restas y cuadrados, 40 para
  multiplicar y dividir, y 45 para porcentajes. Se cuenta desde que la voz termina de leer;
  avisa a los 10 segundos y, al terminar, se cierra la votación (el que no votó, pasa).
- En los otros temas no hay tiempo: cuando votaron todos quedan **5 segundos** para cambiar el voto
  (si alguien lo cambia, vuelve a 5). **⏹ Cerrar votación** cierra sin esperar.
- Apuesta fija de **20 fichas**: el que acierta cobra **x3** (gana 40), aunque acierten varios;
  el que falla pierde las 20; **Paso** no gasta nada. Torneo igual que en las carreras: se
  empieza con 100, con 0 se queda afuera y el primero que llega a 500 gana.
- **Votos secretos**: mientras se vota, en la tele solo se ve quién ya votó (✔). Lo que eligió cada
  uno aparece al cerrarse la votación. La encuesta de WhatsApp muestra cuántos votos tiene cada
  opción, pero no de quién son (necesita wabot 1.4 en Runik; se destilda en el submenú, en
  **Encuesta sin nombres**).
- Al cerrarse, debajo de cada respuesta aparecen las fotos de perfil de WhatsApp de los que la
  votaron (necesita wabot 1.3 en Runik; si no, o si alguien oculta su
  foto, se ve su inicial). En la tabla, la **✕** echa a un jugador.
- Las preguntas están en `preguntas.js` (Matemática arma una cuenta nueva cada vez). No se
  repiten hasta que salieron todas las de ese tema (queda guardado en el celular, aunque se
  cierre la app). Niños tiene 40, casi todas de youtubers.

## Ajustes

El **engranaje ⚙** de arriba a la derecha abre los ajustes, que quedan guardados en el celular:

- **Calidad de imagen**: baja (la escena se dibuja al 65 % de la resolución de la pantalla, sin
  suavizado de bordes, con sombras más simples y sin los árboles del fondo: más fluido), media
  (al 80 %) o alta (a resolución completa, con más suavizado y sombras de más calidad).
- **Ambiente** (carrera de autos): completo (guardarraíl, gomas, carteles, boxes, banderas, relieve
  en el piso y hojas en los árboles) o liviano, para ganar fluidez.
- **Reflejos** (carrera de autos): la chapa, los vidrios y las llantas reflejan el cielo y la
  pista, con el metal que trae cada modelo. Si baja la fluidez, se apagan.
- **Sombras**, **Partículas** (polvo de los caballos, humo y chispas de los autos), **Música** y
  **Voz** (el relato): sí o no.

## Cómo está hecho

- `main.qml`: el menú (¿caballos o autos?), la carga del juego elegido (con la pantalla
  "Cargando" hasta que el juego dibuja sus primeros cuadros) y la vinculación de
  WhatsApp (el QR); si algo falla, muestra el error para copiarlo.
- `WhatsApp.qml`: arranca wabot (el puente de WhatsApp de Runik, en `127.0.0.1:8081`),
  elige el grupo, manda las encuestas y recibe los votos. Vive en `main.qml`, así sigue igual
  al cambiar de juego. Si Runik estuvo en pausa (ej. por pasar a WhatsApp a escribir *yo*) o wabot
  se reinició, vuelve a leer lo pendiente. En pantalla, **recibidos** cuenta los mensajes y votos
  que llegaron del grupo; lo que escribe wabot se ve con el botón **log**.
- **Caballos**: `CarreraCaballos.qml`, `Caballo.qml`, `caballo/` (mallas y 10 pelajes, con
  `herramientas/stl_a_mesh.py` y `herramientas/pelajes.py`). `herramientas/caballo_rig.py` parte
  cada pata en dos (rodilla y corvejón), separa la cola y hace el jinete. El galope es de 4 tiempos
  con un momento en el aire; al ir despacio (largada y después de la llegada) trotan. Las patas
  avanzan según lo que recorre cada caballo, así los cascos no patinan. El cuerpo se hamaca, el
  cuello hace de contrapeso, la cola ondea y los cascos levantan polvo (`PolvoCaballos.qml`,
  partículas de Qt: si Runik no trae ese módulo, la carrera anda igual sin polvo). El jinete es
  un modelo de Meshy AI parado en pose de T que `herramientas/jinete.py` dobla en posición de
  carrera (agachado, con estribos cortos). La textura es la foto de frente del jinete; de ella
  salen 10 versiones (`caballo/jinete1..10.jpg`) con la chaqueta y el casco de otro color.
  el público y los árboles (`herramientas/publico.py`), `suelo/`.
- **Autos**: `CarreraAutos.qml`, `Auto.qml` y el circuito. Los 4 modelos son de Meshy AI, en
  GLB con su textura. `herramientas/glb_auto.py` los convierte: los lleva a la escala del juego
  (4,6 m de largo), los achica a unos 40.000 triángulos (más 4 ruedas de 3.000) conservando la textura y separa las 4
  ruedas, que giran (`auto/<modelo>/`). De la textura salen `auto/pintura1..12.jpg`, con la
  carrocería pintada del color de cada auto (se cambian solo los píxeles claros y sin color, como
  la pintura, sin tocar ruedas ni ópticas), y `auto/<modelo>/luces.jpg`, solo con faros y luces
  traseras, para que brillen. Para recalcularlo: `python3 herramientas/glb_auto.py carpeta`, con
  `golf.glb`, `sedan_blanco.glb`, `sedan_plateado.glb` y `jetta.glb` en esa carpeta. Circuitos:
  `herramientas/circuito.py` genera los 3. Del Gálvez toma el trazado (puntos marcados a mano
  sobre el plano, con las horquillas un poco abiertas para que entren los 5 carriles) y lo alisa;
  el óvalo y la recta son geométricos. De cada uno genera su parte de `circuito.js` (la línea
  central, la velocidad en cada punto, el camino de la cámara y el minimapa), `pista/<nombre>/`
  (asfalto, líneas, pianos, llegada, gradas y techo), el público, las torres de luz y los árboles.
  Una vuelta del Gálvez mide unos 830 m y la del óvalo unos 600 m, a escala del auto. La recta es
  abierta: tiene pista antes de la largada (para la grilla) y después de la llegada (para frenar),
  y su largo está calculado para que el ganador llegue a los 30 segundos.
  El avance de cada auto se mide sobre la línea central, así que ningún carril tiene ventaja.
  Los autos cambian de carril para pasar: si el de adelante los frena buscan un costado, y a
  veces cambian por gusto. Solo cambian si el carril de al lado está libre (nadie al lado ni
  yendo para ahí); si no pueden pasar, van detrás. Nunca se pisan. Antes de cada curva buscan
  la cuerda: por adentro de la curva se gana terreno y por afuera se pierde (`KC` en
  `circuito.js`), así que ahí se dan los adelantamientos. En una vuelta entera ningún carril
  gana ni pierde, y en las carreras simuladas cada carril de largada ganó cerca del 20 %.
  Los autos frenan en las curvas y aceleran en las rectas (`FV` en `circuito.js`, calculado
  según lo cerrada que es cada curva, con la vuelta durando lo mismo). La cámara sigue un
  camino alisado del circuito (`CX`, `CZ`), así no da tirones en las curvas cerradas.
- `Autodromo.qml`: el circuito y lo que lo rodea, con 5 cielos (día, atardecer, noche, nublado y
  lluvia). Las mallas las arma `herramientas/ambiente.py` en `pista/<circuito>/dia` y `noche` (las de
  noche ya traen "pintada" la luz de las torres) y las texturas, `herramientas/ambiente_texturas.py`.
  Todos los objetos van en una sola malla con una sola textura, para que pesen poco. El ruido de la
  lluvia: `herramientas/lluvia.py`. Si se cambia un trazado: correr `circuito.py`,
  `ambiente_texturas.py`, `reflejos.py` y `ambiente.py`, en ese orden.
- Niveles de detalle: en la carrera los autos usan versiones de 9.000 y 2.600 triángulos con su
  propia textura chica, y el público una versión simple. El modelo completo va solo de cerca y en la
  toma del ganador (bajo el arco, a resolución total, reflejando la tribuna: `cielo/podio_*.hdr`).
  Los hace `herramientas/auto_fino.py` (una sola vez, después de `glb_auto.py`) y
  `herramientas/podio.py`. `herramientas/escena.py` dibuja el circuito en la PC, para probar sin Qt.
- `herramientas/reflejos.py`: lo que reflejan los autos (`cielo/reflejo0..4.hdr`, uno por cielo):
  el cielo con el sol más fuerte que el blanco, y abajo el asfalto, el pasto y los árboles.
- `herramientas/personas.py`: las personas de las gradas (sentadas, con ropa, piel y pelo de
  colores distintos; algunas con los brazos arriba) y los árboles del fondo (redondos y pinos),
  en `gente/`, `fondo/` y las tablas `gradas/*_*.xml` y `fondo/*_*.xml`.
- `herramientas/malla.py`: escribe las mallas `.mesh` (mismo formato que las de los caballos).
- `Fluid.qml`: carga el plugin de FluidSynth y le manda los sonidos. Cada carrera tiene su sonido
  aparte, y solo se carga el elegido: `SonidoAutosFluid.qml` y `SonidoCaballosFluid.qml`, o
  `SonidoAutosAnterior.qml`, `SonidoCaballosAnterior.qml` y `SonidoGiroAnterior.qml` (ruleta).
- `sonidos/turf.sf2`: todos los sonidos y la música en un SoundFont. Lo arma
  `herramientas/soundfont.py`: **si se cambia un sonido o un tema, hay que volver a correrlo**.
- `musica/*.ogg`: 4 temas originales (`herramientas/musica_galope.py`, `herramientas/canciones.py`),
  `sonidos/disparo.wav` (`herramientas/disparo.py`) y `sonidos/motor.wav` (`herramientas/motor.py`),
  todo sin derechos de terceros.
