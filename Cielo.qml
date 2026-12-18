import QtQuick
import QtQuick3D

// Cielo de la carrera: una esfera grande con la imagen del cielo, siempre centrada en la cámara.
// tipo: 0 día, 1 atardecer, 2 noche, 3 nublado (cielo/cielo0..3.jpg, ver herramientas/cielo.py).
// Además da la luz que corresponde a cada cielo, para las DirectionalLight de la escena.
Node {
    id: s
    property int tipo: 0
    property real radio: 5000
    // luz principal (sol o luna), relleno y luz de abajo
    readonly property color solColor: ["#fff4e4", "#ffb27a", "#c8d4ff", "#eef2f6"][tipo]
    readonly property real solBrillo: [1.2, 1.0, 0.75, 0.9][tipo]
    readonly property real solAltura: [-50, -20, -55, -60][tipo]       // eulerRotation.x
    readonly property real solGiro: [-60, -75, 40, -60][tipo]          // eulerRotation.y
    readonly property real sombra: [60, 55, 45, 30][tipo]              // cuánto oscurece la sombra
    readonly property color rellenoColor: ["#c8d8ff", "#8090d0", "#6070b0", "#dde4ec"][tipo]
    readonly property real rellenoBrillo: [0.45, 0.4, 0.45, 0.55][tipo]
    readonly property string nombre: ["día", "atardecer", "noche", "nublado"][tipo]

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
            baseColorMap: Texture { source: Qt.resolvedUrl("cielo/cielo" + s.tipo + ".jpg") }
            cullMode: Material.NoCulling
        }
    }
}
