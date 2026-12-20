import QtQuick
import "preguntas.js" as Banco

// Preguntas: juego de preguntas y respuestas por WhatsApp, para mirar en la tele.
// - Se anotan escribiendo "yo" en el grupo (solo juegan los anotados).
// - Una ruleta elige el tema (de los tildados en el menú) y sale una pregunta.
// - La voz lee la pregunta y las respuestas; el bot manda una encuesta con A, B, C, D y "Paso".
// - Matemática tiene tiempo límite (30 a 45 s según la cuenta, desde que la voz termina de leer);
//   al terminar se cierra la votación y el que no votó queda como si hubiera pasado.
// - Los otros temas no tienen tiempo: cuando votaron todos, quedan 5 segundos para cambiar el voto
//   (si alguien lo cambia, vuelve a 5) y se muestra la respuesta.
// - Apuesta fija: el que acierta cobra la apuesta x multiplicador (aunque acierten varios,
//   cobran todos completo); el que falla la pierde; "Paso" no gasta fichas.
// - Torneo como en las carreras: todos empiezan con 100 fichas; con 0 queda afuera y el
//   primero que llega a 500 gana.
// - En la tele, junto a cada respuesta, las fotos de perfil de los que la votaron (como en la
//   encuesta de WhatsApp; necesita wabot 1.3: si no, o si alguien oculta la foto, su inicial).

