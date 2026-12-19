import QtQuick
import QtQuick3D

// El circuito y todo lo que lo rodea en la carrera de autos: pasto, asfalto, pianos, leca,
// guardarraíl, gomas, carteles, boxes, gradas con público, árboles, torres de luz, banderas y
// lluvia. Las mallas las arma herramientas/ambiente.py (pista/<circuito>/dia y noche: las de noche
// ya traen la luz de las torres en el color de cada vértice) y las texturas ambiente_texturas.py.
Node {
    id: a
    required property var carrera              // CarreraAutos.qml
    property Texture entorno: null             // lo que refleja el asfalto mojado (Cielo.entorno)
    readonly property var circ: carrera.circ
    readonly property int cielo: carrera.cielo
    readonly property bool noche: cielo === 2
    readonly property bool lluvia: cielo === 4
    // Ajustes › Ambiente: completo, o liviano (sin relieve ni objetos, y con los árboles simples)
    readonly property bool completo: carrera.ajustes ? carrera.ajustes.ambiente : true
    readonly property string base: "pista/" + circ.nombre + (noche ? "/noche/" : "/dia/")
    readonly property string basePista: base + (circ.abierta ? "c" + carrera.nCarriles + "/" : "")
    // en la recta, lo de la derecha está armado para 5 carriles: se corre según cuántos haya
    readonly property real corrimiento: circ.abierta ? 50 * (carrera.nCarriles - 5) : 0

    // ---------- Piso ----------
    Texture { id: texCesped; source: Qt.resolvedUrl("suelo/cesped.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texCespedN; source: Qt.resolvedUrl("suelo/cesped_n.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texAsfalto; source: Qt.resolvedUrl("pista/asfalto.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texAsfaltoN; source: Qt.resolvedUrl("pista/asfalto_n.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texMojado; source: Qt.resolvedUrl("pista/asfalto_mojado.jpg"); scaleU: 0.37; scaleV: 0.37; generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texObjetos; source: Qt.resolvedUrl("pista/objetos.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texHojas; source: Qt.resolvedUrl("fondo/hojas.png"); generateMipmaps: true; mipFilter: Texture.Linear }
    Texture { id: texAgujas; source: Qt.resolvedUrl("fondo/agujas.png"); generateMipmaps: true; mipFilter: Texture.Linear }

    PrincipledMaterial {
        id: matPasto
        baseColor: a.lluvia ? "#e6e6e6" : "white"
        baseColorMap: texCesped
        normalMap: a.completo ? texCespedN : null
        normalStrength: 0.8
        roughness: 1
        specularAmount: 0.3
    }
    Model { source: Qt.resolvedUrl(a.base + "suelo.mesh"); castsShadows: false; materials: [matPasto] }
    Loader3D { active: a.circ.abierta; sourceComponent: Model { z: a.corrimiento; source: Qt.resolvedUrl(a.base + "suelo_der.mesh"); castsShadows: false; materials: [matPasto] } }

    // asfalto: con lluvia se oscurece, y los charcos (asfalto_mojado.jpg) reflejan el cielo
    Model {
        source: Qt.resolvedUrl(a.basePista + "asfalto.mesh")
        castsShadows: false
        materials: PrincipledMaterial {
            baseColor: a.lluvia ? "#c4c4c4" : "white"
            baseColorMap: texAsfalto
            normalMap: a.completo ? texAsfaltoN : null
            normalStrength: a.lluvia ? 0.2 : 0.8
            roughnessMap: a.lluvia ? texMojado : null
            roughnessChannel: Material.G
            roughness: a.lluvia ? 1 : 0.78
            lightProbe: a.lluvia ? a.entorno : null
            cullMode: Material.NoCulling
        }
    }
    // marcas de frenadas (transparentes, se funden en las puntas)
    Loader3D {
        active: !a.circ.abierta
        sourceComponent: Model {
            source: Qt.resolvedUrl(a.base + "frenadas.mesh")
            castsShadows: false
            materials: PrincipledMaterial { alphaMode: PrincipledMaterial.Blend; roughness: 0.9; cullMode: Material.NoCulling; depthDrawMode: Material.NeverDepthDraw }
        }
    }
    Model {
        source: Qt.resolvedUrl(a.basePista + "lineas.mesh")
        castsShadows: false
        materials: PrincipledMaterial { roughness: 0.9; cullMode: Material.NoCulling }
    }
    // pianos: pintura gastada, dientes y borde de hormigón
    Model {
        source: Qt.resolvedUrl(a.basePista + "pianos.mesh")
        castsShadows: false
        materials: PrincipledMaterial {
            baseColorMap: Texture { source: Qt.resolvedUrl("pista/piano.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
            roughness: a.lluvia ? 0.35 : 0.7
            cullMode: Material.NoCulling
        }
    }
    // leca afuera de las curvas (solo el Gálvez tiene curvas tan cerradas)
    Loader3D {
        active: a.circ.nombre === "galvez"
        sourceComponent: Model {
            source: Qt.resolvedUrl(a.base + "grava.mesh")
            castsShadows: false
            materials: PrincipledMaterial {
                baseColor: a.lluvia ? "#c8c8c8" : "white"
                baseColorMap: Texture { source: Qt.resolvedUrl("suelo/grava.jpg"); generateMipmaps: true; mipFilter: Texture.Linear }
                roughness: 1
                cullMode: Material.NoCulling
            }
        }
    }
    // línea de largada y llegada a cuadros
    Model {
        source: Qt.resolvedUrl("pista/" + a.circ.nombre + (a.circ.abierta ? "/c" + a.carrera.nCarriles : "") + "/llegada.mesh")
        castsShadows: false
        materials: PrincipledMaterial {
            baseColorMap: Texture { source: Qt.resolvedUrl("pista/cuadros.png"); magFilter: Texture.Nearest }
            roughness: 1
            cullMode: Material.NoCulling
        }
    }

    // ---------- Objetos: guardarraíl, gomas, carteles y boxes (una malla y una textura para todos) ----------
    PrincipledMaterial { id: matObjetos; baseColorMap: texObjetos; roughness: 0.55; cullMode: Material.NoCulling }
    Loader3D {
        active: a.completo
        sourceComponent: Node {
            Model { source: Qt.resolvedUrl(a.base + "objetos.mesh"); materials: [matObjetos] }
            Loader3D { active: a.circ.abierta; sourceComponent: Model { z: a.corrimiento; source: Qt.resolvedUrl(a.base + "objetos_der.mesh"); materials: [matObjetos] } }
        }
    }

    // ---------- Arco de llegada (x = hacia la izquierda de la pista) ----------
    Node {
        id: arco
        readonly property var p: a.carrera.punto(a.circ.meta)
        readonly property real centro: a.carrera.centroCarriles
        readonly property real medio: a.carrera.medioAncho + 30
        x: p.x; z: p.z
        eulerRotation.y: Math.atan2(p.tx, p.tz) * 180 / Math.PI
        PrincipledMaterial { id: matFierro; roughness: 0.5; cullMode: Material.NoCulling }
        PrincipledMaterial { id: matArco; baseColorMap: Texture { source: Qt.resolvedUrl("pista/arco.jpg"); generateMipmaps: true; mipFilter: Texture.Linear } roughness: 0.6 }
        Model { source: Qt.resolvedUrl("pista/arco_pata.mesh"); x: arco.centro - arco.medio; materials: [matFierro] }
        Model { source: Qt.resolvedUrl("pista/arco_pata.mesh"); x: arco.centro + arco.medio; materials: [matFierro] }
        Model { source: "#Cube"; x: arco.centro; y: 152; scale: Qt.vector3d(arco.medio * 2 / 100 + 0.14, 0.04, 0.12); materials: PrincipledMaterial { baseColor: "#c8cace"; roughness: 0.5 } }
        Model { source: "#Cube"; x: arco.centro; y: 110; scale: Qt.vector3d(arco.medio * 2 / 100, 0.03, 0.08); materials: PrincipledMaterial { baseColor: "#c8cace"; roughness: 0.5 } }
        Model { source: "#Rectangle"; x: arco.centro; y: 131; z: 6; scale: Qt.vector3d(3.04, 0.38, 1); materials: [matArco] }
        Model { source: "#Rectangle"; x: arco.centro; y: 131; z: -6; eulerRotation.y: 180; scale: Qt.vector3d(3.04, 0.38, 1); materials: [matArco] }
    }

    // ---------- Torres de luz ----------
    Repeater3D {
        model: a.circ.torres.length
        delegate: Node {
            required property int index
            x: a.circ.torres[index][0]; z: a.circ.torres[index][1]
            Model { source: Qt.resolvedUrl("pista/torre.mesh"); castsShadows: false; materials: [matFierro] }
            Model {
                source: Qt.resolvedUrl("pista/focos.mesh"); castsShadows: false
                materials: PrincipledMaterial {
                    baseColor: "#d8dce0"; roughness: 0.3
                    readonly property real luz: a.noche ? 6 : (a.cielo === 1 || a.lluvia ? 2.5 : 0)
                    emissiveFactor: Qt.vector3d(luz, luz * 0.95, luz * 0.82)
                }
            }
            // resplandor: siempre de frente a la cámara
            Model {
                visible: a.completo && (a.noche || a.cielo === 1 || a.lluvia)
                source: "#Rectangle"; y: 245
                scale: a.noche ? Qt.vector3d(3.2, 3.2, 1) : Qt.vector3d(1.7, 1.7, 1)
                eulerRotation: visible ? Qt.vector3d(a.carrera.camPitch, a.carrera.camYaw, 0) : Qt.vector3d(0, 0, 0)
                castsShadows: false; receivesShadows: false
                materials: PrincipledMaterial {
                    lighting: PrincipledMaterial.NoLighting
                    blendMode: PrincipledMaterial.Screen
                    baseColorMap: Texture { source: Qt.resolvedUrl("pista/halo.png") }
                    depthDrawMode: Material.NeverDepthDraw
                }
            }
        }
    }

    // ---------- Gradas (a la izquierda de la recta principal), público y banderas ----------
    Model {
        source: Qt.resolvedUrl(a.base + "gradas.mesh")
        castsShadows: false
        materials: PrincipledMaterial { roughness: 0.8; cullMode: Material.NoCulling }
    }
    // columnas del techo y banderas argentinas arriba, que se mueven con el viento
    property real viento: 0
    SequentialAnimation on viento {
        running: a.completo; loops: Animation.Infinite
        NumberAnimation { from: -1; to: 1; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { from: 1; to: -1; duration: 1200; easing.type: Easing.InOutSine }
    }
    Repeater3D {
        model: 9
        delegate: Node {
            id: col
            required property int index
            readonly property var p: a.carrera.punto(a.circ.meta - 700 + 200 * index)
            function lado(o) { return Qt.vector3d(p.x + p.tz * o, 0, p.z - p.tx * o) }
            Node {
                position: col.lado(a.carrera.bordeIzq + 45)
                Model { source: "#Cube"; y: 78; scale: Qt.vector3d(0.04, 1.56, 0.04); castsShadows: false; materials: PrincipledMaterial { baseColor: "white"; roughness: 0.6 } }
            }
            Node {
                visible: a.completo
                position: col.lado(a.carrera.bordeIzq + 208)
                Model { source: "#Cylinder"; y: 203; scale: Qt.vector3d(0.018, 0.8, 0.018); castsShadows: false; materials: PrincipledMaterial { baseColor: "#e8e8e8"; roughness: 0.4 } }
                Model {
                    source: Qt.resolvedUrl("pista/bandera.mesh"); y: 211
                    eulerRotation.y: 12 + (9 + 3 * (col.index % 3)) * a.viento * (col.index % 2 ? 1 : -1)
                    castsShadows: false
                    materials: PrincipledMaterial { baseColorMap: Texture { source: Qt.resolvedUrl("pista/bandera.png") } roughness: 0.9; cullMode: Material.NoCulling }
                }
            }
        }
    }
    // de lejos, las personas llevan la quinta parte de triángulos (gente/*_l.mesh), y si la tribuna no
    // está a la vista no se dibuja el público
    readonly property var pMeta: carrera.punto(circ.meta + 100)
    readonly property real lejosGradas: Math.hypot(carrera.camX - pMeta.x, carrera.camZ - pMeta.z)
    readonly property string genteL: carrera.podio || (carrera.vistaLibre && lejosGradas < 350) ? "" : "_l"
    // público: personas sentadas mirando la carrera (cuerpo, cabeza y pelo de cada una, con
    // colores distintos), generadas con herramientas/personas.py. FileInstancing dibuja todas de una vez.
    Node {
        visible: a.lejosGradas < 4200
        Model { castsShadows: false; source: Qt.resolvedUrl("gente/cuerpo_abajo" + a.genteL + ".mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/autos_" + a.circ.nombre + "_cuerpos_abajo.xml") }
                materials: PrincipledMaterial { baseColor: "white"; roughness: 0.85; cullMode: Material.NoCulling } }
        Model { castsShadows: false; source: Qt.resolvedUrl("gente/cuerpo_arriba" + a.genteL + ".mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/autos_" + a.circ.nombre + "_cuerpos_arriba.xml") }
                materials: PrincipledMaterial { baseColor: "white"; roughness: 0.85; cullMode: Material.NoCulling } }
        Model { castsShadows: false; source: Qt.resolvedUrl("gente/cabeza" + a.genteL + ".mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/autos_" + a.circ.nombre + "_cabezas.xml") }
                materials: PrincipledMaterial { baseColor: "white"; roughness: 0.6; cullMode: Material.NoCulling } }
        Model { castsShadows: false; source: Qt.resolvedUrl("gente/pelo" + a.genteL + ".mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/autos_" + a.circ.nombre + "_pelos.xml") }
                materials: PrincipledMaterial { baseColor: "white"; roughness: 0.9; cullMode: Material.NoCulling } }
    }

    // ---------- Árboles del fondo: racimos de hojas recortadas (en calidad baja no se dibujan) ----------
    Node {
        visible: a.carrera.calidad > 0
        Model { castsShadows: false; source: Qt.resolvedUrl("fondo/tronco.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/autos_" + a.circ.nombre + "_troncos.xml") }
                materials: PrincipledMaterial { baseColor: "white"; roughness: 0.95 } }
        Model { castsShadows: false; receivesShadows: false
                source: Qt.resolvedUrl(a.completo ? "fondo/copa_hojas.mesh" : "fondo/copa.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/autos_" + a.circ.nombre + "_copas.xml") }
                materials: PrincipledMaterial { baseColorMap: a.completo ? texHojas : null; alphaMode: a.completo ? PrincipledMaterial.Mask : PrincipledMaterial.Default; alphaCutoff: 0.4; roughness: 0.9; cullMode: Material.NoCulling } }
        Model { castsShadows: false; receivesShadows: false
                source: Qt.resolvedUrl(a.completo ? "fondo/pino_agujas.mesh" : "fondo/pino.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/autos_" + a.circ.nombre + "_pinos.xml") }
                materials: PrincipledMaterial { baseColorMap: a.completo ? texAgujas : null; alphaMode: a.completo ? PrincipledMaterial.Mask : PrincipledMaterial.Default; alphaCutoff: 0.4; roughness: 0.9; cullMode: Material.NoCulling } }
    }

    // ---------- Lluvia: una caja de gotas alrededor de la cámara que baja y se repite cada 700 ----------
    Loader3D {
        active: a.lluvia
        sourceComponent: Node {
            id: gotas
            property real cae: 0
            NumberAnimation on cae { from: 0; to: 700; duration: 480; loops: Animation.Infinite }
            position: Qt.vector3d(a.carrera.camX, a.carrera.camY - 540 - cae, a.carrera.camZ)
            Repeater3D {
                model: 3
                delegate: Model {
                    required property int index
                    y: 700 * index
                    source: Qt.resolvedUrl("pista/lluvia.mesh")
                    castsShadows: false; receivesShadows: false
                    materials: PrincipledMaterial {
                        lighting: PrincipledMaterial.NoLighting
                        alphaMode: PrincipledMaterial.Blend
                        cullMode: Material.NoCulling
                        depthDrawMode: Material.NeverDepthDraw
                    }
                }
            }
        }
    }
}
