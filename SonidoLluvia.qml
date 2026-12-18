import QtQuick
import QtMultimedia

// Ruido de la lluvia (sonidos/lluvia.wav, herramientas/lluvia.py), mientras llueve.
Item {
    MediaPlayer {
        id: ll
        source: Qt.resolvedUrl("sonidos/lluvia.wav")
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput { volume: 0.35 }
    }
    Component.onCompleted: ll.play()
}
