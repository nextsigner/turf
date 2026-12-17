import QtQuick

// Sonido con FluidSynth (Ajustes › Sonido › Fluid): un solo sintetizador mezcla todos los
// sonidos y la música en una única salida de audio, en vez de un reproductor por sonido.
// Usa el plugin runik-fluidsynth-plugin, que Runik descarga la primera vez, y el SoundFont
// sonidos/turf.sf2 (lo arma herramientas/soundfont.py: ahí está qué es cada programa y tecla).
// Vive en main.qml. Los juegos lo usan desde SonidoAutosFluid.qml y SonidoCaballosFluid.qml.
// Mientras no esté listo (descargando, o un Runik sin plugins) suena lo de siempre.
Item {
    id: fl
    property bool usar: false
    property var sinte: null
    readonly property bool listo: sinte !== null
    property string estado: ""                  // para mostrar en Ajustes
    readonly property string nombrePlugin: "runik-fluidsynth-plugin"
    property bool instalando: false
    // lo último que se mandó a cada canal, para no repetir
    property var controles: ({})
    property var tonos: ({})
    property var notas: ({})                    // canal -> tecla del loop que está sonando

    onUsarChanged: usar ? preparar() : cerrar()
    Component.onDestruction: cerrar()

    function preparar() {
        if (sinte || instalando) return
        if (typeof plugins === "undefined") {
            estado = "Este Runik no tiene plugins: actualizá el APK. Suena el anterior."
            return
        }
        if (plugins.cargar(nombrePlugin)) { crear(); return }
        instalando = true
        estado = "Descargando FluidSynth… mientras tanto suena el anterior."
        plugins.instalar(nombrePlugin)
    }
    Connections {
        target: typeof plugins !== "undefined" ? plugins : null
        ignoreUnknownSignals: true
        function onProgreso(nombre, recibido, total) {
            if (fl.instalando && nombre === fl.nombrePlugin)
                fl.estado = "Descargando FluidSynth: " + (recibido / 1048576).toFixed(1) + " MB. Mientras tanto suena el anterior."
        }
        function onInstalado(nombre, ok, error) {
            if (!fl.instalando || nombre !== fl.nombrePlugin) return
            fl.instalando = false
            if (!ok) fl.estado = "No se pudo cargar FluidSynth: " + error + ". Suena el anterior."
            else if (fl.usar) fl.crear()
        }
    }
    function crear() {
        let s = null
        try { s = Qt.createQmlObject('import runik.FluidSynth; FluidSynth { }', fl, "sinte") }
        catch (e) { estado = "No se pudo crear FluidSynth: " + e + ". Suena el anterior."; return }
        s.eco = false
        s.volumen = 0.5                         // deja margen para que muchos sonidos juntos no saturen
        s.soundFont = String(Qt.resolvedUrl("sonidos/turf.sf2"))
        if (!s.listo) {
            estado = "FluidSynth: " + s.error + ". Suena el anterior."
            s.destroy()
            return
        }
        controles = ({}); tonos = ({}); notas = ({})
        for (let c = 0; c < 32; c++) {
            s.control(c, 7, 127); s.control(c, 10, 64)      // volumen y paneo
            s.control(c, 91, 0); s.control(c, 93, 0)        // sin eco ni coro
        }
        estado = "FluidSynth funcionando."
        console.log("[turf] sonido por FluidSynth")
        sinte = s                               // recién ahora los juegos lo ven listo
    }
    function cerrar() {
        let s = sinte
        sinte = null
        estado = ""
        if (s) { s.callar(); s.destroy() }
    }

    // ---------- Para los juegos ----------
    function control(canal, numero, valor) {
        let k = canal * 128 + numero
        if (!sinte || controles[k] === valor) return
        controles[k] = valor
        sinte.control(canal, numero, valor)
    }
    // volumen de 0 a 1, igual que el de los reproductores (en MIDI la fuerza va al cuadrado)
    function midi(v) { return Math.round(127 * Math.sqrt(Math.max(0, Math.min(1, v)))) }
    function volumen(canal, v) { control(canal, 7, midi(v)) }
    // lado: -1 izquierda, 0 centro, 1 derecha
    function paneo(canal, lado) { control(canal, 10, Math.round(64 + 50 * Math.max(-1, Math.min(1, lado)))) }
    // velocidad: como playbackRate (1 = normal, 2 = una octava arriba). Solo canales 16 a 31.
    function velocidad(canal, x) {
        let t = Math.round(12 * Math.log2(Math.max(0.26, Math.min(3.9, x))) * 25) / 25
        if (!sinte || tonos[canal] === t) return
        tonos[canal] = t
        sinte.afinar(canal, t)
    }
    function suena(canal) { return notas[canal] !== undefined }
    // loop: empieza en uno de 8 puntos del sonido (fase 0 a 7)
    function loop(canal, programa, fase) {
        if (!sinte) return
        parar(canal)
        sinte.programa(canal, programa)
        notas[canal] = 60 + fase
        sinte.tocar(canal, 60 + fase, 127)
    }
    function parar(canal) {
        if (notas[canal] === undefined) return
        if (sinte) sinte.soltar(canal, notas[canal])
        delete notas[canal]
    }
    // sonido de una sola vez
    function golpe(canal, programa, tecla, v) {
        if (!sinte || v <= 0) return
        sinte.programa(canal, programa)
        sinte.tocar(canal, tecla, Math.max(1, midi(v)))
    }
    function callar() {
        notas = ({})
        if (sinte) sinte.callar()
    }
}
