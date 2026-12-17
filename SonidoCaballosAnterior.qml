import QtQuick
import QtMultimedia

// Sonido anterior de la carrera de caballos (Ajustes › Sonido › Anterior): un MediaPlayer por
// sonido. Lo carga CarreraCaballos.qml; tiene las mismas funciones que SonidoCaballosFluid.qml.
Item {
    id: s
    property var r: null                        // la carrera (CarreraCaballos.qml)

    function nuevaMusica() { musica.play() }
    function largada() { disparo.stop(); disparo.play(); sonidoGatera.stop(); sonidoGatera.play() }
    function relincho(i, cual, vol) {
        sonidoRelincho.source = Qt.resolvedUrl("sonidos/relincho" + cual + ".wav")
        sonidoRelincho.vol = vol
        sonidoRelincho.stop(); sonidoRelincho.play()
    }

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

    // ---------- Gateras: golpe metálico y campana al abrirse (sonidos/gatera.wav) ----------
    MediaPlayer {
        id: sonidoGatera
        source: Qt.resolvedUrl("sonidos/gatera.wav")
        audioOutput: AudioOutput { device: salida.device; volume: 1.0 }
    }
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
                    let d = Math.hypot(r.carril(gp.index) - r.camaraEscena.position.x, r.zs[gp.index] - r.camaraEscena.position.z)
                    return (0.12 + 0.55 * Math.max(0, Math.min(1, 1 - d / 900))) * Math.min(1, gp.vel / 80)
                }
            }
        }
    }
    MediaPlayer {
        id: sonidoRelincho
        property real vol: 0.8
        audioOutput: AudioOutput { device: salida.device; volume: sonidoRelincho.vol }
    }
    MediaPlayer {
        id: disparo
        source: Qt.resolvedUrl("sonidos/disparo.wav")
        audioOutput: AudioOutput { device: salida.device; volume: 1.0 }
    }
}
