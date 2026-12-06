import QtQuick
import QtQuick3D

// Un caballo de la carrera. Mira hacia +Z.
// numero (1..5) elige la textura (pelaje y número del paño).
// fase: ciclo del galope en radianes. intensidad: 0 quieto .. 1 galope pleno.
Node {
    id: c
    property int numero: 1
    property real fase: 0
    property real intensidad: 0
    property bool voltearTextura: false
    property real brillo: 0          // 0.3 = 30 % más de brillo (se suma la propia textura como luz)

    function pata(desfase, amplitud) { return amplitud * Math.sin(fase + desfase) * intensidad }

    Texture {
        id: texPelo
        source: Qt.resolvedUrl("caballo/textura" + c.numero + ".jpg")
        flipV: c.voltearTextura
        generateMipmaps: true
        mipFilter: Texture.Linear
    }
    PrincipledMaterial {
        id: pelo
        baseColorMap: texPelo
        emissiveMap: texPelo
        emissiveFactor: Qt.vector3d(c.brillo, c.brillo, c.brillo)
        roughness: 0.75
        metalness: 0
        cullMode: Material.NoCulling
    }

    Node {
        // sube y baja con cada tranco, y se hamaca un poco
        y: 1.6 * Math.abs(Math.sin(c.fase)) * c.intensidad
        eulerRotation.x: 2.5 * Math.sin(c.fase + 1.2) * c.intensidad

        Model { source: Qt.resolvedUrl("caballo/cuerpo.mesh"); materials: [pelo] }
        Node {
            position: Qt.vector3d(0, 52, 22)
            eulerRotation.x: 6 * Math.sin(c.fase + 2.0) * c.intensidad
            Model { source: Qt.resolvedUrl("caballo/cabeza.mesh"); materials: [pelo] }
        }
        Node {
            position: Qt.vector3d(0, 31, 10)
            eulerRotation.x: c.pata(2.4, 28)
            Model { source: Qt.resolvedUrl("caballo/delIzq.mesh"); materials: [pelo] }
        }
        Node {
            position: Qt.vector3d(0, 31, 10)
            eulerRotation.x: c.pata(3.0, 28)
            Model { source: Qt.resolvedUrl("caballo/delDer.mesh"); materials: [pelo] }
        }
        Node {
            position: Qt.vector3d(0, 31, -33)
            eulerRotation.x: c.pata(0.0, 24)
            Model { source: Qt.resolvedUrl("caballo/traIzq.mesh"); materials: [pelo] }
        }
        Node {
            position: Qt.vector3d(0, 31, -33)
            eulerRotation.x: c.pata(0.6, 24)
            Model { source: Qt.resolvedUrl("caballo/traDer.mesh"); materials: [pelo] }
        }
    }
}
