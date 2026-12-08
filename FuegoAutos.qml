import QtQuick
import QtQuick3D
import QtQuick3D.Particles3D

// Fuego y humo negro de los autos volcados (partículas de Qt Quick 3D), con una luz naranja que
// titila. Se carga con un Loader3D desde CarreraAutos.qml, como HumoAutos.qml: si Runik no trae
// el módulo de partículas, no se carga y la carrera sigue igual.
Node {
    id: f
    property var carrera: null

    ParticleSystem3D {
        id: sistema
        SpriteParticle3D {
            id: llama
            sprite: Texture { source: Qt.resolvedUrl("suelo/polvo.png") }
            maxAmount: 500
            color: "#ff8a20"
            colorVariation: Qt.vector4d(0.1, 0.25, 0.05, 0.1)
            blendMode: SpriteParticle3D.Screen          // suma luz: brilla
            fadeInDuration: 80
            fadeOutDuration: 350
            billboard: true
        }
        SpriteParticle3D {
            id: humoNegro
            sprite: Texture { source: Qt.resolvedUrl("suelo/polvo.png") }
            maxAmount: 400
            color: "#1c1a18"
            colorVariation: Qt.vector4d(0.04, 0.04, 0.04, 0.15)
            fadeInDuration: 300
            fadeOutDuration: 1500
            billboard: true
        }
        Repeater3D {
            model: f.carrera ? f.carrera.nAutos : 0
            delegate: Node {
                id: punto
                required property int index
                readonly property var c: f.carrera && f.carrera.chocado[index] ? f.carrera.chq[index] : null
                // se prende al rato de empezar a dar vueltas y no se apaga más
                readonly property bool prendido: c !== null && c.t > 0.8
                position: c ? Qt.vector3d(c.x, 14, c.z) : Qt.vector3d(0, -500, 0)
                ParticleEmitter3D {
                    system: sistema
                    particle: llama
                    emitRate: punto.prendido ? 90 : 0
                    lifeSpan: 650
                    lifeSpanVariation: 250
                    particleScale: 7
                    particleScaleVariation: 3
                    particleEndScale: 2
                    shape: ParticleShape3D { type: ParticleShape3D.Cube; extents: Qt.vector3d(22, 4, 40) }
                    velocity: VectorDirection3D { direction: Qt.vector3d(0, 70, 0); directionVariation: Qt.vector3d(18, 25, 18) }
                }
                ParticleEmitter3D {
                    system: sistema
                    particle: humoNegro
                    emitRate: punto.prendido ? 22 : 0
                    lifeSpan: 4200
                    lifeSpanVariation: 1000
                    particleScale: 10
                    particleScaleVariation: 4
                    particleEndScale: 45
                    particleEndScaleVariation: 12
                    position: Qt.vector3d(0, 25, 0)
                    shape: ParticleShape3D { type: ParticleShape3D.Cube; extents: Qt.vector3d(15, 4, 25) }
                    velocity: VectorDirection3D { direction: Qt.vector3d(12, 55, 0); directionVariation: Qt.vector3d(10, 12, 10) }
                }
                // luz del fuego: titila (se nota sobre todo al atardecer y de noche)
                PointLight {
                    visible: punto.prendido
                    y: 40
                    color: "#ff7a28"
                    brightness: punto.prendido ? 1.6 + 0.9 * titila.valor : 0
                    constantFade: 1; linearFade: 0; quadraticFade: 1.2
                    castsShadow: false
                }
            }
        }
    }
    QtObject {
        id: titila
        property real valor: 0
    }
    Timer {
        interval: 70; repeat: true
        running: f.carrera !== null && f.carrera.nChocados > 0
        onTriggered: titila.valor = Math.random()
    }
}
