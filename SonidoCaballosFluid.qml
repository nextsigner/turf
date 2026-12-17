import QtQuick

// Sonido de la carrera de caballos con FluidSynth (ver Fluid.qml). Lo carga CarreraCaballos.qml.
// Tiene las mismas funciones que SonidoCaballosAnterior.qml.
Item {
    id: s
    property var r: null                        // la carrera (CarreraCaballos.qml)
    property var fx: null                       // Fluid.qml
    readonly property int cEfectos: 12
    readonly property int cRelincho: 11
    readonly property int cGalope: 16           // 16 a 20, uno por caballo
    readonly property int cMusica: 29
    readonly property int pGalope: 10
    readonly property int pEfectos: 14
    readonly property int pMusica: 16

    Component.onCompleted: {
        fx.volumen(cEfectos, 1); fx.volumen(cRelincho, 1)
        nuevaMusica()
    }
    Component.onDestruction: if (fx) fx.callar()

    // ---------- Música ----------
    function nuevaMusica() {
        fx.volumen(cMusica, r.volMusica)
        if (r.musicaOn) fx.loop(cMusica, pMusica + r.cancion, 0)
        else fx.parar(cMusica)
    }
    Connections {
        target: s.r
        function onVolMusicaChanged() { s.fx.volumen(s.cMusica, s.r.volMusica) }
        function onMusicaOnChanged() { s.nuevaMusica() }
    }

    // ---------- Sonidos de una vez ----------
    function largada() { fx.golpe(cEfectos, pEfectos, 63, 1); fx.golpe(cEfectos, pEfectos, 64, 1) }   // disparo y gateras
    function relincho(i, cual, vol) {
        fx.paneo(cRelincho, lado(i))
        fx.golpe(cRelincho, pEfectos, 64 + cual, vol)
    }

    // ---------- Galope: los cascos van al ritmo del tranco ----------
    function lado(i) {
        let c = r.camaraEscena, dx = r.carril(i) - c.position.x, dz = r.zs[i] - c.position.z, a = c.eulerRotation.y * Math.PI / 180
        return 0.9 * (dx * Math.cos(a) - dz * Math.sin(a)) / Math.max(150, Math.hypot(dx, dz))
    }
    Timer { interval: 33; repeat: true; running: true; onTriggered: s.actualizar() }
    function actualizar() {
        if (!r || !fx) return
        let corre = r.estado === "carrera" || r.estado === "fin", p = r.camaraEscena.position
        for (let i = 0; i < 5; i++) {
            let c = cGalope + i, vel = r.vs[i] * (r.estado === "carrera" ? r.kVel : 1)
            if (!corre || vel <= 15) { fx.parar(c); continue }
            let d = Math.hypot(r.carril(i) - p.x, r.zs[i] - p.z)
            fx.volumen(c, (0.12 + 0.55 * Math.max(0, Math.min(1, 1 - d / 900))) * Math.min(1, vel / 80))
            fx.paneo(c, lado(i))
            fx.velocidad(c, Math.max(0.3, Math.min(2.2, vel / r.velBase)))
            if (!fx.suena(c)) fx.loop(c, pGalope, Math.floor(Math.random() * 8))
        }
    }
}
