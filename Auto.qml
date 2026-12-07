import QtQuick
import QtQuick3D

// Un auto de la carrera (el sedán del STL, ver herramientas/stl_auto.py). Mira hacia +Z.
// numero (1..10) elige el cartel con el número; color: el de la carrocería.
// giro: ángulo de las ruedas en grados (crece con lo que avanza).
Node {
    id: a
    property int numero: 1
    property color color: "red"
    property real giro: 0
    property real brillo: 0          // 0.3 = 30 % más de brillo
    property real faros: 0.3         // 0 apagados .. 1 de noche (iluminan la pista y a los de adelante)

    PrincipledMaterial {
        id: pintura
        baseColor: a.color
        emissiveFactor: Qt.vector3d(a.color.r * a.brillo, a.color.g * a.brillo, a.color.b * a.brillo)
        roughness: 0.32
        metalness: 0.15
        clearcoatAmount: 0.6
        cullMode: Material.NoCulling
    }
    PrincipledMaterial { id: vidrio; baseColor: "#141a22"; roughness: 0.12; metalness: 0.3; cullMode: Material.NoCulling }
    PrincipledMaterial { id: goma; baseColor: "#1a1a1a"; roughness: 0.9; cullMode: Material.NoCulling }
    PrincipledMaterial { id: metal; baseColor: "#c8ccd0"; roughness: 0.3; metalness: 0.6; cullMode: Material.NoCulling }
    PrincipledMaterial { id: faro; baseColor: "#f4f4ec"; emissiveFactor: Qt.vector3d(0.5 + a.faros, 0.5 + a.faros, 0.45 + a.faros * 0.9); roughness: 0.2; cullMode: Material.NoCulling }
    PrincipledMaterial { id: luzRoja; baseColor: "#c01010"; emissiveFactor: Qt.vector3d(0.6 + a.faros * 0.6, 0.05, 0.05); roughness: 0.3; cullMode: Material.NoCulling }

    // luz de los faros: un cono hacia adelante y un poco hacia abajo (la SpotLight mira a -Z: se gira 180°).
    // Sin atenuación por distancia (con atenuación casi no llegaba al asfalto).
    SpotLight {
        position: Qt.vector3d(0, 15, 52)
        eulerRotation: Qt.vector3d(-12, 180, 0)
        color: "#fff6e0"
        brightness: 2.2 * a.faros
        coneAngle: 50
        innerConeAngle: 20
        constantFade: 1
        linearFade: 0
        quadraticFade: 0
        castsShadow: false
        visible: a.faros > 0.5
    }
    // y el reflejo de los faros en el piso (se suma a lo que haya abajo: siempre se ve)
    Model {
        source: "#Rectangle"
        visible: a.faros > 0.5
        y: 0.8; z: 52 + 120
        eulerRotation.x: -90
        scale: Qt.vector3d(1.3, 2.4, 1)
        castsShadows: false
        receivesShadows: false
        materials: PrincipledMaterial {
            lighting: PrincipledMaterial.NoLighting
            blendMode: PrincipledMaterial.Screen
            baseColor: Qt.rgba(1.0 * a.faros * 0.8, 0.95 * a.faros * 0.8, 0.78 * a.faros * 0.8, 1)
            baseColorMap: Texture { source: Qt.resolvedUrl("pista/luzfaro.png") }
            depthDrawMode: Material.NeverDepthDraw
        }
    }    PrincipledMaterial {
        id: cartel
        baseColorMap: Texture { source: Qt.resolvedUrl("auto/numero" + a.numero + ".png"); generateMipmaps: true; mipFilter: Texture.Linear }
        roughness: 0.6
        cullMode: Material.NoCulling
    }

    Model { source: Qt.resolvedUrl("auto/carroceria.mesh"); materials: [pintura] }
    Model { source: Qt.resolvedUrl("auto/vidrios.mesh"); materials: [vidrio] }
    Model { source: Qt.resolvedUrl("auto/faros.mesh"); materials: [faro] }
    Model { source: Qt.resolvedUrl("auto/luces.mesh"); materials: [luzRoja] }

    // carteles con el número: en las dos puertas y en el techo
    Model { source: "#Rectangle"; x: 21.9; y: 13.5; z: -2; eulerRotation.y: 90; scale: Qt.vector3d(0.11, 0.11, 1); materials: [cartel] }
    Model { source: "#Rectangle"; x: -21.9; y: 13.5; z: -2; eulerRotation.y: -90; scale: Qt.vector3d(0.11, 0.11, 1); materials: [cartel] }
    Model { source: "#Rectangle"; y: 34.1; z: -6; eulerRotation.x: -90; eulerRotation.z: 180; scale: Qt.vector3d(0.15, 0.15, 1); materials: [cartel] }

    // 4 ruedas: la malla es la delantera izquierda (centrada en su eje); del otro lado, en espejo
    Repeater3D {
        model: 4
        delegate: Node {
            required property int index
            y: 7.56
            z: index < 2 ? 32.19 : -27.87
            scale.x: index % 2 === 0 ? 1 : -1
            eulerRotation.x: a.giro
            Model { source: Qt.resolvedUrl("auto/cubierta.mesh"); materials: [goma] }
            Model { source: Qt.resolvedUrl("auto/llanta.mesh"); materials: [metal] }
        }
    }
}
