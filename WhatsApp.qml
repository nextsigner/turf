import QtQuick
import unik.UnikQProcess 1.0

// Conexión con WhatsApp a través de wabot, el puente que trae Runik (ver WHATSAPP.md en el
// repo de Runik). wabot corre en el mismo celular y se usa por HTTP en 127.0.0.1:8081.
// Vive en main.qml: sigue igual al cambiar de juego (caballos o autos).
//
// - Arranca wabot si no está corriendo.
// - Mientras no esté vinculado, ofrece el QR (qrUrl) o el código (pedirCodigo).
// - El grupo del juego se elige escribiendo "turf" en ese grupo. Queda guardado.
// - Al abrir un juego manda un aviso para anotarse ("escribí yo", enviar()); después, en cada
//   carrera, solo las 2 encuestas (encuesta()). Al empezar
//   una carrera nueva (nuevaRonda()) borra todo lo de la anterior: sus encuestas y lo que
//   escribió la gente (textos, fotos, stickers…; para borrar lo de otros, la cuenta del bot
//   tiene que ser administradora del grupo). En el grupo queda solo la carrera en curso.
// - Avisa los votos del grupo (señal voto) con el nombre de cada jugador en el juego.

Item {
    id: wa
    readonly property string base: "http://127.0.0.1:8081"
    // sin_wabot (Runik viejo o no arrancó), iniciando, sin_vincular, conectando, conectado, desconectado, error
    property string estado: "iniciando"
    property bool hayQr: false
    property int qrVersion: 0
    readonly property string qrUrl: hayQr ? base + "/qr.png?v=" + qrVersion : ""
    property string numero: ""
    property string version: ""                 // versión de wabot (la del APK de Runik)
    readonly property bool puedeBorrar: version !== "" && version !== "1.0"
    // ocultar en la encuesta quién votó cada opción: wabot 1.4
    readonly property bool puedeOcultar: { let v = version.split(".").map(Number); return v[0] > 1 || (v[0] === 1 && v[1] >= 4) }
    property string problema: ""                // último problema al mandar o borrar (se muestra en pantalla)
    property string error: ""
    property string grupo: ""                   // id del grupo (…@g.us)
    property string nombreGrupo: ""
    property string codigo: ""                  // código para vincular con el número
    property string palabra: "turf"             // escribir esto en el grupo para jugar ahí
    readonly property bool listo: estado === "conectado" && grupo !== ""
    property real ultimo: -1                    // último evento visto (-1: todavía no preguntó)
    property double ultimoArranque: 0
    property var quien: ({})                    // id de WhatsApp -> nombre en el juego

    // de: id de WhatsApp; nombre: el de su WhatsApp (único en el juego)
    signal voto(string de, string nombre, string encuesta, var opciones)
    signal mensaje(string de, string nombre, string texto)      // textos del grupo (ej. "yo" para anotarse)
    signal grupoElegido()

    function carpeta() { try { return unik.getPath(4) + "/wabot" } catch (e) { return "" } }
    property bool carpetaCreada: false
    function crearCarpeta() {
        if (carpetaCreada) return
        try { if (!unik.fileExist(carpeta())) unik.mkdir(carpeta()) } catch (e) {}
        carpetaCreada = true
    }
    function archivoGrupo() { return carpeta() + "/turf_grupo.json" }
    function archivoEnviadas() { return carpeta() + "/turf_encuestas.json" }
    // mensajes de la carrera en curso, para borrar en la próxima: [{chat, id, de}]
    // (encuestas del bot sin "de"; se guardan, por si la app se reinicia)
    property var enviadas: []

    UnikQProcess {
        id: proceso
        // lo que escribe wabot se ve con el botón "log" de Runik
        onLogDataChanged: { let t = String(proceso.getLogData()).trim(); if (t !== "") console.log("wabot:", t) }
    }

    Component.onCompleted: {
        try {
            if (unik.fileExist(archivoGrupo())) {
                let g = JSON.parse(unik.getFile(archivoGrupo()))
                grupo = g.id || ""; nombreGrupo = g.nombre || ""
            }
        } catch (e) {}
        try { if (unik.fileExist(archivoEnviadas())) enviadas = JSON.parse(unik.getFile(archivoEnviadas())) || [] } catch (e) { enviadas = [] }
        consultarEstado()
    }

    function pedir(metodo, ruta, cuerpo, cb) {
        let x = new XMLHttpRequest()
        x.onreadystatechange = function() {
            if (x.readyState !== XMLHttpRequest.DONE) return
            let d = null
            try { d = JSON.parse(x.responseText) } catch (e) {}
            if (cb) cb(x.status, d)
        }
        x.open(metodo, base + ruta)
        if (cuerpo !== undefined && cuerpo !== null) {
            x.setRequestHeader("Content-Type", "application/json")
            x.send(JSON.stringify(cuerpo))
        } else x.send()
    }

    function arrancar() {
        if (Date.now() - ultimoArranque < 10000) return
        ultimoArranque = Date.now()
        let exe = unik.getPath(1) + "/libwabot.so"
        let datos = carpeta()
        crearCarpeta()
        let ok = false
        try { ok = proceso.iniciar(exe, ["-datos", datos]) } catch (e) { ok = false }
        console.log("wabot:", exe, ok ? "arrancó" : "no arrancó")
        if (!ok) {
            estado = "sin_wabot"
            error = "Este Runik no trae WhatsApp (wabot): actualizá el APK"
        }
    }

    function consultarEstado() {
        pedir("GET", "/estado", null, function(st, d) {
            if (st !== 200 || !d) {
                seCorto = true
                if (estado !== "sin_wabot") estado = "iniciando"
                arrancar()
                return
            }
            estado = d.estado
            hayQr = d.hayQr === true
            numero = d.numero || ""
            version = d.version || ""
            error = d.error || ""
            if (estado !== "sin_vincular") codigo = ""
            if (ultimo < 0) ultimo = d.ultimo     // no repetir lo viejo al recargar la app
            else if (seCorto || d.ultimo < ultimo) releer()
            seCorto = false
        })
    }
    Timer { interval: 1000; repeat: true; running: true; onTriggered: { wa.vigilarPausa(); wa.consultarEstado() } }

    // ---------- que no se quede sordo ----------
    // wabot numera los eventos desde 1 cada vez que arranca. Si se cerró y volvió a arrancar, hay
    // que leer otra vez desde 0: si no, se ignoraban los mensajes nuevos hasta pasar el número viejo.
    property bool seCorto: false
    property bool releido: false
    property var vistos: ({})                   // eventos ya procesados, para no repetirlos al releer
    property int recibidos: 0                   // mensajes y votos que llegaron (se ve en pantalla)
    readonly property double inicio: Date.now()
    function releer() { console.log("wabot: arrancó de nuevo, releo los mensajes"); releido = true; ultimo = 0 }
    function yaVisto(e) {
        let k = [e.tipo, e.id || "", e.encuesta || "", e.de, e.hora, (e.opciones || []).join("|")].join("~")
        if (vistos[k] || (releido && e.hora < inicio - 600000)) return true   // al releer, nada de antes de abrir turf
        vistos[k] = true
        return false
    }
    // Android congela Runik y wabot al pasar a otra app (ej. a WhatsApp para escribir "yo"). Al volver,
    // la conexión puede estar muerta y wabot tarda hasta 3 minutos en notarlo, siempre "conectado".
    // Después de una pausa, si en 4 segundos no llegó nada, se reinicia wabot: al conectarse de
    // nuevo WhatsApp le entrega lo pendiente.
    property double ultimoLatido: 0
    property int recibidosAlVolver: 0
    function vigilarPausa() {
        let ahora = Date.now()
        if (ultimoLatido > 0 && ahora - ultimoLatido > 8000 && estado === "conectado") {
            recibidosAlVolver = recibidos
            alVolver.restart()
        }
        ultimoLatido = ahora
    }
    Timer {
        id: alVolver; interval: 4000
        onTriggered: if (wa.recibidos === wa.recibidosAlVolver && !wa.mandando) wa.reiniciarWabot()
    }
    function reiniciarWabot() {
        console.log("wabot: vuelvo de una pausa sin mensajes, lo reinicio")
        pedir("POST", "/terminar", {}, function(st, d) { seCorto = true; ultimoArranque = 0 })
    }
    Timer { interval: 4000; repeat: true; running: wa.hayQr; onTriggered: wa.qrVersion++ }

    // texto corto del estado, para mostrar en pantalla
    function texto() {
        if (estado === "sin_wabot") return error
        if (estado === "iniciando") return "WhatsApp: iniciando…"
        if (estado === "sin_vincular") return "WhatsApp: falta vincular el número del bot"
        if (estado === "conectando") return "WhatsApp: conectando…"
        if (estado === "desconectado") return "WhatsApp: sin conexión, reintentando…"
        if (estado === "error") return "WhatsApp: error: " + error
        if (grupo === "") return "Escribí  " + palabra + "  en el grupo de WhatsApp donde quieren jugar"
        let t = "WhatsApp: grupo " + (nombreGrupo !== "" ? "«" + nombreGrupo + "»" : "elegido") + " · wabot " + version + " · recibidos " + recibidos
        if (!puedeBorrar) t += "\nEste Runik no puede borrar mensajes: actualizá el APK (wabot 1.2)"
        else if (problema !== "") t += "\n" + problema
        return t
    }

    // ---------- eventos del grupo ----------
    property bool preguntando: false
    property double preguntadoEn: 0
    property int numeroPedido: 0
    Timer {
        interval: 500; repeat: true
        running: wa.estado === "conectado" && wa.ultimo >= 0
        onTriggered: {
            // si un pedido queda colgado (ej. por una pausa de Android), a los 5 s se pide de nuevo
            if (wa.preguntando && Date.now() - wa.preguntadoEn < 5000) return
            wa.preguntando = true
            wa.preguntadoEn = Date.now()
            let pedido = ++wa.numeroPedido
            wa.pedir("GET", "/eventos?desde=" + wa.ultimo, null, function(st, d) {
                if (pedido !== wa.numeroPedido) return
                wa.preguntando = false
                if (st !== 200 || !d) return
                if (d.ultimo < wa.ultimo) { wa.releer(); return }
                for (const e of d.eventos) {
                    if (e.n <= wa.ultimo) continue
                    wa.ultimo = e.n
                    if (wa.yaVisto(e)) continue
                    wa.recibidos++
                    wa.procesar(e)
                }
            })
        }
    }
    function procesar(e) {
        if (e.tipo === "mensaje" && e.chat.endsWith("@g.us")
                && e.texto.trim().toLowerCase() === palabra && e.chat !== grupo) {
            elegirGrupo(e.chat)
            anotarParaBorrar(e)
            return
        }
        if (e.chat !== grupo) return
        if (e.tipo === "otro") { anotarParaBorrar(e); return }
        if (e.tipo === "mensaje") {
            anotarParaBorrar(e)
            mensaje(e.de, nombreDeJugador(e.de, e.nombre || ""), e.texto)
            return
        }
        if (e.tipo !== "voto") return
        voto(e.de, nombreDeJugador(e.de, e.nombre || ""), e.encuesta, e.opciones || [])
    }
    // el nombre es el de su WhatsApp; si dos se llaman igual, al segundo se le agrega un número
    function nombreDeJugador(de, nombre) {
        if (quien[de] !== undefined) return quien[de]
        nombre = nombre.trim()
        if (nombre === "") nombre = "Jugador " + de.split("@")[0].slice(-4)
        let n = nombre.substring(0, 20), base = n, k = 2
        let usados = Object.keys(quien).map(x => quien[x])
        while (usados.indexOf(n) >= 0) n = base.substring(0, 17) + " " + (k++)
        let q = Object.assign({}, quien); q[de] = n; quien = q
        return n
    }
    // foto de perfil de un jugador (por su nombre en el juego), servida por wabot 1.3 (/foto);
    // con un wabot más viejo, o si la persona la oculta, la imagen no carga
    function fotoUrl(nombre) {
        for (const de in quien) if (quien[de] === nombre) return base + "/foto?de=" + encodeURIComponent(de)
        return ""
    }
    function elegirGrupo(id) {
        grupo = id
        nombreGrupo = ""
        guardarGrupo()
        grupoElegido()
        pedir("GET", "/grupos", null, function(st, d) {
            if (st !== 200 || !d || !d.grupos) return
            for (const g of d.grupos) if (g.id === id) { nombreGrupo = g.nombre; guardarGrupo() }
        })
    }
    function guardarGrupo() {
        try { crearCarpeta(); unik.setFile(archivoGrupo(), JSON.stringify({ id: grupo, nombre: nombreGrupo })) } catch (e) {}
    }

    // ---------- vincular con el número (sin escanear el QR) ----------
    function pedirCodigo(telefono) {
        codigo = "…"
        pedir("POST", "/vincular", { telefono: telefono }, function(st, d) {
            codigo = (st === 200 && d && d.codigo) ? d.codigo : ""
            if (codigo === "") error = (d && d.error) ? d.error : "No se pudo pedir el código"
        })
    }

    // ---------- carrera nueva: borrar las encuestas de la anterior ----------
    function anotarParaBorrar(e) {
        if (!e.id) return
        let l = enviadas.slice(); l.push({ chat: e.chat, id: e.id, de: e.de }); enviadas = l
        guardarEnviadas()
    }
    function nuevaRonda() {
        for (const m of enviadas) {
            let c = cola.slice()
            c.push({ ruta: "/borrar", cuerpo: { chat: m.chat, id: m.id, de: m.de || "" }, cb: null, intentos: 0 })
            cola = c
        }
        enviadas = []
        guardarEnviadas()
        siguiente()
    }
    function guardarEnviadas() {
        try { crearCarpeta(); unik.setFile(archivoEnviadas(), JSON.stringify(enviadas)) } catch (e) {}
    }

    // ---------- mensajes y encuestas (en orden, de a uno; reintenta si se cortó) ----------
    // texto al grupo (se borra al empezar la carrera siguiente, como todo lo demás)
    function enviar(texto) {
        if (grupo === "") return
        let c = cola.slice(), chat = grupo
        c.push({ ruta: "/enviar", cuerpo: { chat: chat, texto: texto },
                 cb: function(id) {
                     let l = wa.enviadas.slice(); l.push({ chat: chat, id: id }); wa.enviadas = l
                     wa.guardarEnviadas()
                 }, intentos: 0 })
        cola = c
        siguiente()
    }
    property var cola: []
    property bool mandando: false
    // ocultar: que WhatsApp no muestre quién votó cada opción (con un wabot viejo se ven igual)
    function encuesta(pregunta, opciones, cb, ocultar) {
        if (grupo === "") return
        let c = cola.slice()
        let chat = grupo
        c.push({ ruta: "/encuesta", cuerpo: { chat: chat, pregunta: pregunta, opciones: opciones, maximo: 1, ocultar: ocultar === true },
                 cb: function(id) {
                     let l = wa.enviadas.slice(); l.push({ chat: chat, id: id }); wa.enviadas = l
                     wa.guardarEnviadas()
                     if (cb) cb(id)
                 }, intentos: 0 })
        cola = c
        siguiente()
    }
    function siguiente() {
        if (mandando || cola.length === 0 || estado !== "conectado") return
        mandando = true
        let it = cola[0]
        pedir("POST", it.ruta, it.cuerpo, function(st, d) {
            mandando = false
            if (st === 200 && d && d.ok) {
                cola = cola.slice(1)
                if (it.cb) it.cb(d.id)
            } else if (++it.intentos >= 5 || (st >= 400 && st < 500)) {
                let que = it.ruta === "/borrar" ? "borrar un mensaje" : (it.ruta === "/enviar" ? "mandar el aviso" : "mandar la encuesta")
                problema = "No se pudo " + que + " (" + st + (d && d.error ? ": " + d.error : "") + ")"
                console.log("wabot:", problema)
                cola = cola.slice(1)
            }
            reintento.restart()
        })
    }
    Timer { id: reintento; interval: 300; onTriggered: wa.siguiente() }
    Timer { interval: 2000; repeat: true; running: wa.cola.length > 0; onTriggered: wa.siguiente() }
}
