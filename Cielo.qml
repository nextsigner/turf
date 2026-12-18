import QtQuick
import QtQuick3D

// Cielo de la carrera: una esfera grande con la imagen del cielo, siempre centrada en la cámara.
// tipo: 0 día, 1 atardecer, 2 noche, 3 nublado (cielo/cielo0..3.jpg, ver herramientas/cielo.py) y,
// solo en los autos, 4 lluvia. Los autos usan cielos más grandes, con horizonte (cielo/autos0..4.jpg,
// ver herramientas/ambiente_texturas.py).
// Además da la luz que corresponde a cada cielo, para las DirectionalLight de la escena.
Node {
    id: s
    property int tipo: 0
    property bool autos: false
    // color de la bruma a lo lejos (el mismo que tiene el horizonte de la imagen)
    readonly property color bruma: ["#b4cbdd", "#d08a5c", "#1c2740", "#b9c0c8", "#79828b"][tipo]
    property real radio: 5000
    // luz principal (sol o luna), relleno y luz de abajo
    readonly property color solColor: ["#fff4e4", "#ffb27a", "#c8d4ff", "#eef2f6", "#dfe6ee"][tipo]
    readonly property real solBrillo: [1.2, 1.0, 0.75, 0.9, 0.5][tipo]
    readonly property real solAltura: [-50, -20, -55, -60, -65][tipo]       // eulerRotation.x
    readonly property real solGiro: [-60, -75, 40, -60, -60][tipo]          // eulerRotation.y
    readonly property real sombra: [60, 55, 45, 30, 20][tipo]              // cuánto oscurece la sombra
    readonly property color rellenoColor: ["#c8d8ff", "#8090d0", "#6070b0", "#dde4ec", "#c8d2dc"][tipo]
    readonly property real rellenoBrillo: [0.45, 0.4, 0.45, 0.55, 0.5][tipo]
    readonly property string nombre: ["día", "atardecer", "noche", "nublado", "lluvia"][tipo]

    // lo que reflejan los autos con este cielo (herramientas/reflejos.py). Solo se carga si algún
    // material lo usa (Ajustes › Reflejos)
    property alias entorno: texEntorno
    Texture { id: texEntorno; source: Qt.resolvedUrl("cielo/reflejo" + s.tipo + ".hdr"); mappingMode: Texture.LightProbe }

    Model {
        source: "#Sphere"
        scale: Qt.vector3d(s.radio / 50, s.radio / 50, s.radio / 50)
        castsShadows: false
        receivesShadows: false
        materials: PrincipledMaterial {
            lighting: PrincipledMaterial.NoLighting
            baseColorMap: Texture { source: Qt.resolvedUrl((s.autos ? "cielo/autos" : "cielo/cielo") + s.tipo + ".jpg") }
            cullMode: Material.NoCulling
        }
    }
}
