import QtQuick
import QtQuick3D

// Un caballo de la carrera, con su jinete. Mira hacia +Z.
// numero (1..10) elige la textura (pelaje y número del paño) y el color de la ropa del jinete.
// fase: ciclo del tranco en radianes (avanza con lo que recorre el caballo, así los cascos no patinan).
// intensidad: 0 quieto .. 1 en movimiento pleno.
// marcha: 0 trote .. 1 galope (pasa de una a otra según la velocidad).
//
// Esqueleto (ver herramientas/caballo_rig.py): cuerpo, cuello y cabeza, cola, y cada pata en dos
// partes (arriba y abajo de la rodilla o el corvejón).
// Galope de 4 tiempos: trasera izquierda, trasera derecha, delantera izquierda, delantera derecha
// y después un momento con las 4 patas en el aire. Mientras la pata está apoyada va derecha y se
// mueve hacia atrás a la par del suelo; en el aire se dobla y vuelve rápido hacia adelante.
Node {
    id: c
    property int numero: 1
    property real fase: 0
    property real intensidad: 0
    property real marcha: 1
    property bool voltearTextura: false
    property real brillo: 0          // 0.3 = 30 % más de brillo (se suma la propia textura como luz)
    property bool conJinete: true
    // parado en dos patas (cuando relincha en la gatera): 0 normal .. 1 bien parado; las manos patalean
    property real parado: 0
    property real pataleo: 0         // segundos (mueve las manos mientras está parado)

    // ciclo de 0 a 1
    readonly property real ciclo: { let u = fase / (2 * Math.PI); return u - Math.floor(u) }
    function mezcla(a, b) { return a + (b - a) * marcha }
    // ángulos de una pata: desfase del apoyo (trote y galope), cuánto va adelante y atrás (grados)
    // y cuánto dobla la rodilla en el aire. Devuelve [cadera, rodilla] (cadera positiva = adelante).
    function pata(offTrote, offGalope, adelante, atras, flex) {
        let duty = mezcla(0.45, 0.30)                      // parte del ciclo con el casco apoyado
        let t = ciclo - mezcla(offTrote, offGalope); t -= Math.floor(t)
        let cad, rod
        if (t < duty) {                                     // apoyada: derecha, de adelante hacia atrás
            let u = t / duty
            cad = adelante + (-atras - adelante) * u
            rod = 5 * Math.sin(Math.PI * u)
        } else {                                            // en el aire: se dobla y vuelve adelante
            let u = (t - duty) / (1 - duty)
            cad = -atras + (adelante + atras) * (0.5 - 0.5 * Math.cos(Math.PI * u))
            rod = flex * Math.pow(Math.sin(Math.PI * Math.min(1, u * 1.15)), 1.3)
        }
        return [cad * intensidad, rod * intensidad]
    }
    // 4 tiempos: TI 0, TD 0,10, DI 0,22, DD 0,32 (galope); trote: diagonales juntas
    // parado: las manos (delanteras) dobladas y pataleando; las patas traseras se compensan para
    // seguir derechas mientras el cuerpo se levanta (giro del cuerpo: -48° × parado)
    function manos(a, lado) {
        let k = Math.sin(c.pataleo * 9 + lado) * 0.5 + 0.5
        return [a[0] * (1 - parado) + parado * (35 + 30 * k), a[1] * (1 - parado) + parado * (60 + 40 * (1 - k))]
    }
    function traseras(a) { return [a[0] * (1 - parado) - parado * 48 * 0.85, a[1] * (1 - parado) + parado * 18] }
    readonly property var di: manos(pata(0.0, 0.22, 30, 26, 75), 0)
    readonly property var dd: manos(pata(0.5, 0.32, 30, 26, 75), 1.7)
    readonly property var ti: traseras(pata(0.5, 0.00, 24, 28, 55))
    readonly property var td: traseras(pata(0.0, 0.10, 24, 28, 55))
    // galope: el cuerpo sube cuando las 4 patas están en el aire (del 0,6 al 1 del ciclo)
    readonly property real vuelo: { let u = (ciclo - 0.6) / 0.4; return u > 0 && u < 1 ? Math.sin(Math.PI * u) : 0 }
    readonly property real subeBaja: intensidad * mezcla(1.0 * Math.abs(Math.sin(2 * Math.PI * ciclo)), 2.4 * vuelo)
    // se hamaca: baja la cabeza al apoyar las manos y la levanta al empujar con las traseras
    readonly property real hamaca: intensidad * mezcla(0.8 * Math.sin(4 * Math.PI * ciclo), 3.5 * Math.sin(2 * Math.PI * (ciclo - 0.05)))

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
    // jinete: la foto del modelo como textura, con la chaqueta y el casco del color de cada número
    PrincipledMaterial {
        id: ropaJinete
        baseColorMap: Texture {
            source: Qt.resolvedUrl("caballo/jinete" + ((c.numero - 1) % 10 + 1) + ".jpg")
            generateMipmaps: true
            mipFilter: Texture.Linear
        }
        roughness: 0.6
        cullMode: Material.NoCulling
    }

    // una pata: cadera (arriba) y rodilla (abajo)
    component Pata: Node {
        property string nombre
        property var ang: [0, 0]
        property vector3d rodilla
        eulerRotation.x: -ang[0]
        Model { source: Qt.resolvedUrl("caballo/" + nombre + "_arriba.mesh"); materials: [pelo] }
        Node {
            position: rodilla
            eulerRotation.x: ang[1]
            Model { source: Qt.resolvedUrl("caballo/" + nombre + "_abajo.mesh"); materials: [pelo] }
        }
    }

    // pararse en dos patas: todo gira alrededor de los cascos de atrás (Qt corre el modelo lo que
    // mide el pivote: por eso la posición es igual al pivote)
    Node {
        pivot: Qt.vector3d(0, 0, -36)
        position: Qt.vector3d(0, 0, -36)
        eulerRotation.x: -48 * c.parado
    Node {
        // sube en el momento en el aire del galope y se hamaca adelante-atrás
        y: c.subeBaja
        eulerRotation.x: c.hamaca

        Model { source: Qt.resolvedUrl("caballo/cuerpo_rig.mesh"); materials: [pelo] }
        // cuello y cabeza: acompañan el tranco (al revés que el cuerpo, como un contrapeso)
        Node {
            position: Qt.vector3d(0, 52, 22)
            // (cabeza_rig trae un pedazo de cuello de relleno que tapa la rendija al bajar la cabeza)
            eulerRotation.x: -c.parado * 12 - c.hamaca * 1.1 + c.intensidad * c.mezcla(1.2 * Math.sin(4 * Math.PI * c.ciclo), 3.5 * Math.sin(2 * Math.PI * (c.ciclo - 0.25)))
            Model { source: Qt.resolvedUrl("caballo/cabeza_rig.mesh"); materials: [pelo] }
        }
        // cola: se levanta un poco al galopar y ondea
        Node {
            position: Qt.vector3d(0, 46.5, -46.5)
            eulerRotation.x: c.intensidad * (c.mezcla(3, 8) + 5 * Math.sin(2 * Math.PI * (c.ciclo - 0.45)))
            eulerRotation.z: c.intensidad * 6 * Math.sin(2 * Math.PI * c.ciclo + 1)
            Model { source: Qt.resolvedUrl("caballo/cola.mesh"); materials: [pelo] }
        }
        Pata { position: Qt.vector3d(0, 31, 10); nombre: "delIzq"; ang: c.di; rodilla: Qt.vector3d(0, -17, -0.33) }
        Pata { position: Qt.vector3d(0, 31, 10); nombre: "delDer"; ang: c.dd; rodilla: Qt.vector3d(0, -17, -3.0) }
        Pata { position: Qt.vector3d(0, 31, -33); nombre: "traIzq"; ang: c.ti; rodilla: Qt.vector3d(0, -14, -6.34) }
        Pata { position: Qt.vector3d(0, 31, -33); nombre: "traDer"; ang: c.td; rodilla: Qt.vector3d(0, -14, -1.34) }

        // jinete agachado sobre la montura (el de Meshy AI, doblado con herramientas/jinete.py;
        // mallas en metros: escala 1 m = 40 unidades, un 20 % más grande que a escala real para que se vea mejor). Se mueve menos que el caballo: compensa
        // parte del hamaque y del sube y baja.
        Node {
            visible: c.conJinete
            position: Qt.vector3d(0, 60 - c.subeBaja * 0.5, -4)
            eulerRotation.x: -c.hamaca * 0.7
            scale: Qt.vector3d(40, 40, 40)
            Model { source: Qt.resolvedUrl("caballo/jinete.mesh"); materials: [ropaJinete] }
        }
    }
    }
}
