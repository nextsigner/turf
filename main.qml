import QtQuick
import "preguntas.js" as BancoPreguntas

// Lanzador mínimo (solo QtQuick, para que nunca falle).
// Al iniciar pregunta qué jugar: caballos (CarreraCaballos.qml), autos (CarreraAutos.qml) o
// preguntas (Preguntas.qml, con los temas tildados en su submenú).
// Si la carga falla, Runik no se cierra: el error de QML se muestra acá y se puede copiar.
// Las apuestas son por WhatsApp (WhatsApp.qml): vive acá, así el bot, el grupo y los nombres
// siguen igual al cambiar de juego. Mientras falte vincular el bot, se muestra el QR
// (con Omitir se sigue sin WhatsApp; al volver a abrir turf aparece de nuevo).

Window {
    id: w
    visible: true
    width: Qt.platform.os === 'android' ? Screen.width : 1280
    height: Qt.platform.os === 'android' ? Screen.height : 720
    color: "black"
    title: juego === "autos" ? "Carrera de autos" : (juego === "caballos" ? "Carrera de caballos" : (juego === "preguntas" ? "Preguntas" : "Carreras"))

    property string juego: ""            // "", "caballos", "autos" o "preguntas"
    property string errorCarga: ""
    property bool verLog: false
    property real fs: Math.max(12, Math.min(width, height) * 0.03)
    property var app: null
    property var comp: null

    function mensajes() {
        try {
            let m = qmlErrorLogger.messages
            let L = []
            for (let i = Math.max(0, m.length - 60); i < m.length; i++) {
                let t = String(m[i])
                if (t.indexOf("Failed to start frame") < 0) L.push(t)
            }
            return L.join("\n")
        } catch (e) { return "(no hay registro de mensajes disponible)" }
    }

    function archivo() { return juego === "autos" ? "CarreraAutos.qml" : (juego === "preguntas" ? "Preguntas.qml" : "CarreraCaballos.qml") }

    function elegir(j) { verSubAutos = false; verSubPreguntas = false; juego = j; cargar() }
    // submenú de autos: pista y cielo (-1 = aleatorio en cada carrera); quedan elegidos hasta salir
    property bool verSubAutos: false
    property int pistaAutos: -1
    property int cieloAutos: -1
    property bool forzarVuelco: false
    property int cantidadAutos: 5       // submenú de autos: 3 a 10
    // submenú de preguntas: temas tildados para la ruleta (quedan guardados en el celular)
    property bool verSubPreguntas: false
    property var temasPreguntas: BancoPreguntas.temas.slice()
    function archivoTemas() { try { return unik.getPath(4) + "/turf_preguntas_temas.json" } catch (e) { return "" } }
    function tildarTema(t) {
        let l = temasPreguntas.slice(), i = l.indexOf(t)
        if (i >= 0) l.splice(i, 1); else l.push(t)
        // en el orden de la lista
        temasPreguntas = BancoPreguntas.temas.filter(x => l.indexOf(x) >= 0)
        try { unik.setFile(archivoTemas(), JSON.stringify(temasPreguntas)) } catch (e) {}
    }
    Component.onCompleted: {
        try {
            if (unik.fileExist(archivoTemas())) {
                let l = JSON.parse(unik.getFile(archivoTemas()))
                if (Array.isArray(l)) temasPreguntas = BancoPreguntas.temas.filter(x => l.indexOf(x) >= 0)
            }
        } catch (e) {}
    }
    property int vueltasAutos: 2        // submenú de autos: 2 a 5 (Gálvez y óvalo)   // submenú de autos: que siempre vuelque alguno (Gálvez y óvalo)

    // Carga en 3 pasos, con la pantalla "Cargando" encima. Mientras se crea el juego la app no puede
    // dibujar nada, por eso primero se espera a que esa pantalla ya se vea y recién ahí se empieza.
    // Se saca cuando el juego ya dibujó sus primeros cuadros (en el primero suben a la placa de
    // video los modelos y las texturas, que es lo que más tarda).
    property int faseCarga: 0            // 0 nada, 1 mostrando la pantalla, 2 creando el juego, 3 esperando sus primeros cuadros
    property int cuadrosCarga: 0
    onFaseCargaChanged: cuadrosCarga = 0
    function nombreJuego() { return juego === "autos" ? "Carrera de autos" : (juego === "preguntas" ? "Preguntas" : "Carrera de caballos") }
    FrameAnimation {
        running: w.faseCarga === 1 || w.faseCarga === 3
        onTriggered: {
            w.cuadrosCarga++
            if (w.faseCarga === 1 && w.cuadrosCarga >= 4) Qt.callLater(w.empezarCarga)
            else if (w.faseCarga === 3 && w.cuadrosCarga >= 5) w.faseCarga = 0
        }
    }
    // por si la pantalla no avisa los cuadros: se sigue igual
    Timer { interval: 700; running: w.faseCarga === 1; onTriggered: w.empezarCarga() }
    Timer { interval: 15000; running: w.faseCarga === 3; onTriggered: w.faseCarga = 0 }

    function cargar() {
        errorCarga = ""
        if (app) { app.destroy(); app = null }
        faseCarga = 1
    }
    function empezarCarga() {
        if (faseCarga !== 1) return
        faseCarga = 2
        comp = Qt.createComponent(archivo(), Component.Asynchronous)
        if (comp.status === Component.Loading) comp.statusChanged.connect(crear)
        else crear()
    }
    function crear() {
        let c = comp
        if (faseCarga !== 2 || !c || c.status === Component.Loading) return
        if (c.status === Component.Error) {
            faseCarga = 0
            errorCarga = "Error al compilar " + archivo() + ":\n\n" + c.errorString()
            return
        }
        if (c.status !== Component.Ready) {
            faseCarga = 0
            errorCarga = archivo() + " no quedó lista (estado " + c.status + ")"
            return
        }
        let props = { fs: Qt.binding(function() { return w.fs }), wa: wa, ajustes: ajustes, fluid: fluid }
        if (juego === "preguntas") props.temas = temasPreguntas
        if (juego === "autos") { props.pistaFija = pistaAutos; props.cieloFijo = cieloAutos; props.forzarVuelco = forzarVuelco; props.nAutos = cantidadAutos; props.vueltasElegidas = vueltasAutos }
        let o = c.createObject(contenedor, props)
        if (!o) {
            faseCarga = 0
            errorCarga = "Error al crear " + archivo() + ":\n\n" + c.errorString() + "\n\nMensajes:\n" + mensajes()
            return
        }
        o.volverMenu.connect(w.menu)
        app = o
        faseCarga = 3
    }
    // vuelve a la pantalla de elegir juego
    function menu() {
        if (app) { app.destroy(); app = null }
        errorCarga = ""
        faseCarga = 0
        verLog = false
        juego = ""
    }

    Item {
        id: contenedor
        anchors.fill: parent
    }

    WhatsApp { id: wa }
    // sonido con FluidSynth (solo se carga si está elegido en Ajustes › Sonido)
    Fluid { id: fluid; usar: ajustes.cargados && ajustes.sonido === 0 }
    // al cerrar turf, la pantalla vuelve a su frecuencia normal para las otras apps de Runik
    Component.onDestruction: { try { if (typeof dispositivo !== "undefined" && dispositivo.limitarFps) dispositivo.limitarFps(0) } catch (e) {} }

    // ---------- Ajustes (engranaje arriba a la derecha); quedan guardados en el celular ----------
    QtObject {
        id: ajustes
        property int calidad: 1          // 0 baja, 1 media, 2 alta
        // resolución de la escena 3D, aparte de la calidad: parte de los píxeles reales de la
        // pantalla (con la densidad: en la tele 1080p, 100 % = 1920x1080)
        property int resolucion: 1       // 0: 25 %, 1: 50 %, 2: 75 %, 3: 100 %
        // salida de audio: 0 automática (la decide Android: va a la tele con Smart Connect, al
        // Bluetooth si está conectado), 1 la elige el juego (pantalla externa, Bluetooth, USB)
        property int salidaAudio: 0
        readonly property var escalasRes: [0.25, 0.5, 0.75, 1.0]
        property string resDibujo: ""    // a cuánto se está dibujando (lo pone el juego; se ve junto a los FPS)
        property int sonido: 0           // 0 FluidSynth (Fluid.qml), 1 el anterior (un reproductor por sonido), 2 ninguno
        property bool sombras: true
        property bool ambiente: true     // autos: completo (objetos, relieve, hojas) o liviano
        property bool reflejos: true     // los autos reflejan el cielo y la pista
        property bool particulas: true
        property bool musica: true
        property bool voz: true
        property bool votosOcultos: true  // Preguntas: encuesta de WhatsApp sin los nombres (submenú de Preguntas)
        property bool fps: false         // contador de cuadros por segundo arriba a la izquierda
        property bool limite60: true     // pedirle a Runik la pantalla a 60 Hz (cuadros más parejos)
        property bool cargados: false
        function archivo() { try { return unik.getPath(4) + "/turf_ajustes.json" } catch (e) { return "" } }
        function cargar() {
            try {
                if (unik.fileExist(archivo())) {
                    let d = JSON.parse(unik.getFile(archivo()))
                    if (d.calidad !== undefined) calidad = d.calidad
                    if (d.resolucion !== undefined) resolucion = d.resolucion
                    if (d.salidaAudio !== undefined) salidaAudio = d.salidaAudio
                    if (d.sonido !== undefined) sonido = d.sonido
                    if (d.sombras !== undefined) sombras = d.sombras
                    if (d.ambiente !== undefined) ambiente = d.ambiente
                    if (d.reflejos !== undefined) reflejos = d.reflejos
                    if (d.particulas !== undefined) particulas = d.particulas
                    if (d.musica !== undefined) musica = d.musica
                    if (d.voz !== undefined) voz = d.voz
                    if (d.votosOcultos !== undefined) votosOcultos = d.votosOcultos
                    if (d.fps !== undefined) fps = d.fps
                    if (d.limite60 !== undefined) limite60 = d.limite60
                }
            } catch (e) {}
            cargados = true
            aplicarLimite()
        }
        function guardar() {
            if (!cargados) return
            try { unik.setFile(archivo(), JSON.stringify({ calidad: calidad, resolucion: resolucion, salidaAudio: salidaAudio, sonido: sonido, sombras: sombras, reflejos: reflejos, ambiente: ambiente, particulas: particulas, musica: musica, voz: voz, votosOcultos: votosOcultos, fps: fps, limite60: limite60 })) } catch (e) {}
        }
        onCalidadChanged: guardar()
        onResolucionChanged: guardar()
        onSalidaAudioChanged: guardar()
        onSonidoChanged: guardar()
        onSombrasChanged: guardar()
        onReflejosChanged: guardar()
        onAmbienteChanged: guardar()
        onParticulasChanged: guardar()
        onMusicaChanged: guardar()
        onVozChanged: guardar()
        onVotosOcultosChanged: guardar()
        onFpsChanged: guardar()
        onLimite60Changed: { guardar(); aplicarLimite() }
        // dispositivo.limitarFps viene de Runik (desde dic 2026); si esta versión no lo trae, no hace nada
        function aplicarLimite() {
            try { if (typeof dispositivo !== "undefined" && dispositivo.limitarFps) dispositivo.limitarFps(limite60 ? 60 : 0) } catch (e) {}
        }
        Component.onCompleted: cargar()
    }
    property bool verAjustes: false
    // "Omitir" en la pantalla del QR: seguir sin vincular. No se guarda a propósito: la próxima
    // vez que se abre turf, si sigue sin vincular, el QR aparece de nuevo
    property bool omitirVincular: false

    // botón engranaje
    Rectangle {
        z: 800
        visible: w.errorCarga === "" && !w.verLog
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: contenedor.SafeArea.margins.top + w.fs * 0.3
        anchors.rightMargin: contenedor.SafeArea.margins.right + w.fs * 0.3
        width: w.fs * 2.6; height: width; radius: width / 2
        color: w.verAjustes ? "#ffd040" : "#d0000000"
        border.color: "white"; border.width: 2
        Text {
            anchors.centerIn: parent
            text: "⚙"
            color: w.verAjustes ? "black" : "white"
            font.bold: true; font.pixelSize: w.fs * 1.7
        }
        MouseArea { anchors.fill: parent; onClicked: w.verAjustes = !w.verAjustes }
        Accessible.role: Accessible.Button
        Accessible.name: w.verAjustes ? "Cerrar ajustes" : "Ajustes"
        Accessible.onPressAction: w.verAjustes = !w.verAjustes
    }

    // contador de FPS (se prende en Ajustes › Mostrar FPS): cuadros del último segundo y el
    // peor momento de ese segundo (el cuadro más lento, pasado a FPS), para ver los bajones
    Rectangle {
        id: cuadroFps
        z: 800
        visible: ajustes.fps && w.errorCarga === "" && !w.verLog
        property int fps: 0
        property int minimo: 0
        property int cuadros: 0
        property real acumulado: 0
        property real peor: 0
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: contenedor.SafeArea.margins.top + w.fs * 0.3
        anchors.leftMargin: contenedor.SafeArea.margins.left + w.fs * 0.3
        width: txFps.implicitWidth + w.fs; height: txFps.implicitHeight + w.fs * 0.5
        radius: w.fs * 0.4
        color: "black"; border.color: "white"; border.width: 2
        Text {
            id: txFps
            anchors.centerIn: parent
            text: cuadroFps.fps + " FPS  ·  mín " + cuadroFps.minimo + (ajustes.resDibujo !== "" ? "  ·  " + ajustes.resDibujo : "")
                  + "  ·  " + (ajustes.sonido === 2 ? "Sin sonido" : (ajustes.sonido === 0 && fluid.listo ? "Fluid" : "Anterior"))
            color: "white"; font.bold: true; font.pixelSize: w.fs * 1.1
        }
        FrameAnimation {
            running: cuadroFps.visible
            onRunningChanged: { cuadroFps.cuadros = 0; cuadroFps.acumulado = 0; cuadroFps.peor = 0 }
            onTriggered: {
                cuadroFps.cuadros++
                cuadroFps.acumulado += frameTime
                if (frameTime > cuadroFps.peor) cuadroFps.peor = frameTime
                if (cuadroFps.acumulado >= 1) {
                    cuadroFps.fps = Math.round(cuadroFps.cuadros / cuadroFps.acumulado)
                    cuadroFps.minimo = cuadroFps.peor > 0 ? Math.round(1 / cuadroFps.peor) : 0
                    cuadroFps.cuadros = 0; cuadroFps.acumulado = 0; cuadroFps.peor = 0
                }
            }
        }
        Accessible.role: Accessible.StaticText
        Accessible.name: cuadroFps.fps + " cuadros por segundo"
    }

    // menú de ajustes
    Rectangle {
        z: 790
        visible: w.verAjustes && w.errorCarga === "" && !w.verLog
        anchors.fill: parent
        color: "#c0000000"
        MouseArea { anchors.fill: parent; onClicked: w.verAjustes = false }     // tocar afuera: cerrar
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - w.fs * 2, colAj.implicitWidth + w.fs * 2)
            height: Math.min(parent.height - w.fs * 2, colAj.implicitHeight + w.fs * 2)
            color: "black"; border.color: "white"; border.width: 3; radius: w.fs * 0.6
            MouseArea { anchors.fill: parent }      // que tocar el panel no lo cierre
            Flickable {
                anchors.fill: parent; anchors.margins: w.fs
                contentWidth: colAj.implicitWidth; contentHeight: colAj.implicitHeight; clip: true
                Column {
                    id: colAj
                    width: w.fs * 21             // ancho fijo (Opcion usa el ancho de la columna)
                    spacing: w.fs * 0.6
                    Text {
                        text: "⚙ Ajustes"
                        color: "#ffd040"; font.bold: true; font.pixelSize: w.fs * 1.4
                        Accessible.role: Accessible.Heading; Accessible.name: "Ajustes"
                    }
                    FilaAjuste {
                        titulo: "Calidad de imagen"
                        opciones: ["Baja", "Media", "Alta"]
                        elegida: ajustes.calidad
                        onElegir: (i) => ajustes.calidad = i
                    }
                    FilaAjuste {
                        titulo: "Resolución"
                        opciones: ["25 %", "50 %", "75 %", "100 %"]
                        elegida: ajustes.resolucion
                        onElegir: (i) => ajustes.resolucion = i
                    }
                    FilaAjuste {
                        titulo: "Sonido"
                        opciones: ["Fluid", "Anterior", "No"]
                        elegida: ajustes.sonido
                        onElegir: (i) => ajustes.sonido = i
                    }
                    Text {
                        visible: ajustes.sonido === 0 && text !== ""
                        width: parent.width; wrapMode: Text.WordWrap
                        text: fluid.estado
                        color: fluid.listo ? "#80ff80" : "#ffd040"; font.bold: true; font.pixelSize: w.fs
                        Accessible.role: Accessible.StaticText; Accessible.name: text
                    }
                    FilaAjuste {
                        visible: ajustes.sonido === 1       // (con Fluid la elige siempre Android)
                        titulo: "Salida de audio"
                        opciones: ["Automática", "Elegida por el juego"]
                        elegida: ajustes.salidaAudio
                        onElegir: (i) => ajustes.salidaAudio = i
                    }
                    FilaAjuste { titulo: "Sombras"; opciones: ["Sí", "No"]; elegida: ajustes.sombras ? 0 : 1; onElegir: (i) => ajustes.sombras = (i === 0) }
                    FilaAjuste { titulo: "Ambiente"; opciones: ["Completo", "Liviano"]; elegida: ajustes.ambiente ? 0 : 1; onElegir: (i) => ajustes.ambiente = (i === 0) }
                    FilaAjuste { titulo: "Reflejos"; opciones: ["Sí", "No"]; elegida: ajustes.reflejos ? 0 : 1; onElegir: (i) => ajustes.reflejos = (i === 0) }
                    FilaAjuste { titulo: "Partículas"; opciones: ["Sí", "No"]; elegida: ajustes.particulas ? 0 : 1; onElegir: (i) => ajustes.particulas = (i === 0) }
                    FilaAjuste { titulo: "Música"; opciones: ["Sí", "No"]; elegida: ajustes.musica ? 0 : 1; onElegir: (i) => ajustes.musica = (i === 0) }
                    FilaAjuste { titulo: "Voz"; opciones: ["Sí", "No"]; elegida: ajustes.voz ? 0 : 1; onElegir: (i) => ajustes.voz = (i === 0) }
                    FilaAjuste { titulo: "Límite FPS"; opciones: ["60", "Sin límite"]; elegida: ajustes.limite60 ? 0 : 1; onElegir: (i) => ajustes.limite60 = (i === 0) }
                    FilaAjuste { titulo: "Mostrar FPS"; opciones: ["Sí", "No"]; elegida: ajustes.fps ? 0 : 1; onElegir: (i) => ajustes.fps = (i === 0) }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "Calidad: alta con suavizado de bordes fuerte y sombras finas; media, intermedia; baja, sin suavizado, sombras simples y sin árboles del fondo. Resolución: cuántos píxeles de la pantalla se dibujan en 3D (100 % = la resolución real, más nítido pero más pesado; en el celular conviene 50 %, en la tele 75 o 100 %). Ambiente (autos): completo, con guardarraíl, gomas, carteles, boxes, banderas, relieve en el piso y hojas en los árboles; liviano, sin eso, para ganar fluidez. Reflejos: los autos reflejan el cielo y la pista (más real, algo más pesado). Sonido: Fluid mezcla todo en una sola salida (más liviano); Anterior usa un reproductor por sonido; No apaga los efectos y la música (la voz va aparte). Con Mostrar FPS se ve la resolución a la que dibuja y el sonido que está usando."
                        color: "#c0c0c0"; font.bold: true; font.pixelSize: w.fs * 0.7
                    }
                    Opcion { texto: "Cerrar"; onClick: w.verAjustes = false }
                }
            }
        }
    }

    // ---------- Menú: ¿qué carrera? ----------
    Rectangle {
        visible: w.juego === "" && w.errorCarga === "" && !w.verSubAutos && !w.verSubPreguntas
        anchors.fill: parent
        color: "black"
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - w.fs * 2, w.fs * 26)
            spacing: w.fs * 1.2
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "¿Qué jugamos?"
                color: "white"; font.bold: true; font.pixelSize: w.fs * 1.8
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: wa.texto()
                color: wa.listo ? "#80ff80" : "#ffd040"; font.bold: true; font.pixelSize: w.fs
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Opcion { texto: "🐎  Carrera de caballos"; detalle: "Pista recta de 1700 m"; onClick: w.elegir("caballos") }
            Opcion { texto: "🏎  Carrera de autos"; detalle: "3 circuitos: Gálvez, óvalo y recta · día, atardecer, noche, nublado o lluvia"; onClick: w.verSubAutos = true }
            Opcion { texto: "❓  Preguntas"; detalle: "Ruleta de temas · se responde con encuestas de WhatsApp"; onClick: w.verSubPreguntas = true }
            Opcion { texto: "Salir"; onClick: Qt.quit() }
        }
    }

    // ---------- Submenú de autos: pista (1ª fila) y cielo (2ª fila), cada uno con Aleatorio ----------
    Rectangle {
        visible: w.juego === "" && w.errorCarga === "" && w.verSubAutos
        anchors.fill: parent
        color: "black"
        Flickable {
            anchors.fill: parent
            anchors.topMargin: contenedor.SafeArea.margins.top + w.fs
            anchors.bottomMargin: contenedor.SafeArea.margins.bottom + w.fs
            contentWidth: width; contentHeight: colSub.implicitHeight; clip: true
            Column {
                id: colSub
                x: (parent.width - width) / 2
                width: Math.min(w.width - w.fs * 2, w.fs * 30)
                spacing: w.fs * 1.2
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "🏎  Carrera de autos"
                    color: "white"; font.bold: true; font.pixelSize: w.fs * 1.8
                    Accessible.role: Accessible.Heading; Accessible.name: "Carrera de autos"
                }
                FilaEleccion {
                    titulo: "Pista"
                    opciones: ["🎲 Aleatoria", "Gálvez", "Óvalo", "Recta"]
                    detalles: ["Una distinta en cada carrera", "Autódromo Gálvez", "Óvalo", "Recta, una sola pasada"]
                    elegida: w.pistaAutos + 1
                    onElegir: (i) => w.pistaAutos = i - 1
                }
                FilaEleccion {
                    titulo: "Cielo"
                    opciones: ["🎲 Aleatorio", "Día", "Atardecer", "Noche", "Nublado", "Lluvia"]
                    detalles: ["Uno distinto en cada carrera", "", "", "", "", "Asfalto mojado"]
                    elegida: w.cieloAutos + 1
                    onElegir: (i) => w.cieloAutos = i - 1
                }
                FilaEleccion {
                    titulo: "Cantidad de autos"
                    opciones: ["3", "4", "5", "6", "7", "8", "9", "10"]
                    detalles: ["En la recta, un carril por auto", "", "", "Gálvez y óvalo: largan en grilla de a dos", "", "", "", ""]
                    elegida: w.cantidadAutos - 3
                    onElegir: (i) => w.cantidadAutos = i + 3
                }
                FilaEleccion {
                    // (en la recta no se elige: es una sola pasada)
                    enabled: w.pistaAutos !== 2
                    opacity: enabled ? 1 : 0.35
                    titulo: "Vueltas"
                    opciones: ["2", "3", "4", "5"]
                    detalles: ["Gálvez y óvalo (la recta es una sola pasada)", "", "", ""]
                    elegida: w.vueltasAutos - 2
                    onElegir: (i) => w.vueltasAutos = i + 2
                }
                // casilla con tilde: forzar vuelco
                Rectangle {
                    width: parent.width
                    height: filaVuelco.implicitHeight + w.fs
                    color: "black"; border.color: "white"; border.width: 2; radius: w.fs * 0.4
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: "Forzar vuelco"
                    Accessible.checkable: true
                    Accessible.checked: w.forzarVuelco
                    Accessible.onPressAction: w.forzarVuelco = !w.forzarVuelco
                    Accessible.onToggleAction: w.forzarVuelco = !w.forzarVuelco
                    Row {
                        id: filaVuelco
                        anchors.left: parent.left; anchors.leftMargin: w.fs * 0.6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: w.fs * 0.6
                        Rectangle {
                            width: w.fs * 1.8; height: width
                            anchors.verticalCenter: parent.verticalCenter
                            color: "black"; border.color: w.forzarVuelco ? "#ffd040" : "white"; border.width: 3; radius: w.fs * 0.25
                            Text {
                                anchors.centerIn: parent
                                text: "✔"; visible: w.forzarVuelco
                                color: "#ffd040"; font.bold: true; font.pixelSize: w.fs * 1.4
                            }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text { text: "Forzar vuelco"; color: w.forzarVuelco ? "#ffd040" : "white"; font.bold: true; font.pixelSize: w.fs * 1.2 }
                            Text { text: "Siempre vuelca alguno (solo Gálvez y óvalo)"; color: "#c0c0c0"; font.bold: true; font.pixelSize: w.fs * 0.75 }
                        }
                    }
                    MouseArea { anchors.fill: parent; onClicked: w.forzarVuelco = !w.forzarVuelco }
                }
                Opcion { texto: "▶  Jugar"; onClick: w.elegir("autos") }
                Opcion { texto: "Volver"; onClick: w.verSubAutos = false }
            }
        }
    }

    // ---------- Submenú de preguntas: tildar o destildar los temas de la ruleta ----------
    Rectangle {
        visible: w.juego === "" && w.errorCarga === "" && w.verSubPreguntas
        anchors.fill: parent
        color: "black"
        Flickable {
            anchors.fill: parent
            anchors.topMargin: contenedor.SafeArea.margins.top + w.fs
            anchors.bottomMargin: contenedor.SafeArea.margins.bottom + w.fs
            contentWidth: width; contentHeight: colPreg.implicitHeight; clip: true
            Column {
                id: colPreg
                x: (parent.width - width) / 2
                width: Math.min(w.width - w.fs * 2, w.fs * 30)
                spacing: w.fs * 0.8
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "❓  Preguntas"
                    color: "white"; font.bold: true; font.pixelSize: w.fs * 1.8
                    Accessible.role: Accessible.Heading; Accessible.name: "Preguntas"
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Temas que salen en la ruleta"
                    color: "#ffd040"; font.bold: true; font.pixelSize: w.fs * 1.3
                    Accessible.role: Accessible.Heading; Accessible.name: text
                }
                Repeater {
                    model: BancoPreguntas.temas
                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool tildado: w.temasPreguntas.indexOf(modelData) >= 0
                        width: colPreg.width
                        height: w.fs * 3
                        color: "black"; border.color: "white"; border.width: 2; radius: w.fs * 0.4
                        Row {
                            anchors.left: parent.left; anchors.leftMargin: w.fs * 0.6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: w.fs * 0.6
                            Rectangle {
                                width: w.fs * 1.8; height: width
                                anchors.verticalCenter: parent.verticalCenter
                                color: "black"; border.color: tildado ? "#ffd040" : "white"; border.width: 3; radius: w.fs * 0.25
                                Text {
                                    anchors.centerIn: parent
                                    text: "✔"; visible: tildado
                                    color: "#ffd040"; font.bold: true; font.pixelSize: w.fs * 1.4
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData; color: tildado ? "#ffd040" : "white"
                                font.bold: true; font.pixelSize: w.fs * 1.3
                            }
                        }
                        MouseArea { anchors.fill: parent; onClicked: w.tildarTema(modelData) }
                        Accessible.role: Accessible.CheckBox
                        Accessible.name: modelData
                        Accessible.checkable: true
                        Accessible.checked: tildado
                        Accessible.onPressAction: w.tildarTema(modelData)
                        Accessible.onToggleAction: w.tildarTema(modelData)
                    }
                }
                Text {
                    visible: w.temasPreguntas.length === 0
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Tildá al menos un tema para jugar"
                    color: "#ff8060"; font.bold: true; font.pixelSize: w.fs
                    Accessible.role: Accessible.StaticText; Accessible.name: text
                }
                // casilla con tilde: encuesta sin nombres
                Rectangle {
                    width: parent.width
                    height: filaOcultos.implicitHeight + w.fs
                    color: "black"; border.color: "white"; border.width: 2; radius: w.fs * 0.4
                    Row {
                        id: filaOcultos
                        x: w.fs * 0.6; anchors.verticalCenter: parent.verticalCenter
                        spacing: w.fs * 0.6
                        Rectangle {
                            width: w.fs * 1.8; height: width
                            anchors.verticalCenter: parent.verticalCenter
                            color: "black"; border.color: ajustes.votosOcultos ? "#ffd040" : "white"; border.width: 3; radius: w.fs * 0.25
                            Text {
                                anchors.centerIn: parent
                                text: "✔"; visible: ajustes.votosOcultos
                                color: "#ffd040"; font.bold: true; font.pixelSize: w.fs * 1.4
                            }
                        }
                        Column {
                            width: colPreg.width - w.fs * 3.6
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                text: "Encuesta sin nombres"
                                color: ajustes.votosOcultos ? "#ffd040" : "white"; font.bold: true; font.pixelSize: w.fs * 1.3
                            }
                            Text {
                                id: detalleOcultos
                                width: parent.width; wrapMode: Text.WordWrap
                                text: ajustes.votosOcultos && wa.version !== "" && !wa.puedeOcultar
                                      ? "Este Runik todavía muestra los nombres: actualizá el APK (wabot 1.4)"
                                      : "En WhatsApp no se ve quién votó cada opción"
                                color: "white"; font.bold: true; font.pixelSize: w.fs
                            }
                        }
                    }
                    MouseArea { anchors.fill: parent; onClicked: ajustes.votosOcultos = !ajustes.votosOcultos }
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: "Encuesta sin nombres. " + detalleOcultos.text
                    Accessible.checkable: true
                    Accessible.checked: ajustes.votosOcultos
                    Accessible.onPressAction: ajustes.votosOcultos = !ajustes.votosOcultos
                    Accessible.onToggleAction: ajustes.votosOcultos = !ajustes.votosOcultos
                }
                Opcion {
                    texto: "▶  Jugar"
                    opacity: w.temasPreguntas.length > 0 ? 1 : 0.35
                    onClick: if (w.temasPreguntas.length > 0) w.elegir("preguntas")
                }
                Opcion { texto: "Volver"; onClick: w.verSubPreguntas = false }
            }
        }
    }


    // ---------- Cargando (al elegir un juego, hasta que se ve) ----------
    Rectangle {
        visible: w.faseCarga > 0 && w.errorCarga === ""
        z: 850
        anchors.fill: parent
        color: "black"
        MouseArea { anchors.fill: parent }          // que no se toque lo de atrás
        Accessible.role: Accessible.StaticText
        Accessible.name: "Cargando " + w.nombreJuego() + ". Esperá un momento."
        Column {
            anchors.centerIn: parent
            width: parent.width - w.fs * 2
            spacing: w.fs * 1.4
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: w.juego === "autos" ? "🏎" : (w.juego === "preguntas" ? "❓" : "🐎")
                font.pixelSize: w.fs * 5
                Accessible.ignored: true
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: "Cargando…"
                color: "#ffd040"; font.bold: true; font.pixelSize: w.fs * 3
                Accessible.ignored: true
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: w.nombreJuego()
                color: "white"; font.bold: true; font.pixelSize: w.fs * 2
                Accessible.ignored: true
            }
            // rueda de puntos: con RotationAnimator la mueve el hilo que dibuja, así sigue girando
            // aunque la app esté ocupada creando el juego
            Item {
                id: rueda
                anchors.horizontalCenter: parent.horizontalCenter
                width: w.fs * 5; height: width
                Repeater {
                    model: 8
                    delegate: Rectangle {
                        required property int index
                        readonly property real ang: index * Math.PI / 4
                        width: w.fs * 0.9; height: width; radius: width / 2
                        color: "white"; opacity: 0.15 + 0.85 * index / 7
                        x: rueda.width / 2 + Math.cos(ang) * w.fs * 2 - width / 2
                        y: rueda.height / 2 + Math.sin(ang) * w.fs * 2 - height / 2
                    }
                }
                RotationAnimator on rotation { from: 0; to: 360; duration: 1100; loops: Animation.Infinite; running: w.faseCarga > 0 }
            }
        }
    }

    // ---------- Vincular WhatsApp: QR grande en el medio (o código con el número) ----------
    Rectangle {
        visible: wa.estado === "sin_vincular" && !w.omitirVincular && w.errorCarga === "" && !w.verLog
        z: 900
        anchors.fill: parent
        color: "#e8000000"
        MouseArea { anchors.fill: parent }          // que no se toque lo de atrás
        Flickable {
            anchors.fill: parent; anchors.margins: w.fs
            anchors.topMargin: contenedor.SafeArea.margins.top + w.fs
            contentWidth: width; contentHeight: filaQr.implicitHeight; clip: true
            Flow {
                id: filaQr
                width: parent.width
                spacing: w.fs
                Rectangle {
                    // el QR va sobre blanco para que la cámara lo lea bien
                    width: Math.min(w.height * 0.7, w.width * 0.45, 700); height: width
                    color: "white"
                    Image {
                        anchors.fill: parent; anchors.margins: parent.width * 0.04
                        source: wa.qrUrl; cache: false; smooth: false
                        fillMode: Image.PreserveAspectFit
                        Accessible.role: Accessible.Graphic
                        Accessible.name: "Código QR para vincular WhatsApp"
                    }
                    Text {
                        visible: !wa.hayQr; anchors.centerIn: parent
                        text: "Esperando QR…"; color: "black"; font.bold: true; font.pixelSize: w.fs
                    }
                }
                Column {
                    width: Math.min(w.fs * 18, filaQr.width)
                    spacing: w.fs * 0.6
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "Vincular el WhatsApp del bot"
                        color: "white"; font.bold: true; font.pixelSize: w.fs * 1.4
                        Accessible.role: Accessible.Heading; Accessible.name: text
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "En el celular con el número del bot: WhatsApp › Dispositivos vinculados › Vincular un dispositivo, y escaneá este código."
                        color: "white"; font.bold: true; font.pixelSize: w.fs
                        Accessible.role: Accessible.StaticText; Accessible.name: text
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "O con el número del bot (con código de país, ej. 5491122334455):"
                        color: "#ffd040"; font.bold: true; font.pixelSize: w.fs * 0.9
                        Accessible.role: Accessible.StaticText; Accessible.name: text
                    }
                    Rectangle {
                        width: parent.width; height: w.fs * 2.4
                        color: "black"; border.color: "white"; border.width: 2; radius: w.fs * 0.3
                        TextInput {
                            id: telBot
                            anchors.fill: parent; anchors.margins: w.fs * 0.5
                            verticalAlignment: TextInput.AlignVCenter
                            color: "white"; font.bold: true; font.pixelSize: w.fs * 1.2
                            inputMethodHints: Qt.ImhDialableCharactersOnly
                            Accessible.role: Accessible.EditableText
                            Accessible.name: "Número del bot"
                        }
                    }
                    Opcion { texto: "Pedir código"; onClick: if (telBot.text.trim() !== "") wa.pedirCodigo(telBot.text) }
                    Text {
                        visible: wa.codigo !== ""
                        width: parent.width; wrapMode: Text.WordWrap
                        text: wa.codigo === "…" ? "Pidiendo código…" : "Código: " + wa.codigo + "\nEscribilo en WhatsApp › Dispositivos vinculados › Vincular con el número de teléfono."
                        color: "#80ff80"; font.bold: true; font.pixelSize: w.fs * 1.2
                        Accessible.role: Accessible.StaticText; Accessible.name: text
                    }
                    Opcion { texto: "Salir"; onClick: Qt.quit() }
                    Opcion {
                        texto: "Omitir"
                        detalle: "Seguir sin WhatsApp. La próxima vez se muestra el QR de nuevo"
                        onClick: { telBot.focus = false; w.omitirVincular = true }
                    }
                }
            }
        }
    }

    // una fila del submenú: título arriba y botones grandes que bajan de renglón si no entran (el elegido, amarillo)
    component FilaEleccion: Column {
        id: fe
        property string titulo: ""
        property var opciones: []
        property var detalles: []
        property int elegida: 0
        signal elegir(int i)
        width: parent ? parent.width : 300
        spacing: w.fs * 0.5
        Text {
            text: fe.titulo
            color: "#ffd040"; font.bold: true; font.pixelSize: w.fs * 1.3
            Accessible.role: Accessible.Heading; Accessible.name: fe.titulo
        }
        Flow {
            width: parent.width
            spacing: w.fs * 0.5
            Repeater {
                model: fe.opciones
                delegate: Rectangle {
                    required property int index
                    required property string modelData
                    readonly property bool sel: index === fe.elegida
                    width: txE.implicitWidth + w.fs * 1.6; height: w.fs * 3
                    radius: w.fs * 0.5
                    color: sel ? "#ffd040" : (maE.pressed ? "#303030" : "black")
                    border.color: "white"; border.width: 3
                    Text {
                        id: txE
                        anchors.centerIn: parent
                        text: modelData
                        color: parent.sel ? "black" : "white"
                        font.bold: true; font.pixelSize: w.fs * 1.2
                        Accessible.ignored: true
                    }
                    MouseArea { id: maE; anchors.fill: parent; onClicked: fe.elegir(index) }
                    Accessible.role: Accessible.RadioButton
                    Accessible.checkable: true
                    Accessible.checked: sel
                    Accessible.name: fe.titulo + ": " + modelData + (fe.detalles[index] ? ". " + fe.detalles[index] : "") + (sel ? ", elegida" : "")
                    Accessible.onPressAction: fe.elegir(index)
                }
            }
        }
    }

    // una fila del menú de ajustes: título y botones (el elegido, amarillo)
    component FilaAjuste: Row {
        id: fa
        property string titulo: ""
        property var opciones: []
        property int elegida: 0
        signal elegir(int i)
        spacing: w.fs * 0.5
        Text {
            width: w.fs * 7.5
            anchors.verticalCenter: parent.verticalCenter
            text: fa.titulo
            color: "white"; font.bold: true; font.pixelSize: w.fs
        }
        Repeater {
            model: fa.opciones
            delegate: Rectangle {
                required property int index
                required property string modelData
                width: Math.max(w.fs * 3.6, tx.implicitWidth + w.fs * 1.2); height: w.fs * 2.2
                radius: w.fs * 0.4
                color: index === fa.elegida ? "#ffd040" : "black"
                border.color: "white"; border.width: 2
                Text {
                    id: tx
                    anchors.centerIn: parent
                    text: modelData
                    color: index === fa.elegida ? "black" : "white"
                    font.bold: true; font.pixelSize: w.fs
                }
                MouseArea { anchors.fill: parent; onClicked: fa.elegir(index) }
                Accessible.role: Accessible.RadioButton
                Accessible.name: fa.titulo + ": " + modelData + (index === fa.elegida ? ", elegido" : "")
                Accessible.onPressAction: fa.elegir(index)
            }
        }
    }

    // ---------- Panel de error / registro ----------
    Rectangle {
        visible: w.errorCarga !== "" || w.verLog
        anchors.fill: parent
        anchors.margins: w.fs
        anchors.topMargin: contenedor.SafeArea.margins.top + w.fs
        anchors.bottomMargin: contenedor.SafeArea.margins.bottom + w.fs
        z: 1000
        color: "#f0181010"
        border.color: w.errorCarga !== "" ? "#ff6060" : "#6080ff"
        border.width: 2
        radius: w.fs * 0.5

        Column {
            id: cabErr
            x: w.fs; y: w.fs
            width: parent.width - w.fs * 2
            spacing: w.fs * 0.5
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: w.errorCarga !== "" ? "⚠ La app no pudo cargar. Copiá este texto y pasáselo a Claude:" : "Registro de mensajes de QML"
                color: "white"
                font.pixelSize: w.fs * 0.9
                font.bold: true
            }
            Row {
                spacing: w.fs * 0.5
                Boton { fs: w.fs; texto: "Copiar"; onClick: { try { clipboard.setText(txtErr.text) } catch (e) {} ; txtErr.selectAll(); txtErr.copy() } }
                Boton { fs: w.fs; texto: "Reintentar"; visible: w.juego !== ""; onClick: { w.verLog = false; w.cargar() } }
                Boton { fs: w.fs; texto: "Menú"; onClick: w.menu() }
                Boton { fs: w.fs; texto: "Cerrar"; visible: w.errorCarga === ""; onClick: w.verLog = false }
                Boton { fs: w.fs; texto: "Salir"; onClick: Qt.quit() }
            }
        }
        Flickable {
            anchors.top: cabErr.bottom
            anchors.topMargin: w.fs * 0.5
            anchors.bottom: parent.bottom
            anchors.bottomMargin: w.fs
            x: w.fs
            width: parent.width - w.fs * 2
            contentHeight: txtErr.paintedHeight
            clip: true
            TextEdit {
                id: txtErr
                width: parent.width
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                color: "#ffd0d0"
                font.pixelSize: w.fs * 0.7
                text: w.errorCarga !== "" ? w.errorCarga : (w.verLog ? w.mensajes() : "")
            }
        }
    }

    // Botoncito para ver el registro aunque la app haya cargado
    Rectangle {
        visible: w.juego !== "" && w.errorCarga === "" && !w.verLog && !(typeof ventana !== "undefined" && ventana.pip)
        z: 999
        width: w.fs * 2.2; height: width; radius: width / 2
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: w.fs * 0.4
        anchors.bottomMargin: contenedor.SafeArea.margins.bottom + w.fs * 0.4
        color: "#80202840"
        border.color: "#506080"
        Text { anchors.centerIn: parent; text: "log"; color: "#a0b0d0"; font.pixelSize: w.fs * 0.55; Accessible.ignored: true }
        MouseArea { anchors.fill: parent; onClicked: w.verLog = true }
        Accessible.role: Accessible.Button
        Accessible.name: "Ver registro de mensajes"
        Accessible.onPressAction: w.verLog = true
    }

    // botón grande del menú: texto blanco en negrita sobre negro, borde blanco
    component Opcion: Rectangle {
        id: op
        property string texto: ""
        property string detalle: ""
        signal click()
        width: parent ? parent.width : 300
        height: col.implicitHeight + w.fs * 1.4
        radius: w.fs * 0.5
        color: maO.pressed ? "#303030" : "black"
        border.color: "white"; border.width: 3
        Column {
            id: col
            anchors.centerIn: parent
            width: parent.width - w.fs
            spacing: w.fs * 0.2
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                   text: op.texto; color: "white"; font.bold: true; font.pixelSize: w.fs * 1.4; Accessible.ignored: true }
            Text { visible: op.detalle !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                   text: op.detalle; color: "#ffd040"; font.bold: true; font.pixelSize: w.fs * 0.9; Accessible.ignored: true }
        }
        MouseArea { id: maO; anchors.fill: parent; onClicked: op.click() }
        Accessible.role: Accessible.Button
        Accessible.name: op.texto + (op.detalle !== "" ? ". " + op.detalle : "")
        Accessible.onPressAction: op.click()
    }

    component Boton: Rectangle {
        id: b
        property string texto: ""
        property real fs: 14
        signal click()
        width: t.implicitWidth + fs * 1.4
        height: fs * 2.2
        radius: height / 2
        color: ma.pressed ? "#3a4060" : "#2a3050"
        border.color: "#6070a0"
        Text { id: t; anchors.centerIn: parent; text: b.texto; color: "white"; font.pixelSize: b.fs * 0.8; Accessible.ignored: true }
        MouseArea { id: ma; anchors.fill: parent; onClicked: b.click() }
        Accessible.role: Accessible.Button
        Accessible.name: b.texto
        Accessible.onPressAction: b.click()
    }
}
