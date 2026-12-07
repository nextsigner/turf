import QtQuick
import QtQuick3D
import QtQuick3D.Particles3D

// Polvo y terrones de tierra que levantan los cascos de los caballos (partículas de Qt Quick 3D).
// Se carga con un Loader3D desde CarreraCaballos.qml: si esta versión de Runik no trae el módulo
// de partículas, no se carga y la carrera sigue igual, sin polvo.
Node {
    id: p
    property var carrera: null

    ParticleSystem3D {
        id: sistema
        logging: true
        SpriteParticle3D {
            id: polvo
            sprite: Texture { source: Qt.resolvedUrl("suelo/polvo.png") }
            maxAmount: 450
            color: "#b89870"
            colorVariation: Qt.vector4d(0.06, 0.06, 0.06, 0.25)
            fadeInDuration: 120
            fadeOutDuration: 800
            billboard: true
        }
        // terrones de tierra que saltan de los cascos y caen
        SpriteParticle3D {
            id: terron
            sprite: Texture { source: Qt.resolvedUrl("suelo/polvo.png") }
            maxAmount: 250
            color: "#4a2e1a"
            colorVariation: Qt.vector4d(0.05, 0.04, 0.03, 0)
            fadeOutDuration: 200
            billboard: true
        }
        Gravity3D { particles: [terron]; magnitude: 520; direction: Qt.vector3d(0, -1, 0) }
        Repeater3D {
            model: 5
            delegate: ParticleEmitter3D {
                system: sistema      // explícito: creado por Repeater3D (o dentro de un Node) no encuentra solo su sistema
                required property int index
                readonly property real v: p.carrera ? p.carrera.vs[index] : 0
                particle: terron
                position: p.carrera ? Qt.vector3d(p.carrera.carril(index), 2, p.carrera.zs[index] - 28) : Qt.vector3d(0, -100, 0)
                emitRate: Math.min(1, v / 143) * 12
                lifeSpan: 700
                lifeSpanVariation: 200
                particleScale: 2
                particleScaleVariation: 0.9
                particleEndScale: 1.6
                velocity: VectorDirection3D {
                    direction: Qt.vector3d(0, 75, -70)
                    directionVariation: Qt.vector3d(22, 30, 30)
                }
            }
        }
        Repeater3D {
            model: 5
            delegate: ParticleEmitter3D {
                system: sistema      // explícito: creado por Repeater3D (o dentro de un Node) no encuentra solo su sistema
                required property int index
                readonly property real v: p.carrera ? p.carrera.vs[index] : 0
                particle: polvo
                // detrás de los cascos traseros
                position: p.carrera ? Qt.vector3d(p.carrera.carril(index), 2, p.carrera.zs[index] - 32) : Qt.vector3d(0, -100, 0)
                emitRate: Math.min(1, v / 143) * 24
                lifeSpan: 1000
                lifeSpanVariation: 350
                particleScale: 9
                particleScaleVariation: 3.6
                particleEndScale: 19.8
                particleEndScaleVariation: 7.2
                particleRotationVariation: Qt.vector3d(0, 0, 180)
                velocity: VectorDirection3D {
                    direction: Qt.vector3d(0, 16, -35)
                    directionVariation: Qt.vector3d(18, 10, 22)
                }
            }
        }
    }
    // diagnóstico (ver el log de Runik): partículas vivas cada 3 segundos mientras corren
    Timer {
        interval: 3000; repeat: true
        running: p.carrera && p.carrera.estado === "carrera"
        onTriggered: console.warn("[turf] polvo: partículas vivas", sistema.loggingData.particlesUsed, "de", sistema.loggingData.particlesMax)
    }
}
