import QtQuick
import QtQuick3D
import QtMultimedia

// Carrera de caballos: de 10 caballos, en cada carrera corren 5 elegidos al azar y en
// carriles mezclados. Pista recta con largada (z = 0) y llegada (z = largo).
// Cada caballo cambia de velocidad al azar durante la carrera y tiene un remate final
// propio, así que el ganador sale aleatorio. Las apuestas se hacen solo por la web.
// Torneo: cada jugador empieza con 100 fichas; con 0 queda afuera ("PERDIÓ") y el
// primero que llega a 500 gana el torneo ("GANÓ") y se muestra la tabla.
// Si el que apostaste sale 2º, te devuelve lo apostado.
// Apuestas desde un grupo de WhatsApp: en cada carrera se mandan 2 encuestas al grupo
// (¿a qué caballo? y ¿cuántas fichas?) y cada uno vota en las dos desde su celular.
// La conexión con WhatsApp está en WhatsApp.qml (usa wabot, el puente que trae Runik).

Item {
    id: r
    anchors.fill: parent
    property real fs: 20
    signal volverMenu()        // (sin uso en turf: hay un solo juego)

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
    }

    property string estado: "eligiendo"         // eligiendo, cuenta, carrera, fin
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
    readonly property int fichasMeta: 500
    property string campeon: ""                 // quien llegó a 500 fichas (fin del torneo)
    property var perdieron: []                  // quienes quedaron en 0 en la última carrera
    property var tabla: []                      // {nombre, fichas} ordenada, al haber campeón
    property int segOtra: 10                    // cuenta para la próxima carrera automática
    // Jugadores de esta carrera: los que votaron alguna encuesta de esta carrera y los que
    // apostaron en la carrera anterior (si alguien deja de jugar, deja de esperarse su apuesta
    // a partir de la carrera siguiente; y "▶ Largar" larga igual sin los que faltan).
    property var enLinea: []
    property var apostaronAntes: []             // nombres que apostaron en la carrera anterior
    // los que tienen 0 fichas ya no cuentan: quedaron afuera
    readonly property var activosEnLinea: enLinea.filter(n => fichasDe(n) > 0)
    readonly property var faltanApostar: activosEnLinea.filter(n => !apuestas.some(a => a.nombre === n))
    readonly property bool puedeLargar: faltanApostar.length === 0
    // cuando apostaron todos los conectados, larga solo (después de una pausa corta)
    readonly property bool listosTodos: estado === "eligiendo" && activosEnLinea.length > 0 && faltanApostar.length === 0
    onListosTodosChanged: {
        if (listosTodos) {
            decir("Apostaron todos. Largan en 5 segundos"); empezarPausa()
            wa.enviar("✅ Apostaron todos. Largan en 5 segundos (todavía se puede cambiar el voto).")
        }
        else { largadaAuto.stop(); segLargada = -1 }
    }
    // WhatsApp
    property var quien: ({})                    // id de WhatsApp -> nombre en el juego
    property var votoCaballo: ({})              // nombre -> número de caballo votado
    property var votoMonto: ({})                // nombre -> "20", "40", "60", "100" o "todo"
    property int numeroCarrera: 1
    property int carreraMandada: 0              // última carrera cuyas encuestas se mandaron
    property string encuestaCaballo: ""
    property string encuestaFichas: ""
    readonly property var opcionesFichas: ["20", "40", "60", "100", "Todo"]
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
    property bool musicaOn: true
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
        const prefer = [/bluetooth|a2dp|\bbt\b|buds|airpods|headset|auricular|headphone/i, /usb/i]
        for (const re of prefer) {
            for (let i = 0; i < outs.length && !elegido; i++)
                if (re.test(outs[i].description) || re.test(String(outs[i].id))) elegido = outs[i]
            if (elegido) break
        }
        if (!elegido) {
            // cualquier salida que no sea el parlante o el auricular del propio celular
            const interno = /built.?in|speaker|altavoz|earpiece|telephon|interno|phone/i
            for (let i = 0; i < outs.length && !elegido; i++)
                if (!interno.test(outs[i].description)) elegido = outs[i]
        }
        if (!elegido) elegido = dispositivos.defaultAudioOutput
        let antes = nombreSalida
        salida.device = elegido
        nombreSalida = elegido.description
        console.log("Audio por:", nombreSalida, "| disponibles:", outs.map(o => o.description).join(", "))
        if (antes !== "" && antes !== nombreSalida && musica.playbackState === MediaPlayer.PlayingState) {
            musica.pause(); musica.play()     // reabrir la salida en el dispositivo nuevo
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
        if (jugadores[nombre] === undefined) return 100
        return jugadores[nombre]
    }

    // ---------- Apuestas por WhatsApp ----------
    WhatsApp {
        id: wa
        onVoto: (de, nombre, encuesta, opciones) => r.alVotar(de, nombre, encuesta, opciones)
        onMensaje: (de, nombre, texto) => r.alMensaje(de, nombre, texto)
        onGrupoElegido: {
            r.carreraMandada = 0
            wa.enviar("🏇 *Turf*: este grupo quedó elegido para las carreras de caballos.\n"
                      + "En cada carrera llegan 2 encuestas: votá *a qué caballo* y *cuántas fichas*. "
                      + "Todos empiezan con 100 fichas; gana el torneo el primero que llega a " + r.fichasMeta + ".\n"
                      + "Escribí *fichas* para ver cómo va el torneo.")
        }
    }
    Timer {
        // cuando WhatsApp está listo y hay carrera nueva: mandar las encuestas
        interval: 1000; repeat: true; running: true
        onTriggered: r.mandarEncuestas()
    }
    function mandarEncuestas() {
        if (!wa.listo || estado !== "eligiendo" || carreraMandada === numeroCarrera) return
        carreraMandada = numeroCarrera
        encuestaCaballo = ""; encuestaFichas = ""
        let corren = enCarrera.slice().sort((a, b) => a - b).map(k => k + " " + nombreDe(k))
        wa.enviar("🏇 *Carrera " + numeroCarrera + "*. Corren: " + corren.join(", ") + ".\n"
                  + "Votá en las 2 encuestas: el caballo y las fichas. Se puede cambiar el voto hasta la largada.")
        let n = numeroCarrera
        wa.encuesta("Carrera " + n + " · ¿A qué caballo apostás?", corren, function(id) { if (r.numeroCarrera === n) r.encuestaCaballo = id })
        wa.encuesta("Carrera " + n + " · ¿Cuántas fichas?", opcionesFichas, function(id) { if (r.numeroCarrera === n) r.encuestaFichas = id })
    }
    // el nombre de cada jugador es el de su WhatsApp (si dos se llaman igual, al segundo se le agrega un número)
    function nombreDeJugador(de, nombre) {
        if (quien[de] !== undefined) return quien[de]
        let n = nombre.substring(0, 20), base = n, k = 2
        let usados = Object.keys(quien).map(x => quien[x])
        while (usados.indexOf(n) >= 0) n = base.substring(0, 17) + " " + (k++)
        let q = Object.assign({}, quien); q[de] = n; quien = q
        return n
    }
    function alVotar(de, nombre, encuesta, opciones) {
        if (estado !== "eligiendo") return
        if (encuesta !== encuestaCaballo && encuesta !== encuestaFichas) return    // encuesta de otra carrera
        let n = nombreDeJugador(de, nombre)
        if (enLinea.indexOf(n) < 0) { let l = enLinea.slice(); l.push(n); enLinea = l }
        let vc = Object.assign({}, votoCaballo), vm = Object.assign({}, votoMonto)
        let op = opciones.length > 0 ? opciones[0] : ""
        if (encuesta === encuestaCaballo) { if (op === "") delete vc[n]; else vc[n] = parseInt(op) }
        else { if (op === "") delete vm[n]; else vm[n] = (op === "Todo") ? "todo" : op }
        votoCaballo = vc; votoMonto = vm
        if (vc[n] === undefined || vm[n] === undefined) {
            // le falta una de las dos: si tenía apuesta, se la saca
            if (apuestas.some(a => a.nombre === n)) apuestas = apuestas.filter(a => a.nombre !== n)
            return
        }
        let res = apostar(n, vc[n], vm[n])
        if (!res.ok) {
            apuestas = apuestas.filter(a => a.nombre !== n)
            wa.enviar(n + ": " + res.mensaje)
        }
    }
    function alMensaje(de, nombre, texto) {
        let t = texto.trim().toLowerCase()
        if (t === "fichas" || t === "torneo") {
            let tv = tablaEnVivo()
            wa.enviar(tv.length === 0 ? "Todavía no hay jugadores en el torneo."
                      : "🏆 *Torneo* (meta: " + fichasMeta + " fichas)\n"
                        + tv.map((x, i) => (i + 1) + "º " + x.nombre + ": " + x.fichas).join("\n"))
        }
    }
    function apostar(n, c, monto) {
        if (estado !== "eligiendo") return { ok: false, mensaje: "Las apuestas están cerradas." }
        if (enCarrera.indexOf(c) < 0) return { ok: false, mensaje: "Ese caballo no corre en esta carrera." }
        let j = Object.assign({}, jugadores)
        if (j[n] === undefined) j[n] = 100                     // empieza con 100
        if (j[n] <= 0) return { ok: false, mensaje: "perdiste todas tus fichas: quedaste afuera de este torneo." }
        let m = (monto === "todo") ? j[n] : parseInt(monto)
        if (montosValidos.indexOf(m) < 0 && m !== j[n]) return { ok: false, mensaje: "monto inválido." }
        if (m > j[n]) return { ok: false, mensaje: "no te alcanzan las fichas (tenés " + j[n] + "). Elegí otro monto." }
        jugadores = j
        let nueva = apuestas.filter(a => a.nombre !== n)
        nueva.push({ nombre: n, caballo: c, monto: m })
        apuestas = nueva
        decir(n + " apostó " + m + " al " + c, false, n)     // si cambia la apuesta, reemplaza el aviso pendiente
        if (listosTodos && segLargada >= 0) { segLargada = pausaLargada; esperaVoz = 0 }   // corrigió: otros 5 s
        return { ok: true }
    }

    function liquidar() {
        if (orden.length === 0) return
        let j = Object.assign({}, jugadores), res = {}
        for (const a of apuestas) {
            let gano = a.caballo === ganadorNum
            let segundo = !gano && a.caballo === segundoNum
            // gana: cobra 5 veces lo apostado; 2º: se le devuelve lo apostado; si no, lo pierde
            let cambio = gano ? a.monto * 4 : (segundo ? 0 : -a.monto)
            j[a.nombre] = Math.max(0, fichasDe(a.nombre) + cambio)
            res[a.nombre] = { gano: gano, segundo: segundo, cambio: cambio }
        }
        jugadores = j
        resultados = res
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
        if (!voz) return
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
        votoCaballo = ({}); votoMonto = ({})
        encuestaCaballo = ""; encuestaFichas = ""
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
        camZ = 0; camDist = camMin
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
            else { stop(); r.musicaBaja = true; subirMusica.restart(); disparo.stop(); disparo.play(); r.estado = "carrera"; r.decir("¡Largaron!", true) }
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
        posiciones = idx.map(i => enCarrera[i])
        relatar(idx, z, 35, dt)
        let punta = Math.max.apply(null, z) + 50
        metrosFaltan = Math.max(0, (largo - punta) * metrosPorUnidad)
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
    // al terminar: la cámara va (en 1 segundo, suave) a enfocar al caballo ganador
    FrameAnimation {
        running: r.estado === "fin" && r.camFoco < 0.999
        onTriggered: r.camFoco += (1 - r.camFoco) * Math.min(1, Math.min(frameTime, 0.05) * 3)
    }

    // ---------- Escena 3D ----------
    View3D {
        anchors.fill: parent
        camera: camara

        environment: SceneEnvironment {
            clearColor: "#0a1020"
            backgroundMode: SceneEnvironment.Color
            antialiasingMode: SceneEnvironment.MSAA
            antialiasingQuality: SceneEnvironment.Medium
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

        DirectionalLight { eulerRotation.x: -45; eulerRotation.y: -60; brightness: 1.1 }
        DirectionalLight { eulerRotation.x: -25; eulerRotation.y: 120; brightness: 0.45 }
        DirectionalLight { eulerRotation.x: 60; brightness: 0.15 }

        // pasto (textura repetida en espejo, así no se notan las uniones; una baldosa = 80 unidades)
        Model {
            source: "#Rectangle"; eulerRotation.x: -90; y: -0.5; z: r.largo / 2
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
        // líneas de los carriles
        Repeater3D {
            model: 6
            delegate: Model {
                required property int index
                source: "#Rectangle"; eulerRotation.x: -90; y: 0.3; z: r.largo / 2
                x: -131.25 + 52.5 * index
                scale: Qt.vector3d(0.012, r.largo / 100, 1)
                materials: PrincipledMaterial { baseColor: "#f0e8d8"; roughness: 1 }
            }
        }
        // barandas blancas
        Repeater3D {
            model: 2
            delegate: Model {
                required property int index
                source: "#Cube"
                x: index === 0 ? -168 : 168; y: 22; z: r.largo / 2
                scale: Qt.vector3d(0.02, 0.025, (r.largo + 800) / 100)
                materials: PrincipledMaterial { baseColor: "white"; roughness: 0.5 }
            }
        }
        // postes de las barandas
        Repeater3D {
            model: Math.floor((r.largo + 800) / 150) * 2
            delegate: Model {
                required property int index
                source: "#Cube"
                x: index % 2 === 0 ? -168 : 168; y: 11
                z: -400 + Math.floor(index / 2) * 150
                scale: Qt.vector3d(0.025, 0.22, 0.025)
                materials: PrincipledMaterial { baseColor: "white"; roughness: 0.5 }
            }
        }
        // carteles de distancia cada 100 m (postes rojos)
        Repeater3D {
            model: Math.floor(r.largo / 300) - 1
            delegate: Model {
                required property int index
                source: "#Cube"
                x: -182; y: 30; z: (index + 1) * 300
                scale: Qt.vector3d(0.06, 0.6, 0.06)
                materials: PrincipledMaterial { baseColor: "#d03030"; roughness: 0.6 }
            }
        }
        // línea de largada
        Model {
            source: "#Rectangle"; eulerRotation.x: -90; y: 0.4; z: 0
            scale: Qt.vector3d(2.625, 0.06, 1)
            materials: PrincipledMaterial { baseColor: "white"; roughness: 1 }
        }
        // línea de llegada a cuadros
        Repeater3D {
            model: 42
            delegate: Model {
                required property int index
                readonly property int col: index % 21
                readonly property int fila: Math.floor(index / 21)
                source: "#Rectangle"; eulerRotation.x: -90; y: 0.5
                x: -131.25 + 12.5 * col + 6.25
                z: r.largo - 3 + fila * 6
                scale: Qt.vector3d(0.125, 0.06, 1)
                materials: PrincipledMaterial { baseColor: (col + fila) % 2 === 0 ? "white" : "black"; roughness: 1 }
            }
        }
        // arco de llegada
        Model { source: "#Cube"; x: -168; y: 70; z: r.largo; scale: Qt.vector3d(0.06, 1.4, 0.06); materials: PrincipledMaterial { baseColor: "white" } }
        Model { source: "#Cube"; x: 168; y: 70; z: r.largo; scale: Qt.vector3d(0.06, 1.4, 0.06); materials: PrincipledMaterial { baseColor: "white" } }
        Model { source: "#Cube"; x: 0; y: 140; z: r.largo; scale: Qt.vector3d(3.45, 0.18, 0.06); materials: PrincipledMaterial { baseColor: "#d03030" } }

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
            Model { source: Qt.resolvedUrl("gente/cuerpo_abajo.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/caballos_cuerpos_abajo.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.85; cullMode: Material.NoCulling } }
            Model { source: Qt.resolvedUrl("gente/cuerpo_arriba.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/caballos_cuerpos_arriba.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.85; cullMode: Material.NoCulling } }
            Model { source: Qt.resolvedUrl("gente/cabeza.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/caballos_cabezas.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.6; cullMode: Material.NoCulling } }
            Model { source: Qt.resolvedUrl("gente/pelo.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/caballos_pelos.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.9; cullMode: Material.NoCulling } }
        }
        // árboles del fondo (tronco y copa redonda o de pino)
        Node {
            Model { source: Qt.resolvedUrl("fondo/tronco.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/caballos_troncos.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.95 } }
            Model { source: Qt.resolvedUrl("fondo/copa.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/caballos_copas.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.9; cullMode: Material.NoCulling } }
            Model { source: Qt.resolvedUrl("fondo/pino.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/caballos_pinos.xml") }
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
        Repeater3D {
            model: Math.floor((r.largo + 700) / 400) + 1
            delegate: Model {
                required property int index
                source: "#Cube"; x: 198; y: 75; z: -300 + index * 400
                scale: Qt.vector3d(0.04, 1.5, 0.04)
                materials: PrincipledMaterial { baseColor: "white"; roughness: 0.6 }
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
                // el que va primero brilla un 30 % más
                brillo: (r.estado === "carrera" || r.estado === "fin") && r.posiciones[0] === r.enCarrera[index] ? 0.3 : 0
            }
        }
    }

    // ---------- Texto de arriba ----------
    Rectangle {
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
                    if (r.estado === "eligiendo") return r.listosTodos ? (r.segLargada > 0 ? "¡Apostaron todos! Largan en " + r.segLargada + "…\nSe puede cambiar la apuesta" : "¡Apostaron todos! Ya largan…") : "Apuestas abiertas"
                    if (r.estado === "cuenta") return String(r.cuenta)
                    if (r.orden.length > 0) return "¡Ganó el " + r.ganadorNum + "!"
                    return "¡Largaron!  Faltan " + Math.round(r.metrosFaltan) + " m"
                }
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Text {
                visible: r.estado === "eligiendo" && !wa.listo && !(wa.estado === "sin_vincular")
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: "#ffb080"
                font.bold: true; font.pixelSize: r.fs
                text: r.textoWhatsApp()
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Text {
                visible: r.estado === "eligiendo" && r.apuestas.length > 0
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: "white"; font.bold: true; font.pixelSize: r.fs
                text: r.apuestas.map(a => a.nombre + " → " + a.caballo + " (" + a.monto + ")").join("   ")
                Accessible.role: Accessible.StaticText
                Accessible.name: "Apuestas: " + text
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
            Text {
                visible: r.estado === "carrera"
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: "white"; font.bold: true; font.pixelSize: r.fs
                text: r.ranking
                Accessible.role: Accessible.StaticText
                Accessible.name: "Posiciones: " + text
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
                    texto: "▶ Largar"
                    nombre: r.puedeLargar ? "Largar la carrera" : "Largar igual, sin " + r.faltanApostar.join(", ")
                    onClick: r.largar(true)
                }
                BotonG {
                    tam: r.fs * 0.5
                    texto: r.musicaOn ? "♪ Música: sí" : "♪ Música: no"
                    nombre: r.musicaOn ? "Música encendida. Tocar para apagar" : "Música apagada. Tocar para encender"
                    onClick: r.musicaOn = !r.musicaOn
                }
                BotonG { tam: r.fs * 0.5; texto: "Salir"; onClick: Qt.quit() }
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                color: "#ffd040"; font.bold: true; font.pixelSize: r.fs * 0.7
                text: r.textoWhatsApp()
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }
    }

    // ---------- Vincular WhatsApp: QR grande en el medio (o código con el número) ----------
    Rectangle {
        visible: r.estado === "eligiendo" && wa.estado === "sin_vincular"
        z: 50
        anchors.centerIn: parent
        width: Math.min(parent.width - r.fs * 2, colQr.implicitWidth + r.fs * 2)
        height: Math.min(parent.height - r.fs * 2, colQr.implicitHeight + r.fs * 2)
        radius: r.fs * 0.6
        color: "black"; border.color: "white"; border.width: 3
        Flickable {
            anchors.fill: parent; anchors.margins: r.fs
            contentHeight: colQr.implicitHeight; clip: true
            Row {
                id: colQr
                spacing: r.fs
                Rectangle {
                    // el QR va sobre blanco para que la cámara lo lea bien
                    width: Math.min(r.height * 0.6, r.width * 0.4); height: width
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
                        text: "Esperando QR…"; color: "black"; font.bold: true; font.pixelSize: r.fs
                    }
                }
                Column {
                    width: Math.min(r.fs * 16, r.width * 0.45)
                    spacing: r.fs * 0.5
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "Vincular el WhatsApp del bot"
                        color: "white"; font.bold: true; font.pixelSize: r.fs * 1.3
                        Accessible.role: Accessible.Heading; Accessible.name: text
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "En el celular con el número del bot: WhatsApp › Dispositivos vinculados › Vincular un dispositivo, y escaneá este código."
                        color: "white"; font.bold: true; font.pixelSize: r.fs * 0.8
                        Accessible.role: Accessible.StaticText; Accessible.name: text
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "O con el número (con código de país, ej. 5491122334455):"
                        color: "#ffd040"; font.bold: true; font.pixelSize: r.fs * 0.7
                        Accessible.role: Accessible.StaticText; Accessible.name: text
                    }
                    Rectangle {
                        width: parent.width; height: r.fs * 2
                        color: "black"; border.color: "white"; border.width: 2; radius: r.fs * 0.3
                        TextInput {
                            id: telBot
                            anchors.fill: parent; anchors.margins: r.fs * 0.4
                            verticalAlignment: TextInput.AlignVCenter
                            color: "white"; font.bold: true; font.pixelSize: r.fs
                            inputMethodHints: Qt.ImhDialableCharactersOnly
                            Accessible.role: Accessible.EditableText
                            Accessible.name: "Número del bot"
                        }
                    }
                    BotonG {
                        tam: r.fs * 0.5
                        texto: "Pedir código"
                        onClick: if (telBot.text.trim() !== "") wa.pedirCodigo(telBot.text)
                    }
                    Text {
                        visible: wa.codigo !== ""
                        width: parent.width; wrapMode: Text.WordWrap
                        text: wa.codigo === "…" ? "Pidiendo código…" : "Código: " + wa.codigo + "\nEn WhatsApp › Dispositivos vinculados › Vincular con el número de teléfono."
                        color: "#80ff80"; font.bold: true; font.pixelSize: r.fs
                        Accessible.role: Accessible.StaticText; Accessible.name: text
                    }
                }
            }
        }
    }

    // ---------- Cuadro de apuestas durante la carrera ----------
    Rectangle {
        visible: (r.estado === "cuenta" || r.estado === "carrera") && r.apuestas.length > 0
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
                    text: modelData.nombre + (rr ? (rr.gano ? " ganó " + rr.cambio : (rr.segundo ? " recuperó " + modelData.monto + " (salió 2º)" : " perdió " + (-rr.cambio))) : "")
                          + " · tiene " + r.fichasDe(modelData.nombre)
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

    function textoWhatsApp() {
        if (wa.estado === "sin_wabot") return wa.error
        if (wa.estado === "iniciando") return "WhatsApp: iniciando…"
        if (wa.estado === "sin_vincular") return "WhatsApp: falta vincular el número del bot"
        if (wa.estado === "conectando") return "WhatsApp: conectando…"
        if (wa.estado === "desconectado") return "WhatsApp: sin conexión, reintentando…"
        if (wa.estado === "error") return "WhatsApp: error: " + wa.error
        if (wa.grupo === "") return "Escribí  " + wa.palabra + "  en el grupo de WhatsApp donde quieren jugar"
        return "WhatsApp: grupo " + (wa.nombreGrupo !== "" ? "«" + wa.nombreGrupo + "»" : "elegido")
               + " · para cambiarlo, escribí " + wa.palabra + " en otro grupo"
    }
    // resultado para el grupo de WhatsApp
    function textoResultado() {
        let t = "🏁 *Carrera " + numeroCarrera + "*: ganó el " + ganadorNum + " " + nombreDe(ganadorNum) + "\n"
        t += orden.map((c, i) => (i + 1) + "º " + enCarrera[c] + " " + nombreDe(enCarrera[c])).join(" · ")
        if (apuestas.length > 0) {
            t += "\n"
            for (const a of apuestas) {
                let rr = resultados[a.nombre]
                t += "\n" + a.nombre + (rr.gano ? " ganó " + rr.cambio : (rr.segundo ? " recuperó " + a.monto + " (salió 2º)" : " perdió " + (-rr.cambio)))
                     + " · tiene " + fichasDe(a.nombre)
            }
        }
        for (const n of perdieron) t += "\n❌ *" + n.toUpperCase() + "* PERDIÓ: quedó sin fichas"
        if (campeon !== "") {
            t += "\n\n🏆 *" + campeon.toUpperCase() + "* GANÓ EL TORNEO\n"
            t += tabla.map((x, i) => (i + 1) + "º " + x.nombre + ": " + x.fichas).join("\n")
            t += "\nLa próxima carrera empieza un torneo nuevo."
        }
        return t
    }
    onEstadoChanged: {
        if (estado === "carrera" && apuestas.length > 0) wa.enviar("🔫 ¡Largaron! Carrera " + numeroCarrera)
        if (estado !== "fin") return
        liquidar()
        if (orden.length > 0 && apuestas.length > 0) wa.enviar(textoResultado())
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
