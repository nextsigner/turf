import QtQuick
import QtMultimedia

// Sonido anterior de la carrera de autos (Ajustes › Sonido › Anterior): un MediaPlayer por
// sonido. Lo carga CarreraAutos.qml; tiene las mismas funciones que SonidoAutosFluid.qml.
Item {
    id: s
    property var r: null                        // la carrera (CarreraAutos.qml)

    Component.onCompleted: {
        aplicarEscena()
        for (const i of r.cortando) if (i >= 0) corte(i, true)
    }
    Connections { target: s.r; function onEscenaMotorChanged() { s.aplicarEscena() } }
    function aplicarEscena() {
        switch (r.escenaMotor) {
        case "ralenti": motor.ralenti(); break
        case "corte": motor.limitar(); break
        case "carrera": motor.play(); break
        default: motor.stop()
        }
    }
    function nuevaMusica() { musica.play() }
    function pitar(verde) { let p = verde ? pitidoVerde : pitidoRojo; p.stop(); p.play() }
    function choque(vol) { sonidoChoque.vol = vol; sonidoChoque.stop(); sonidoChoque.play() }
    // el sonido "al corte" del auto i, desde cualquier punto del loop
    function corte(i, si) {
        let m = limitadores.objectAt(i)
        if (!m) return
        if (si) { m.play(); if (m.duration > 0) m.position = Math.floor(Math.random() * m.duration) } else m.stop()
    }
    function segundosCorte(i) { let m = limitadores.objectAt(i); return m ? m.segundos() : -1 }
    // petardeos: 3 reproductores que se van turnando
    property int petardoSig: 0
    function petardo(i, vol) {
        let p = petardos.objectAt(petardoSig); petardoSig = (petardoSig + 1) % 3
        if (!p) return
        p.vol = vol; p.playbackRate = 0.85 + 0.3 * Math.random(); p.stop(); p.play()
    }
    property var rates: r.nArr(0.42)

    // ---------- Música de fondo: 4 temas originales, uno distinto en cada carrera ----------
    // (ver herramientas/musica_galope.py y herramientas/canciones.py)
    MediaPlayer {
        id: musica
        source: Qt.resolvedUrl(r.canciones[r.cancion])
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            id: salida
            volume: r.volMusica
        }
        Component.onCompleted: { s.elegirSalida(); play() }
    }
    // Salida de audio: si hay un dispositivo Bluetooth (o auriculares) se usa ese.
    // Qt fija la salida al crear el AudioOutput y no sigue sola los cambios de Android,
    // así que se vuelve a elegir cada vez que cambia la lista de dispositivos.
    MediaDevices {
        id: dispositivos
        onAudioOutputsChanged: s.elegirSalida()
        onDefaultAudioOutputChanged: s.elegirSalida()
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

    // ---------- Semáforo ----------
    MediaPlayer { id: pitidoRojo; source: Qt.resolvedUrl("sonidos/rojo.wav"); audioOutput: AudioOutput { device: salida.device; volume: 1.0 } }
    MediaPlayer { id: pitidoVerde; source: Qt.resolvedUrl("sonidos/verde.wav"); audioOutput: AudioOutput { device: salida.device; volume: 1.0 } }

    // ---------- Motores ----------
    // Un motor distinto por carril (5 sonidos: 4, 6, 8 y 5 cilindros, con cambios de marcha y
    // loops de distinto largo); cada uno suena más fuerte cuanto más cerca está ese auto de la
    // cámara. Las gomas chirrían cuando sale humo (al frenar fuerte y al largar).
    Instantiator {
        id: motores
        model: r.nAutos
        delegate: MediaPlayer {
            required property int index
            source: Qt.resolvedUrl("sonidos/motor" + (index % 5 + 1) + ".wav")
            loops: MediaPlayer.Infinite
            pitchCompensation: false          // que al acelerar suba el tono (como un motor de verdad)
            playbackRate: s.rates[index]
            audioOutput: AudioOutput {
                device: salida.device
                volume: {
                    if (r.qs.length !== r.nAutos) return 0.2
                    let q = r.qs[index], d = Math.hypot(q.x - r.camX, q.z - r.camZ)
                    let v = 0.06 + 0.36 * Math.max(0, Math.min(1, 1 - d / 1700))
                    // al cambiar de marcha (sin acelerar un instante) baja
                    // (en la vista libre: ralentí bajito; sube con las vueltas cuando acelera)
                    let libre = r.vistaLibre ? 0.55 + 0.6 * (r.rpms[index] - 0.3) : 1
                    if (r.chocado[index]) return 0
                    return v * libre * (r.cortes[index] > 0 ? 0.55 : 1) * (0.75 + 0.25 * r.rpms[index]) * (r.escalaTiempo < 0.9 ? 0.45 : 1)
                }
            }
        }
    }
    // en el semáforo: los 5 motores "al corte" (wantatatata), cada uno con su ritmo
    Instantiator {
        id: limitadores
        model: r.nAutos
        delegate: MediaPlayer {
            id: lim
            required property int index
            source: Qt.resolvedUrl("sonidos/corte" + (index % 5 + 1) + ".wav")
            loops: MediaPlayer.Infinite
            // dónde va el sonido (para sincronizar las llamaradas): la última posición que avisó
            // el reproductor y cuándo, y se interpola con el reloj
            property real posMs: 0
            property real posCuando: 0
            onPositionChanged: { posMs = lim.position; posCuando = Date.now() }
            function segundos() {
                if (playbackState !== MediaPlayer.PlayingState || duration <= 0) return -1
                return ((posMs + (Date.now() - posCuando)) % duration) / 1000
            }
            audioOutput: AudioOutput {
                device: salida.device
                volume: {
                    if (r.qs.length !== r.nAutos) return 0.5
                    let q = r.qs[index], d = Math.hypot(q.x - r.camX, q.z - r.camZ)
                    let g = r.vistaLibre ? r.fundidoCorte[index] : 1       // al terminar un corte se apaga suave
                    return g * Math.min(1, 0.3 + 0.8 * Math.max(0, Math.min(1, 1 - d / 1700)))   // fuerte: por encima de la música
                }
            }
        }
    }
    // motor.limitar(): al corte en la grilla; motor.play(): carrera (y chirrido); motor.stop(): nada
    QtObject {
        id: motor
        function todos(inst, f) { for (let i = 0; i < r.nAutos; i++) { let m = inst.objectAt(i); if (m) f(m) } }
        function ralenti() {
            todos(motores, m => m.play()); desfasar.restart()
        }
        function limitar() {
            todos(motores, m => m.stop()); todos(limitadores, m => m.play())
            desfasarCorte.restart()
        }
        function play() {
            todos(limitadores, m => m.stop()); todos(motores, m => m.play())
            gomas.play(); rodadura.play(); desfasar.restart()
        }
        function stop() {
            todos(limitadores, m => m.stop()); todos(motores, m => m.stop())
            gomas.stop(); rodadura.stop()
        }
    }
    Timer {
        id: desfasarCorte; interval: 120
        onTriggered: { for (let i = 0; i < r.nAutos; i++) { let m = limitadores.objectAt(i); if (m && m.duration > 0) m.position = Math.floor(Math.random() * m.duration) } }
    }
    // que no arranquen todos los motores en el mismo punto del loop
    Timer {
        id: desfasar; interval: 120
        onTriggered: { for (let i = 0; i < r.nAutos; i++) { let m = motores.objectAt(i); if (m && m.duration > 0) m.position = Math.floor(Math.random() * m.duration) } }
    }
    MediaPlayer {
        id: sonidoChoque
        property real vol: 1
        source: Qt.resolvedUrl("sonidos/choque.wav")
        audioOutput: AudioOutput { device: salida.device; volume: sonidoChoque.vol }
    }
    Instantiator {
        id: sonidosFuego
        model: r.nAutos
        delegate: MediaPlayer {
            id: fg
            required property int index
            readonly property var c: r.chocado[index] ? r.chq[index] : null
            readonly property bool prendido: c !== null && c.t > 0.8 && (r.estado === "carrera" || r.estado === "fin")
            source: Qt.resolvedUrl("sonidos/fuego.wav")
            loops: MediaPlayer.Infinite
            onPrendidoChanged: prendido ? play() : stop()
            audioOutput: AudioOutput {
                device: salida.device
                volume: fg.c ? 0.7 * Math.max(0.05, Math.min(1, 1 - Math.hypot(fg.c.x - r.camX, fg.c.z - r.camZ) / 1800)) : 0
            }
        }
    }
    Instantiator {
        id: petardos
        model: 3
        delegate: MediaPlayer {
            id: pet
            property real vol: 0
            required property int index
            source: Qt.resolvedUrl("sonidos/petardo" + (index + 1) + ".wav")
            pitchCompensation: false
            audioOutput: AudioOutput { device: salida.device; volume: 0.9 * pet.vol }
        }
    }
    MediaPlayer {
        id: rodadura
        source: Qt.resolvedUrl("sonidos/rodadura.wav")
        loops: MediaPlayer.Infinite
        pitchCompensation: false
        playbackRate: Math.round(Math.max(0.5, Math.min(1.8, (0.55 + 0.9 * r.rodaduraVel) * r.rodaduraDop)) * 50) / 50
        audioOutput: AudioOutput {
            device: salida.device
            volume: r.estado === "carrera" || r.estado === "fin" ? Math.min(0.8, 0.9 * r.rodaduraVel * r.rodaduraVel * (0.25 + 0.75 * r.rodaduraCerca)) : 0
        }
    }
    // el playbackRate cambia de a saltitos (cada 80 ms), no en cada cuadro
    Timer {
        interval: 80; repeat: true
        running: r.vistaLibre || r.estado === "cuenta" || r.estado === "carrera" || r.estado === "fin"
        onTriggered: s.rates = r.rpms.map((x, i) => Math.round(Math.max(0.4, Math.min(1.8, x / 0.72 * r.doppler[i])) * 50) / 50)
    }
    MediaPlayer {
        id: gomas
        source: Qt.resolvedUrl("sonidos/gomas.wav")
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            device: salida.device
            // fuerte al largar; en las curvas más suave
            volume: r.estado !== "carrera" ? 0 : Math.min(1, r.frenadaMax * 1.3) * (r.tCarrera < r.tPatinar ? 0.7 : 0.13) * (r.escalaTiempo < 0.9 ? 0.5 : 1)
        }
    }
}
