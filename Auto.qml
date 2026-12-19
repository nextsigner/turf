import QtQuick
import QtQuick3D

// Un auto de la carrera. Mira hacia +Z, con las ruedas apoyadas en y = 0.
// Hay 4 modelos de Meshy AI con sus texturas PBR (auto/auto1..auto4: color, normales,
// rugosidad/metal; ver herramientas/glb_auto.py) y 12 autos: el número elige el modelo
// ((numero - 1) % 4) y la textura con la carrocería de su color (auto/pintura<numero>.jpg).
// giro: ángulo de las ruedas en grados (crece con lo que avanza).
Node {
    id: a
    property int numero: 1
    property color color: "red"          // (el color ya viene en la textura; se usa en el reflejo de los faros)
    property real giro: 0
    // llamarada del escape: cada vez que sube llamaradas sale una (va pegada al auto)
    property int llamaradas: 0
    property bool conLlamas: true
    property real llama: 0               // 1 recién largada .. 0 apagada
    onLlamaradasChanged: if (conLlamas && llamaradas > 0) { animLlama.restart() }
    SequentialAnimation {
        id: animLlama
        NumberAnimation { target: a; property: "llama"; from: 0.4; to: 1; duration: 35 }
        NumberAnimation { target: a; property: "llama"; to: 0.75; duration: 60 }
        NumberAnimation { target: a; property: "llama"; to: 0.95; duration: 45 }
        NumberAnimation { target: a; property: "llama"; to: 0; duration: 140; easing.type: Easing.InQuad }
    }
    property real direccion: 0           // grados que doblan las ruedas de adelante (+ = a la izquierda)
    property real brillo: 0              // 0.3 = 30 % más de brillo
    property real faros: 0.3             // 0 apagados .. 1 de noche (iluminan la pista y a los de adelante)
    property bool luzReal: false         // calidad alta: los faros son una SpotLight de verdad (luz baja);
                                         // en media y baja, los haces dibujados en el piso (luzfaro.png)

    // lo que refleja la chapa (Cielo.entorno), o null sin reflejos (Ajustes › Reflejos)
    property Texture entorno: null

    readonly property var orden: ["auto1", "auto2", "auto3", "auto4"]
    readonly property string modelo: orden[(numero - 1) % 4]
    // medidas de cada modelo (las calcula herramientas/glb_auto.py: auto/modelos.json;
    // faroX, la distancia del centro de cada faro al medio del auto, se midió en el frente)
    readonly property var medidas: ({
        "auto1": { ruedas: [[17.57, 7.16, 32.47], [-16.18, 7.16, 32.22], [13.23, 7.16, -27.76], [-19.05, 7.16, -27.94]],
                   puerta: 21.24, puertaY: 14, techo: 33.4, faroY: 13.77, faroX: 10.6, punta: 54.52 },
        "auto2": { ruedas: [[16.25, 8.19, 30.99], [-16.07, 8.19, 31.68], [19.91, 8.19, -32.87], [-18.88, 8.19, -32.72]],
                   puerta: 20.31, puertaY: 14, techo: 34.93, faroY: 15.13, faroX: 11.3, punta: 54.54 },
        "auto3": { ruedas: [[18.64, 7.45, 30.1], [-18.96, 7.45, 30.6], [18.07, 7.45, -31.18], [-17.91, 7.45, -30.91]],
                   puerta: 22.98, puertaY: 14, techo: 35.3, faroY: 13.84, faroX: 9.3, punta: 54.51 },
        "auto4": { ruedas: [[17.73, 8.02, 31.59], [-17.91, 8.02, 31.53], [17.72, 8.02, -33.39], [-17.73, 8.02, -33.44]],
                   puerta: 22.22, puertaY: 14, techo: 36.61, faroY: 16.27, faroX: 10.5, punta: 54.52 }
    })
    readonly property var m: medidas[modelo]

    // nivel de detalle: 0 completo (unos 52.000 triángulos, textura de 2048 y relieve), 1 medio (9.000,
    // textura de 1024) y 2 lejos (2.600). En la carrera va 1 o 2; el 0 es para verlo de cerca.
    property int nivel: 1
    readonly property string carpeta: "auto/" + modelo + "/"
    // la óptica de los faros (blanco cálido) y las luces traseras (rojo) brillan al atardecer y de
    // noche con la textura de luces del modelo (negra en todo lo demás); de día y nublado, apagadas
    readonly property real luzPropia: (faros > 0.5 ? 0.6 + faros * 1.4 : 0) + brillo
    Texture { id: texColor; source: Qt.resolvedUrl("auto/pintura" + a.numero + ".jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texNormal; source: Qt.resolvedUrl(a.carpeta + "normal.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texMr; source: Qt.resolvedUrl(a.carpeta + "mr.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texLuces; source: Qt.resolvedUrl(a.carpeta + "luces.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texColorL; source: Qt.resolvedUrl("auto/pintura" + a.numero + "_l.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texMrL; source: Qt.resolvedUrl(a.carpeta + "mr_l.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texLucesL; source: Qt.resolvedUrl(a.carpeta + "luces_l.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    PinturaAuto { id: pintura; baseColorMap: texColor; normalMap: texNormal; mapaMr: texMr; emissiveMap: texLuces; entorno: a.entorno; luz: a.luzPropia }
    PinturaAuto { id: pinturaRueda; baseColorMap: texColor; normalMap: texNormal; mapaMr: texMr; entorno: a.entorno; barniz: false }
    PinturaAuto { id: pinturaL; baseColorMap: texColorL; mapaMr: texMrL; emissiveMap: texLucesL; entorno: a.entorno; luz: a.luzPropia }
    PinturaAuto { id: pinturaRuedaL; baseColorMap: texColorL; mapaMr: texMrL; entorno: a.entorno; barniz: false }

    // sombra de contacto: oscurece el piso justo debajo del auto y alrededor de las gomas
    property bool volcado: false
    Model {
        visible: !a.volcado
        source: "#Rectangle"
        y: 0.55
        eulerRotation.x: -90
        scale: Qt.vector3d(0.72, 1.44, 1)
        castsShadows: false
        receivesShadows: false
        materials: PrincipledMaterial {
            lighting: PrincipledMaterial.NoLighting
            alphaMode: PrincipledMaterial.Blend
            baseColorMap: Texture { source: Qt.resolvedUrl(a.carpeta + "sombra.png") }
            depthDrawMode: Material.NeverDepthDraw
        }
    }

    // resplandor de los faros (en la toma del ganador): mira siempre a la cámara
    property bool resplandor: false
    property real giroCamara: 0              // giro de la cámara menos el del auto
    Repeater3D {
        model: 2
        delegate: Model {
            required property int index
            visible: a.resplandor && a.faros > 0.5
            source: "#Rectangle"
            x: (index === 0 ? 1 : -1) * a.m.faroX; y: a.m.faroY; z: a.m.punta - 1
            eulerRotation.y: a.giroCamara
            scale: Qt.vector3d(0.3, 0.3, 1)
            castsShadows: false
            receivesShadows: false
            materials: PrincipledMaterial {
                lighting: PrincipledMaterial.NoLighting
                blendMode: PrincipledMaterial.Screen
                baseColorMap: Texture { source: Qt.resolvedUrl("pista/halo.png") }
                depthDrawMode: Material.NeverDepthDraw
            }
        }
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

    Model { visible: a.nivel === 0; source: Qt.resolvedUrl(a.carpeta + "carroceria.mesh"); materials: [pintura] }
    Model { visible: a.nivel === 1; source: Qt.resolvedUrl(a.carpeta + "carroceria_medio.mesh"); materials: [pinturaL] }
    Model { visible: a.nivel === 2; source: Qt.resolvedUrl(a.carpeta + "carroceria_lejos.mesh"); materials: [pinturaL] }

    // carteles con el número: en las dos puertas
    Model { source: "#Rectangle"; x: a.m.puerta; y: a.m.puertaY; z: -2; eulerRotation.y: 90; scale: Qt.vector3d(0.11, 0.11, 1); materials: [cartel] }
    Model { source: "#Rectangle"; x: -a.m.puerta; y: a.m.puertaY; z: -2; eulerRotation.y: -90; scale: Qt.vector3d(0.11, 0.11, 1); materials: [cartel] }

    // 4 ruedas: cada malla está centrada en su eje y gira sobre él
    Repeater3D {
        model: 4
        delegate: Node {
            required property int index
            position: Qt.vector3d(a.m.ruedas[index][0], a.m.ruedas[index][1], a.m.ruedas[index][2])
            // las de adelante (0 y 1) doblan con la dirección
            eulerRotation.y: index < 2 ? a.direccion : 0
            Node {
                eulerRotation.x: a.giro
                Model { visible: a.nivel === 0; source: Qt.resolvedUrl(a.carpeta + "rueda" + index + ".mesh"); materials: [pinturaRueda] }
                // la liviana es una sola para las 4: en el lado derecho va dada vuelta
                Model { visible: a.nivel > 0; source: Qt.resolvedUrl(a.carpeta + "rueda_l.mesh"); eulerRotation.y: index % 2 ? 180 : 0; materials: [pinturaRuedaL] }
            }
        }
    }

    // la llamarada: dos planos cruzados (acostado y parado) con la textura auto/llama.png, que
    // apuntan hacia atrás desde cada caño (atrás, abajo); brillan solos (sin luz)
    PrincipledMaterial {
        id: matLlama
        baseColorMap: Texture { source: Qt.resolvedUrl("auto/llama.png") }
        alphaMode: PrincipledMaterial.Blend
        blendMode: PrincipledMaterial.Screen
        lighting: PrincipledMaterial.NoLighting
        cullMode: Material.NoCulling
        depthDrawMode: Material.NeverDepthDraw
    }
    // caños de escape de cada modelo (x: + izquierda, - derecha): auto1 doble a la izquierda (uno al
    // lado del otro), Golf uno más al centro, auto3 doble (uno a cada lado)
    readonly property var escapes: ({ "auto1": [15, 6], "auto2": [-6], "auto3": [-15, 15], "auto4": [-15] })
    Repeater3D {
        model: a.escapes[a.modelo] || [-15]
        delegate: Node {
            required property var modelData
            visible: a.llama > 0.01
            position: Qt.vector3d(modelData, 8, -a.m.punta + 2)
            // (ancho en x e y, largo en z: el plano queda a lo largo del auto)
            scale: Qt.vector3d(0.12 + 0.05 * a.llama, 0.12 + 0.05 * a.llama, 0.09 + 0.135 * a.llama)
            Node {
                Model { source: "#Rectangle"; eulerRotation.x: -90; z: -50; materials: [matLlama] }
            }
            Node {
                eulerRotation.z: 90
                Model { source: "#Rectangle"; eulerRotation.x: -90; z: -50; materials: [matLlama] }
            }
        }
    }
}
