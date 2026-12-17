import QtQuick

// Sonido de la carrera de autos con FluidSynth (ver Fluid.qml). Lo carga CarreraAutos.qml.
// Tiene las mismas funciones que SonidoAutosAnterior.qml.
Item {
    id: s
    property var r: null                        // la carrera (CarreraAutos.qml)
    property var fx: null                       // Fluid.qml
    readonly property int n: r ? r.nAutos : 0

    // canales: del 16 al 31 pueden cambiar de tono. El 9 y el 25 son de batería: no se usan
    function cMotor(i) { return i < 9 ? 16 + i : 26 }
    function cCorte(i) { return i < 9 ? i : 10 }
    readonly property int cPetardos: 11
    readonly property int cEfectos: 12
    readonly property var cFuego: [13, 14]
    readonly property int cRodadura: 27
    readonly property int cGomas: 28
    readonly property int cMusica: 29
    // programas de turf.sf2
    readonly property int pMotor: 0
    readonly property int pCorte: 5
    readonly property int pRodadura: 11
    readonly property int pGomas: 12
    readonly property int pFuego: 13
    readonly property int pEfectos: 14
    readonly property int pPetardos: 15
    readonly property int pMusica: 16

    Component.onCompleted: {
        for (let i = 0; i < n; i++) { fx.volumen(cMotor(i), 0.1); fx.volumen(cCorte(i), 0.3) }
        fx.volumen(cEfectos, 1); fx.volumen(cPetardos, 1)
        nuevaMusica()
        aplicarEscena()
        for (const i of r.cortando) if (i >= 0) corte(i, true)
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
        function onEscenaMotorChanged() { s.aplicarEscena() }
    }

    // ---------- Sonidos de una vez ----------
    function pitar(verde) { fx.golpe(cEfectos, pEfectos, verde ? 61 : 60, 1) }
    function choque(vol) { fx.golpe(cEfectos, pEfectos, 62, vol) }
    property int petardoSig: 0
    function petardo(i, vol) {
        petardoSig = (petardoSig + 1) % 3
        fx.paneo(cPetardos, lado(r.qs[i]))
        fx.golpe(cPetardos, pPetardos, 48 + 12 * petardoSig + Math.floor(Math.random() * 6) - 3, 0.9 * vol)
    }

    // ---------- Motores ----------
    function fase() { return Math.floor(Math.random() * 8) }       // que no arranquen todos en el mismo punto
    // escenaMotor: "nada", "ralenti" (vista libre), "corte" (semáforo) o "carrera"
    function aplicarEscena() {
        let e = r.escenaMotor
        actualizar()                            // primero los volúmenes
        for (let i = 0; i < n; i++) {
            if (e === "ralenti" || e === "carrera") { if (!fx.suena(cMotor(i))) fx.loop(cMotor(i), pMotor + i % 5, fase()) }
            else fx.parar(cMotor(i))
            corte(i, e === "corte")
        }
        if (e === "carrera") { fx.loop(cRodadura, pRodadura, fase()); fx.loop(cGomas, pGomas, fase()) }
        else { fx.parar(cRodadura); fx.parar(cGomas) }
    }
    // el sonido "al corte" del auto i (con reloj, para sincronizar las llamaradas: los 5 duran 2 s)
    property var corteDesde: ({})
    function corte(i, si) {
        if (!si) { fx.parar(cCorte(i)); return }
        if (fx.suena(cCorte(i))) return
        let f = fase()
        actualizar()
        fx.loop(cCorte(i), pCorte + i % 5, f)
        corteDesde[i] = Date.now() - f * 250
    }
    function segundosCorte(i) { return fx.suena(cCorte(i)) ? ((Date.now() - corteDesde[i]) % 2000) / 1000 : -1 }

    // de qué lado de la cámara está q (-1 izquierda a 1 derecha; cerca de la cámara, más al centro)
    function lado(q) {
        if (!q) return 0
        let dx = q.x - r.camX, dz = q.z - r.camZ, a = r.camYaw * Math.PI / 180
        return 0.9 * (dx * Math.cos(a) - dz * Math.sin(a)) / Math.max(250, Math.hypot(dx, dz))
    }
    Timer { interval: 33; repeat: true; running: true; onTriggered: s.actualizar() }
    // Todo se mezcla en una sola salida: cuantos más autos suenan juntos, más bajo va cada uno,
    // para que la suma no sature (al corte suenan todos a la vez y muy fuerte)
    readonly property real nivelMotor: Math.min(1, Math.sqrt(5 / Math.max(1, n)))
    readonly property real nivelCorte: 0.9 / Math.sqrt(Math.max(1, n))
    function actualizar() {
        if (!r || !fx || r.qs.length !== n) return
        let lento = r.escalaTiempo < 0.9, enCarrera = r.estado === "carrera" || r.estado === "fin", arden = []
        for (let i = 0; i < n; i++) {
            let q = r.qs[i], cerca = Math.max(0, Math.min(1, 1 - Math.hypot(q.x - r.camX, q.z - r.camZ) / 1700)), l = lado(q)
            // motor: más fuerte cerca de la cámara; al cambiar de marcha (sin acelerar un instante) baja
            // (en la vista libre: ralentí bajito; sube con las vueltas cuando acelera)
            let libre = r.vistaLibre ? 0.55 + 0.6 * (r.rpms[i] - 0.3) : 1
            fx.volumen(cMotor(i), r.chocado[i] ? 0 : nivelMotor * (0.06 + 0.36 * cerca) * libre * (r.cortes[i] > 0 ? 0.55 : 1) * (0.75 + 0.25 * r.rpms[i]) * (lento ? 0.45 : 1))
            fx.paneo(cMotor(i), l)
            fx.velocidad(cMotor(i), Math.max(0.4, Math.min(1.8, r.rpms[i] / 0.72 * r.doppler[i])))
            // al corte (en la vista libre, al terminar se apaga suave)
            if (fx.suena(cCorte(i)) || r.escenaMotor === "corte" || r.vistaLibre) {
                fx.volumen(cCorte(i), (r.vistaLibre ? 0.8 * r.fundidoCorte[i] : nivelCorte) * Math.min(1, 0.3 + 0.8 * cerca))
                fx.paneo(cCorte(i), l)
            }
            if (enCarrera && r.chocado[i] && r.chq[i] && r.chq[i].t > 0.8) arden.push(r.chq[i])
        }
        // rodadura, viento y silbido del auto más cercano
        fx.volumen(cRodadura, enCarrera ? Math.min(0.8, 0.9 * r.rodaduraVel * r.rodaduraVel * (0.25 + 0.75 * r.rodaduraCerca)) : 0)
        fx.velocidad(cRodadura, Math.max(0.5, Math.min(1.8, (0.55 + 0.9 * r.rodaduraVel) * r.rodaduraDop)))
        // gomas: fuerte al largar; en las curvas más suave
        fx.volumen(cGomas, r.estado !== "carrera" ? 0 : Math.min(1, r.frenadaMax * 1.3) * (r.tCarrera < r.tPatinar ? 0.7 : 0.13) * (lento ? 0.5 : 1))
        // fuego de los volcados (2 como mucho)
        for (let k = 0; k < 2; k++) {
            let c = arden[k]
            if (!c) { fx.parar(cFuego[k]); continue }
            fx.volumen(cFuego[k], 0.7 * Math.max(0.05, Math.min(1, 1 - Math.hypot(c.x - r.camX, c.z - r.camZ) / 1800)))
            fx.paneo(cFuego[k], lado(c))
            if (!fx.suena(cFuego[k])) fx.loop(cFuego[k], pFuego, fase())
        }
    }
}
