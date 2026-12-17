import QtQuick
import QtMultimedia

// Giro de la ruleta con el sonido anterior (Ajustes › Sonido › Anterior). Lo carga Preguntas.qml.
Item {
    id: s
    property bool giro15: false
    signal empezo()
    function sonar() { sonidoGiro.stop(); sonidoGiro.play() }
    MediaPlayer {
        id: sonidoGiro
        source: Qt.resolvedUrl(s.giro15 ? "sonidos/ruleta_giro15.wav" : "sonidos/ruleta_giro12.wav")
        audioOutput: AudioOutput { volume: 0.9 }
        onPlaybackStateChanged: if (playbackState === MediaPlayer.PlayingState) s.empezo()
    }
}