Item {
    id: r
    anchors.fill: parent
    property real fs: 20
    property var wa: null
    property var ajustes: null
    property var temas: Banco.temas           // los tildados en el menú
    signal volverMenu()

    // ---------- Reglas ----------
    readonly property int apuesta: 20
    readonly property real multiplicador: 3
    readonly property int fichasInicio: 100
    readonly property int fichasMeta: 500
    readonly property int pausaCierre: 5
    readonly property var letras: ["A", "B", "C", "D"]

    readonly property bool apaisado: width >= height

    // ---------- Estado ----------
    // anotando (antes de comenzar), ruleta, pregunta, respuesta, fin (alguien ganó el torneo)
    property string estado: "anotando"
    property bool partidaIniciada: false
    property bool avisoMandado: false
    property int numeroPregunta: 0
    property int preguntaMandada: 0
    property string tema: ""
    property string pregunta: ""
    property var opciones: []                 // 4 respuestas, ya mezcladas
    property int correcta: -1
    property string encuestaId: ""
    property var opcionesEncuesta: []         // los textos de la encuesta (A) …, Paso)
    property var enLinea: []                  // anotados con "yo"
    property var jugadores: ({})              // nombre -> fichas
    property var votos: ({})                  // nombre -> 0..3, o 4 = Paso
    property var resultados: ({})             // nombre -> cambio de fichas en esta pregunta
    property var usadas: ({})                 // tema -> [índices ya preguntados]
    property string campeon: ""
    property var tabla: []
    property var perdieron: []
    property string aviso: ""
    property int segCierre: -1
    property int segSiguiente: -1
    property int segLimite: 0                 // tiempo para contestar (0 = sin límite; solo Matemática)
    property int segRestan: -1                // -1: todavía no empezó a contar

    readonly property var temasActivos: (temas && temas.length > 0) ? temas : Banco.temas
    readonly property var activos: enLinea.filter(n => fichasDe(n) > 0)
    readonly property var faltanVotar: activos.filter(n => votos[n] === undefined)
    readonly property bool votaronTodos: estado === "pregunta" && encuestaId !== "" && activos.length > 0 && faltanVotar.length === 0
    onVotaronTodosChanged: {
        if (votaronTodos) { segCierre = pausaCierre; cierreTimer.restart(); decir("Votaron todos. Quedan 5 segundos para cambiar") }
        else { cierreTimer.stop(); segCierre = -1 }
    }

    function fichasDe(n) { return jugadores[n] === undefined ? fichasEntrada() : jugadores[n] }
    function fichasEntrada() {
        let v = Object.keys(jugadores).map(n => jugadores[n]).filter(x => x > 0)
        return v.length > 0 ? Math.min.apply(null, v) : fichasInicio
    }
    function apuestaDe(n) { return Math.min(apuesta, fichasDe(n)) }
    // Los votos son secretos hasta que se cierra la votación (no cuando votaron todos: en esos
    // 5 segundos todavía se puede cambiar). Mientras tanto solo se ve quién ya votó.
    readonly property bool votosALaVista: estado === "respuesta" || estado === "fin"
    function votaron(i) { return enLinea.filter(n => votos[n] === i) }
    function foto(n) { return wa && wa.fotoUrl ? wa.fotoUrl(n) : "" }

    // ---------- Voz (igual que en las carreras: en fila, sin cortarse) ----------
    property var voz: null
    property var colaVoz: []
    property double vozLibreDesde: 0
    Component.onCompleted: {
        try { voz = Qt.createQmlObject('import QtTextToSpeech; TextToSpeech { }', r, "voz") } catch (e) { voz = null }
        cargarUsadas()
    }
    function decir(t, urgente, clave) {
        if (!voz || (ajustes && !ajustes.voz)) return
        if (urgente) { colaVoz = []; try { voz.stop() } catch (e) {} ; hablar(t); return }
        let c = colaVoz.slice(), i = clave ? c.findIndex(x => x.clave === clave) : -1
        if (i >= 0) c[i] = { t: t, clave: clave }; else c.push({ t: t, clave: clave || "" })
        colaVoz = c
        siguienteVoz()
    }
    function hablar(t) { try { voz.say(t) } catch (e) {} ; vozLibreDesde = Date.now() + 500 }
    function vozOcupada() {
        if (!voz) return false
        if (colaVoz.length > 0 || Date.now() < vozLibreDesde) return true
        return voz.state === 1 || voz.state === 4
    }
    function siguienteVoz() {
        if (!voz || colaVoz.length === 0) return
        if (Date.now() < vozLibreDesde || voz.state === 1 || voz.state === 4) return
        let c = colaVoz.slice(), x = c.shift()
        colaVoz = c
        hablar(x.t)
    }
    Timer { interval: 150; repeat: true; running: r.colaVoz.length > 0; onTriggered: r.siguienteVoz() }

    // ---------- WhatsApp ----------
    Connections {
        target: r.wa
        function onVoto(de, nombre, encuesta, opciones) { r.alVotar(nombre, encuesta, opciones) }
        function onMensaje(de, nombre, texto) { if (texto.trim().toLowerCase() === "yo") r.anotar(nombre) }
        function onGrupoElegido() { r.avisoMandado = false; r.preguntaMandada = 0 }
    }
    Timer { interval: 1000; repeat: true; running: true; onTriggered: r.mandar() }
    Timer { id: borrarAviso; interval: 6000; onTriggered: r.aviso = "" }
    function mandar() {
        if (!wa || !wa.listo) return
        if (!partidaIniciada) {
            if (avisoMandado) return
            avisoMandado = true
            wa.nuevaRonda()
            wa.enviar("❓ Preguntas: esperando participantes, escribí *yo* para participar")
            return
        }
        if (estado !== "pregunta" || preguntaMandada === numeroPregunta) return
        preguntaMandada = numeroPregunta
        let n = numeroPregunta
        let ops = opciones.map((o, i) => (letras[i] + ") " + o).substring(0, 100))
        ops.push("Paso")
        opcionesEncuesta = ops
        wa.encuesta(("Pregunta " + n + " · " + tema + ": " + pregunta).substring(0, 250), ops,
                    function(id) { if (r.numeroPregunta === n) r.encuestaId = id },
                    !ajustes || ajustes.votosOcultos)
    }
    function anotar(n) {
        if (enLinea.indexOf(n) >= 0) return
        let l = enLinea.slice(); l.push(n); enLinea = l
        if (jugadores[n] === undefined) { let j = Object.assign({}, jugadores); j[n] = fichasEntrada(); jugadores = j }
        decir(n + " se anotó", false, n)
    }
    // ✕ de la tabla: sale del juego (si vuelve a escribir yo, entra como nuevo)
    function sacarJugador(n) {
        enLinea = enLinea.filter(x => x !== n)
        let v = Object.assign({}, votos), j = Object.assign({}, jugadores)
        delete v[n]; delete j[n]
        votos = v; jugadores = j
        decir(n + " salió del juego", false, n)
    }
    function alVotar(n, encuesta, ops) {
        if (estado !== "pregunta" || encuesta === "" || encuesta !== encuestaId) return
        if (enLinea.indexOf(n) < 0) {
            aviso = n + ": escribí yo en el grupo para jugar"
            borrarAviso.restart()
            return
        }
        if (fichasDe(n) <= 0) return
        let v = Object.assign({}, votos)
        let i = ops.length > 0 ? opcionesEncuesta.indexOf(ops[0]) : -1
        if (i < 0) delete v[n]; else v[n] = i
        let cambio = votaronTodos
        votos = v
        if (cambio && votaronTodos) segCierre = pausaCierre          // cambió el voto: otros 5 s
    }

    // ---------- Flujo ----------
    function comenzarPartida() {
        partidaIniciada = true
        decir("¡Comienza la partida!")
        girar()
    }
    property real anguloRuleta: 0
    // clavijas del borde de la ruleta: en cada división entre temas y en el medio (al menos 12
    // en total, para que siempre se oigan los clicks); el palito señalero hace "tac" en cada una
    readonly property int clavijasPorTema: Math.max(1, Math.ceil(12 / temasActivos.length))
    readonly property real pasoClavija: 360 / (temasActivos.length * clavijasPorTema)
    property int ultimaClavija: 0
    onAnguloRuletaChanged: {
        let k = Math.floor(anguloRuleta / pasoClavija)
        if (k === ultimaClavija) return
        ultimaClavija = k
        if (estado === "ruleta") click()
    }
    // el palito se dobla en cada clavija (el "tac" ya viene dentro del sonido de giro)
    function click() { palitoGolpe.restart() }
    // Sonido de giro: un solo archivo por girada, con los clicks ya mezclados en su lugar
    // (la ruleta gira siempre 5 vueltas justas en 4,5 s y para entre dos clavijas, así que los
    // clicks caen siempre igual; ver herramientas/ruleta_sonidos.py). Antes eran efectos
    // sueltos (SoundEffect) y en Android la app se cerraba después de varias giradas.
    property var fluid: null                    // Fluid.qml: con Ajustes › Sonido › Fluid
    readonly property bool giro15: temasActivos.length * clavijasPorTema === 15
    Loader { id: giroAnterior; source: Qt.resolvedUrl("SonidoGiroAnterior.qml"); active: !r.ajustes || r.ajustes.sonido === 1 || (r.ajustes.sonido === 0 && !(r.fluid && r.fluid.listo)) }
    Binding { target: giroAnterior.item; when: giroAnterior.item !== null; property: "giro15"; value: r.giro15 }
    Connections { target: giroAnterior.item; function onEmpezo() { r.arrancarRuleta() } }
    Component.onDestruction: if (fluid) fluid.callar()
    function sonarGiro() {
        // la animación arranca cuando el sonido ya está sonando, así los clicks coinciden
        if (giroAnterior.item) { giroAnterior.item.sonar(); arranqueSinSonido.restart(); return }
        if (ajustes && ajustes.sonido === 0 && fluid) { fluid.volumen(12, 1); fluid.golpe(12, 14, giro15 ? 70 : 69, 0.9) }
        arrancarRuleta()
    }
    // por si el sonido no arranca (o tarda): la ruleta gira igual
    Timer { id: arranqueSinSonido; interval: 700; onTriggered: r.arrancarRuleta() }
    function arrancarRuleta() {
        arranqueSinSonido.stop()
        if (estado !== "ruleta" || animRuleta.running || ruletaArrancada) return
        ruletaArrancada = true
        animRuleta.restart()
    }
    property bool ruletaArrancada: false
    function girar() {
        siguienteTimer.stop(); segSiguiente = -1
        limiteTimer.stop(); segLimite = 0; segRestan = -1
        if (campeon !== "") { jugadores = ({}); campeon = ""; tabla = []; enLinea = enLinea.slice() }
        perdieron = []
        votos = ({}); resultados = ({}); encuestaId = ""; aviso = ""
        if (wa && wa.listo) wa.nuevaRonda()          // borra del grupo la pregunta anterior
        let ts = temasActivos
        let k = Math.floor(Math.random() * ts.length)
        tema = ts[k]
        // para en el medio de dos clavijas del tema elegido, después de 5 vueltas justas: se
        // acomoda antes el ángulo de salida (la ruleta no se ve durante la pregunta)
        let cpt = clavijasPorTema
        let local = (k * cpt + Math.floor(Math.random() * cpt) + 0.5) * pasoClavija
        let fin = 360 * 1000 - local                  // positivo y con el mismo resto
        animRuleta.from = fin - 360 * 5
        animRuleta.to = fin
        anguloRuleta = fin - 360 * 5
        ultimaClavija = Math.floor(anguloRuleta / pasoClavija)
        ruletaArrancada = false
        estado = "ruleta"
        sonarGiro()
        decir("Gira la ruleta", true)
    }
    // preguntas ya hechas, por tema: quedan guardadas en el celular, así no se repiten aunque
    // se salga al menú o se cierre la app, hasta que salieron todas las de ese tema
    function archivoUsadas() { try { return unik.getPath(4) + "/turf_preguntas_usadas.json" } catch (e) { return "" } }
    function cargarUsadas() {
        try { if (unik.fileExist(archivoUsadas())) usadas = JSON.parse(unik.getFile(archivoUsadas())) || ({}) } catch (e) { usadas = ({}) }
    }
    function guardarUsadas() { try { unik.setFile(archivoUsadas(), JSON.stringify(usadas)) } catch (e) {} }
    function armarPregunta() {
        let q
        if (tema === "Matemática" || !Banco.banco[tema]) q = Banco.matematica()
        else {
            let lista = Banco.banco[tema]
            let u = (usadas[tema] || []).slice()
            if (u.length >= lista.length) u = []
            let libres = []
            for (let i = 0; i < lista.length; i++) if (u.indexOf(i) < 0) libres.push(i)
            let i = libres[Math.floor(Math.random() * libres.length)]
            u.push(i)
            let us = Object.assign({}, usadas); us[tema] = u; usadas = us
            guardarUsadas()
            q = lista[i]
        }
        segLimite = q.length > 5 ? q[5] : 0
        segRestan = -1
        let resp = [q[1], q[2], q[3], q[4]]
        for (let i = resp.length - 1; i > 0; i--) { let j = Math.floor(Math.random() * (i + 1)); let t = resp[i]; resp[i] = resp[j]; resp[j] = t }
        pregunta = q[0]
        opciones = resp
        correcta = resp.indexOf(q[1])
        numeroPregunta++
        estado = "pregunta"
        let t = tema + ". " + pregunta
        for (let i = 0; i < 4; i++) t += " " + letras[i] + ": " + resp[i] + "."
        if (segLimite > 0) { t += " Tienen " + segLimite + " segundos."; limiteTimer.restart() }
        decir(t)
    }
    function cerrar() {
        cierreTimer.stop(); segCierre = -1
        limiteTimer.stop()
        if (estado !== "pregunta") return
        let j = Object.assign({}, jugadores), res = {}
        let ganaron = [], fallaron = []
        for (const n of enLinea) {
            let v = votos[n]
            if (v === undefined || v === 4 || fichasDe(n) <= 0) continue
            let a = apuestaDe(n)
            let c = v === correcta ? Math.round(a * multiplicador) - a : -a
            j[n] = Math.max(0, fichasDe(n) + c)
            res[n] = c
            if (c > 0) ganaron.push(n); else fallaron.push(n)
        }
        jugadores = j
        resultados = res
        perdieron = fallaron.filter(n => j[n] <= 0)
        let mejor = ""
        for (const n in j) if (j[n] >= fichasMeta && (mejor === "" || j[n] > j[mejor])) mejor = n
        let conFichas = Object.keys(j).filter(n => j[n] > 0)
        if (mejor === "" && Object.keys(j).length >= 2 && conFichas.length === 1) mejor = conFichas[0]
        campeon = mejor
        if (campeon !== "") tabla = Object.keys(j).map(n => ({ nombre: n, fichas: j[n] })).sort((x, y) => y.fichas - x.fichas)
        estado = campeon !== "" ? "fin" : "respuesta"
        let t = "La respuesta correcta es la " + letras[correcta] + ": " + opciones[correcta] + "."
        t += ganaron.length ? " Acertaron: " + ganaron.join(", ") + "." : " Nadie acertó."
        for (const n of perdieron) t += " " + n + " perdió."
        if (campeon !== "") t += " ¡" + campeon + " ganó el torneo!"
        decir(t)
        segSiguiente = campeon !== "" ? 20 : 10
        siguienteTimer.restart()
    }
    Timer {
        id: cierreTimer
        interval: 1000; repeat: true
        onTriggered: {
            if (!r.votaronTodos) { stop(); r.segCierre = -1; return }
            if (r.segCierre > 0) r.segCierre--
            if (r.segCierre <= 0) r.cerrar()
        }
    }
    // tiempo límite (Matemática): empieza cuando la voz terminó de leer y ya está la encuesta
    Timer {
        id: limiteTimer
        interval: 1000; repeat: true
        onTriggered: {
            if (r.estado !== "pregunta" || r.segLimite <= 0) { stop(); return }
            if (r.segRestan < 0) {
                if (r.vozOcupada() || r.encuestaId === "") return
                r.segRestan = r.segLimite
                return
            }
            if (r.segRestan > 0) r.segRestan--
            if (r.segRestan === 10) r.decir("Quedan 10 segundos")
            if (r.segRestan <= 0) { r.decir("¡Tiempo!", true); r.cerrar() }
        }
    }
    Timer {
        id: siguienteTimer
        interval: 1000; repeat: true
        onTriggered: {
            if (r.segSiguiente > 0) r.segSiguiente--
            if (r.segSiguiente > 0) return
            if (r.vozOcupada()) return            // espera a que termine de leer el resultado
            stop(); r.segSiguiente = -1; r.girar()
        }
    }

    // ---------- Pantalla ----------
    Rectangle { anchors.fill: parent; color: "black" }

    // texto de arriba
    Rectangle {
        id: panelArriba
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        height: colArriba.height + r.SafeArea.margins.top + r.fs
        color: "black"
        Column {
            id: colArriba
            y: r.SafeArea.margins.top + r.fs * 0.5
            x: r.fs * 3; width: parent.width - r.fs * 6
            spacing: r.fs * 0.3
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                color: "white"; font.bold: true; font.pixelSize: r.fs * 1.3
                text: {
                    if (r.estado === "anotando") return "❓ Preguntas · escriban yo en el grupo\n" + (r.enLinea.length ? r.enLinea.length + " anotados · tocá Comenzar partida" : "Todavía no se anotó nadie")
                    if (r.estado === "ruleta") return "Gira la ruleta…"
                    if (r.estado === "pregunta") return r.votaronTodos ? "¡Votaron todos! Se cierra en " + Math.max(0, r.segCierre) + "…  Se puede cambiar el voto"
                                                       : "Voten en la encuesta del grupo" + (r.segLimite > 0 ? (r.segRestan >= 0 ? " · quedan " + r.segRestan + " s" : " · " + r.segLimite + " s para contestar") : "")
                    if (r.estado === "respuesta") return "Respuesta: " + r.letras[r.correcta] + ") " + r.opciones[r.correcta]
                    return "\"" + r.campeon.toUpperCase() + "\" GANÓ"
                }
                Accessible.role: Accessible.StaticText; Accessible.name: text
            }
            Text {
                visible: text !== ""
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                color: "#ffb080"; font.bold: true; font.pixelSize: r.fs
                text: r.aviso !== "" ? r.aviso : (r.estado === "pregunta" && r.faltanVotar.length > 0 ? "Falta que vote: " + r.faltanVotar.join(", ") : "")
                Accessible.role: Accessible.StaticText; Accessible.name: text
            }
        }
    }

    // tabla de jugadores: foto, nombre, fichas, voto, resultado y ✕ para echar
    Rectangle {
        id: tj
        anchors.left: parent.left; anchors.top: panelArriba.bottom
        anchors.leftMargin: r.fs * 0.4 + r.SafeArea.margins.left
        readonly property real pad: r.fs * 0.4
        readonly property real alto: r.fs * 2.2
        readonly property real c0: Math.max(medida.width, r.fs * 6) + alto + pad * 3
        readonly property real c1: r.fs * 4
        readonly property real c2: r.fs * 3.6
        readonly property real c3: r.fs * 3.6
        readonly property real c4: r.fs * 2.4
        width: colTabla.width + 4; height: colTabla.height + 4
        color: "black"; border.color: "white"; border.width: 2
        Column {
            id: medida
            visible: false
            Repeater { model: r.enLinea; delegate: Text { required property string modelData; text: modelData; font.bold: true; font.pixelSize: r.fs } }
        }
        Column {
            id: colTabla
            x: 2; y: 2
            Row {
                Celda { ancho: tj.c0; texto: "Jugador"; titulo: true; izquierda: true }
                Celda { ancho: tj.c1; texto: "Fichas"; titulo: true }
                Celda { ancho: tj.c2; texto: "Voto"; titulo: true }
                Celda { ancho: tj.c3; texto: "+/−"; titulo: true }
                Celda { ancho: tj.c4; texto: ""; titulo: true }
            }
            Repeater {
                model: r.enLinea.slice().sort((a, b) => r.fichasDe(b) - r.fichasDe(a) || a.localeCompare(b))
                delegate: Row {
                    required property string modelData
                    readonly property int fichas: r.fichasDe(modelData)
                    readonly property var voto: r.votos[modelData]
                    readonly property var res: r.resultados[modelData]
                    Rectangle {
                        width: tj.c0; height: tj.alto
                        color: "transparent"; border.color: "#808080"; border.width: 1
                        Row {
                            x: tj.pad; anchors.verticalCenter: parent.verticalCenter
                            spacing: tj.pad
                            Avatar { nombre: modelData; tam: tj.alto - tj.pad; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData; color: fichas <= 0 ? "#ff6060" : "white"
                                font.bold: true; font.pixelSize: r.fs
                            }
                        }
                        Accessible.role: Accessible.Cell; Accessible.name: modelData
                    }
                    Celda { ancho: tj.c1; texto: fichas <= 0 ? "Afuera" : String(fichas); color2: fichas <= 0 ? "#ff6060" : "white" }
                    Celda {
                        ancho: tj.c2
                        texto: voto === undefined ? "—" : !r.votosALaVista ? "✔" : (voto === 4 ? "Paso" : r.letras[voto])
                        color2: (r.estado === "respuesta" || r.estado === "fin") && voto !== undefined && voto < 4
                                ? (voto === r.correcta ? "#80ff80" : "#ff6060") : "white"
                    }
                    Celda {
                        ancho: tj.c3
                        texto: res === undefined ? "—" : (res > 0 ? "+" + res : String(res))
                        color2: res === undefined ? "white" : (res > 0 ? "#80ff80" : "#ff6060")
                    }
                    Celda {
                        ancho: tj.c4; texto: "✕"; color2: "#ff6060"
                        MouseArea { anchors.fill: parent; onClicked: r.sacarJugador(modelData) }
                        Accessible.role: Accessible.Button
                        Accessible.name: "Echar a " + modelData
                        Accessible.onPressAction: r.sacarJugador(modelData)
                    }
                }
            }
            Rectangle {
                visible: r.enLinea.length === 0
                width: tj.c0 + tj.c1 + tj.c2 + tj.c3 + tj.c4; height: tj.alto
                color: "transparent"; border.color: "#808080"; border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: "Escriban yo en el grupo para anotarse"
                    color: "white"; font.bold: true; font.pixelSize: r.fs * 0.8
                    Accessible.role: Accessible.StaticText; Accessible.name: text
                }
            }
        }
    }

    // zona principal: ruleta o pregunta (a la derecha de la tabla, o abajo en vertical)
    Item {
        id: zona
        anchors.left: r.apaisado ? tj.right : parent.left
        anchors.top: r.apaisado ? panelArriba.bottom : tj.bottom
        anchors.right: parent.right
        anchors.bottom: panelAbajo.top
        anchors.margins: r.fs * 0.5

        // ---- ruleta ----
        Item {
            id: ruleta
            visible: r.estado === "ruleta" || r.estado === "anotando"
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height) * 0.92; height: width
            Canvas {
                id: rueda
                anchors.fill: parent
                rotation: r.anguloRuleta
                antialiasing: true
                onWidthChanged: requestPaint()
                property var ts: r.temasActivos
                onTsChanged: requestPaint()
                onPaint: {
                    let c = getContext("2d")
                    c.reset()
                    let n = ts.length, R = width / 2 - 4, seg = 2 * Math.PI / n
                    for (let i = 0; i < n; i++) {
                        let a0 = -Math.PI / 2 + i * seg
                        c.beginPath(); c.moveTo(R + 4, R + 4)
                        c.arc(R + 4, R + 4, R, a0, a0 + seg)
                        c.closePath()
                        c.fillStyle = Banco.colores[ts[i]] || "#404040"; c.fill()
                        c.lineWidth = 4; c.strokeStyle = "white"; c.stroke()
                        c.save()
                        c.translate(R + 4, R + 4)
                        c.rotate(a0 + seg / 2)
                        c.fillStyle = "white"
                        c.font = "bold " + Math.round(R * 0.11) + "px sans-serif"
                        c.textAlign = "right"; c.textBaseline = "middle"
                        c.fillText(ts[i], R - R * 0.08, 0)
                        c.restore()
                    }
                    // clavijas del borde
                    let m = n * r.clavijasPorTema
                    for (let j = 0; j < m; j++) {
                        let a = -Math.PI / 2 + j * 2 * Math.PI / m
                        c.beginPath()
                        c.arc(R + 4 + Math.cos(a) * R * 0.93, R + 4 + Math.sin(a) * R * 0.93, Math.max(3, R * 0.03), 0, 2 * Math.PI)
                        c.fillStyle = "white"; c.fill(); c.lineWidth = 2; c.strokeStyle = "black"; c.stroke()
                    }
                    c.beginPath(); c.arc(R + 4, R + 4, R * 0.12, 0, 2 * Math.PI)
                    c.fillStyle = "black"; c.fill(); c.lineWidth = 4; c.strokeStyle = "white"; c.stroke()
                }
            }
            // palito señalero arriba: se dobla un poco con cada clavija que pasa
            Text {
                id: palito
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.top; anchors.bottomMargin: -height * 0.45
                text: "▼"; color: "white"; font.bold: true; font.pixelSize: ruleta.width * 0.12
                style: Text.Outline; styleColor: "black"
                transformOrigin: Item.Top
                Accessible.ignored: true
                SequentialAnimation {
                    id: palitoGolpe
                    NumberAnimation { target: palito; property: "rotation"; to: -22; duration: 25 }
                    NumberAnimation { target: palito; property: "rotation"; to: 0; duration: 160; easing.type: Easing.OutBack }
                }
            }
            Accessible.role: Accessible.Graphic
            Accessible.name: r.estado === "ruleta" ? "Ruleta girando" : "Ruleta de temas: " + r.temasActivos.join(", ")
        }
        NumberAnimation {
            id: animRuleta
            target: r; property: "anguloRuleta"
            duration: 4500; easing.type: Easing.OutCubic
            onFinished: {
                if (r.estado !== "ruleta") return
                r.decir(r.tema, true)
                esperaTema.restart()
            }
        }
        Timer { id: esperaTema; interval: 1200; onTriggered: if (r.estado === "ruleta") r.armarPregunta() }

        // ---- pregunta y respuestas ----
        Flickable {
            visible: r.estado === "pregunta" || r.estado === "respuesta" || r.estado === "fin"
            anchors.fill: parent
            contentWidth: width; contentHeight: colPregunta.height; clip: true
            Column {
                id: colPregunta
                width: parent.width
                spacing: r.fs * 0.6
                Row {
                    spacing: r.fs * 0.6
                    Rectangle {
                        width: txTema.implicitWidth + r.fs * 1.4; height: txTema.implicitHeight + r.fs * 0.6
                        radius: r.fs * 0.4
                        color: Banco.colores[r.tema] || "#404040"; border.color: "white"; border.width: 2
                        Text { id: txTema; anchors.centerIn: parent; text: r.tema; color: "white"; font.bold: true; font.pixelSize: r.fs * 1.2 }
                        Accessible.role: Accessible.StaticText; Accessible.name: "Tema: " + r.tema
                    }
                    // reloj del tiempo límite (Matemática)
                    Rectangle {
                        visible: r.estado === "pregunta" && r.segLimite > 0
                        width: txReloj.implicitWidth + r.fs * 1.4; height: txTema.implicitHeight + r.fs * 0.6
                        radius: r.fs * 0.4
                        color: "black"
                        border.color: r.segRestan >= 0 && r.segRestan <= 10 ? "#ff6060" : "white"; border.width: 3
                        Text {
                            id: txReloj; anchors.centerIn: parent
                            text: "⏱ " + (r.segRestan >= 0 ? r.segRestan : r.segLimite) + " s"
                            color: r.segRestan >= 0 && r.segRestan <= 10 ? "#ff6060" : "white"
                            font.bold: true; font.pixelSize: r.fs * 1.2
                        }
                        Accessible.role: Accessible.StaticText
                        Accessible.name: r.segRestan >= 0 ? "Quedan " + r.segRestan + " segundos" : r.segLimite + " segundos para contestar"
                    }
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: r.pregunta; color: "white"; font.bold: true; font.pixelSize: r.fs * 1.8
                    Accessible.role: Accessible.Heading; Accessible.name: text
                }
                Grid {
                    id: grilla
                    width: parent.width
                    columns: r.apaisado ? 2 : 1
                    spacing: r.fs * 0.5
                    Repeater {
                        model: 5           // A, B, C, D y Paso
                        delegate: Rectangle {
                            required property int index
                            readonly property bool esPaso: index === 4
                            readonly property bool fin: r.estado === "respuesta" || r.estado === "fin"
                            readonly property var quienes: r.votosALaVista ? r.votaron(index) : []
                            width: (grilla.width - (grilla.columns - 1) * grilla.spacing) / grilla.columns
                            height: Math.max(r.fs * 4.2, colOp.implicitHeight + r.fs)
                            radius: r.fs * 0.5
                            color: fin && index === r.correcta ? "#005020" : "black"
                            border.color: fin && index === r.correcta ? "#80ff80" : (fin && !esPaso && quienes.length > 0 ? "#ff6060" : "white")
                            border.width: fin && index === r.correcta ? 6 : 3
                            Column {
                                id: colOp
                                x: r.fs * 0.6; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - r.fs * 1.2
                                spacing: r.fs * 0.3
                                Text {
                                    width: parent.width; wrapMode: Text.WordWrap
                                    text: esPaso ? "Paso" : r.letras[index] + ")  " + (r.opciones[index] || "")
                                    color: esPaso ? "#c0c0c0" : "white"; font.bold: true; font.pixelSize: r.fs * 1.4
                                }
                                Flow {
                                    width: parent.width; spacing: r.fs * 0.3
                                    visible: quienes.length > 0
                                    Repeater {
                                        model: quienes
                                        delegate: Avatar { required property string modelData; nombre: modelData; tam: r.fs * 2.2 }
                                    }
                                }
                            }
                            Accessible.role: Accessible.StaticText
                            Accessible.name: (esPaso ? "Paso" : r.letras[index] + ": " + (r.opciones[index] || ""))
                                             + (quienes.length ? ". Votaron: " + quienes.join(", ") : "")
                                             + (fin && index === r.correcta ? ". Correcta" : "")
                        }
                    }
                }
                // tabla final del torneo
                Column {
                    visible: r.estado === "fin"
                    width: parent.width; spacing: r.fs * 0.3
                    Text {
                        width: parent.width; horizontalAlignment: Text.AlignHCenter
                        text: "Tabla de posiciones"; color: "#ffd040"; font.bold: true; font.pixelSize: r.fs * 1.2
                        Accessible.role: Accessible.Heading; Accessible.name: text
                    }
                    Repeater {
                        model: r.estado === "fin" ? r.tabla : []
                        delegate: Text {
                            required property var modelData
                            required property int index
                            width: parent.width; horizontalAlignment: Text.AlignHCenter
                            text: (index + 1) + "º  " + modelData.nombre + "  " + modelData.fichas + " fichas"
                            color: "white"; font.bold: true; font.pixelSize: r.fs
                            Accessible.role: Accessible.StaticText; Accessible.name: text
                        }
                    }
                }
            }
        }
    }

    // botones de abajo
    Rectangle {
        id: panelAbajo
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: colAbajo.height + r.fs * 0.5 + r.SafeArea.margins.bottom
        color: "black"
        Column {
            id: colAbajo
            x: r.fs * 0.25; y: r.fs * 0.25
            width: parent.width - r.fs * 3.2
            spacing: r.fs * 0.25
            Flow {
                width: parent.width; spacing: r.fs * 0.3
                BotonP { visible: !r.partidaIniciada; texto: "🏁 Comenzar partida"; onClick: r.comenzarPartida() }
                BotonP {
                    visible: r.estado === "pregunta"
                    texto: "⏹ Cerrar votación"
                    nombre: "Cerrar la votación ya, aunque falte que voten algunos"
                    onClick: r.cerrar()
                }
                BotonP {
                    visible: r.estado === "respuesta" || r.estado === "fin"
                    texto: "▶ Siguiente" + (r.segSiguiente > 0 ? " (" + r.segSiguiente + ")" : "")
                    nombre: "Siguiente pregunta"
                    onClick: r.girar()
                }
                BotonP { texto: "☰ Menú"; nombre: "Volver al menú de juegos"; onClick: r.volverMenu() }
                BotonP { texto: "Salir"; onClick: Qt.quit() }
            }
            Text {
                visible: r.wa !== null
                width: parent.width; wrapMode: Text.WordWrap
                color: "#ffd040"; font.bold: true; font.pixelSize: r.fs * 0.7
                text: r.wa ? r.wa.texto() + "  ·  Apuesta " + r.apuesta + " · acierto x" + r.multiplicador : ""
                Accessible.role: Accessible.StaticText; Accessible.name: text
            }
        }
    }

    // foto de perfil de WhatsApp (o la inicial si no hay)
    component Avatar: Rectangle {
        id: av
        property string nombre: ""
        property real tam: r.fs * 2
        width: tam; height: tam
        radius: tam * 0.18
        color: "#303030"; border.color: "white"; border.width: 2
        clip: true
        Image {
            id: img
            anchors.fill: parent; anchors.margins: 2
            source: r.foto(av.nombre)
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 128; sourceSize.height: 128
            visible: status === Image.Ready
        }
        Text {
            visible: img.status !== Image.Ready
            anchors.centerIn: parent
            text: av.nombre.charAt(0).toUpperCase()
            color: "white"; font.bold: true; font.pixelSize: av.tam * 0.55
        }
        Accessible.ignored: true
    }

    component Celda: Rectangle {
        id: ce
        property real ancho: 50
        property string texto: ""
        property bool titulo: false
        property bool izquierda: false
        property color color2: "white"
        width: ancho; height: tj.alto
        color: titulo ? "#303030" : "transparent"
        border.color: "#808080"; border.width: 1
        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: ce.izquierda ? tj.pad : (parent.width - width) / 2
            text: ce.texto
            color: ce.titulo ? "#ffd040" : ce.color2
            font.bold: true; font.pixelSize: r.fs
            Accessible.ignored: true
        }
        Accessible.role: Accessible.Cell
        Accessible.name: texto
    }

    component BotonP: Rectangle {
        id: b
        property string texto: ""
        property string nombre: texto
        signal click()
        width: tb.implicitWidth + r.fs * 1.4
        height: r.fs * 2.6
        radius: r.fs * 0.4
        color: mb.pressed ? "#404040" : "black"
        border.color: "white"; border.width: 2
        Text { id: tb; anchors.centerIn: parent; text: b.texto; color: "white"; font.bold: true; font.pixelSize: r.fs; Accessible.ignored: true }
        MouseArea { id: mb; anchors.fill: parent; onClicked: b.click() }
        Accessible.role: Accessible.Button
        Accessible.name: b.nombre
        Accessible.onPressAction: b.click()
    }
}
