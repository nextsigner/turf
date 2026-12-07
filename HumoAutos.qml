import QtQuick
import QtQuick3D
import QtQuick3D.Particles3D

// Humo de las gomas cuando los autos frenan fuerte antes de una curva, y chispas cuando pasan
// por los pianos en la curva (partículas de Qt Quick 3D). Se carga con un Loader3D desde
// CarreraAutos.qml: si esta versión de Runik no trae el módulo de partículas, no se carga y la
// carrera sigue igual.
Node {
    id: h
    property var carrera: null

    ParticleSystem3D {
        id: sistema
        logging: true
        SpriteParticle3D {
            id: humo
            sprite: Texture { source: Qt.resolvedUrl("suelo/polvo.png") }
            maxAmount: 350
            color: "#d0d0d0"
            colorVariation: Qt.vector4d(0.05, 0.05, 0.05, 0.2)
            fadeInDuration: 150
            fadeOutDuration: 900
            billboard: true
        }
        SpriteParticle3D {
            id: chispa
            sprite: Texture { source: Qt.resolvedUrl("suelo/polvo.png") }
            maxAmount: 150
            color: "#ffc040"
            colorVariation: Qt.vector4d(0.1, 0.15, 0.1, 0)
            fadeOutDuration: 120
            billboard: true
        }
        Gravity3D { particles: [chispa]; magnitude: 600; direction: Qt.vector3d(0, -1, 0) }
        Repeater3D {
            model: 5
            delegate: Node {
                required property int index
                readonly property var q: h.carrera && h.carrera.qs.length === 5 ? h.carrera.qs[index] : null
                readonly property real d: h.carrera ? h.carrera.desvios[index] : 0
                // humo: atrás del auto, en las ruedas traseras
                ParticleEmitter3D {
                    particle: humo
                    position: parent.q ? Qt.vector3d(parent.q.x - parent.q.tx * 30, 4, parent.q.z - parent.q.tz * 30) : Qt.vector3d(0, -100, 0)
                    emitRate: h.carrera ? h.carrera.frenadas[parent.index] * 26 : 0
                    lifeSpan: 1300
                    lifeSpanVariation: 400
                    particleScale: 18
                    particleScaleVariation: 6
                    particleEndScale: 48
                    particleEndScaleVariation: 18
                    velocity: VectorDirection3D { direction: Qt.vector3d(0, 14, 0); directionVariation: Qt.vector3d(14, 6, 14) }
                }
                // chispas: del costado que pisa el piano
                ParticleEmitter3D {
                    particle: chispa
                    position: parent.q ? Qt.vector3d(parent.q.x + parent.q.tz * (parent.d > 0 ? 24 : -24), 1.5,
                                                     parent.q.z - parent.q.tx * (parent.d > 0 ? 24 : -24)) : Qt.vector3d(0, -100, 0)
                    emitRate: h.carrera ? h.carrera.chispas[parent.index] * 32 : 0
                    lifeSpan: 380
                    lifeSpanVariation: 150
                    particleScale: 2.1
                    particleScaleVariation: 0.9
                    particleEndScale: 0.9
                    velocity: VectorDirection3D {
                        direction: parent.q ? Qt.vector3d(-parent.q.tx * 120, 70, -parent.q.tz * 120) : Qt.vector3d(0, 70, 0)
                        directionVariation: Qt.vector3d(50, 40, 50)
                    }
                }
            }
        }
    }
    Timer {
        interval: 3000; repeat: true
        running: h.carrera && h.carrera.estado === "carrera"
        onTriggered: console.log("[turf] humo: partículas vivas", sistema.loggingData.particlesUsed, "de", sistema.loggingData.particlesMax)
    }
}
