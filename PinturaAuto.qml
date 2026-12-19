import QtQuick
import QtQuick3D

// El material de los autos (Auto.qml lo usa 4 veces: carrocería y ruedas, cada una con su versión
// completa y la liviana). mapaMr: rojo = oclusión (cuánto cielo ve cada punto), verde = rugosidad,
// azul = metal (herramientas/auto_fino.py).
PrincipledMaterial {
    id: p
    property Texture mapaMr: null
    property Texture entorno: null            // lo que refleja (null = sin reflejos)
    property bool barniz: true                // la chapa y los vidrios; las ruedas no llevan
    property real luz: 0                      // faros y luces traseras prendidas
    readonly property bool conReflejos: entorno !== null
    // solo en este material (no en toda la escena), así el resto del juego se ve igual y no pesa más
    lightProbe: entorno
    roughnessMap: mapaMr
    roughnessChannel: Material.G
    roughness: 1                              // (multiplica al mapa)
    metalnessMap: conReflejos ? mapaMr : null  // (sin reflejos, las partes metálicas se verían negras)
    metalnessChannel: Material.B
    metalness: conReflejos ? 1 : 0.1
    occlusionMap: conReflejos ? mapaMr : null
    occlusionChannel: Material.R
    occlusionAmount: 1
    emissiveFactor: Qt.vector3d(luz, luz, luz)
    // barniz: con reflejos, una capa entera y casi espejo sobre la pintura (y la pintura de abajo
    // brilla menos, para no reflejar dos veces lo mismo)
    specularAmount: conReflejos && barniz ? 0.25 : 1
    clearcoatAmount: !barniz ? 0 : (conReflejos ? 1 : 0.4)
    clearcoatRoughnessAmount: conReflejos ? 0.03 : 0.15
    cullMode: Material.NoCulling
}
