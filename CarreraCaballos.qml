import QtQuick
import QtQuick3D
import QtMultimedia

// Carrera de caballos: de 10 caballos, en cada carrera corren 5 elegidos al azar y en
// carriles mezclados. Pista recta con largada (z = 0) y llegada (z = largo).
// Cada caballo cambia de velocidad al azar durante la carrera y tiene un remate final
// propio, así que el ganador sale aleatorio. Las apuestas se hacen por WhatsApp.
// Torneo: cada jugador empieza con 100 fichas; con 0 queda afuera ("PERDIÓ") y el
// primero que llega a 500 gana el torneo ("GANÓ") y se muestra la tabla.
// Si el que apostaste sale 2º, te devuelve lo apostado.
// Apuestas desde un grupo de WhatsApp: en cada carrera se mandan 2 encuestas al grupo
// (a cuál y cuántas fichas) y cada uno vota en las dos desde su celular (WhatsApp.qml,
// que vive en main.qml y usa wabot, el puente que trae Runik).

Item {
    id: r
    anchors.fill: parent
    property real fs: 20
    signal volverMenu()        // main.qml vuelve a la pantalla de elegir juego
    // al salir al menú: soltar el puerto 8080 para que lo use el otro juego

    // ---------- Datos de la carrera ----------
    readonly property real largo: 5100          // unidades de pista (1700 m)
    // duración: el ganador cruza a los 25 s reales = 20 s normales + sus últimos 2 s en
    // cámara lenta a 0,4x (5 s). Un regulador ajusta la velocidad de todo el grupo
    // (sin cambiar quién va adelante) para que el puntero llegue a los 22 s de carrera.
    readonly property real tiempoCarrera: 22
    readonly property real lento: 0.4
    property real tCarrera: 0                   // segundos de carrera (tiempo de juego)
    property real kVel: 1                       // multiplicador de velocidad del regulador
    property real escalaTiempo: 1               // 1 normal, 0.4 cámara lenta
    property real tGanador: -1                  // tCarrera cuando cruzó el ganador
    readonly property real metrosPorUnidad: 1 / 3
    readonly property real velBase: 195         // unidades por segundo (150 * 1.3)
    readonly property var nombres: ["Alazán", "Zaino", "Tordillo", "Moro", "Bayo",
                                    "Tobiano", "Rosillo", "Palomino", "Lobuno", "Overo"]
    readonly property var colores: ["#c8662a", "#6a3a22", "#d8d8d8", "#30343c", "#e0b060",
                                    "#8a4a2a", "#c08070", "#f0d080", "#8a7a60", "#f4f4f4"]
    property var enCarrera: [1, 2, 3, 4, 5]     // número de caballo en cada carril (0..4)
    readonly property int ganadorNum: orden.length > 0 ? enCarrera[orden[0]] : 0
    readonly property int segundoNum: orden.length > 1 ? enCarrera[orden[1]] : 0
    function nombreDe(n) { return nombres[n - 1] }
    function sortear() {
        // 5 de los 10 caballos, en carriles mezclados
        let a = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
        for (let i = a.length - 1; i > 0; i--) { let j = Math.floor(Math.random() * (i + 1)); let t = a[i]; a[i] = a[j]; a[j] = t }
        enCarrera = a.slice(0, 5)
        cielo = 0                                   // caballos: siempre de día
    }

    property string estado: "eligiendo"         // eligiendo, cuenta, carrera, fin
    property int cielo: 0                       // 0 día, 1 atardecer, 2 noche, 3 nublado (Cielo.qml)
    property int cuenta: 3
    property var zs: [-50, -50, -50, -50, -50]  // posición del centro de cada caballo (la nariz está en z + 50)
    property var vs: [0, 0, 0, 0, 0]
    property var fases: [0, 1.3, 2.6, 3.9, 5.2]
    property var orden: []                      // carriles (0..4) en orden de llegada
    property string ranking: ""
    property var posiciones: [1, 2, 3, 4, 5]    // números de caballo, del 1º al 5º

    // ---------- Apuestas (fichas, mientras la app esté abierta) ----------
    property var jugadores: ({})                // nombre -> fichas
    property var apuestas: []                   // {nombre, caballo, monto}
    property var resultados: ({})               // nombre -> {gano, cambio}
    readonly property var montosValidos: [20, 40, 60, 100]   // o "todo" (todas las fichas)
    // Multiplicador: si al ganador le apostó un solo jugador, cobra lo apostado x4; si le
    // apostaron 2 o más, cada uno cobra lo apostado x2,5. Queda fijo al largar.
    property var cuotasCarrera: ({})
    function cuotas() {
        let cuantos = {}
        for (const a of apuestas) cuantos[a.caballo] = (cuantos[a.caballo] || 0) + 1
        let c = {}
        for (const k of enCarrera) c[k] = (cuantos[k] || 0) >= 2 ? 2.5 : 4
        return c
    }
    function cuotaDe(k) { let c = estado === "eligiendo" ? cuotas() : cuotasCarrera; return c[k] || 4 }
    // Historial de esta sesión: los últimos ganadores (el más nuevo primero)
    property var historial: []
    function victorias(k) { let n = 0; for (const h of historial) if (h.numero === k) n++; return n }
    readonly property int fichasMeta: 500
    property string campeon: ""                 // quien llegó a 500 fichas (fin del torneo)
    property var perdieron: []                  // quienes quedaron en 0 en la última carrera
    property var tabla: []                      // {nombre, fichas} ordenada, al haber campeón
    property int segOtra: 10                    // cuenta para la próxima carrera automática
    // Jugadores de esta carrera: los que votaron alguna encuesta de esta carrera y los que
    // apostaron en la anterior (si alguien deja de jugar, deja de esperarse su apuesta desde
    // la carrera siguiente; y "▶ Largar" larga igual sin los que faltan).
    property var enLinea: []
    property var apostaronAntes: []
    // WhatsApp (WhatsApp.qml, lo pasa main.qml): en cada carrera, 2 encuestas en el grupo
    property var wa: null
    property var votoNumero: ({})               // nombre -> número votado
    property var votoMonto: ({})                // nombre -> "20", "40", "60", "100" o "todo"
    property int numeroCarrera: 1
    property int carreraMandada: 0              // última carrera cuyas encuestas se mandaron
    property string encuestaNumero: ""
    property string encuestaFichas: ""
    readonly property var opcionesFichas: ["20", "40", "60", "100", "Todo"]
    property string aviso: ""                   // ej. "Nico: no te alcanzan las fichas"
    // Partida: al abrir el juego el bot pide que se anoten ("escribí yo"); las encuestas y la
    // largada automática empiezan recién con "Comenzar partida". Después se puede sumar gente
    // (escribiendo yo o votando): entra con las fichas del que va último.
    property bool partidaIniciada: false
    property bool avisoMandado: false
    // los que tienen 0 fichas ya no cuentan: quedaron afuera
    readonly property var activosEnLinea: enLinea.filter(n => fichasDe(n) > 0)
    readonly property var faltanApostar: activosEnLinea.filter(n => !apuestas.some(a => a.nombre === n))
    readonly property bool puedeLargar: faltanApostar.length === 0
    // cuando apostaron todos los conectados, larga solo (después de una pausa corta)
    readonly property bool listosTodos: estado === "eligiendo" && activosEnLinea.length > 0 && faltanApostar.length === 0
    onListosTodosChanged: {
        if (listosTodos) { decir("Apostaron todos. Largan en 5 segundos"); empezarPausa() }
        else { largadaAuto.stop(); segLargada = -1 }
    }
    property real metrosFaltan: 1000

    // internos (no hace falta que avisen cambios)
    property var objetivo: [0, 0, 0, 0, 0]
    property var cambio: [0, 0, 0, 0, 0]
    property var remate: [1, 1, 1, 1, 1]
    property var llego: [false, false, false, false, false]

    // cámara
    property real camZ: 0
    readonly property real camMin: width < height ? 340 : 440
    property real camDist: camMin
    property bool camaraMeta: false              // últimos 2 s: cámara horizontal en la meta
    property real camK: 0                        // 0 = sigue al grupo, 1 = en la meta
    property real camFoco: 0                     // 0 = como estaba, 1 = enfocando al ganador (al terminar)
    // ajustes del engranaje (main.qml): calidad 0 baja, 1 media, 2 alta; sombras, partículas, música y voz
    property var ajustes: null
    readonly property int calidad: ajustes ? ajustes.calidad : 1
    readonly property bool musicaOn: ajustes ? ajustes.musica : true
    readonly property var canciones: ["musica/galope.ogg", "musica/cabalgata.ogg", "musica/persecucion.ogg", "musica/fanfarria.ogg"]
    property int cancion: 0

    function carril(i) { return -105 + 52.5 * i }   // el 1 es el más cercano a la cámara

    // ---------- Música de fondo: 4 temas originales, uno distinto en cada carrera ----------
    // (ver herramientas/musica_galope.py y herramientas/canciones.py)
    MediaPlayer {
        id: musica
        source: Qt.resolvedUrl(r.canciones[r.cancion])
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            id: salida
            volume: !r.musicaOn ? 0 : (r.musicaBaja ? 0.08 : ((r.estado === "carrera" || r.estado === "cuenta") ? 0.7 : 0.3))
        }
        Component.onCompleted: { r.elegirSalida(); play() }
    }
    // Salida de audio: si hay un dispositivo Bluetooth (o auriculares) se usa ese.
    // Qt fija la salida al crear el AudioOutput y no sigue sola los cambios de Android,
    // así que se vuelve a elegir cada vez que cambia la lista de dispositivos.
    MediaDevices {
        id: dispositivos
        onAudioOutputsChanged: r.elegirSalida()
        onDefaultAudioOutputChanged: r.elegirSalida()
    }
    property string nombreSalida: ""
    function elegirSalida() {
        let outs = dispositivos.audioOutputs
        let elegido = null
        // 1º pantalla externa (Smart Connect, HDMI, transmisión), 2º Bluetooth, 3º USB. Si no hay
        // ninguna, la salida por defecto del sistema: así Android la manda solo a la pantalla
        // inalámbrica cuando está conectada (antes se elegía a mano otra salida y eso lo forzaba
        // al parlante del celular)
        const prefer = [/hdmi|display|pantalla|cast|remote|submix|wireless|miracast|smart.?connect|\btv\b|televis/i,
                        /bluetooth|a2dp|\bbt\b|buds|airpods|headset|auricular|headphone/i, /usb/i]
        for (const re of prefer) {
            for (let i = 0; i < outs.length && !elegido; i++)
                if (re.test(outs[i].description) || re.test(String(outs[i].id))) elegido = outs[i]
            if (elegido) break
        }
        if (!elegido) elegido = dispositivos.defaultAudioOutput
        let antes = nombreSalida
        if (r.ajustes && r.ajustes.salidaAudio === 0) {
            // automática: no se toca la salida (Android la elige: tele con Smart Connect, Bluetooth…)
            nombreSalida = "automática (sistema)"
            console.warn("[turf] audio por:", nombreSalida, "| disponibles:", outs.map(o => o.description).join(", "))
            return
        }
        salida.device = elegido
        nombreSalida = elegido.description
        console.warn("[turf] audio por:", nombreSalida, "| disponibles:", outs.map(o => o.description).join(", "))
        if (antes !== "" && antes !== nombreSalida && musica.playbackState === MediaPlayer.PlayingState) {
            musica.pause(); musica.play()     // reabrir la salida en el dispositivo nuevo
        }
    }

    // ---------- Gateras: golpe metálico y campana al abrirse (sonidos/gatera.wav) ----------
    MediaPlayer {
        id: sonidoGatera
        source: Qt.resolvedUrl("sonidos/gatera.wav")
        audioOutput: AudioOutput { device: salida.device; volume: 1.0 }
    }
    // puertas de las gateras: 0 cerradas, 1 abiertas (se abren al largar)
    property real puertas: (estado === "carrera" || estado === "fin") ? 1 : 0
    Behavior on puertas { NumberAnimation { duration: 280; easing.type: Easing.OutQuad } }

    // ---------- Galope de cada caballo (ver herramientas/caballos_sonidos.py) ----------
    // Un loop de galope por caballo, acelerado o frenado según su velocidad (así los cascos van al
    // ritmo del tranco) y más fuerte cuanto más cerca de la cámara.
    Instantiator {
        id: galopes
        model: 5
        delegate: MediaPlayer {
            id: gp
            required property int index
            readonly property real vel: r.vs[index] * (r.estado === "carrera" ? r.kVel : 1)
            readonly property bool anda: (r.estado === "carrera" || r.estado === "fin") && vel > 15
            source: Qt.resolvedUrl("sonidos/galope.wav")
            loops: MediaPlayer.Infinite
            pitchCompensation: false
            playbackRate: Math.round(Math.max(0.3, Math.min(2.2, vel / r.velBase)) * 20) / 20
            onAndaChanged: { if (anda) { play(); if (duration > 0) position = Math.floor(Math.random() * duration) } else stop() }
            audioOutput: AudioOutput {
                device: salida.device
                volume: {
                    let d = Math.hypot(r.carril(gp.index) - camara.position.x, r.zs[gp.index] - camara.position.z)
                    return (0.12 + 0.55 * Math.max(0, Math.min(1, 1 - d / 900))) * Math.min(1, gp.vel / 80)
                }
            }
        }
    }
    // ---------- En la gatera (apuestas abiertas): de vez en cuando uno relincha y se para en dos patas ----------
    property var parados: [0, 0, 0, 0, 0]
    property real tPataleo: 0
    property int relinchando: -1
    property real tRelincho: 0
    MediaPlayer {
        id: relincho
        property real vol: 0.8
        audioOutput: AudioOutput { device: salida.device; volume: relincho.vol }
    }
    Timer {
        id: proxRelincho
        running: r.estado === "eligiendo" && r.relinchando < 0
        interval: 2500
        onRunningChanged: if (running) interval = 2000 + Math.random() * 3500
        onTriggered: {
            let i = Math.floor(Math.random() * 5)
            r.relinchando = i; r.tRelincho = 0
            relincho.source = Qt.resolvedUrl("sonidos/relincho" + (1 + Math.floor(Math.random() * 4)) + ".wav")   // (del video que pasó Ricardo)
            let d = Math.hypot(r.carril(i) - camara.position.x, r.zs[i] - camara.position.z)
            relincho.vol = 0.35 + 0.55 * Math.max(0, Math.min(1, 1 - d / 900))
            relincho.stop(); relincho.play()
        }
    }
    // se para (0,45 s), se queda pataleando (0,9 s) y baja (0,55 s)
    FrameAnimation {
        running: r.relinchando >= 0 || Math.max.apply(null, r.parados) > 0
        onTriggered: {
            let dt = Math.min(frameTime, 0.05), p = r.parados.slice()
            r.tPataleo += dt
            for (let i = 0; i < 5; i++) {
                let obj = 0
                if (i === r.relinchando) {
                    r.tRelincho += dt / 5
                    let t = r.tRelincho * 5
                    obj = t < 0.45 ? t / 0.45 : (t < 1.35 ? 1 : Math.max(0, 1 - (t - 1.35) / 0.55))
                    if (t > 1.9 || r.estado !== "eligiendo") { r.relinchando = -1; obj = 0 }
                    p[i] = obj * obj * (3 - 2 * obj)
                } else p[i] = Math.max(0, p[i] - dt * 3)
            }
            r.parados = p
        }
    }

    // ---------- Disparo de largada (ver herramientas/disparo.py) ----------
    // Al disparar, la música baja casi a cero 1,5 s para que el tiro se oiga bien fuerte.
    property bool musicaBaja: false
    Timer { id: subirMusica; interval: 1500; onTriggered: r.musicaBaja = false }
    MediaPlayer {
        id: disparo
        source: Qt.resolvedUrl("sonidos/disparo.wav")
        audioOutput: AudioOutput { device: salida.device; volume: 1.0 }
    }

    // ---------- Voz (si Runik tiene Qt Text to Speech) ----------
    property var voz: null
    Component.onCompleted: {
        try { voz = Qt.createQmlObject('import QtTextToSpeech; TextToSpeech { }', r, "voz") } catch (e) { voz = null }
        sortear()
    }

    // todos los jugadores del torneo (los que apostaron alguna vez y los conectados), con sus fichas
    function tablaEnVivo() {
        let nombres = Object.keys(jugadores)
        for (const n of enLinea) if (nombres.indexOf(n) < 0) nombres.push(n)
        return nombres.map(n => ({ nombre: n, fichas: fichasDe(n), enLinea: enLinea.indexOf(n) >= 0 }))
                      .sort((a, b) => b.fichas - a.fichas || a.nombre.localeCompare(b.nombre))
    }
    function fichasDe(nombre) {
        if (jugadores[nombre] === undefined) return fichasEntrada()
        return jugadores[nombre]
    }
    // con cuántas fichas entra un jugador nuevo: 100 al empezar el torneo; si entra ya empezado,
    // con las mismas que el que va último (de los que todavía tienen fichas)
    function fichasEntrada() {
        let v = Object.keys(jugadores).map(n => jugadores[n]).filter(x => x > 0)
        return v.length > 0 ? Math.min.apply(null, v) : 100
    }
    // botón ✕ de la tabla: sacar a un jugador que se desconectó (deja de esperarse su apuesta
    // y sale del torneo; si vuelve a votar, entra como nuevo)
    function sacarJugador(n) {
        enLinea = enLinea.filter(x => x !== n)
        apostaronAntes = apostaronAntes.filter(x => x !== n)
        apuestas = apuestas.filter(a => a.nombre !== n)
        let vn = Object.assign({}, votoNumero), vm = Object.assign({}, votoMonto), j = Object.assign({}, jugadores)
        delete vn[n]; delete vm[n]; delete j[n]
        votoNumero = vn; votoMonto = vm; jugadores = j
        decir(n + " salió del juego", false, n)
    }

    // ---------- Apuestas por WhatsApp ----------
    Connections {
        target: r.wa
        function onVoto(de, nombre, encuesta, opciones) { r.alVotar(nombre, encuesta, opciones) }
        function onGrupoElegido() { r.carreraMandada = 0; r.avisoMandado = false }
        function onMensaje(de, nombre, texto) { if (texto.trim().toLowerCase() === "yo") r.anotar(nombre) }
    }
    Timer {
        // cuando WhatsApp está listo y hay carrera nueva: mandar las 2 encuestas
        interval: 1000; repeat: true; running: true
        onTriggered: r.mandarEncuestas()
    }
    Timer { id: borrarAviso; interval: 6000; onTriggered: r.aviso = "" }
    function mandarEncuestas() {
        if (!wa || !wa.listo) return
        if (!partidaIniciada) {
            // antes de empezar: un solo aviso para anotarse (borra lo que haya quedado de antes)
            if (avisoMandado) return
            avisoMandado = true
            wa.nuevaRonda()
            wa.enviar("🏁 Esperando participantes, escribí *yo* para participar")
            return
        }
        if (estado !== "eligiendo" || carreraMandada === numeroCarrera) return
        carreraMandada = numeroCarrera
        encuestaNumero = ""; encuestaFichas = ""
        let corren = enCarrera.slice().sort((a, b) => a - b).map(k => k + " " + nombreDe(k))
        let n = numeroCarrera
        wa.nuevaRonda()          // borra del grupo las encuestas de la carrera anterior
        wa.encuesta("Carrera " + n + " · ¿A qué caballo apostás?", corren, function(id) { if (r.numeroCarrera === n) r.encuestaNumero = id })
        wa.encuesta("Carrera " + n + " · ¿Cuántas fichas?", opcionesFichas, function(id) { if (r.numeroCarrera === n) r.encuestaFichas = id })
    }
    // alguien escribió "yo": queda en la lista de jugadores (con las fichas de entrada)
    function anotar(n) {
        if (enLinea.indexOf(n) >= 0) return
        let l = enLinea.slice(); l.push(n); enLinea = l
        if (jugadores[n] === undefined) { let j = Object.assign({}, jugadores); j[n] = fichasEntrada(); jugadores = j }
        decir(n + " se anotó", false, n)
    }
    function comenzarPartida() {
        partidaIniciada = true
        carreraMandada = 0          // manda ya las encuestas de esta carrera
        decir("¡Comienza la partida!")
    }
    function alVotar(n, encuesta, opciones) {
        if (estado !== "eligiendo" || !partidaIniciada) return
        if (encuesta === "" || (encuesta !== encuestaNumero && encuesta !== encuestaFichas)) return   // de otra carrera
        if (enLinea.indexOf(n) < 0) { let l = enLinea.slice(); l.push(n); enLinea = l }
        if (jugadores[n] === undefined) { let j = Object.assign({}, jugadores); j[n] = fichasEntrada(); jugadores = j }
        let vn = Object.assign({}, votoNumero), vm = Object.assign({}, votoMonto)
        let op = opciones.length > 0 ? opciones[0] : ""
        if (encuesta === encuestaNumero) { if (op === "") delete vn[n]; else vn[n] = parseInt(op) }
        else { if (op === "") delete vm[n]; else vm[n] = (op === "Todo") ? "todo" : op }
        votoNumero = vn; votoMonto = vm
        if (vn[n] === undefined || vm[n] === undefined) {
            // le falta votar una de las dos: si tenía apuesta, se la saca
            if (apuestas.some(a => a.nombre === n)) apuestas = apuestas.filter(a => a.nombre !== n)
            return
        }
        let res = api({ ruta: "/api/apostar", metodo: "POST", json: { nombre: n, caballo: vn[n], monto: vm[n] } })
        if (!res.cuerpo.ok) {
            apuestas = apuestas.filter(a => a.nombre !== n)
            aviso = n + ": " + res.cuerpo.mensaje
            borrarAviso.restart()
            decir(aviso, false, n)
        }
    }

    function api(p) {
        if (p.ruta === "/api/apostar" && p.metodo === "POST") {
            let d = p.json || {}
            let n = String(d.nombre || "").trim().substring(0, 20)
            let c = parseInt(d.caballo)
            if (estado !== "eligiendo") return { cuerpo: { ok: false, mensaje: "Las apuestas están cerradas." } }
            if (n === "") return { estado: 400, cuerpo: { ok: false, mensaje: "Falta el nombre." } }
            if (enCarrera.indexOf(c) < 0) return { estado: 400, cuerpo: { ok: false, mensaje: "Ese caballo no corre en esta carrera." } }
            let j = Object.assign({}, jugadores)
            if (j[n] === undefined) j[n] = fichasEntrada()        // 100, o las del último si el torneo ya empezó
            if (j[n] <= 0) return { cuerpo: { ok: false, mensaje: "Perdiste todas tus fichas: quedaste afuera de este torneo." } }
            let m = (d.monto === "todo") ? j[n] : parseInt(d.monto)
            if (montosValidos.indexOf(m) < 0 && m !== j[n]) return { estado: 400, cuerpo: { ok: false, mensaje: "Monto inválido." } }
            if (m > j[n]) return { cuerpo: { ok: false, mensaje: "No te alcanzan las fichas (tenés " + j[n] + ")." } }
            jugadores = j
            let nueva = apuestas.filter(a => a.nombre !== n)
            nueva.push({ nombre: n, caballo: c, monto: m })
            apuestas = nueva
            decir(n + " apostó " + m + " al " + c, false, n)     // si cambia la apuesta, reemplaza el aviso pendiente
            if (listosTodos && segLargada >= 0) { segLargada = pausaLargada; esperaVoz = 0 }   // corrigió: otros 5 s
            return { cuerpo: { ok: true, mensaje: "Apostaste " + m + " fichas al " + c + " " + nombreDe(c) + ".", fichas: j[n] } }
        }
        return { estado: 404, cuerpo: { ok: false, mensaje: "Ruta desconocida" } }
    }

    function liquidar() {
        if (orden.length === 0) return
        let j = Object.assign({}, jugadores), res = {}
        for (const a of apuestas) {
            let gano = a.caballo === ganadorNum
            let segundo = !gano && a.caballo === segundoNum
            // gana: cobra lo apostado x4 (solo) o x2,5 (si le apostaron 2 o más); 2º: se le devuelve
            // lo apostado (no gana ni pierde); si no, lo pierde
            let cambio = gano ? Math.round(a.monto * (cuotasCarrera[a.caballo] || 4)) - a.monto : (segundo ? 0 : -a.monto)
            let antes = fichasDe(a.nombre)
            j[a.nombre] = Math.max(0, antes + cambio)
            res[a.nombre] = { gano: gano, segundo: segundo, cambio: cambio, antes: antes, despues: j[a.nombre] }
        }
        jugadores = j
        resultados = res
        let hist = [{ numero: ganadorNum, nombre: nombreDe(ganadorNum), color: colores[ganadorNum - 1], cuota: cuotasCarrera[ganadorNum] || 4 }].concat(historial)
        historial = hist.slice(0, 20)
        // quienes quedaron en 0 fichas: PERDIÓ (ya no hace falta su apuesta para largar)
        perdieron = apuestas.filter(a => j[a.nombre] <= 0).map(a => a.nombre)
        // el que llegó a 500 (si llegan varios, el que más tiene): GANÓ el torneo
        let mejor = ""
        for (const n in j) if (j[n] >= fichasMeta && (mejor === "" || j[n] > j[mejor])) mejor = n
        // o si queda un solo jugador con fichas (de 2 o más que jugaron el torneo), gana ese
        let conFichas = Object.keys(j).filter(n => j[n] > 0)
        if (mejor === "" && Object.keys(j).length >= 2 && conFichas.length === 1) mejor = conFichas[0]
        campeon = mejor
        if (campeon !== "") {
            let nombresT = enLinea.slice()
            for (const a of apuestas) if (nombresT.indexOf(a.nombre) < 0) nombresT.push(a.nombre)
            tabla = nombresT.map(n => ({ nombre: n, fichas: fichasDe(n) })).sort((x, y) => y.fichas - x.fichas)
        }
    }
    // Voz con lista de espera: cada aviso espera a que termine el anterior, así no se cortan.
    // urgente (cuenta, largada, ganador): borra la lista y habla ya.
    // clave: si ya hay un aviso pendiente con la misma clave (ej. el mismo jugador), se reemplaza.
    property var colaVoz: []
    property double vozLibreDesde: 0
    function decir(t, urgente, clave) {
        if (!voz || (ajustes && !ajustes.voz)) return
        if (urgente) {
            colaVoz = []
            try { voz.stop() } catch (e) {}
            hablar(t)
            return
        }
        let c = colaVoz.slice(), i = clave ? c.findIndex(x => x.clave === clave) : -1
        if (i >= 0) c[i] = { t: t, clave: clave }; else c.push({ t: t, clave: clave || "" })
        colaVoz = c
        siguienteVoz()
    }
    function hablar(t) {
        try { voz.say(t) } catch (e) {}
        vozLibreDesde = Date.now() + 500       // le da tiempo a pasar a "hablando"
    }
    // estados de TextToSpeech: 0 listo, 1 hablando, 2 pausa, 3 error, 4 sintetizando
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

    // ---------- Flujo del juego ----------
    function reiniciar() {
        otraTimer.stop(); largadaAuto.stop(); segLargada = -1
        if (campeon !== "") {
            // torneo nuevo: todos vuelven a empezar con 100 fichas
            jugadores = ({}); campeon = ""; tabla = []
        }
        perdieron = []
        apostaronAntes = apuestas.map(a => a.nombre)
        enLinea = apostaronAntes.filter(n => fichasDe(n) > 0)
        votoNumero = ({}); votoMonto = ({}); aviso = ""
        encuestaNumero = ""; encuestaFichas = ""
        numeroCarrera++
        sortear()
        cancion = (cancion + 1) % canciones.length
        musica.play()
        zs = [-50, -50, -50, -50, -50]
        vs = [0, 0, 0, 0, 0]
        orden = []
        posiciones = [1, 2, 3, 4, 5]
        apuestas = []
        resultados = ({})
        llego = [false, false, false, false, false]
        ranking = ""
        metrosFaltan = largo * metrosPorUnidad
        camZ = 0; camDist = camMin;
        camaraMeta = false; camK = 0; camFoco = 0
        tCarrera = 0; kVel = 1; escalaTiempo = 1; tGanador = -1
        estado = "eligiendo"
    }
    // Pausa antes de largar: cuando apostaron todos, 5 segundos para que alguien pueda corregir
    // su apuesta (si alguien la cambia, vuelve a 5). Si la voz todavía está leyendo apuestas,
    // espera a que termine (hasta 8 segundos más).
    readonly property int pausaLargada: 5
    property int segLargada: -1                 // segundos que faltan para largar solo (-1 = no)
    property int esperaVoz: 0
    function empezarPausa() { segLargada = pausaLargada; esperaVoz = 0; largadaAuto.restart() }
    Timer {
        id: largadaAuto
        interval: 1000; repeat: true
        onTriggered: {
            if (!r.listosTodos) { stop(); r.segLargada = -1; return }
            if (r.segLargada > 0) r.segLargada--
            if (r.segLargada > 0) return
            if (r.vozOcupada() && r.esperaVoz < 8) { r.esperaVoz++; return }
            stop(); r.segLargada = -1; r.largar()
        }
    }

    // forzar: largar aunque falte que alguien apueste (botón "▶ Largar"); el que no apostó no juega esta carrera
    function largar(forzar) {
        largadaAuto.stop(); segLargada = -1
        if (!puedeLargar && !forzar) {
            decir("Falta que apueste " + faltanApostar.join(", "))
            return
        }
        for (let i = 0; i < 5; i++) {
            objetivo[i] = velBase * (0.85 + 0.3 * Math.random())
            cambio[i] = 0.3 + Math.random()
            remate[i] = 0.92 + 0.25 * Math.random()
        }
        relatoReiniciar()
        cuotasCarrera = cuotas()
        cuenta = 3
        estado = "cuenta"
        decir("3", true)
        reloj.restart()
    }
    Timer {
        id: reloj
        interval: 1000
        repeat: true
        onTriggered: {
            r.cuenta--
            if (r.cuenta > 0) { r.decir(String(r.cuenta), true) }
            else { stop(); r.musicaBaja = true; subirMusica.restart(); disparo.stop(); disparo.play(); sonidoGatera.stop(); sonidoGatera.play(); r.estado = "carrera"; r.decir("¡Largaron!", true) }
        }
    }

    function paso(dtReal) {
        // cámara lenta: desde que el puntero está a 2 s de la meta hasta un poco después de que cruza
        let objetivoEsc = (camaraMeta && (tGanador < 0 || tCarrera - tGanador < 0.6)) ? lento : 1
        escalaTiempo += (objetivoEsc - escalaTiempo) * Math.min(1, dtReal * (objetivoEsc < 1 ? 12 : 3))
        let dt = dtReal * escalaTiempo
        tCarrera += dt
        let z = zs.slice(), v = vs.slice(), f = fases.slice()
        // regulador: que el puntero llegue a los 22 s de carrera
        if (tCarrera > 3 && orden.length === 0) {
            let li = 0
            for (let i = 1; i < 5; i++) if (z[i] > z[li]) li = i
            let necesita = (largo - (z[li] + 50)) / Math.max(0.3, tiempoCarrera - tCarrera)
            let kObj = Math.min(1.5, Math.max(0.6, necesita / Math.max(v[li], 1)))
            kVel += (kObj - kVel) * Math.min(1, dt * 2)
        }
        let o = orden
        for (let i = 0; i < 5; i++) {
            let meta
            if (!llego[i]) {
                cambio[i] -= dt
                if (cambio[i] <= 0) {
                    objetivo[i] = velBase * (0.82 + 0.36 * Math.random())
                    cambio[i] = 0.5 + Math.random()
                }
                meta = objetivo[i] * ((z[i] + 50) > largo * 0.7 ? remate[i] : 1)
            } else {
                meta = 0
            }
            v[i] += (meta - v[i]) * Math.min(1, dt * (llego[i] ? 0.8 : 1.2))
            z[i] += v[i] * kVel * dt
            f[i] += dt * (v[i] * kVel / velBase) * 2 * Math.PI * 2.08   // 1.6 trancos/s * 1.3
            if (!llego[i] && z[i] + 50 >= largo) {
                llego[i] = true
                o = o.concat([i])
                if (o.length === 1) tGanador = tCarrera
                if (o.length === 1) decir("¡Ganó el número " + enCarrera[i] + ", " + nombreDe(enCarrera[i]) + "!", true)
            }
        }
        zs = z; vs = v; fases = f
        if (o.length !== orden.length) orden = o

        // posiciones en vivo
        let idx = [0, 1, 2, 3, 4]
        let llegados = orden
        idx.sort(function(a, b) {
            let la = llegados.indexOf(a), lb = llegados.indexOf(b)
            if (la >= 0 && lb >= 0) return la - lb
            if (la >= 0) return -1
            if (lb >= 0) return 1
            return z[b] - z[a]
        })
        let txt = []
        for (let k = 0; k < 5; k++) txt.push((k + 1) + "º " + enCarrera[idx[k]])
        ranking = txt.join("  ")
        let pn = idx.map(i => enCarrera[i])
        if (pn.join() !== posiciones.join()) posiciones = pn       // así la tabla no se recalcula en cada cuadro
        relatar(idx, z, 35, dt)
        let punta = Math.max.apply(null, z) + 50
        metrosFaltan = Math.round(Math.max(0, (largo - punta) * metrosPorUnidad) / 5) * 5    // de a 5 m: el texto no cambia en cada cuadro
        if (!relUltimos && orden.length === 0 && metrosFaltan < 300) {
            relUltimos = true
            decir("¡Últimos 300 metros! Adelante " + nombreDe(posiciones[0]), false, "relato")
        }

        // cámara: sigue al grupo y se aleja si se estiran
        let mx = Math.max.apply(null, z), mn = Math.min.apply(null, z)
        let centro = Math.min(largo, (mx + mn) / 2)
        let separacion = mx - mn
        camZ += (centro - camZ) * Math.min(1, dtReal * 2)
        camDist += (Math.max(camMin, separacion * 1.0 + 300) - camDist) * Math.min(1, dtReal * 1.5)

        // últimos 2 segundos: la cámara se va a la línea de llegada, horizontal
        if (!camaraMeta && orden.length === 0) {
            let li = 0
            for (let i = 1; i < 5; i++) if (z[i] > z[li]) li = i
            if ((largo - (z[li] + 50)) / Math.max(v[li] * kVel, 1) < 2) camaraMeta = true
        }
        camK += ((camaraMeta ? 1 : 0) - camK) * Math.min(1, dtReal * 5)

        // fin: todos llegaron y frenaron bastante
        if (orden.length === 5 && Math.max.apply(null, v) < 25) estado = "fin"
    }

    // ---------- Relato en vivo (con los nombres) ----------
    // Se fija en quién va primero y quién lo ataca. Usa la voz en fila con la clave "relato":
    // si hay un comentario pendiente sin leer, lo reemplaza el nuevo (así no se atrasa).
    property int relLider: -1          // carril del que va primero (confirmado)
    property int relCand: -1           // carril que pasó adelante, esperando confirmarse
    property real relCandT: 0
    property int relAsomo: -1          // carril del segundo que ya se anunció que ataca
    property real relSilencio: 0       // segundos sin comentar
    property int relN: 0
    property bool relUltimos: false
    function relatoReiniciar() { relLider = -1; relCand = -1; relCandT = 0; relAsomo = -1; relSilencio = 0; relN = 0; relUltimos = false }
    function unoDe(l) { return l[Math.floor(Math.random() * l.length)] }
    function relatar(idx, pos, cerca, dt) {
        if (orden.length > 0 || tCarrera < 1.5) return
        relSilencio += dt
        let p = idx[0], seg = idx[1]
        let np = nombreDe(enCarrera[p]), ns = nombreDe(enCarrera[seg])
        if (relLider < 0) {
            relLider = p; relSilencio = 0
            decir(unoDe([np + " toma la punta", "Sale mejor " + np + ", va primero", np + " arranca adelante"]), false, "relato")
            return
        }
        // cambio de puntero: tiene que sostenerse medio segundo
        if (p !== relLider) {
            if (relCand !== p) { relCand = p; relCandT = 0 }
            relCandT += dt
            if (relCandT >= 0.5) {
                let viejo = nombreDe(enCarrera[relLider])
                relLider = p; relCand = -1; relSilencio = 0
                relAsomo = seg          // el que perdió la punta queda segundo: no anunciar que "se asoma" enseguida
                decir(unoDe(["¡" + np + " gana el primer puesto!", "¡" + np + " pasa al frente!",
                             "¡" + np + " supera a " + viejo + "!", "¡Ahora manda " + np + "!"]), false, "relato")
            }
            return
        }
        relCand = -1
        let dif = pos[p] - pos[seg]
        // el segundo se acerca
        if (dif < cerca && relAsomo !== seg && relSilencio > 2.5 && tCarrera > 4) {
            relAsomo = seg; relSilencio = 0
            decir(unoDe(["Se asoma " + ns, ns + " viene atacando", ns + " se acerca a " + np, "¡Atención con " + ns + "!"]), false, "relato")
            return
        }
        if (dif > cerca * 2.5 && relAsomo === seg) relAsomo = -1
        // si hace rato que no se dice nada, cómo vienen
        if (relSilencio > 7) {
            relSilencio = 0; relN++
            let n3 = nombreDe(enCarrera[idx[2]])
            let frases = [np + " va primero, " + ns + " segundo", np + " sigue adelante",
                          np + " lidera, lo sigue " + ns + " y tercero " + n3]
            if (dif > cerca * 4) frases.push(np + " se escapa", np + " saca ventaja")
            decir(unoDe(frases), false, "relato")
        }
    }

    FrameAnimation {
        running: r.estado === "carrera"
        onTriggered: r.paso(Math.min(frameTime, 0.05))
    }
    // después de la llegada los caballos terminan de frenar al paso, hasta quedar quietos
    FrameAnimation {
        running: r.estado === "fin" && Math.max.apply(null, r.vs) > 0.5
        onTriggered: {
            let dt = Math.min(frameTime, 0.05), z = r.zs.slice(), v = r.vs.slice(), f = r.fases.slice()
            for (let i = 0; i < 5; i++) {
                v[i] *= Math.exp(-dt * 0.9)
                if (v[i] < 0.5) v[i] = 0
                z[i] += v[i] * dt
                f[i] += dt * (v[i] / r.velBase) * 2 * Math.PI * 2.08
            }
            r.zs = z; r.vs = v; r.fases = f
        }
    }
    // al terminar: la cámara va (en 1 segundo, suave) a enfocar al caballo ganador
    FrameAnimation {
        running: r.estado === "fin" && r.camFoco < 0.999
        onTriggered: r.camFoco += (1 - r.camFoco) * Math.min(1, Math.min(frameTime, 0.05) * 3)
    }

    // ---------- Escena 3D ----------
    // a cuánto dibuja la escena 3D (se ve junto a los FPS)
    Binding { target: r.ajustes; property: "resDibujo"; when: r.ajustes !== null; value: vista3d.explicitTextureWidth + "x" + vista3d.explicitTextureHeight }
    View3D {
        id: vista3d
        anchors.fill: parent
        camera: camara
        // se dibuja a una parte de los píxeles reales de la pantalla (Ajustes › Resolución, aparte
        // de la calidad) y se agranda; los textos de encima siguen nítidos. Se multiplica por la
        // densidad de la pantalla: width y height son unidades lógicas, no píxeles.
        readonly property real escalaRes: r.ajustes ? r.ajustes.escalasRes[r.ajustes.resolucion] : 0.5
        readonly property real densidad: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1
        explicitTextureWidth: Math.max(1, Math.round(width * densidad * escalaRes))
        explicitTextureHeight: Math.max(1, Math.round(height * densidad * escalaRes))

        environment: SceneEnvironment {
            clearColor: "#0a1020"
            backgroundMode: SceneEnvironment.Color
            // calidad baja: sin suavizado de bordes; media: MSAA medio (2x); alta: MSAA alto (4x)
            antialiasingMode: r.calidad === 0 ? SceneEnvironment.NoAA : SceneEnvironment.MSAA
            antialiasingQuality: r.calidad === 2 ? SceneEnvironment.High : SceneEnvironment.Medium
        }

        // Cámara única en perspectiva: de costado, alta y un poco adelante del grupo.
        // En los últimos 2 segundos pasa (en medio segundo) a una toma horizontal
        // desde afuera de la pista, justo sobre la línea de llegada (camK de 0 a 1).
        PerspectiveCamera {
            id: camara
            // seguir: dirección desde el grupo hacia la cámara (-260, 200, 80) normalizada = (-0.7701, 0.5924, 0.2369)
            readonly property vector3d seguir: Qt.vector3d(-0.7701 * r.camDist, 25 + 0.5924 * r.camDist, r.camZ + 0.2369 * r.camDist)
            readonly property vector3d meta: Qt.vector3d(-330, 40, r.largo)
            // foco: de costado, adelante y un poco arriba del ganador. Se apunta un poco
            // por delante de él para que quede a la izquierda (el cuadro está a la derecha).
            // dirección hacia la cámara (-0.75, 0.45, 0.48) normalizada -> yaw -57.4, pitch -26.8
            readonly property int carrilGanador: r.orden.length > 0 ? r.orden[0] : 0
            readonly property real distFoco: 190
            readonly property vector3d foco: Qt.vector3d(r.carril(carrilGanador) - 0.7514 * distFoco,
                                                         35 + 0.4509 * distFoco,
                                                         r.zs[carrilGanador] + 85 + 0.4809 * distFoco)
            readonly property vector3d base: seguir.times(1 - r.camK).plus(meta.times(r.camK))
            position: base.times(1 - r.camFoco).plus(foco.times(r.camFoco))
            eulerRotation.y: (-72.9 - 17.1 * r.camK) * (1 - r.camFoco) + (-57.4) * r.camFoco
            eulerRotation.x: (-36.3 * (1 - r.camK)) * (1 - r.camFoco) + (-26.8) * r.camFoco
            fieldOfViewOrientation: r.width < r.height ? PerspectiveCamera.Horizontal : PerspectiveCamera.Vertical
            fieldOfView: r.width < r.height ? 62 : 45
            clipNear: 5
            clipFar: 6000
        }

        // cielo al azar en cada carrera, centrado en la cámara; las luces cambian con él
        Cielo { id: cieloEsc; tipo: r.cielo; radio: 5400; position: camara.position }
        // sol (o luna) con sombras
        DirectionalLight {
            eulerRotation.x: cieloEsc.solAltura; eulerRotation.y: cieloEsc.solGiro
            color: cieloEsc.solColor; brightness: cieloEsc.solBrillo
            castsShadow: r.ajustes ? r.ajustes.sombras : true
            shadowFactor: cieloEsc.sombra
            shadowMapQuality: r.calidad === 0 ? Light.ShadowMapQualityLow : (r.calidad === 2 ? Light.ShadowMapQualityHigh : Light.ShadowMapQualityMedium)
            // la sombra cubre solo hasta un poco más allá del grupo (más nítida y más liviana)
            shadowMapFar: Math.min(2600, r.camDist + 900)
            csmNumSplits: 1
        }
        // relleno (y la luz suave de arriba que había antes, ahora como luz ambiente: una luz menos por píxel)
        DirectionalLight { eulerRotation.x: -25; eulerRotation.y: 120; color: cieloEsc.rellenoColor; brightness: cieloEsc.rellenoBrillo
                           ambientColor: Qt.rgba(0.11, 0.11, 0.11, 1) }

        // pasto (textura repetida en espejo, así no se notan las uniones; una baldosa = 80 unidades)
        Model {
            source: "#Rectangle"; eulerRotation.x: -90; y: -0.5; z: r.largo / 2
            castsShadows: false
            scale: Qt.vector3d(30, (r.largo + 3000) / 100, 1)
            materials: PrincipledMaterial {
                baseColor: "#d8d8d8"
                baseColorMap: Texture {
                    source: Qt.resolvedUrl("suelo/pasto.jpg")
                    tilingModeHorizontal: Texture.MirroredRepeat
                    tilingModeVertical: Texture.MirroredRepeat
                    scaleU: 3000 / 80
                    scaleV: (r.largo + 3000) / 80
                    generateMipmaps: true
                    mipFilter: Texture.Linear
                }
                roughness: 1
            }
        }
        // pista de tierra (una baldosa = 60 unidades). Las líneas de los carriles van encima (y: 0.3).
        Model {
            source: "#Rectangle"; eulerRotation.x: -90; y: 0; z: r.largo / 2
            castsShadows: false
            scale: Qt.vector3d(3.3, (r.largo + 800) / 100, 1)
            materials: PrincipledMaterial {
                baseColor: "#c8bcb0"
                baseColorMap: Texture {
                    source: Qt.resolvedUrl("suelo/tierra.jpg")
                    tilingModeHorizontal: Texture.MirroredRepeat
                    tilingModeVertical: Texture.MirroredRepeat
                    scaleU: 330 / 60
                    scaleV: (r.largo + 800) / 60
                    generateMipmaps: true
                    mipFilter: Texture.Linear
                }
                roughness: 1
            }
        }
        // utilería de la pista con instancias (herramientas/utileria.py): líneas de los carriles, de largada y
        // de llegada a cuadros (rectángulos en el piso); barandas, postes, carteles de distancia, columnas
        // del techo y arco de llegada (cubos). Antes eran ~170 modelos sueltos; así son 2 dibujos.
        Model {
            source: "#Rectangle"; castsShadows: false
            instancing: FileInstancing { source: Qt.resolvedUrl("fondo/caballos_utileria_planos.xml") }
            materials: PrincipledMaterial { baseColor: "white"; roughness: 1 }
        }
        Model {
            source: "#Cube"; castsShadows: false
            instancing: FileInstancing { source: Qt.resolvedUrl("fondo/caballos_utileria_cubos.xml") }
            materials: PrincipledMaterial { baseColor: "white"; roughness: 0.55 }
        }

        // ---------- Gradas con público (del lado de enfrente) ----------
        Repeater3D {
            model: 6
            delegate: Node {
                id: grada
                required property int index
                readonly property real x0: 200 + 24 * index
                readonly property real alto: 12 + 16 * index
                readonly property real largoG: r.largo + 700
                // escalón de cemento
                Model {
                    source: "#Cube"
                    x: grada.x0 + 12; y: grada.alto / 2; z: (r.largo + 100) / 2
                    scale: Qt.vector3d(0.24, grada.alto / 100, grada.largoG / 100)
                    materials: PrincipledMaterial { baseColor: grada.index % 2 === 0 ? "#8a8f98" : "#7a7f88"; roughness: 0.9 }
                }
            }
        }
        // público: personas sentadas mirando la carrera (cuerpo, cabeza y pelo de cada una, con
        // colores distintos), generadas con herramientas/personas.py. FileInstancing dibuja todas de una vez.
        Node {
            Model { castsShadows: false; source: Qt.resolvedUrl("gente/cuerpo_abajo.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/caballos_cuerpos_abajo.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.85; cullMode: Material.NoCulling } }
            Model { castsShadows: false; source: Qt.resolvedUrl("gente/cuerpo_arriba.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/caballos_cuerpos_arriba.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.85; cullMode: Material.NoCulling } }
            Model { castsShadows: false; source: Qt.resolvedUrl("gente/cabeza.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/caballos_cabezas.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.6; cullMode: Material.NoCulling } }
            Model { castsShadows: false; source: Qt.resolvedUrl("gente/pelo.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/caballos_pelos.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.9; cullMode: Material.NoCulling } }
        }
        // árboles del fondo (tronco y copa redonda o de pino); en calidad baja no se dibujan
        Node {
            visible: r.calidad > 0
            Model { castsShadows: false; source: Qt.resolvedUrl("fondo/tronco.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/caballos_troncos.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.95 } }
            Model { castsShadows: false; source: Qt.resolvedUrl("fondo/copa.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/caballos_copas.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.9; cullMode: Material.NoCulling } }
            Model { castsShadows: false; source: Qt.resolvedUrl("fondo/pino.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/caballos_pinos.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.9; cullMode: Material.NoCulling } }
        }
        // pared de atrás y techo
        Model {
            source: "#Cube"; x: 350; y: 80; z: (r.largo + 100) / 2
            scale: Qt.vector3d(0.06, 1.6, (r.largo + 700) / 100)
            materials: PrincipledMaterial { baseColor: "#5a5f68"; roughness: 0.9 }
        }
        Model {
            source: "#Cube"; x: 272; y: 165; z: (r.largo + 100) / 2; eulerRotation.z: 8
            scale: Qt.vector3d(1.7, 0.04, (r.largo + 700) / 100)
            materials: PrincipledMaterial { baseColor: "#b03030"; roughness: 0.7 }
        }

        // ---------- Gateras de largada: un box por carril con dos puertas que se abren hacia adelante ----------
        Node {
            id: gateras
            // separadores entre carriles (acolchados) y postes
            Repeater3D {
                model: 6
                delegate: Node {
                    required property int index
                    x: -131.25 + 52.5 * index
                    // (a media altura y sin techo, para que se vean los caballos)
                    Model { source: "#Cube"; y: 25; z: -53; scale: Qt.vector3d(0.035, 0.375, 1.1)
                            materials: PrincipledMaterial { baseColor: "#2f7d3a"; roughness: 0.6 } }
                    Model { source: "#Cube"; y: 29; z: 2; scale: Qt.vector3d(0.06, 0.58, 0.06)
                            materials: PrincipledMaterial { baseColor: "#e8e8e8"; roughness: 0.4; metalness: 0.4 } }
                    Model { source: "#Cube"; y: 29; z: -108; scale: Qt.vector3d(0.06, 0.58, 0.06)
                            materials: PrincipledMaterial { baseColor: "#e8e8e8"; roughness: 0.4; metalness: 0.4 } }
                    Model { source: "#Cube"; y: 57; z: -53; scale: Qt.vector3d(0.05, 0.05, 1.12)
                            materials: PrincipledMaterial { baseColor: "#e8e8e8"; roughness: 0.4; metalness: 0.4 } }
                }
            }
            // por carril: cartel con el número y las dos puertas
            Repeater3D {
                model: 5
                delegate: Node {
                    required property int index
                    x: r.carril(index)
                    Model { source: "#Rectangle"; y: 49; z: 5.5; scale: Qt.vector3d(0.1, 0.1, 1)
                            materials: PrincipledMaterial {
                                baseColorMap: Texture { source: Qt.resolvedUrl("auto/numero" + r.enCarrera[index] + ".png") }
                                roughness: 0.6 } }
                    // puerta izquierda (bisagra en el separador de la izquierda) y derecha
                    Node {
                        x: -26.25; z: 4
                        eulerRotation.y: -100 * r.puertas
                        Model { source: "#Cube"; x: 12.8; y: 24; scale: Qt.vector3d(0.25, 0.36, 0.025)
                                materials: PrincipledMaterial { baseColor: "#e04030"; roughness: 0.5 } }
                    }
                    Node {
                        x: 26.25; z: 4
                        eulerRotation.y: 100 * r.puertas
                        Model { source: "#Cube"; x: -12.8; y: 24; scale: Qt.vector3d(0.25, 0.36, 0.025)
                                materials: PrincipledMaterial { baseColor: "#e04030"; roughness: 0.5 } }
                    }
                }
            }
        }

        // los 5 caballos de esta carrera
        Repeater3D {
            model: 5
            delegate: Caballo {
                required property int index
                numero: r.enCarrera[index]
                x: r.carril(index)
                z: r.zs[index]
                fase: r.fases[index]
                intensidad: Math.min(1, r.vs[index] / 143)
                // trote cuando va despacio (al largar y después de la llegada), galope cuando va rápido
                marcha: Math.max(0, Math.min(1, (r.vs[index] / r.velBase - 0.35) / 0.3))
                parado: r.parados[index]
                pataleo: r.tPataleo
            }
        }
        // polvo de los cascos (si el módulo de partículas no está, no se carga y no pasa nada)
        Loader3D {
            active: r.ajustes ? r.ajustes.particulas : true
            source: Qt.resolvedUrl("PolvoCaballos.qml")
            onLoaded: item.carrera = r
            onStatusChanged: if (status === Loader3D.Error) console.warn("[turf] no se pudieron cargar las partículas (PolvoCaballos.qml): ¿Runik sin QtQuick3D.Particles3D?")
        }
    }

    // ---------- Texto de arriba ----------
    Rectangle {
        id: panelArriba
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: arriba.height + r.SafeArea.margins.top + r.fs
        color: "#c0000000"
        Column {
            id: arriba
            y: r.SafeArea.margins.top + r.fs * 0.5
            width: parent.width
            spacing: r.fs * 0.3
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: "white"; font.bold: true
                font.pixelSize: r.estado === "cuenta" ? r.fs * 2.2 : r.fs * 1.2
                text: {
                    if (r.estado === "eligiendo" && !r.partidaIniciada)
                        return "Esperando participantes: escriban yo en el grupo\n" + (r.enLinea.length ? r.enLinea.length + " anotados · tocá Comenzar partida" : "Todavía no se anotó nadie · se puede comenzar igual, de prueba")
                    if (r.estado === "eligiendo") return r.listosTodos ? (r.segLargada > 0 ? "¡Apostaron todos! Largan en " + r.segLargada + "…\nSe puede cambiar la apuesta" : "¡Apostaron todos! Ya largan…") : "Apuestas abiertas" + (r.historial.length ? "\nÚltimos: " + r.historial.slice(0, 5).map(h => h.numero).join(" · ") : "")
                    if (r.estado === "cuenta") return String(r.cuenta)
                    if (r.orden.length > 0) return "¡Ganó el " + r.ganadorNum + "!"
                    return "¡Largaron!  Faltan " + Math.round(r.metrosFaltan) + " m"
                }
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Text {
                visible: r.estado === "eligiendo" && r.aviso !== ""
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: "#ffb080"
                font.bold: true; font.pixelSize: r.fs
                text: r.aviso
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Text {
                visible: r.estado === "eligiendo" && r.faltanApostar.length > 0
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: "#ffb080"; font.bold: true; font.pixelSize: r.fs
                text: "Falta que apueste: " + r.faltanApostar.join(", ")
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }
    }

    // ---------- Panel de abajo: elegir caballo y largar ----------
    Rectangle {
        visible: r.estado === "eligiendo"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: abajo.height + r.fs * 0.5 + r.SafeArea.margins.bottom
        color: "#d0000000"
        Column {
            id: abajo
            x: r.fs * 0.25; y: r.fs * 0.25
            width: parent.width - r.fs * 3.2
            spacing: r.fs * 0.25
            Flow {
                width: parent.width
                spacing: r.fs * 0.25
                BotonG {
                    tam: r.fs * 0.5
                    visible: !r.partidaIniciada
                    // se puede comenzar aunque no haya nadie anotado (para probar sin escribir yo en WhatsApp)
                    texto: "🏁 Comenzar partida"
                    nombre: r.enLinea.length > 0 ? "Comenzar la partida con " + r.enLinea.length + " anotados"
                                                 : "Comenzar la partida sin jugadores, de prueba"
                    onClick: r.comenzarPartida()
                }
                BotonG {
                    tam: r.fs * 0.5
                    visible: r.partidaIniciada
                    texto: "▶ Largar"
                    nombre: r.puedeLargar ? "Largar la carrera" : "Largar, no disponible: falta que apueste " + r.faltanApostar.join(", ")
                    onClick: r.largar(true)
                }
                BotonG {
                    tam: r.fs * 0.5
                    texto: "☰ Menú"
                    nombre: "Volver al menú para elegir carrera de caballos o de autos"
                    onClick: r.volverMenu()
                }
                BotonG { tam: r.fs * 0.5; texto: "Salir"; onClick: Qt.quit() }
            }
            Text {
                visible: r.wa !== null
                width: parent.width
                wrapMode: Text.WrapAnywhere
                color: "#ffd040"; font.bold: true; font.pixelSize: r.fs * 0.7
                // la IP (con el puerto, que el navegador necesita)
                text: r.wa ? r.wa.texto() : ""
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }
    }

    // ---------- Tabla fija: jugadores de esta carrera (filas y columnas, tipo planilla) ----------
    // Jugador | Fichas (las que le quedan) | Caballo (votado en esta carrera) | Monto (apostado) | Puesto (en la carrera en curso)
    Rectangle {
        id: tablaJugadores
        z: 20
        anchors.left: parent.left
        anchors.top: panelArriba.bottom
        anchors.leftMargin: r.fs * 0.4 + r.SafeArea.margins.left
        anchors.topMargin: r.fs * 0.4
        // anchos de las columnas
        readonly property real pad: r.fs * 0.4
        // ancho variable: el del nombre más largo (medido con textos ocultos iguales a los de la tabla)
        readonly property real c0: Math.ceil(medidaNombres.width) + pad * 2 + 2
        readonly property real c1: Math.ceil(Math.max(mFichas.implicitWidth, r.fs * 2.4)) + pad * 2 + 2
        readonly property real c2: Math.ceil(Math.max(mNumero.implicitWidth, r.fs * 2.6)) + pad * 2 + 2
        readonly property real c3: Math.ceil(Math.max(mMonto.implicitWidth, r.fs * 2.4)) + pad * 2 + 2
        readonly property real c4: Math.ceil(Math.max(mPuesto.implicitWidth, r.fs * 2.4)) + pad * 2 + 2
        readonly property real c5: r.fs * 2.2
        readonly property real alto: r.fs * 1.7
        width: colJug.width + 4
        height: colJug.height + 4
        color: "#e8000000"
        border.color: "white"; border.width: 2
        Column {
            id: medidaNombres
            visible: false
            Text { id: mFichas; visible: false; text: "Fichas"; font.bold: true; font.pixelSize: r.fs }
            Text { id: mNumero; visible: false; text: "Caballo"; font.bold: true; font.pixelSize: r.fs }
            Text { id: mMonto; visible: false; text: "Monto"; font.bold: true; font.pixelSize: r.fs }
            Text { id: mPuesto; visible: false; text: "Puesto"; font.bold: true; font.pixelSize: r.fs }
            Text { text: "Jugador"; font.bold: true; font.pixelSize: r.fs }
            Repeater {
                model: r.enLinea
                delegate: Text { required property string modelData; text: modelData; font.bold: true; font.pixelSize: r.fs }
            }
        }
        Column {
            id: colJug
            x: 2; y: 2
            // encabezado
            Row {
                Celda { ancho: tablaJugadores.c0; texto: "Jugador"; titulo: true; izquierda: true }
                Celda { ancho: tablaJugadores.c1; texto: "Fichas"; titulo: true }
                Celda { ancho: tablaJugadores.c2; texto: "Caballo"; titulo: true }
                Celda { ancho: tablaJugadores.c3; texto: "Monto"; titulo: true }
                Celda { ancho: tablaJugadores.c4; texto: "Puesto"; titulo: true }
                Celda { ancho: tablaJugadores.c5; texto: ""; titulo: true }
            }
            Repeater {
                // de mayor a menor por las fichas que le quedan
                model: r.enLinea.slice().sort((a, b) => r.fichasDe(b) - r.fichasDe(a) || a.localeCompare(b))
                delegate: Row {
                    required property string modelData
                    readonly property var ap: r.apuestas.find(a => a.nombre === modelData)
                    readonly property int fichas: r.fichasDe(modelData)
                    readonly property var votado: r.votoNumero[modelData]
                    readonly property var montoVotado: r.votoMonto[modelData]
                    Celda {
                        ancho: tablaJugadores.c0; texto: modelData; izquierda: true
                        color2: fichas <= 0 ? "#ff6060" : "white"
                    }
                    Celda {
                        ancho: tablaJugadores.c1; texto: String(fichas)
                        color2: fichas <= 0 ? "#ff6060" : "white"
                    }
                    Celda {
                        ancho: tablaJugadores.c2; texto: votado !== undefined ? String(votado) : "—"
                        punto: votado !== undefined ? r.colores[votado - 1] : ""
                    }
                    Celda {
                        ancho: tablaJugadores.c3
                        texto: ap ? String(ap.monto) : (montoVotado !== undefined ? (montoVotado === "todo" ? "Todo" : montoVotado) : "—")
                        color2: ap ? "white" : "#909090"        // gris: votado pero sin apuesta válida
                    }
                    Celda {
                        // puesto actual del votado en la carrera en curso (y el final, al terminar)
                        readonly property int puesto: votado !== undefined && (r.estado === "carrera" || r.estado === "fin")
                                                      ? r.posiciones.indexOf(votado) + 1 : 0
                        ancho: tablaJugadores.c4; texto: puesto > 0 ? puesto + "º" : "—"
                        color2: puesto === 1 ? "#80ff80" : "white"
                    }
                    Celda {
                        // ✕: sacar al jugador (por ejemplo, si se desconectó)
                        ancho: tablaJugadores.c5; texto: "✕"; color2: "#ff6060"
                        MouseArea { anchors.fill: parent; onClicked: r.sacarJugador(modelData) }
                        Accessible.role: Accessible.Button
                        Accessible.name: "Sacar a " + modelData
                        Accessible.onPressAction: r.sacarJugador(modelData)
                    }
                }
            }
            Rectangle {
                visible: r.enLinea.length === 0
                width: tablaJugadores.c0 + tablaJugadores.c1 + tablaJugadores.c2 + tablaJugadores.c3 + tablaJugadores.c4 + tablaJugadores.c5
                height: tablaJugadores.alto
                color: "transparent"; border.color: "#808080"; border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: r.partidaIniciada ? "Voten en las encuestas del grupo" : "Escriban yo en el grupo para anotarse"
                    color: "white"; font.bold: true; font.pixelSize: r.fs * 0.8
                    Accessible.role: Accessible.StaticText; Accessible.name: text
                }
            }
        }
    }
    // una celda de la tabla: borde gris, texto blanco en negrita (y un círculo de color opcional)
    component Celda: Rectangle {
        id: ce
        property real ancho: 50
        property string texto: ""
        property bool titulo: false
        property bool izquierda: false
        property color color2: "white"
        property string punto: ""
        width: ancho; height: tablaJugadores.alto
        color: titulo ? "#303030" : "transparent"
        border.color: "#808080"; border.width: 1
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: ce.izquierda ? tablaJugadores.pad : (parent.width - width) / 2
            spacing: r.fs * 0.25
            Rectangle {
                visible: ce.punto !== ""
                width: r.fs * 0.7; height: width; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: ce.punto !== "" ? ce.punto : "transparent"
                border.color: "white"; border.width: 2
            }
            Text {
                text: ce.texto
                color: ce.titulo ? "#ffd040" : ce.color2
                font.bold: true; font.pixelSize: r.fs
                Accessible.ignored: true
            }
        }
        Accessible.role: Accessible.Cell
        Accessible.name: texto
    }

    // (el cuadro de apuestas de la carrera quedó reemplazado por la tabla de jugadores)
    Rectangle {
        visible: false
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: r.fs * 0.5
        anchors.bottomMargin: r.SafeArea.margins.bottom + r.fs * 0.5
        width: Math.min(parent.width - r.fs * 4, colAp.implicitWidth + r.fs * 1.2)
        height: colAp.height + r.fs
        radius: r.fs * 0.4
        color: "#d0000000"
        border.color: "white"
        border.width: 2
        Column {
            id: colAp
            x: r.fs * 0.6; y: r.fs * 0.5
            spacing: r.fs * 0.25
            Text { text: "Apuestas"; color: "#ffd040"; font.bold: true; font.pixelSize: r.fs; Accessible.role: Accessible.Heading; Accessible.name: text }
            Repeater {
                model: r.apuestas
                delegate: Row {
                    required property var modelData
                    readonly property int puesto: r.posiciones.indexOf(modelData.caballo) + 1
                    spacing: r.fs * 0.35
                    Rectangle {
                        width: r.fs * 0.8; height: width; radius: width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: r.colores[modelData.caballo - 1]; border.color: "white"; border.width: 2
                    }
                    Text {
                        color: "white"; font.bold: true; font.pixelSize: r.fs
                        text: modelData.nombre + " → " + modelData.caballo + " (" + modelData.monto + ")"
                              + (r.estado === "carrera" ? "  va " + puesto + "º" : "")
                        Accessible.role: Accessible.StaticText; Accessible.name: text
                    }
                }
            }
        }
    }

    // ---------- Resultado ----------
    Rectangle {
        visible: r.estado === "fin"
        anchors.right: parent.right
        anchors.rightMargin: r.fs * 0.5
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(parent.width * 0.55, r.fs * 20)
        height: res.height + r.fs * 2
        radius: r.fs * 0.6
        color: "black"
        border.color: "white"
        border.width: 3
        Column {
            id: res
            x: r.fs; y: r.fs
            width: parent.width - r.fs * 2
            spacing: r.fs * 0.5
            Text {
                width: parent.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                color: "white"; font.bold: true; font.pixelSize: r.fs * 1.5
                text: r.orden.length > 0 ? "Ganó el " + r.ganadorNum + ", " + r.nombreDe(r.ganadorNum) : ""
                Accessible.role: Accessible.StaticText; Accessible.name: text
            }
            Repeater {
                model: r.orden.length
                delegate: Text {
                    required property int index
                    width: res.width; horizontalAlignment: Text.AlignHCenter
                    color: "white"; font.bold: true; font.pixelSize: r.fs
                    text: (index + 1) + "º  " + r.enCarrera[r.orden[index]] + " " + r.nombreDe(r.enCarrera[r.orden[index]])
                    Accessible.role: Accessible.StaticText; Accessible.name: text
                }
            }
            Repeater {
                model: r.estado === "fin" ? r.apuestas : []
                delegate: Text {
                    required property var modelData
                    readonly property var rr: r.resultados[modelData.nombre]
                    width: res.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                    color: rr && rr.gano ? "#80ff80" : (rr && rr.segundo ? "#80c0ff" : "#ffb080")
                    font.bold: true; font.pixelSize: r.fs
                    text: modelData.nombre + (rr ? (rr.gano ? " cobró " + (modelData.monto + rr.cambio) + " (+" + rr.cambio + ")"
                                                     : (rr.segundo ? " recuperó " + modelData.monto + " (+0, salió 2º)" : " perdió " + (-rr.cambio) + " (−" + (-rr.cambio) + ")")) : "")
                          + (rr ? " · " + rr.antes + " → " + rr.despues : "")
                    Accessible.role: Accessible.StaticText; Accessible.name: text
                }
            }
            // los que quedaron en 0
            Repeater {
                model: r.estado === "fin" ? r.perdieron : []
                delegate: Text {
                    required property var modelData
                    width: res.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                    color: "#ff6060"; font.bold: true; font.pixelSize: r.fs * 1.4
                    text: "\"" + modelData.toUpperCase() + "\" PERDIÓ"
                    Accessible.role: Accessible.StaticText; Accessible.name: modelData + " perdió"
                }
            }
            // campeón del torneo y tabla de posiciones
            Text {
                visible: r.campeon !== ""
                width: res.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                color: "#80ff80"; font.bold: true; font.pixelSize: r.fs * 1.8
                text: "\"" + r.campeon.toUpperCase() + "\" GANÓ"
                Accessible.role: Accessible.StaticText; Accessible.name: r.campeon + " ganó el torneo"
            }
            Text {
                visible: r.campeon !== ""
                width: res.width; horizontalAlignment: Text.AlignHCenter
                color: "#ffd040"; font.bold: true; font.pixelSize: r.fs * 1.1
                text: "Tabla de posiciones"
                Accessible.role: Accessible.Heading; Accessible.name: text
            }
            Repeater {
                model: r.campeon !== "" ? r.tabla : []
                delegate: Text {
                    required property var modelData
                    required property int index
                    width: res.width; horizontalAlignment: Text.AlignHCenter
                    color: "white"; font.bold: true; font.pixelSize: r.fs
                    text: (index + 1) + "º  " + modelData.nombre + "  " + modelData.fichas + " fichas"
                    Accessible.role: Accessible.StaticText; Accessible.name: text
                }
            }
            BotonG {
                anchors.horizontalCenter: parent.horizontalCenter
                texto: "Otra carrera (" + r.segOtra + ")"
                nombre: "Otra carrera. Empieza sola en " + r.segOtra + " segundos"
                onClick: r.reiniciar()
            }
        }
    }

    onEstadoChanged: {
        if (estado !== "fin") return
        liquidar()
        if (orden.length > 0 && apuestas.length > 0) {
            let g = apuestas.filter(a => a.caballo === ganadorNum).map(a => a.nombre)
            let t = g.length > 0 ? "Ganaron: " + g.join(", ") + "." : "Nadie le acertó al ganador."
            let rec = apuestas.filter(a => a.caballo === segundoNum && a.caballo !== ganadorNum).map(a => a.nombre)
            if (rec.length > 0) t += " Recuperan lo apostado: " + rec.join(", ") + "."
            for (const n of perdieron) t += " " + n + " perdió."
            if (campeon !== "") t += " ¡" + campeon + " ganó el torneo!"
            decir(t)
        }
        segOtra = 10
        otraTimer.restart()
    }
    Timer {
        // "Otra carrera" sola a los 10 segundos
        id: otraTimer
        interval: 1000; repeat: true
        onTriggered: {
            r.segOtra--
            if (r.segOtra <= 0) r.reiniciar()
        }
    }

    component BotonG: Rectangle {
        id: b
        property string texto: ""
        property string nombre: texto
        property string muestra: ""
        property bool marcado: false
        property bool activo: true
        property real tam: r.fs                 // tamaño de letra (la botonera de abajo usa la mitad)
        signal click()
        opacity: activo ? 1 : 0.35
        width: Math.max(fila.implicitWidth + tam * 1.2, height)
        height: tam * 2.4
        radius: tam * 0.4
        color: marcado ? "#303030" : (ma.pressed ? "#404040" : "black")
        border.color: marcado ? "#ffd040" : "white"
        border.width: marcado ? 5 : 2
        Row {
            id: fila
            anchors.centerIn: parent
            spacing: b.tam * 0.35
            Rectangle {
                visible: b.muestra !== ""
                width: b.tam * 0.9; height: width; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: b.muestra || "transparent"
                border.color: "white"; border.width: 2
            }
            Text { text: b.texto; color: "white"; font.pixelSize: b.tam; font.bold: true; Accessible.ignored: true }
        }
        MouseArea { id: ma; anchors.fill: parent; enabled: b.activo; onClicked: b.click() }
        Accessible.role: Accessible.Button
        Accessible.name: b.nombre
        Accessible.onPressAction: if (b.activo) b.click()
    }
}
