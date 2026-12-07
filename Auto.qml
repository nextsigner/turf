import QtQuick
import QtQuick3D

// Un auto de la carrera. Mira hacia +Z, con las ruedas apoyadas en y = 0.
// Hay 4 modelos de Meshy AI con su textura (Golf, sedán blanco, sedán plateado y Jetta;
// ver herramientas/glb_auto.py) y 12 autos: el número elige el modelo ((numero - 1) % 4)
// y la textura con la carrocería de su color (auto/pintura<numero>.jpg).
// giro: ángulo de las ruedas en grados (crece con lo que avanza).
Node {
    id: a
    property int numero: 1
    property color color: "red"          // (el color ya viene en la textura; se usa en el reflejo de los faros)
    property real giro: 0
    property real brillo: 0              // 0.3 = 30 % más de brillo
    property real faros: 0.3             // 0 apagados .. 1 de noche (iluminan la pista y a los de adelante)
    property bool luzReal: false         // calidad alta: los faros son una SpotLight de verdad (luz baja);
                                         // en media y baja, los haces dibujados en el piso (luzfaro.png)

    readonly property var orden: ["golf", "sedan_blanco", "sedan_plateado", "jetta"]
    readonly property string modelo: orden[(numero - 1) % 4]
    // medidas de cada modelo (las calcula herramientas/glb_auto.py: auto/modelos.json;
    // faroX, la distancia del centro de cada faro al medio del auto, se midió en el frente)
    readonly property var medidas: ({
        "golf":           { ruedas: [[16.25, 8.19, 30.99], [-16.07, 8.19, 31.68], [19.91, 8.19, -32.87], [-18.88, 8.19, -32.72]],
                            puerta: 20.31, puertaY: 14, techo: 34.93, faroY: 15.54, faroX: 12.9, punta: 54.54 },
        "sedan_blanco":   { ruedas: [[17.57, 7.91, 32.47], [-16.18, 7.91, 32.22], [13.23, 7.91, -27.76], [-19.05, 7.91, -27.94]],
                            puerta: 21.24, puertaY: 14, techo: 33.4, faroY: 13.86, faroX: 15.2, punta: 54.52 },
        "sedan_plateado": { ruedas: [[17.73, 8.71, 31.59], [-17.91, 8.71, 31.53], [17.72, 8.71, -33.39], [-17.73, 8.71, -33.44]],
                            puerta: 22.22, puertaY: 14, techo: 36.61, faroY: 16.91, faroX: 15.2, punta: 54.52 },
        "jetta":          { ruedas: [[18.64, 8.71, 30.1], [-18.96, 8.71, 30.6], [18.07, 8.71, -31.18], [-17.91, 8.71, -30.91]],
                            puerta: 22.98, puertaY: 14, techo: 35.3, faroY: 13.85, faroX: 14.3, punta: 54.51 }
    })
    readonly property var m: medidas[modelo]

    // la textura del modelo con la carrocería del color de este auto; faros y luces traseras
    // brillan (más de noche) con la textura de luces del modelo (negra en todo lo demás)
    PrincipledMaterial {
        id: pintura
        baseColorMap: Texture { source: Qt.resolvedUrl("auto/pintura" + a.numero + ".jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
        emissiveMap: Texture { source: Qt.resolvedUrl("auto/" + a.modelo + "/luces.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
        emissiveFactor: Qt.vector3d(0.35 + a.faros * 1.3 + a.brillo, 0.35 + a.faros * 1.3 + a.brillo, 0.35 + a.faros * 1.2 + a.brillo)
        roughness: 0.38
        metalness: 0.1
        clearcoatAmount: 0.4
        cullMode: Material.NoCulling
    }

    // calidad alta: luz baja de verdad. Una SpotLight ancha y muy brillante, metida un poco hacia
    // atrás en el auto e inclinada hacia abajo, de modo que el borde de arriba del cono quede apenas
    // debajo de la horizontal (-2°, el corte neto de una luz baja). Por ser ancha y salir de más atrás,
    // en la trompa ya ilumina todo el ancho del auto y la mancha en el asfalto queda casi cuadrada
    // (unos 17 m de largo por otro tanto de ancho al final).
    // coneAngle es de borde a borde: 64° => de -2° a -66° bajo la horizontal al inclinarla 34°.
    SpotLight {
        visible: a.luzReal && a.faros > 0.5
        position: Qt.vector3d(0, a.m.faroY, a.m.punta - 22)
        eulerRotation: Qt.vector3d(-34, 180, 0)        // la SpotLight mira a -Z: se gira 180° y se baja 34°
        color: "#fff4dc"
        brightness: 7 * a.faros
        coneAngle: 64
        innerConeAngle: 56                              // corte neto: solo se difuminan los últimos grados
        constantFade: 1
        linearFade: 0
        quadraticFade: 0
        castsShadow: false
    }
    // calidad media y baja: los dos haces de los faros dibujados en el piso, uno delante de cada faro: salen angostos y se
    // abren en abanico hasta juntarse adelante (pista/luzfaro.png, herramientas/luzfaro.py).
    // Se suman a lo que haya abajo: siempre se ven.
    Repeater3D {
        model: 2
        delegate: Node {
            required property int index
            readonly property real lado: index === 0 ? 1 : -1
            x: lado * a.m.faroX
            z: a.m.punta - 4
            eulerRotation.y: lado * 3                 // apenas hacia afuera
            visible: a.faros > 0.5 && !a.luzReal
            Model {
                source: "#Rectangle"
                y: 0.8; z: 128
                eulerRotation.x: -90
                scale: Qt.vector3d(1.2, 2.6, 1)           // 120 de ancho al final y 260 de largo
                castsShadows: false
                receivesShadows: false
                materials: PrincipledMaterial {
                    lighting: PrincipledMaterial.NoLighting
                    blendMode: PrincipledMaterial.Screen
                    baseColor: Qt.rgba(1.0 * a.faros * 0.7, 0.95 * a.faros * 0.7, 0.78 * a.faros * 0.7, 1)
                    baseColorMap: Texture { source: Qt.resolvedUrl("pista/luzfaro.png") }
                    depthDrawMode: Material.NeverDepthDraw
                }
            }
        }
    }
    PrincipledMaterial {
        id: cartel
        baseColorMap: Texture { source: Qt.resolvedUrl("auto/numero" + a.numero + ".png"); generateMipmaps: true; mipFilter: Texture.Linear }
        roughness: 0.6
        cullMode: Material.NoCulling
    }

    Model { source: Qt.resolvedUrl("auto/" + a.modelo + "/carroceria.mesh"); materials: [pintura] }

    // carteles con el número: en las dos puertas y en el techo
    Model { source: "#Rectangle"; x: a.m.puerta; y: a.m.puertaY; z: -2; eulerRotation.y: 90; scale: Qt.vector3d(0.11, 0.11, 1); materials: [cartel] }
    Model { source: "#Rectangle"; x: -a.m.puerta; y: a.m.puertaY; z: -2; eulerRotation.y: -90; scale: Qt.vector3d(0.11, 0.11, 1); materials: [cartel] }
    Model { source: "#Rectangle"; y: a.m.techo; z: -6; eulerRotation.x: -90; eulerRotation.z: 180; scale: Qt.vector3d(0.15, 0.15, 1); materials: [cartel] }

    // 4 ruedas: cada malla está centrada en su eje y gira sobre él
    Repeater3D {
        model: 4
        delegate: Node {
            required property int index
            position: Qt.vector3d(a.m.ruedas[index][0], a.m.ruedas[index][1], a.m.ruedas[index][2])
            eulerRotation.x: a.giro
            Model { source: Qt.resolvedUrl("auto/" + a.modelo + "/rueda" + index + ".mesh"); materials: [pintura] }
        }
    }
}
