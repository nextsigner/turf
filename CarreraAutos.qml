import QtQuick
import QtQml
import QtQuick3D
import QtMultimedia
import "circuito.js" as Circuitos
import "cortes.js" as Cortes

// Carrera de autos: de 12 autos, en cada carrera corren 5 elegidos al azar y en
// carriles mezclados. Circuito con la forma del Autódromo Óscar y Juan Gálvez, de 5 carriles
// (circuito.js y pista/, ver herramientas/circuito.py); la carrera es a 2 vueltas. En cada carrera
// sale al azar ese circuito, un óvalo (2 vueltas) o una recta larga (una pasada, unos 30 s).
// Cada auto cambia de velocidad al azar durante la carrera y tiene un remate final
// propio, así que el ganador sale aleatorio. Las apuestas se hacen por WhatsApp.
// Torneo: cada jugador empieza con 100 fichas; con 0 queda afuera ("PERDIÓ") y el
// primero que llega a 500 gana el torneo ("GANÓ") y se muestra la tabla.
// Si el que apostaste sale 2º, te devuelve lo apostado.
// Apuestas desde un grupo de WhatsApp: en cada carrera se mandan 2 encuestas al grupo
// (a cuál y cuántas fichas) y cada uno vota en las dos desde su celular (WhatsApp.qml,
// que vive en main.qml y usa wabot, el puente que trae Runik).

Item {
    id: r
    anchors.fill: parent
    property real fs: 20
    signal volverMenu()        // main.qml vuelve a la pantalla de elegir juego
    // al salir al menú: soltar el puerto 8080 para que lo use el otro juego

    // ---------- Datos de la carrera ----------
    // Pista: 5 carriles de 50 de ancho. El avance de cada auto (ss) se mide sobre la línea
    // central del circuito: todos los carriles valen lo mismo.
    readonly property real anchoCarril: 50
    // cantidad de autos (3 a 10, del submenú) y vueltas (2 a 5, en Gálvez y óvalo)
    property int nAutos: 5
    property int vueltasElegidas: 2
    // recta: un carril por auto; Gálvez y óvalo: siempre 5 (con más autos largan en grilla)
    readonly property int nCarriles: circ.abierta ? nAutos : 5
    readonly property real medioAncho: nCarriles * anchoCarril / 2
    // el borde izquierdo (gradas, torres) queda siempre en 125: la recta se ensancha hacia la derecha
    readonly property real bordeIzq: 125
    readonly property real centroCarriles: circ.abierta ? bordeIzq - medioAncho : 0
    function nArr(v) { let a = []; for (let i = 0; i < nAutos; i++) a.push(v); return a }
    function idxs() { let a = []; for (let i = 0; i < nAutos; i++) a.push(i); return a }
    // Largada: hasta 5 (y siempre en la recta) todos en la misma línea. Más de 5 en Gálvez y óvalo:
    // grilla de a dos como la Fórmula 1, en los carriles 2 y 4, cada auto un poco más atrás que el
    // anterior y corrido al otro carril. Los de atrás tienen un plus de velocidad parejo durante
    // la carrera que compensa justo lo que largan atrás: todos tienen la misma chance.
    readonly property bool grillaDeADos: !circ.abierta && nAutos > 5
    readonly property real pasoGrilla: 85          // de un auto al siguiente (en el mismo carril: 170)
    function carrilInicial(i) { return grillaDeADos ? [1, 3][i % 2] : i % nCarriles }
    function sInicial(i) { return grillaDeADos ? -i * pasoGrilla : 0 }
    function ventajaGrilla(i) { return (largo - sInicial(i)) / largo }
    function carrilDe(dd) { return Math.round((dd - centroCarriles) / anchoCarril + (nCarriles - 1) / 2) }
    // circuito de esta carrera (sale uno al azar en cada carrera, ver herramientas/circuito.py):
    // 0 Gálvez y 1 óvalo, a 2 vueltas; 2 la recta, abierta, de una sola pasada (unos 30 s)
    property int nPista: 0
    // elegidos en el submenú de main.qml (-1 = al azar en cada carrera)
    property int pistaFija: -1
    property int cieloFijo: -1
    property bool forzarVuelco: false            // (submenú) que siempre vuelque alguno
    readonly property var circ: Circuitos.pistas[nPista]
    readonly property int vueltas: circ.abierta ? 1 : vueltasElegidas
    readonly property real largoVuelta: circ.largo            // una vuelta (en la recta: hasta la llegada)
    readonly property real largo: vueltas * largoVuelta     // lo que hay que recorrer hasta la llegada
    readonly property real medioAuto: 54.5                  // del centro del auto a la trompa
    readonly property real radioRueda: 8.4             // radio de las ruedas (promedio de los 4 modelos)
    // duración: lo que tardan en dar las vueltas a velBase, frenando en las curvas (circ.TF), más
    // 1 s de la largada (unos 59 s). Un regulador ajusta la velocidad de todo el grupo (sin
    // cambiar quién va adelante) para que el puntero llegue en ese tiempo; como es el tiempo
    // natural, casi no la cambia. El último segundo real va en cámara lenta (0,4x).
    readonly property real tiempoCarrera: vueltas * largoVuelta * circ.TF / velBase + 1
    readonly property real lento: 0.4
    property real tCarrera: 0                   // segundos de carrera (tiempo de juego)
    property real kVel: 1                       // multiplicador de velocidad del regulador
    property real escalaTiempo: 1               // 1 normal, 0.4 cámara lenta
    property real tGanador: -1                  // tCarrera cuando cruzó el ganador
    readonly property real metrosPorUnidad: 4.6 / 109           // el auto mide 109 unidades (4,6 m)
    readonly property real velBase: 810         // unidades por segundo (1350 bajado un 40 %)
    // 12 autos de 4 modelos (Auto.qml): 1, 5, 9 sedán (auto1); 2, 6, 10 Golf (auto2);
    // 3, 7, 11 Jetta (auto3); 4, 8, 12 sedán (auto4). (El negro de la tabla es un poco más
    // claro que el de la pintura, para que se vea sobre el fondo oscuro.) Los colores son los de las texturas (herramientas/glb_auto.py).
    readonly property var nombres: ["Rojo", "Azul", "Verde", "Amarillo", "Rosa", "Blanco",
                                    "Naranja", "Violeta", "Celeste", "Gris", "Negro", "Bordó"]
    readonly property var colores: ["#c81414", "#1840c8", "#149028", "#f0c000", "#ff5aac", "#f0f0f0",
                                    "#f06808", "#6a20b8", "#38b0f0", "#8a9098", "#202226", "#6e0c22"]
    property var enCarrera: [1, 2, 3, 4, 5]     // número de auto en cada carril (0..4, el 0 es el de adentro)
    readonly property int ganadorNum: orden.length > 0 ? enCarrera[orden[0]] : 0
    readonly property int segundoNum: orden.length > 1 ? enCarrera[orden[1]] : 0
    function nombreDe(n) { return nombres[n - 1] }
    function sortear() {
        // nAutos de los 12 autos, en carriles mezclados
        let a = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
        for (let i = a.length - 1; i > 0; i--) { let j = Math.floor(Math.random() * (i + 1)); let t = a[i]; a[i] = a[j]; a[j] = t }
        enCarrera = a.slice(0, nAutos)
        // día, atardecer, noche o nublado, y el circuito: los elegidos en el menú, o al azar
        cielo = cieloFijo >= 0 ? cieloFijo : Math.floor(Math.random() * 4)
        nPista = pistaFija >= 0 ? pistaFija : Math.floor(Math.random() * Circuitos.pistas.length)
    }

    property string estado: "eligiendo"         // eligiendo, cuenta, carrera, fin
    property int cielo: 0                       // 0 día, 1 atardecer, 2 noche, 3 nublado (Cielo.qml)
    property int cuenta: 3
    property var ss: idxs().map(sInicial)   // avance de la trompa de cada auto (0 = línea de largada; atrás si hay grilla)
    property var vs: nArr(0)
    property var giros: nArr(0)         // ángulo de las ruedas (grados)
    property int vueltaPuntero: 1
    property var orden: []                      // carriles (0..4) en orden de llegada
    property string ranking: ""
    property var posiciones: [1, 2, 3, 4, 5]    // números de auto, del 1º al 5º

    // ---------- Apuestas (fichas, mientras la app esté abierta) ----------
    property var jugadores: ({})                // nombre -> fichas
    property var apuestas: []                   // {nombre, auto, monto}
    property var resultados: ({})               // nombre -> {gano, cambio}
    readonly property var montosValidos: [20, 40, 60, 100]   // o "todo" (todas las fichas)
    // Multiplicador: si al ganador le apostó un solo jugador, cobra lo apostado x4; si le
    // apostaron 2 o más, cada uno cobra lo apostado x2,5. Queda fijo al largar.
    property var cuotasCarrera: ({})
    function cuotas() {
        let cuantos = {}
        for (const a of apuestas) cuantos[a.auto] = (cuantos[a.auto] || 0) + 1
        let c = {}
        for (const k of enCarrera) c[k] = (cuantos[k] || 0) >= 2 ? 2.5 : 4
        return c
    }
    function cuotaDe(k) { let c = estado === "eligiendo" ? cuotas() : cuotasCarrera; return c[k] || 4 }
    // Historial de esta sesión: los últimos ganadores (el más nuevo primero)
    property var historial: []
    function victorias(k) { let n = 0; for (const h of historial) if (h.numero === k) n++; return n }
    readonly property int fichasMeta: 500
    property string campeon: ""                 // quien llegó a 500 fichas (fin del torneo)
    property var perdieron: []                  // quienes quedaron en 0 en la última carrera
    property var tabla: []                      // {nombre, fichas} ordenada, al haber campeón
    property int segOtra: 10                    // cuenta para la próxima carrera automática
    // Jugadores de esta carrera: los que votaron alguna encuesta de esta carrera y los que
    // apostaron en la anterior (si alguien deja de jugar, deja de esperarse su apuesta desde
    // la carrera siguiente; y "▶ Largar" larga igual sin los que faltan).
    property var enLinea: []
    property var apostaronAntes: []
    // WhatsApp (WhatsApp.qml, lo pasa main.qml): en cada carrera, 2 encuestas en el grupo
    property var wa: null
    property var votoNumero: ({})               // nombre -> número votado
    property var votoMonto: ({})                // nombre -> "20", "40", "60", "100" o "todo"
    property int numeroCarrera: 1
    property int carreraMandada: 0              // última carrera cuyas encuestas se mandaron
    property string encuestaNumero: ""
    property string encuestaFichas: ""
    readonly property var opcionesFichas: ["20", "40", "60", "100", "Todo"]
    property string aviso: ""                   // ej. "Nico: no te alcanzan las fichas"
    // Partida: al abrir el juego el bot pide que se anoten ("escribí yo"); las encuestas y la
    // largada automática empiezan recién con "Comenzar partida". Después se puede sumar gente
    // (escribiendo yo o votando): entra con las fichas del que va último.
    property bool partidaIniciada: false
    property bool avisoMandado: false
    // los que tienen 0 fichas ya no cuentan: quedaron afuera
    readonly property var activosEnLinea: enLinea.filter(n => fichasDe(n) > 0)
    readonly property var faltanApostar: activosEnLinea.filter(n => !apuestas.some(a => a.nombre === n))
    readonly property bool puedeLargar: faltanApostar.length === 0
    // cuando apostaron todos los conectados, larga solo (después de una pausa corta)
    readonly property bool listosTodos: estado === "eligiendo" && activosEnLinea.length > 0 && faltanApostar.length === 0
    onListosTodosChanged: {
        if (listosTodos) { decir("Apostaron todos. Largan en 5 segundos"); empezarPausa() }
        else { largadaAuto.stop(); segLargada = -1 }
    }
    property real metrosFaltan: 1000

    // internos (no hace falta que avisen cambios)
    property var objetivo: nArr(0)
    property var cambio: nArr(0)
    property var remate: nArr(1)
    property var llego: nArr(false)

    // cámara
    property real camS: 0                        // avance (sobre el carril del medio) que mira la cámara
    readonly property real camMin: width < height ? 720 : 660
    property real camDist: camMin
    property bool camaraMeta: false              // último segundo: cámara horizontal en la meta
    readonly property real segMeta: 1            // segundos reales antes de la llegada en que la cámara va a la meta
    property real camK: 0                        // 0 = sigue al grupo, 1 = en la meta
    property real camFoco: 0                     // 0 = como estaba, 1 = enfocando al ganador (al terminar)
    // cámara a bordo (sobre el que va último, por unos segundos: se ve a todos adelante)
    property bool bordo: false
    property bool bordoHecho: false
    property real bordoT: 0
    property int bordoCarril: 0
    property real camBordo: 0
    property var bordoVista: null
    property var camSuave: null                  // la vista final, suavizada (sin tirones)
    property real camX: 0
    property real camY: 0
    property real camZ: 0
    property real camYaw: 0
    property real camPitch: 0
    // ajustes del engranaje (main.qml): calidad 0 baja, 1 media, 2 alta; sombras, partículas, música y voz
    property var ajustes: null
    readonly property int calidad: ajustes ? ajustes.calidad : 1
    readonly property bool musicaOn: ajustes ? ajustes.musica : true
    readonly property var canciones: ["musica/galope.ogg", "musica/cabalgata.ogg", "musica/persecucion.ogg", "musica/fanfarria.ogg"]
    property int cancion: 0

    // desplazamiento del carril i hacia la izquierda de la línea central (el 2 va por el medio)
    function desvioCarril(i) { return centroCarriles + (i - (nCarriles - 1) / 2) * anchoCarril }

    // ---------- Carriles: los autos cambian de carril para pasar ----------
    // Cada auto tiene un carril objetivo (0..4) y un desvío lateral que se mueve suave hacia él.
    // Solo cambia si el carril de al lado está libre (nadie ahí ni yendo ahí, desde un auto y
    // medio atrás hasta un auto y medio adelante). Si alguien lo frena adelante y no puede
    // pasar, va detrás (nunca se pisan).
    readonly property real largoAuto: 109
    readonly property real distSegura: 118          // de trompa a trompa, en el mismo carril
    property var desvios: idxs().map(i => desvioCarril(carrilInicial(i)))   // desvío lateral actual de cada auto
    property var carrilObj: idxs().map(carrilInicial)
    property var latVel: nArr(0)            // velocidad lateral (para inclinar el auto al cambiar)
    property var proxCambio: nArr(3)        // segundos hasta pensar un cambio "por gusto"
    property var frenadas: nArr(0)          // 0..1: cuánto frena cada auto (humo de las gomas)
    property var chispas: nArr(0)           // 1 si pasa por el piano en una curva (chispas)
    property var qs: []                             // posición y rumbo de cada auto (posAuto), una vez por cuadro
    function calcularQs() {
        qs = idxs().map(i => chocado[i] && chq[i] ? { x: chq[i].x, z: chq[i].z, tx: chq[i].tx, tz: chq[i].tz, yaw: chq[i].yaw } : posAuto(i, ss[i]))
    }
    function carrilesReiniciar() {
        carrilObj = idxs().map(carrilInicial); desvios = carrilObj.map(desvioCarril); latVel = nArr(0)
        proxCambio = nArr(0).map(() => 2 + 4 * Math.random())
    }
    // los carriles que ocupa (o va a ocupar) el auto j
    function ocupa(j, d, c, L) {
        let actual = carrilDe(d[j])
        return c[j] === L || actual === L || Math.abs(d[j] - desvioCarril(L)) < 46
    }
    function carrilLibre(i, L, s, d, c) {
        if (L < 0 || L > nCarriles - 1) return false
        for (let j = 0; j < nAutos; j++) {
            if (j === i) continue
            if (Math.abs(s[j] - s[i]) < largoAuto * 1.5 && ocupa(j, d, c, L)) return false
        }
        return true
    }
    // el auto que tiene adelante en su franja (o -1), y a qué distancia
    function adelante(i, s, d) {
        let k = -1, gap = 1e9
        for (let j = 0; j < nAutos; j++) {
            if (j === i || s[j] <= s[i]) continue
            if (Math.abs(d[j] - d[i]) < 48 && s[j] - s[i] < gap) { gap = s[j] - s[i]; k = j }
        }
        return { k: k, gap: gap }
    }
    // posición en las tablas del circuito para la distancia s de la largada (cerrado: se repite
    // cada vuelta; abierto: las tablas empiezan en s = -s0 y no se repiten)
    function indice(s, n) {
        if (circ.abierta) return Math.max(0, Math.min(n - 1.0001, (s + circ.s0) / circ.paso))
        return (((s % circ.largo) + circ.largo) % circ.largo) / circ.paso
    }
    function siguiente(i, n) { return circ.abierta ? Math.min(i + 1, n - 1) : (i + 1) % n }
    // punto de la línea central a una distancia s de la largada: {x, z, tx, tz} (t = dirección)
    function punto(s) {
        let n = circ.X.length
        let u = indice(s, n)
        let i = Math.floor(u) % n, j = siguiente(i, n), f = u - Math.floor(u)
        let tx = circ.TX[i] + (circ.TX[j] - circ.TX[i]) * f, tz = circ.TZ[i] + (circ.TZ[j] - circ.TZ[i]) * f
        let m = Math.hypot(tx, tz) || 1
        return { x: circ.X[i] + (circ.X[j] - circ.X[i]) * f, z: circ.Z[i] + (circ.Z[j] - circ.Z[i]) * f, tx: tx / m, tz: tz / m }
    }
    // factor de velocidad en el punto s del circuito (menos de 1 en curvas, más en rectas)
    function factorVel(s) {
        let n = circ.FV.length, u = indice(s, n)
        let i = Math.floor(u) % n, f = u - Math.floor(u)
        return circ.FV[i] + (circ.FV[siguiente(i, n)] - circ.FV[i]) * f
    }
    // curvatura con signo en s (positiva = dobla a la izquierda)
    function curva(s) {
        let n = circ.KC.length, u = indice(s, n)
        let i = Math.floor(u) % n, f = u - Math.floor(u)
        return circ.KC[i] + (circ.KC[siguiente(i, n)] - circ.KC[i]) * f
    }
    // por la cuerda (adentro de la curva) se recorre menos camino: avanza más; por afuera, menos
    // (se le resta la curvatura media, así en una vuelta entera ningún carril gana ni pierde:
    // la ventaja es solo para adelantar en las curvas)
    readonly property real kcMedia: { let t = 0; for (let k = 0; k < circ.KC.length; k++) t += circ.KC[k]; return t / circ.KC.length }
    function factorLinea(s, d) { return Math.max(0.85, Math.min(1.18, 1 + 0.3 * (curva(s) - kcMedia) * d)) }
    // punto del camino de la cámara (la línea central alisada): {x, z}
    function puntoCam(s) {
        let n = circ.CX.length, u = indice(s, n)
        let i = Math.floor(u) % n, j = siguiente(i, n), f = u - Math.floor(u)
        let x = circ.CX[i] + (circ.CX[j] - circ.CX[i]) * f, z = circ.CZ[i] + (circ.CZ[j] - circ.CZ[i]) * f
        if (centroCarriles !== 0) { let q = punto(s); x += q.tz * centroCarriles; z -= q.tx * centroCarriles }   // (recta ancha)
        return { x: x, z: z }
    }
    // posición y rumbo del centro del auto del carril i: {x, z, tx, tz, yaw}
    function posAuto(i, s) {
        let p = punto(s - medioAuto), o = desvios[i]
        // izquierda = (tz, -tx)
        // al cambiar de carril gira un poco hacia donde va
        let giro = Math.atan2(latVel[i], Math.max(150, vs[i])) * 180 / Math.PI
        return { x: p.x + p.tz * o, z: p.z - p.tx * o, tx: p.tx, tz: p.tz, yaw: Math.atan2(p.tx, p.tz) * 180 / Math.PI + giro }
    }

    // ---------- Cámara ----------
    // Una vista es {x, y, z, yaw, pitch} (grados; yaw 0 mira hacia -Z, pitch negativo mira abajo).
    function vistaHacia(px, py, pz, tx, ty, tz) {
        let fx = tx - px, fy = ty - py, fz = tz - pz
        return { x: px, y: py, z: pz, yaw: Math.atan2(-fx, -fz) * 180 / Math.PI,
                 pitch: Math.atan2(fy, Math.hypot(fx, fz)) * 180 / Math.PI }
    }
    // sigue al grupo: como desde un helicóptero, alto y del lado sur, siempre mirando al norte
    // (así la cámara no gira en las curvas y el circuito se ve como en el plano)
    function vistaSeguir(s, d) {
        let p = puntoCam(s), a = 52 * Math.PI / 180
        return vistaHacia(p.x, 20 + d * Math.sin(a), p.z + d * Math.cos(a), p.x, 20, p.z)
    }
    // último segundo: horizontal, desde el lado de adentro, sobre la línea de llegada (con las gradas atrás)
    function vistaMeta() {
        let p = punto(circ.meta), nx = p.tz, nz = -p.tx
        let der = 205 - (centroCarriles - medioAncho)          // (desde afuera del borde derecho)
        return vistaHacia(p.x - nx * der, 38, p.z - nz * der, p.x + nx * bordeIzq, 22, p.z + nz * bordeIzq)
    }
    // al terminar: de costado, adelante y arriba del ganador
    function vistaFoco(i) {
        let q = posAuto(i, ss[i]), d = 210, nx = q.tz, nz = -q.tx
        let px = q.x - nx * 0.75 * d + q.tx * 0.48 * d, pz = q.z - nz * 0.75 * d + q.tz * 0.48 * d
        // se apunta un poco por delante del auto para que quede a la izquierda (el cuadro está a la derecha)
        return vistaHacia(px, 18 + 0.45 * d, pz, q.x + q.tx * 85, 12, q.z + q.tz * 85)
    }
    // a bordo: arriba del techo del auto, mirando hacia adelante por la pista
    function vistaBordo(i) {
        let q = posAuto(i, ss[i]), p = puntoCam(ss[i] + 320)
        return vistaHacia(q.x - q.tx * 12, 48, q.z - q.tz * 12, p.x, 18, p.z)
    }
    // mezcla dos vistas. El giro va por el lado más corto, salvo con lineal = true (para la
    // cámara a bordo, que ya viene "desenrollada" y así nunca da media vuelta de golpe)
    function mezclar(a, b, k, lineal) {
        let dy = lineal ? b.yaw - a.yaw : ((b.yaw - a.yaw) % 360 + 540) % 360 - 180
        return { x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k, z: a.z + (b.z - a.z) * k,
                 yaw: a.yaw + dy * k, pitch: a.pitch + (b.pitch - a.pitch) * k }
    }
    function girarCerca(yaw, ref) { return ref + ((yaw - ref) % 360 + 540) % 360 - 180 }

    // ---------- Vista libre (antes de la cuenta de largada) ----------
    // Mientras no largan (estado "eligiendo") se puede recorrer el circuito con el dedo:
    // 1 dedo rota (a los costados gira, arriba/abajo inclina); 2 dedos mueven el circuito y
    // pellizcando hacen zoom. Arranca en la vista de siempre; al empezar la cuenta vuelve a la de siempre.
    readonly property bool vistaLibre: estado === "eligiendo"
    property real libreX: 0                      // punto del piso que se mira
    property real libreZ: 0
    property real libreDist: camMin              // distancia de la cámara a ese punto
    property real libreAz: 0                     // giro alrededor del punto (0 = desde el sur, como siempre)
    property real libreElev: 52                  // inclinación (grados sobre el piso; 52 = la de siempre)
    // límites del circuito (para no irse lejos)
    readonly property var limites: {
        let a = circ.CX, b = circ.CZ, x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9
        for (let k = 0; k < a.length; k++) { x0 = Math.min(x0, a[k]); x1 = Math.max(x1, a[k]); z0 = Math.min(z0, b[k]); z1 = Math.max(z1, b[k]) }
        return { x0: x0 - 400, x1: x1 + 400, z0: z0 - 400, z1: z1 + 400 }
    }
    function libreReiniciar() {
        let p = puntoCam(camS)
        libreX = p.x; libreZ = p.z; libreDist = camMin; libreAz = 0; libreElev = 52
    }
    function vistaLibreCalc() {
        let a = libreAz * Math.PI / 180, e = libreElev * Math.PI / 180
        return vistaHacia(libreX + libreDist * Math.cos(e) * Math.sin(a), 20 + libreDist * Math.sin(e),
                          libreZ + libreDist * Math.cos(e) * Math.cos(a), libreX, 20, libreZ)
    }
    function libreMover(dx, dy) {               // dx, dy en píxeles de pantalla
        let k = libreDist / Math.max(1, height) * 1.25
        let a = libreAz * Math.PI / 180, kv = k / Math.max(0.35, Math.sin(libreElev * Math.PI / 180))
        // derecha de la cámara = (cos a, -sin a); adelante (hacia donde mira, en el piso) = (-sin a, -cos a)
        let nx = libreX - Math.cos(a) * dx * k - Math.sin(a) * dy * kv
        let nz = libreZ + Math.sin(a) * dx * k - Math.cos(a) * dy * kv
        libreX = Math.max(limites.x0, Math.min(limites.x1, nx))
        libreZ = Math.max(limites.z0, Math.min(limites.z1, nz))
        aplicarCamara()
    }
    onVistaLibreChanged: { libreReiniciar(); camSuave = null; aplicarCamara() }

    // ---------- Cámaras de la largada ----------
    // Primeros 2 pitidos: desde atrás de la grilla. Últimos 2 pitidos y mientras patinan las gomas:
    // de adelante y del costado, siguiendo a los autos. Los cambios son de golpe; al terminar el
    // humo de la largada vuelve suave a la cámara de siempre.
    property int camLargada: 0                   // 0 nada, 1 trasera, 2 frontal
    property real camLargadaK: 0                 // 1 = toda la vista de largada, 0 = la de siempre
    property var largadaCentro: null             // {x, z, tx, tz}: medio de la grilla al empezar la cuenta
    readonly property real tPatinar: 1.5         // segundos que patinan las gomas al largar
    function centroAutos() {
        let x = 0, z = 0, tx = 0, tz = 0
        for (let i = 0; i < nAutos; i++) { let q = qs.length === nAutos ? qs[i] : posAuto(i, ss[i]); x += q.x / nAutos; z += q.z / nAutos; tx += q.tx / nAutos; tz += q.tz / nAutos }
        let m = Math.hypot(tx, tz) || 1
        return { x: x, z: z, tx: tx / m, tz: tz / m }
    }
    function vistaLargada() {
        let c = largadaCentro || centroAutos(), lx = c.tz, lz = -c.tx     // izquierda = (tz, -tx)
        if (camLargada === 1)
            return vistaHacia(c.x - c.tx * 250 + lx * 70, 55, c.z - c.tz * 250 + lz * 70,
                              c.x + c.tx * 420, 6, c.z + c.tz * 420)
        // de adelante, alto y del costado de afuera; mira al medio de los autos (los sigue)
        let a = centroAutos(), d = medioAncho + 90
        return vistaHacia(c.x + c.tx * 320 - lx * d, 135, c.z + c.tz * 320 - lz * d, a.x, 14, a.z)
    }
    function largadaCambiar(n) {
        if (n === 1) largadaCentro = centroAutos()
        camLargada = n; camLargadaK = n > 0 ? 1 : 0
        camSuave = null                              // de golpe, sin transición
        aplicarCamara()
        camPrevX = camX; camPrevZ = camZ             // (que el salto de cámara no cuente para el Doppler)
    }

    // antes de largar, si cambia el tamaño (se gira el celular), la cámara se acomoda
    onCamMinChanged: if (estado === "eligiendo" || estado === "cuenta") { camDist = camMin; aplicarCamara() }
    function aplicarCamara(dt) {
        if (vistaLibre) {
            let w = vistaLibreCalc()
            camSuave = null
            camX = w.x; camY = w.y; camZ = w.z; camYaw = w.yaw; camPitch = w.pitch
            return
        }
        let v = vistaSeguir(camS, camDist)
        let kb = camBordo * camBordo * (3 - 2 * camBordo)          // entra y sale suave
        // (el giro a bordo viene "desenrollado" y puede estar una o más vueltas lejos del de la
        // cámara que sigue al grupo: se lo trae a menos de 180° antes de mezclar, si no, al
        // entrar o salir de la vista a bordo la cámara daba vueltas)
        if (kb > 0.001 && bordoVista) {
            let b = Object.assign({}, bordoVista)
            b.yaw = girarCerca(b.yaw, v.yaw)
            v = mezclar(v, b, kb, true)
        }
        v = mezclar(v, vistaMeta(), camK)
        if (camLargada > 0 && camLargadaK > 0.001) {
            let k = camLargadaK * camLargadaK * (3 - 2 * camLargadaK)
            let l = vistaLargada(); l.yaw = girarCerca(l.yaw, v.yaw)
            v = mezclar(v, l, k)
        }
        if (camFoco > 0 && orden.length > 0) v = mezclar(v, vistaFoco(orden[0]), camFoco)
        // último filtro: la cámara nunca salta (sigue a la vista calculada con un poquito de demora)
        if (dt !== undefined && camSuave) v = mezclar(camSuave, v, Math.min(1, dt * 7))
        camSuave = v
        camX = v.x; camY = v.y; camZ = v.z; camYaw = v.yaw; camPitch = v.pitch
    }

    // ---------- Música de fondo: 4 temas originales, uno distinto en cada carrera ----------
    // (ver herramientas/musica_galope.py y herramientas/canciones.py)
    MediaPlayer {
        id: musica
        source: Qt.resolvedUrl(r.canciones[r.cancion])
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            id: salida
            volume: !r.musicaOn ? 0 : (r.musicaBaja ? 0.08 : ((r.estado === "carrera" || r.estado === "cuenta") ? 0.7 : 0.3))
        }
        Component.onCompleted: { r.elegirSalida(); play() }
    }
    // Salida de audio: si hay un dispositivo Bluetooth (o auriculares) se usa ese.
    // Qt fija la salida al crear el AudioOutput y no sigue sola los cambios de Android,
    // así que se vuelve a elegir cada vez que cambia la lista de dispositivos.
    MediaDevices {
        id: dispositivos
        onAudioOutputsChanged: r.elegirSalida()
        onDefaultAudioOutputChanged: r.elegirSalida()
    }
    property string nombreSalida: ""
    function elegirSalida() {
        let outs = dispositivos.audioOutputs
        let elegido = null
        // 1º pantalla externa (Smart Connect, HDMI, transmisión), 2º Bluetooth, 3º USB. Si no hay
        // ninguna, la salida por defecto del sistema: así Android la manda solo a la pantalla
        // inalámbrica cuando está conectada (antes se elegía a mano otra salida y eso lo forzaba
        // al parlante del celular)
        const prefer = [/hdmi|display|pantalla|cast|remote|submix|wireless|miracast|smart.?connect|\btv\b|televis/i,
                        /bluetooth|a2dp|\bbt\b|buds|airpods|headset|auricular|headphone/i, /usb/i]
        for (const re of prefer) {
            for (let i = 0; i < outs.length && !elegido; i++)
                if (re.test(outs[i].description) || re.test(String(outs[i].id))) elegido = outs[i]
            if (elegido) break
        }
        if (!elegido) elegido = dispositivos.defaultAudioOutput
        let antes = nombreSalida
        if (r.ajustes && r.ajustes.salidaAudio === 0) {
            // automática: no se toca la salida (Android la elige: tele con Smart Connect, Bluetooth…)
            nombreSalida = "automática (sistema)"
            console.warn("[turf] audio por:", nombreSalida, "| disponibles:", outs.map(o => o.description).join(", "))
            return
        }
        salida.device = elegido
        nombreSalida = elegido.description
        console.warn("[turf] audio por:", nombreSalida, "| disponibles:", outs.map(o => o.description).join(", "))
        if (antes !== "" && antes !== nombreSalida && musica.playbackState === MediaPlayer.PlayingState) {
            musica.pause(); musica.play()     // reabrir la salida en el dispositivo nuevo
        }
    }

    // Al largar (luz verde), la música baja casi a cero 1,5 s para que el pitido se oiga bien fuerte.
    property bool musicaBaja: false
    Timer { id: subirMusica; interval: 1500; onTriggered: r.musicaBaja = false }
    // ---------- Semáforo de largada: un pitido por cada luz roja y otro para la verde ----------
    // (ver herramientas/semaforo.py)
    MediaPlayer { id: pitidoRojo; source: Qt.resolvedUrl("sonidos/rojo.wav"); audioOutput: AudioOutput { device: salida.device; volume: 1.0 } }
    MediaPlayer { id: pitidoVerde; source: Qt.resolvedUrl("sonidos/verde.wav"); audioOutput: AudioOutput { device: salida.device; volume: 1.0 } }
    function pitar(p) { p.stop(); p.play() }
    property int luces: 0              // 0 apagado, 1..3 rojas encendidas, 4 verde (largaron)
    Timer { id: apagarSemaforo; interval: 1800; onTriggered: r.luces = 0 }
    // ---------- Motores y gomas durante la carrera (ver herramientas/motores.py) ----------
    // Un motor distinto por carril (5 sonidos: 4, 6, 8 y 5 cilindros, con cambios de marcha y
    // loops de distinto largo); cada uno suena más fuerte cuanto más cerca está ese auto de la
    // cámara. Las gomas chirrían cuando sale humo (al frenar fuerte y al largar).
    Instantiator {
        id: motores
        model: r.nAutos
        delegate: MediaPlayer {
            required property int index
            source: Qt.resolvedUrl("sonidos/motor" + (index % 5 + 1) + ".wav")
            loops: MediaPlayer.Infinite
            pitchCompensation: false          // que al acelerar suba el tono (como un motor de verdad)
            playbackRate: r.rates[index]
            audioOutput: AudioOutput {
                device: salida.device
                volume: {
                    if (r.qs.length !== nAutos) return 0.2
                    let q = r.qs[index], d = Math.hypot(q.x - r.camX, q.z - r.camZ)
                    let v = 0.06 + 0.36 * Math.max(0, Math.min(1, 1 - d / 1700))
                    // al cambiar de marcha (sin acelerar un instante) baja
                    // (en la vista libre: ralentí bajito; sube con las vueltas cuando acelera)
                    let libre = r.vistaLibre ? 0.55 + 0.6 * (r.rpms[index] - 0.3) : 1
                    if (r.chocado[index]) return 0
                    return v * libre * (r.cortes[index] > 0 ? 0.55 : 1) * (0.75 + 0.25 * r.rpms[index]) * (r.escalaTiempo < 0.9 ? 0.45 : 1)
                }
            }
        }
    }
    // en el semáforo: los 5 motores "al corte" (wantatatata), cada uno con su ritmo
    Instantiator {
        id: limitadores
        model: r.nAutos
        delegate: MediaPlayer {
            id: lim
            required property int index
            source: Qt.resolvedUrl("sonidos/corte" + (index % 5 + 1) + ".wav")
            loops: MediaPlayer.Infinite
            // dónde va el sonido (para sincronizar las llamaradas): la última posición que avisó
            // el reproductor y cuándo, y se interpola con el reloj
            property real posMs: 0
            property real posCuando: 0
            onPositionChanged: { posMs = lim.position; posCuando = Date.now() }
            function segundos() {
                if (playbackState !== MediaPlayer.PlayingState || duration <= 0) return -1
                return ((posMs + (Date.now() - posCuando)) % duration) / 1000
            }
            audioOutput: AudioOutput {
                device: salida.device
                volume: {
                    if (r.qs.length !== nAutos) return 0.5
                    let q = r.qs[index], d = Math.hypot(q.x - r.camX, q.z - r.camZ)
                    let g = r.vistaLibre ? r.fundidoCorte[index] : 1       // al terminar un corte se apaga suave
                    return g * Math.min(1, 0.3 + 0.8 * Math.max(0, Math.min(1, 1 - d / 1700)))   // fuerte: por encima de la música
                }
            }
        }
    }
    // llamaradas al corte, sincronizadas con el sonido: cada corte del loop (en u = 0,62 de cada
    // rebote, donde está el petardo del sonido) tira una llamarada en ese auto: pa pa pa pa
    // (en qué segundos de cada sonido de corte hay un petardo: cortes.js, de herramientas/sonidos_reales.py)
    property var ultimoCorte: []
    FrameAnimation {
        running: r.estado === "cuenta" || r.aceleron >= 0 || Math.max.apply(null, r.fundidoCorte) > 0.3
        onTriggered: {
            let uc = r.ultimoCorte.length === r.nAutos ? r.ultimoCorte.slice() : r.nArr(-99), ll = null
            for (let i = 0; i < r.nAutos; i++) {
                let m = limitadores.objectAt(i)
                if (!m) continue
                // en la vista libre solo el que está cortando
                if (r.vistaLibre && !(r.cortando.indexOf(i) >= 0 || r.fundidoCorte[i] > 0.3)) continue
                let t = m.segundos()
                if (t < 0) continue
                let ts = Cortes.tiempos[i % 5], k = 0
                while (k < ts.length && ts[k] <= t) k++
                // (al dar la vuelta el loop k vuelve a empezar: eso no es un corte)
                if (uc[i] !== -99 && k > uc[i]) { if (!ll) ll = r.llamaradas.slice(); ll[i]++ }
                uc[i] = k
            }
            r.ultimoCorte = uc
            if (ll) r.llamaradas = ll
        }
    }
    // motor.limitar(): al corte en la grilla; motor.play(): carrera (y chirrido); motor.stop(): nada
    QtObject {
        id: motor
        function todos(inst, f) { for (let i = 0; i < nAutos; i++) { let m = inst.objectAt(i); if (m) f(m) } }
        function ralenti() {
            todos(motores, m => m.play()); desfasar.restart()
        }
        function limitar() {
            todos(motores, m => m.stop()); todos(limitadores, m => m.play())
            desfasarCorte.restart()
        }
        function play() {
            todos(limitadores, m => m.stop()); todos(motores, m => m.play())
            gomas.play(); rodadura.play(); desfasar.restart()
        }
        function stop() {
            todos(limitadores, m => m.stop()); todos(motores, m => m.stop())
            gomas.stop(); rodadura.stop()
        }
    }
    // vista libre (antes de largar): de vez en cuando un auto al azar pega un corte, de a uno
    // (mientras tanto, todos los motores en ralentí; el que corta sube de vueltas y al terminar
    // el corte se apaga suave y las vueltas bajan de a poco hasta el ralentí)
    property var cortando: [-1, -1]               // autos que están cortando ahora (hasta 2 a la vez)
    readonly property int aceleron: cortando[0] >= 0 ? cortando[0] : cortando[1]   // (alguno cortando: -1 = ninguno)
    property var fundidoCorte: nArr(0)   // volumen del corte de cada auto (1 cortando, baja al terminar)
    Timer {                                      // al entrar a la vista libre: motores en ralentí
        interval: 300
        running: r.vistaLibre
        onTriggered: { r.rpms = nArr(0.3); r.marchas = nArr(1); r.cortes = nArr(0); motor.ralenti() }
    }
    FrameAnimation {
        running: r.vistaLibre
        onTriggered: {
            let dt = Math.min(frameTime, 0.05), rp = r.rpms.slice(), fc = r.fundidoCorte.slice()
            for (let i = 0; i < nAutos; i++) {
                if (r.cortando.indexOf(i) >= 0) { fc[i] = 1; rp[i] += (1 - rp[i]) * Math.min(1, dt * 8) }
                else {
                    if (fc[i] > 0) {
                        fc[i] = Math.max(0, fc[i] - dt / 0.35)
                        if (fc[i] === 0) { let m = limitadores.objectAt(i); if (m) m.stop() }
                    }
                    rp[i] += (0.3 - rp[i]) * Math.min(1, dt * 1.8)       // baja de vueltas de a poco
                }
            }
            r.rpms = rp; r.fundidoCorte = fc
        }
    }
    // dos "manos" que aceleran por su cuenta: casi siempre corta uno, pero a veces se pisan y
    // cortan 2 juntos (nunca el mismo auto)
    component Acelerador: Timer {
        property int slot: 0
        property real pausaMin: 0.8
        property real pausaMax: 2.2
        running: r.vistaLibre
        interval: 1500
        onRunningChanged: {
            if (!running && r.cortando[slot] >= 0) {
                let m = limitadores.objectAt(r.cortando[slot]); if (m) m.stop()
                let c = r.cortando.slice(); c[slot] = -1; r.cortando = c
            }
            if (!running) r.fundidoCorte = nArr(0)
            if (running) interval = 1000 * (pausaMin + Math.random() * (pausaMax - pausaMin))
        }
        onTriggered: {
            let c = r.cortando.slice()
            if (c[slot] >= 0) {
                c[slot] = -1                                       // (se apaga suave: ver FrameAnimation)
                interval = 1000 * (pausaMin + Math.random() * (pausaMax - pausaMin))
            } else {
                let libres = r.idxs().filter(k => c.indexOf(k) < 0 && r.fundidoCorte[k] < 0.3)
                if (libres.length) {
                    let i = libres[Math.floor(Math.random() * libres.length)], m = limitadores.objectAt(i)
                    let fc = r.fundidoCorte.slice(); fc[i] = 1; r.fundidoCorte = fc
                    if (m) { m.play(); if (m.duration > 0) m.position = Math.floor(Math.random() * m.duration) }
                    c[slot] = i
                }
                interval = 600 + Math.random() * 1200              // cuánto dura el corte
            }
            r.cortando = c
            restart()
        }
    }
    Acelerador { slot: 0; pausaMin: 0.6; pausaMax: 1.8 }
    Acelerador { slot: 1; pausaMin: 1.2; pausaMax: 3.5 }
    Timer {
        id: desfasarCorte; interval: 120
        onTriggered: { for (let i = 0; i < nAutos; i++) { let m = limitadores.objectAt(i); if (m && m.duration > 0) m.position = Math.floor(Math.random() * m.duration) } }
    }
    // que no arranquen todos los motores en el mismo punto del loop
    Timer {
        id: desfasar; interval: 120
        onTriggered: { for (let i = 0; i < nAutos; i++) { let m = motores.objectAt(i); if (m && m.duration > 0) m.position = Math.floor(Math.random() * m.duration) } }
    }
    // ---------- Vuelcos (solo Gálvez y óvalo) ----------
    // En el 60 % de las carreras un auto se olvida de frenar en una curva: sigue derecho, se va
    // al pasto, da una vuelta y media y queda volcado prendido fuego. En el 15 % de esas, pasa
    // con 2 autos en 2 curvas distintas. El volcado no llega: queda último (y abandona).
    property var vuelcoEn: nArr(-1)       // distancia de la largada donde vuelca cada auto (-1 = no)
    property var chocado: nArr(false)
    property var chq: nArr(null)  // {x, z, tx, tz, yaw, vel, rueda, roll, y, t, quieto}
    property int nChocados: 0
    property int camChoque: -1                         // auto que muestra la cámara del accidente
    property real camChoqueT: 0
    property real camChoqueK: 0
    property var choqueVista: null
    function curvasDelCircuito() {
        // entradas de curva: mínimos de la velocidad que permite la pista (bien cerradas)
        let L = largoVuelta, paso = 40, res = []
        for (let x = paso; x < L - paso; x += paso) {
            let f = factorVel(x)
            if (f < 1.0 && f <= factorVel(x - paso) && f < factorVel(x + paso)) {
                let e = x                                   // donde empieza a frenar
                while (e > x - 900 && factorVel(e - paso) < 1.3) e -= paso
                // (en una curva larga y pareja, como las del óvalo, hay varios "mínimos" casi
                // iguales: se cuenta como una sola curva si no volvió a ser recta entre medio)
                let ant = res.length ? res[res.length - 1] : null, misma = false
                if (ant) {
                    misma = Math.abs(ant.f - f) < 0.03
                    for (let y = ant.m; y < x && misma; y += paso) if (factorVel(y) >= 1.15) misma = false
                }
                if (!misma && (!ant || x - ant.m > 600)) res.push({ m: x, e: e, f: f })
            }
        }
        return res
    }
    function planearVuelcos() {
        vuelcoEn = nArr(-1); chocado = nArr(false)
        chq = nArr(null); nChocados = 0; camChoque = -1; camChoqueK = 0
        if (esRecta || (!forzarVuelco && Math.random() >= 0.6)) return
        let n = Math.random() < 0.15 ? 2 : 1
        let curvas = curvasDelCircuito()
        if (curvas.length === 0) return
        let autos = idxs().sort(() => Math.random() - 0.5)
        // vuelca ya metido en la curva (un poco antes del vértice), no en la recta de antes
        let enCurva = c => Math.max(c.e + 60, c.m - 220)
        let cs = curvas.filter(c => enCurva(c) > 1800 && enCurva(c) < Math.min(largoVuelta, largo - 1500))
                       .sort(() => Math.random() - 0.5).slice(0, n)
        let ve = vuelcoEn.slice()
        for (let k = 0; k < cs.length; k++) {
            // siempre en la primera vuelta (así se ve bien), pero no en los primeros segundos
            ve[autos[k]] = enCurva(cs[k])
        }
        vuelcoEn = ve
    }
    // sonido del vuelco (golpes y chapa) y del fuego, según la distancia a la cámara
    function sonarChoque(q) {
        let d = Math.hypot(q.x - camX, q.z - camZ)
        sonidoChoque.vol = Math.max(0.35, Math.min(1, 1 - d / 2500))
        sonidoChoque.stop(); sonidoChoque.play()
    }
    MediaPlayer {
        id: sonidoChoque
        property real vol: 1
        source: Qt.resolvedUrl("sonidos/choque.wav")
        audioOutput: AudioOutput { device: salida.device; volume: sonidoChoque.vol }
    }
    Instantiator {
        id: sonidosFuego
        model: r.nAutos
        delegate: MediaPlayer {
            id: fg
            required property int index
            readonly property var c: r.chocado[index] ? r.chq[index] : null
            readonly property bool prendido: c !== null && c.t > 0.8 && (r.estado === "carrera" || r.estado === "fin")
            source: Qt.resolvedUrl("sonidos/fuego.wav")
            loops: MediaPlayer.Infinite
            onPrendidoChanged: prendido ? play() : stop()
            audioOutput: AudioOutput {
                device: salida.device
                volume: fg.c ? 0.7 * Math.max(0.05, Math.min(1, 1 - Math.hypot(fg.c.x - r.camX, fg.c.z - r.camZ) / 1800)) : 0
            }
        }
    }
    // el auto i vuelca ahora: sale derecho por la tangente
    function volcar(i, q, vel) {
        let c = chocado.slice(); c[i] = true; chocado = c; nChocados++
        let h = chq.slice()
        // sale hacia afuera de la curva (30° desde la tangente): siempre termina en el pasto
        let k = curva(ss[i]), afuera = k >= 0 ? -1 : 1, a = 30 * Math.PI / 180
        let lx = q.tz, lz = -q.tx                       // izquierda
        let dx = Math.cos(a) * q.tx + Math.sin(a) * afuera * lx, dz = Math.cos(a) * q.tz + Math.sin(a) * afuera * lz
        h[i] = { x: q.x, z: q.z, tx: dx, tz: dz, yaw: Math.atan2(dx, dz) * 180 / Math.PI, vel: Math.max(vel, velBase * 0.8), rueda: 0, roll: 0, pitch: 0, y: 0, t: 0, quieto: false, lado: Math.random() < 0.5 ? 1 : -1,
                 tipo: Math.floor(Math.random() * 3) }
        chq = h
        sonarChoque(q)
        decir(unoDe(["¡" + nombreDe(enCarrera[i]) + " se pasó de largo y volcó!", "¡Se olvidó de frenar " + nombreDe(enCarrera[i]) + "! ¡Volcó en el pasto!"]), true)
        // ventanita con la cámara del accidente (abajo a la derecha); la carrera sigue en la pantalla
        if (camChoque < 0 || (chq[camChoque] && chq[camChoque].quieto)) {
            camChoque = i; camChoqueT = 0; camChoqueK = 1
            choqueVista = { x: q.x - h[i].tx * 380 + h[i].tz * 220, z: q.z - h[i].tz * 380 - h[i].tx * 220 }
        }
    }
    // física del vuelco. Tres maneras (se sortea), para que no sea siempre igual:
    //  0) de costado: al salir de la pista da una vuelta y media sobre su largo y queda panza arriba
    //  1) trompo: gira sobre sí mismo patinando en el asfalto, y en el pasto vuelca y queda de costado
    //  2) campana: en el pasto clava la trompa y da una vuelta y media de punta (salta alto) y queda
    //     panza arriba mirando para atrás
    // c.y es la altura extra (rebotes y lo que sobresale según cómo quedó apoyado)
    function moverVolcados(dt) {
        if (nChocados === 0) return
        let h = chq.slice()
        for (let i = 0; i < nAutos; i++) {
            let c = h[i]; if (!c || c.quieto) continue
            c = Object.assign({}, c)
            c.t += dt
            let enPasto = c.t > 0.35, rad = Math.PI / 180
            c.vel = Math.max(0, c.vel - (enPasto ? (c.tipo === 2 ? 430 : 520) : 160) * dt)
            let d = c.vel * dt
            c.x += c.tx * d; c.z += c.tz * d
            c.rueda += d / radioRueda * 180 / Math.PI
            let listo
            if (c.tipo === 1) {
                // trompo mientras patina (gira respecto de hacia dónde va), después de costado
                if (c.t < 1.1) c.yaw += c.lado * 330 * dt * Math.min(1, c.vel / (velBase * 0.5) + 0.3)
                if (c.t > 0.7 && c.roll < 450) c.roll = Math.min(450, c.roll + d * 1.0 + 230 * dt)
                // de costado sobresale medio ancho: unos 5 más que de pie
                c.y = (c.roll < 450 ? 15 * Math.abs(Math.sin(c.roll * rad)) : 0) + 5 * Math.abs(Math.sin(c.roll * rad))
                listo = c.roll >= 450
            } else if (c.tipo === 2) {
                // de punta: el largo hace que salte mucho (medio largo menos la altura del pivote)
                if (enPasto && c.pitch < 540) c.pitch = Math.min(540, c.pitch + d * 1.0 + 220 * dt)
                c.y = 37 * Math.abs(Math.sin(c.pitch * rad)) + (c.pitch < 540 ? 10 * Math.abs(Math.sin(c.pitch * 2 * rad)) : 0)
                listo = c.pitch >= 540
            } else {
                if (enPasto && c.roll < 540) c.roll = Math.min(540, c.roll + d * 1.15 + 260 * dt)
                c.y = c.roll < 540 ? 16 * Math.abs(Math.sin(c.roll * rad)) : 0
                c.yaw += (enPasto ? c.lado * 40 * dt * Math.min(1, c.vel / velBase) : 0)
                listo = c.roll >= 540
            }
            if (c.vel <= 0 && listo) c.quieto = true
            h[i] = c
        }
        chq = h
    }

    // ---------- Manejo: frenadas antes de las curvas, aceleración por marcha y rebufo ----------
    // fvAct: el factor de velocidad que lleva de verdad cada auto. Frena ANTES de una curva (mira
    // hacia adelante: a qué velocidad puede ir para llegar frenando a la de la curva) y al salir
    // acelera de a poco, más fuerte en marchas bajas. Detrás de otro auto (rebufo) va un poco más rápido.
    readonly property real aFreno: 330               // unidades/s² (unos 14 m/s²)
    readonly property real aAcel: 210                // en 1ª; baja con cada marcha
    property var fvAct: nArr(1)
    function fvPermitido(x) {
        let vb = velBase * kVel, best = factorVel(x)
        for (let k = 1; k <= 12; k++) {
            let d = k * 130, f = factorVel(x + d)
            if (f >= best) continue
            best = Math.min(best, Math.sqrt(f * f + 2 * aFreno * d / (vb * vb)))
        }
        return best
    }
    // ángulo de las ruedas de adelante: el de la curva (distancia entre ejes por curvatura, algo
    // exagerado para que se vea) más el de los cambios de carril; máximo 28°
    function direccionDe(i) {
        let k = curva(ss[i] - medioAuto)
        let a = Math.atan(64 * k) * 180 / Math.PI * 1.8
        a += Math.atan2(latVel[i], Math.max(150, vs[i])) * 180 / Math.PI * 1.5
        return Math.max(-28, Math.min(28, a))
    }
    function rebufo(i, s, d) {
        let a = adelante(i, s, d)
        if (a.k < 0 || a.gap > largoAuto * 4.5) return 1
        return 1 + 0.035 * (1 - Math.max(0, a.gap - distSegura) / (largoAuto * 4.5 - distSegura))
    }

    // ---------- Marchas y vueltas de cada motor ----------
    // Carriles 0, 2, 4 con 6 marchas; 1 y 3 con 5. La marcha sale de lo recorrido: la 1ª corta y
    // cada una más larga, y la última ocupa el 35 % final de la aceleración (en la recta, el 35 %
    // final de la carrera; en los circuitos se llega en el primer cuarto de vuelta y después solo
    // se baja en las curvas).
    // En las curvas (la pista permite menos velocidad) baja marchas, y las sube al salir.
    // rpms: 0,3 ralentí .. 1 al máximo; el sonido va a playbackRate = rpm / 0,72.
    readonly property var cambiosDe: [6, 5, 6, 5, 6]
    property var llamaradas: nArr(0)              // contador por auto: cada vez que sube, Auto.qml tira una llamarada
    property var rpms: nArr(0.3)
    property var marchas: nArr(1)
    property var cortes: nArr(0)          // segundos que faltan del corte al cambiar
    property var rates: nArr(0.42)
    // recta: acelera toda la carrera; circuitos: las marchas suben en el primer cuarto de vuelta
    readonly property bool esRecta: circ.abierta
    readonly property real largoAceleracion: esRecta ? largo : largoVuelta * 0.25
    // Aceleración a lo largo de la carrera (solo en la recta): la velocidad crece parejo (lineal)
    // de 0,55 a 1,3 (normalizado para que la carrera dure lo mismo).
    // Sigue habiendo cambios de velocidad al azar por auto y remates: puede ganar cualquiera.
    readonly property real acelA: 0.55
    readonly property real acelB: 0.75
    // ∫ ds / f(s) desde 0 hasta s (sin normalizar)
    function integralInvAcel(x) {
        let LA = largoAceleracion
        if (x <= LA) return LA / acelB * Math.log((acelA + acelB * x / LA) / acelA)
        return LA / acelB * Math.log((acelA + acelB) / acelA) + (x - LA) / (acelA + acelB)
    }
    readonly property real acelNorm: integralInvAcel(largo) / largo
    // (solo en la recta: en los circuitos la velocidad es la de siempre y las vueltas duran igual)
    function factorAcel(x) { return esRecta ? (acelA + acelB * Math.max(0, Math.min(1, x / largoAceleracion))) * acelNorm : 1 }
    function marchaIdeal(i, s) {
        let N = cambiosDe[i % 5], p = Math.max(0, Math.min(1, s / largoAceleracion))
        // límites: marchas 1..N-1 en el 65 % (cada una 1,35 veces más larga), la N en el 35 % final
        let tot = 0; for (let k = 0; k < N - 1; k++) tot += Math.pow(1.35, k)
        let G, acum = 0
        if (p >= 0.65) G = N + (p - 0.65) / 0.35 * 0.999
        else {
            G = N - 1 + 0.999
            for (let k = 0; k < N - 1; k++) {
                let l = 0.65 * Math.pow(1.35, k) / tot
                if (p < acum + l) { G = k + 1 + (p - acum) / l; break }
                acum += l
            }
        }
        // curvas: cuanto menos velocidad permite la pista, más marchas abajo
        let caida = Math.max(0, Math.min(3.6, (1.35 - fvAct[i]) / 1.35 * 5.2))
        return Math.max(1, Math.min(N + 0.999, G - caida))
    }
    function actualizarMotores(s, dt) {
        let rp = rpms.slice(), mc = marchas.slice(), ct = cortes.slice()
        for (let i = 0; i < nAutos; i++) {
            if (chocado[i]) { rp[i] = 0.3; continue }
            let G = llego[i] ? Math.max(1, mc[i] - 0.5) : marchaIdeal(i, s[i])
            let m = Math.floor(G), u = G - m
            // sube: corte, y en el 35 % de los cambios una llamarada del escape con su petardo
            if (m > mc[i]) {
                ct[i] = 0.14
                if (Math.random() < 0.35) { let ll = llamaradas.slice(); ll[i]++; llamaradas = ll; petardear(i, 0.75) }
            }
            if (m < mc[i] && Math.random() < 0.7) petardear(i, 0.1)                        // rebaja: petardeo (bajito)
            mc[i] = m
            ct[i] = Math.max(0, ct[i] - dt)
            // 1ª desde el ralentí; las demás arrancan donde cae al cambiar (0,62)
            let bajo = m === 1 ? 0.38 : 0.62
            let obj = ct[i] > 0 ? bajo : bajo + (0.97 - bajo) * u
            if (tCarrera < tPatinar) obj = Math.max(obj, 0.9)            // patinando: a fondo
            if (llego[i]) obj = 0.45
            rp[i] += (obj - rp[i]) * Math.min(1, dt * (obj < rp[i] ? 16 : 7))
        }
        rpms = rp; marchas = mc; cortes = ct
        // Doppler: el que se acerca a la cámara suena más agudo y el que se aleja más grave
        let dp = doppler.slice(), cvx = (camX - camPrevX) / Math.max(dt, 1e-3), cvz = (camZ - camPrevZ) / Math.max(dt, 1e-3)
        camPrevX = camX; camPrevZ = camZ
        let cerca = -1, dmin = 1e9
        for (let i = 0; i < nAutos; i++) {
            let q = qs.length === nAutos ? qs[i] : posAuto(i, s[i])
            let vel = vs[i] * kVel * fvAct[i] * factorAcel(s[i]) * escalaTiempo
            let rx = q.x - camX, rz = q.z - camZ, dd = Math.max(1, Math.hypot(rx, rz))
            // velocidad con que se aleja (+) o se acerca (-) de la cámara
            let vr = ((q.tx * vel - cvx) * rx + (q.tz * vel - cvz) * rz) / dd
            let f = Math.max(0.8, Math.min(1.25, velSonido / (velSonido + vr)))
            dp[i] += (f - dp[i]) * Math.min(1, dt * 6)
            if (dd < dmin) { dmin = dd; cerca = i }
        }
        doppler = dp
        // rodadura, viento y silbido de la caja del auto más cercano
        if (cerca >= 0) {
            let vel = vs[cerca] * kVel * fvAct[cerca] * factorAcel(s[cerca]) * escalaTiempo
            rodaduraVel = vel / (velBase * 1.6); rodaduraCerca = Math.max(0, Math.min(1, 1 - dmin / 1500)); rodaduraDop = dp[cerca]
        }
    }
    readonly property real velSonido: 8130           // 343 m/s en unidades del juego
    property var doppler: nArr(1)
    property real camPrevX: 0
    property real camPrevZ: 0
    property real rodaduraVel: 0
    property real rodaduraCerca: 0
    property real rodaduraDop: 1
    // petardeos del escape (al rebajar y a veces al subir): 3 reproductores que se van turnando
    property int petardoSig: 0
    function petardear(i, fuerza) {
        if (qs.length !== nAutos) return
        let q = qs[i], d = Math.hypot(q.x - camX, q.z - camZ)
        let vol = fuerza * (0.3 + 0.7 * Math.max(0, Math.min(1, 1 - d / 1600)))   // (se oye aunque la cámara siga de lejos)
        if (vol < 0.05) return
        let p = petardos.objectAt(petardoSig); petardoSig = (petardoSig + 1) % 3
        if (!p) return
        p.vol = vol; p.playbackRate = 0.85 + 0.3 * Math.random(); p.stop(); p.play()
    }
    Instantiator {
        id: petardos
        model: 3
        delegate: MediaPlayer {
            id: pet
            property real vol: 0
            required property int index
            source: Qt.resolvedUrl("sonidos/petardo" + (index + 1) + ".wav")
            pitchCompensation: false
            audioOutput: AudioOutput { device: salida.device; volume: 0.9 * pet.vol }
        }
    }
    MediaPlayer {
        id: rodadura
        source: Qt.resolvedUrl("sonidos/rodadura.wav")
        loops: MediaPlayer.Infinite
        pitchCompensation: false
        playbackRate: Math.round(Math.max(0.5, Math.min(1.8, (0.55 + 0.9 * r.rodaduraVel) * r.rodaduraDop)) * 50) / 50
        audioOutput: AudioOutput {
            device: salida.device
            volume: r.estado === "carrera" || r.estado === "fin" ? Math.min(0.8, 0.9 * r.rodaduraVel * r.rodaduraVel * (0.25 + 0.75 * r.rodaduraCerca)) : 0
        }
    }
    // el playbackRate cambia de a saltitos (cada 80 ms), no en cada cuadro
    Timer {
        interval: 80; repeat: true
        running: r.vistaLibre || r.estado === "cuenta" || r.estado === "carrera" || r.estado === "fin"
        onTriggered: r.rates = r.rpms.map((x, i) => Math.round(Math.max(0.4, Math.min(1.8, x / 0.72 * r.doppler[i])) * 50) / 50)
    }
    readonly property real frenadaMax: Math.max.apply(null, frenadas)
    MediaPlayer {
        id: gomas
        source: Qt.resolvedUrl("sonidos/gomas.wav")
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            device: salida.device
            // fuerte al largar; en las curvas más suave
            volume: r.estado !== "carrera" ? 0 : Math.min(1, r.frenadaMax * 1.3) * (r.tCarrera < r.tPatinar ? 0.7 : 0.13) * (r.escalaTiempo < 0.9 ? 0.5 : 1)
        }
    }

    // ---------- Voz (si Runik tiene Qt Text to Speech) ----------
    property var voz: null
    Component.onCompleted: {
        try { voz = Qt.createQmlObject('import QtTextToSpeech; TextToSpeech { }', r, "voz") } catch (e) { voz = null }
        sortear()
        libreReiniciar()
        aplicarCamara()
    }

    // todos los jugadores del torneo (los que apostaron alguna vez y los conectados), con sus fichas
    function tablaEnVivo() {
        let nombres = Object.keys(jugadores)
        for (const n of enLinea) if (nombres.indexOf(n) < 0) nombres.push(n)
        return nombres.map(n => ({ nombre: n, fichas: fichasDe(n), enLinea: enLinea.indexOf(n) >= 0 }))
                      .sort((a, b) => b.fichas - a.fichas || a.nombre.localeCompare(b.nombre))
    }
    function fichasDe(nombre) {
        if (jugadores[nombre] === undefined) return fichasEntrada()
        return jugadores[nombre]
    }
    // con cuántas fichas entra un jugador nuevo: 100 al empezar el torneo; si entra ya empezado,
    // con las mismas que el que va último (de los que todavía tienen fichas)
    function fichasEntrada() {
        let v = Object.keys(jugadores).map(n => jugadores[n]).filter(x => x > 0)
        return v.length > 0 ? Math.min.apply(null, v) : 100
    }
    // botón ✕ de la tabla: sacar a un jugador que se desconectó (deja de esperarse su apuesta
    // y sale del torneo; si vuelve a votar, entra como nuevo)
    function sacarJugador(n) {
        enLinea = enLinea.filter(x => x !== n)
        apostaronAntes = apostaronAntes.filter(x => x !== n)
        apuestas = apuestas.filter(a => a.nombre !== n)
        let vn = Object.assign({}, votoNumero), vm = Object.assign({}, votoMonto), j = Object.assign({}, jugadores)
        delete vn[n]; delete vm[n]; delete j[n]
        votoNumero = vn; votoMonto = vm; jugadores = j
        decir(n + " salió del juego", false, n)
    }

    // ---------- Apuestas por WhatsApp ----------
    Connections {
        target: r.wa
        function onVoto(de, nombre, encuesta, opciones) { r.alVotar(nombre, encuesta, opciones) }
        function onGrupoElegido() { r.carreraMandada = 0; r.avisoMandado = false }
        function onMensaje(de, nombre, texto) { if (texto.trim().toLowerCase() === "yo") r.anotar(nombre) }
    }
    Timer {
        // cuando WhatsApp está listo y hay carrera nueva: mandar las 2 encuestas
        interval: 1000; repeat: true; running: true
        onTriggered: r.mandarEncuestas()
    }
    Timer { id: borrarAviso; interval: 6000; onTriggered: r.aviso = "" }
    function mandarEncuestas() {
        if (!wa || !wa.listo) return
        if (!partidaIniciada) {
            // antes de empezar: un solo aviso para anotarse (borra lo que haya quedado de antes)
            if (avisoMandado) return
            avisoMandado = true
            wa.nuevaRonda()
            wa.enviar("🏁 Esperando participantes, escribí *yo* para participar")
            return
        }
        if (estado !== "eligiendo" || carreraMandada === numeroCarrera) return
        carreraMandada = numeroCarrera
        encuestaNumero = ""; encuestaFichas = ""
        let corren = enCarrera.slice().sort((a, b) => a - b).map(k => k + " " + nombreDe(k))
        let n = numeroCarrera
        wa.nuevaRonda()          // borra del grupo las encuestas de la carrera anterior
        wa.encuesta("Carrera " + n + " · ¿A qué auto apostás?", corren, function(id) { if (r.numeroCarrera === n) r.encuestaNumero = id })
        wa.encuesta("Carrera " + n + " · ¿Cuántas fichas?", opcionesFichas, function(id) { if (r.numeroCarrera === n) r.encuestaFichas = id })
    }
    // alguien escribió "yo": queda en la lista de jugadores (con las fichas de entrada)
    function anotar(n) {
        if (enLinea.indexOf(n) >= 0) return
        let l = enLinea.slice(); l.push(n); enLinea = l
        if (jugadores[n] === undefined) { let j = Object.assign({}, jugadores); j[n] = fichasEntrada(); jugadores = j }
        decir(n + " se anotó", false, n)
    }
    function comenzarPartida() {
        partidaIniciada = true
        carreraMandada = 0          // manda ya las encuestas de esta carrera
        decir("¡Comienza la partida!")
    }
    function alVotar(n, encuesta, opciones) {
        if (estado !== "eligiendo" || !partidaIniciada) return
        if (encuesta === "" || (encuesta !== encuestaNumero && encuesta !== encuestaFichas)) return   // de otra carrera
        if (enLinea.indexOf(n) < 0) { let l = enLinea.slice(); l.push(n); enLinea = l }
        if (jugadores[n] === undefined) { let j = Object.assign({}, jugadores); j[n] = fichasEntrada(); jugadores = j }
        let vn = Object.assign({}, votoNumero), vm = Object.assign({}, votoMonto)
        let op = opciones.length > 0 ? opciones[0] : ""
        if (encuesta === encuestaNumero) { if (op === "") delete vn[n]; else vn[n] = parseInt(op) }
        else { if (op === "") delete vm[n]; else vm[n] = (op === "Todo") ? "todo" : op }
        votoNumero = vn; votoMonto = vm
        if (vn[n] === undefined || vm[n] === undefined) {
            // le falta votar una de las dos: si tenía apuesta, se la saca
            if (apuestas.some(a => a.nombre === n)) apuestas = apuestas.filter(a => a.nombre !== n)
            return
        }
        let res = api({ ruta: "/api/apostar", metodo: "POST", json: { nombre: n, caballo: vn[n], monto: vm[n] } })
        if (!res.cuerpo.ok) {
            apuestas = apuestas.filter(a => a.nombre !== n)
            aviso = n + ": " + res.cuerpo.mensaje
            borrarAviso.restart()
            decir(aviso, false, n)
        }
    }

    function api(p) {
        if (p.ruta === "/api/apostar" && p.metodo === "POST") {
            let d = p.json || {}
            let n = String(d.nombre || "").trim().substring(0, 20)
            let c = parseInt(d.auto !== undefined ? d.auto : d.caballo)
            if (estado !== "eligiendo") return { cuerpo: { ok: false, mensaje: "Las apuestas están cerradas." } }
            if (n === "") return { estado: 400, cuerpo: { ok: false, mensaje: "Falta el nombre." } }
            if (enCarrera.indexOf(c) < 0) return { estado: 400, cuerpo: { ok: false, mensaje: "Ese auto no corre en esta carrera." } }
            let j = Object.assign({}, jugadores)
            if (j[n] === undefined) j[n] = fichasEntrada()        // 100, o las del último si el torneo ya empezó
            if (j[n] <= 0) return { cuerpo: { ok: false, mensaje: "Perdiste todas tus fichas: quedaste afuera de este torneo." } }
            let m = (d.monto === "todo") ? j[n] : parseInt(d.monto)
            if (montosValidos.indexOf(m) < 0 && m !== j[n]) return { estado: 400, cuerpo: { ok: false, mensaje: "Monto inválido." } }
            if (m > j[n]) return { cuerpo: { ok: false, mensaje: "No te alcanzan las fichas (tenés " + j[n] + ")." } }
            jugadores = j
            let nueva = apuestas.filter(a => a.nombre !== n)
            nueva.push({ nombre: n, auto: c, monto: m })
            apuestas = nueva
            decir(n + " apostó " + m + " al " + c, false, n)     // si cambia la apuesta, reemplaza el aviso pendiente
            if (listosTodos && segLargada >= 0) { segLargada = pausaLargada; esperaVoz = 0 }   // corrigió: otros 5 s
            return { cuerpo: { ok: true, mensaje: "Apostaste " + m + " fichas al " + c + " " + nombreDe(c) + ".", fichas: j[n] } }
        }
        return { estado: 404, cuerpo: { ok: false, mensaje: "Ruta desconocida" } }
    }

    function liquidar() {
        if (orden.length === 0) return
        let j = Object.assign({}, jugadores), res = {}
        for (const a of apuestas) {
            let gano = a.auto === ganadorNum
            let segundo = !gano && a.auto === segundoNum
            // gana: cobra lo apostado x4 (solo) o x2,5 (si le apostaron 2 o más); 2º: se le devuelve
            // lo apostado (no gana ni pierde); si no, lo pierde
            let cambio = gano ? Math.round(a.monto * (cuotasCarrera[a.auto] || 4)) - a.monto : (segundo ? 0 : -a.monto)
            let antes = fichasDe(a.nombre)
            j[a.nombre] = Math.max(0, antes + cambio)
            res[a.nombre] = { gano: gano, segundo: segundo, cambio: cambio, antes: antes, despues: j[a.nombre] }
        }
        jugadores = j
        resultados = res
        let hist = [{ numero: ganadorNum, nombre: nombreDe(ganadorNum), color: colores[ganadorNum - 1], cuota: cuotasCarrera[ganadorNum] || 4 }].concat(historial)
        historial = hist.slice(0, 20)
        // quienes quedaron en 0 fichas: PERDIÓ (ya no hace falta su apuesta para largar)
        perdieron = apuestas.filter(a => j[a.nombre] <= 0).map(a => a.nombre)
        // el que llegó a 500 (si llegan varios, el que más tiene): GANÓ el torneo
        let mejor = ""
        for (const n in j) if (j[n] >= fichasMeta && (mejor === "" || j[n] > j[mejor])) mejor = n
        // o si queda un solo jugador con fichas (de 2 o más que jugaron el torneo), gana ese
        let conFichas = Object.keys(j).filter(n => j[n] > 0)
        if (mejor === "" && Object.keys(j).length >= 2 && conFichas.length === 1) mejor = conFichas[0]
        campeon = mejor
        if (campeon !== "") {
            let nombresT = enLinea.slice()
            for (const a of apuestas) if (nombresT.indexOf(a.nombre) < 0) nombresT.push(a.nombre)
            tabla = nombresT.map(n => ({ nombre: n, fichas: fichasDe(n) })).sort((x, y) => y.fichas - x.fichas)
        }
    }
    // Voz con lista de espera: cada aviso espera a que termine el anterior, así no se cortan.
    // urgente (cuenta, largada, ganador): borra la lista y habla ya.
    // clave: si ya hay un aviso pendiente con la misma clave (ej. el mismo jugador), se reemplaza.
    property var colaVoz: []
    property double vozLibreDesde: 0
    function decir(t, urgente, clave) {
        if (!voz || (ajustes && !ajustes.voz)) return
        if (urgente) {
            colaVoz = []
            try { voz.stop() } catch (e) {}
            hablar(t)
            return
        }
        let c = colaVoz.slice(), i = clave ? c.findIndex(x => x.clave === clave) : -1
        if (i >= 0) c[i] = { t: t, clave: clave }; else c.push({ t: t, clave: clave || "" })
        colaVoz = c
        siguienteVoz()
    }
    function hablar(t) {
        try { voz.say(t) } catch (e) {}
        vozLibreDesde = Date.now() + 500       // le da tiempo a pasar a "hablando"
    }
    // estados de TextToSpeech: 0 listo, 1 hablando, 2 pausa, 3 error, 4 sintetizando
    function vozOcupada() {
        if (!voz) return false
        if (colaVoz.length > 0 || Date.now() < vozLibreDesde) return true
        return voz.state === 1 || voz.state === 4
    }
    function siguienteVoz() {
        if (!voz || colaVoz.length === 0) return
        if (Date.now() < vozLibreDesde || voz.state === 1 || voz.state === 4) return
        let c = colaVoz.slice(), x = c.shift()
        colaVoz = c
        hablar(x.t)
    }
    Timer { interval: 150; repeat: true; running: r.colaVoz.length > 0; onTriggered: r.siguienteVoz() }

    // ---------- Flujo del juego ----------
    function reiniciar() {
        // el que volcó vuelve a correr en la carrera siguiente
        vuelcoEn = nArr(-1); chocado = nArr(false)
        chq = nArr(null); nChocados = 0; camChoque = -1; camChoqueK = 0
        otraTimer.stop(); largadaAuto.stop(); segLargada = -1
        if (campeon !== "") {
            // torneo nuevo: todos vuelven a empezar con 100 fichas
            jugadores = ({}); campeon = ""; tabla = []
        }
        perdieron = []
        apostaronAntes = apuestas.map(a => a.nombre)
        enLinea = apostaronAntes.filter(n => fichasDe(n) > 0)
        votoNumero = ({}); votoMonto = ({}); aviso = ""
        encuestaNumero = ""; encuestaFichas = ""
        numeroCarrera++
        sortear()
        cancion = (cancion + 1) % canciones.length
        musica.play()
        ss = idxs().map(sInicial)                           // con más de 5 en Gálvez/óvalo: grilla de a dos
        carrilesReiniciar()
        vs = nArr(0)
        calcularQs()
        vueltaPuntero = 1
        motor.stop()
        orden = []
        posiciones = enCarrera.slice()
        apuestas = []
        resultados = ({})
        llego = nArr(false)
        ranking = ""
        metrosFaltan = largo * metrosPorUnidad
        camS = 0; camDist = camMin; bordo = false; bordoHecho = false; bordoT = 0; camBordo = 0; bordoVista = null; camSuave = null
        camaraMeta = false; camK = 0; camFoco = 0; camLargada = 0; camLargadaK = 0
        tCarrera = 0; kVel = 1; escalaTiempo = 1; tGanador = -1
        libreReiniciar()
        aplicarCamara()
        estado = "eligiendo"
    }
    // Pausa antes de largar: cuando apostaron todos, 5 segundos para que alguien pueda corregir
    // su apuesta (si alguien la cambia, vuelve a 5). Si la voz todavía está leyendo apuestas,
    // espera a que termine (hasta 8 segundos más).
    readonly property int pausaLargada: 5
    property int segLargada: -1                 // segundos que faltan para largar solo (-1 = no)
    property int esperaVoz: 0
    function empezarPausa() { segLargada = pausaLargada; esperaVoz = 0; largadaAuto.restart() }
    Timer {
        id: largadaAuto
        interval: 1000; repeat: true
        onTriggered: {
            if (!r.listosTodos) { stop(); r.segLargada = -1; return }
            if (r.segLargada > 0) r.segLargada--
            if (r.segLargada > 0) return
            if (r.vozOcupada() && r.esperaVoz < 8) { r.esperaVoz++; return }
            stop(); r.segLargada = -1; r.largar()
        }
    }

    // forzar: largar aunque falte que alguien apueste (botón "▶ Largar"); el que no apostó no juega esta carrera
    function largar(forzar) {
        largadaAuto.stop(); segLargada = -1
        if (!puedeLargar && !forzar) {
            decir("Falta que apueste " + faltanApostar.join(", "))
            return
        }
        for (let i = 0; i < nAutos; i++) {
            objetivo[i] = velBase * (0.9 + 0.2 * Math.random())
            cambio[i] = 0.3 + Math.random()
            remate[i] = 0.96 + 0.08 * Math.random()
        }
        relatoReiniciar()
        cuotasCarrera = cuotas()
        carrilesReiniciar()
        planearVuelcos()
        calcularQs()
        luces = 0
        frenadas = nArr(0); chispas = nArr(0)
        cuenta = 3
        largadaCambiar(1)
        estado = "cuenta"
        rpms = nArr(0.3); marchas = nArr(1); cortes = nArr(0)
        fvAct = idxs().map(() => factorVel(0)); doppler = nArr(1); camPrevX = camX; camPrevZ = camZ
        motor.limitar()                                 // en la grilla: al corte
        decir("3", true)
        luces = 1; apagarSemaforo.stop(); pitar(pitidoRojo)
        reloj.restart()
    }
    Timer {
        id: reloj
        interval: 1200                 // (20 % más lento que 1 s)
        repeat: true
        onTriggered: {
            r.cuenta--
            if (r.cuenta > 0) {
                r.decir(String(r.cuenta), true); r.luces = 4 - r.cuenta; r.pitar(pitidoRojo)
                if (r.cuenta === 1) r.largadaCambiar(2)          // 3er pitido: vista de adelante
            }
            else {
                stop(); r.musicaBaja = true; subirMusica.restart()
                r.luces = 4; r.pitar(pitidoVerde); apagarSemaforo.restart()     // verde: ¡largaron!
                motor.play(); r.estado = "carrera"; r.decir("¡Largaron!", true)
            }
        }
    }

    function paso(dtReal) {
        // cámara lenta: desde que el puntero está a 1 s (real) de la meta hasta un poco después de que cruza
        let objetivoEsc = (camaraMeta && (tGanador < 0 || tCarrera - tGanador < 0.6)) ? lento : 1
        escalaTiempo += (objetivoEsc - escalaTiempo) * Math.min(1, dtReal * (objetivoEsc < 1 ? 12 : 3))
        let dt = dtReal * escalaTiempo
        tCarrera += dt
        let s = ss.slice(), v = vs.slice(), g = giros.slice()
        // regulador: que el puntero llegue en tiempoCarrera
        if (tCarrera > 3 && orden.length === 0) {
            let li = -1
            for (let i = 0; i < nAutos; i++) if (!chocado[i] && (li < 0 || s[i] > s[li])) li = i
            let necesita = (largo - s[li]) / Math.max(0.3, tiempoCarrera - tCarrera)
            // (lo que falta se recorre con la aceleración que viene: se usa su promedio armónico)
            let falta = Math.max(1, largo - s[li])
            let medioInv = esRecta ? (integralInvAcel(largo) - integralInvAcel(s[li])) / falta / acelNorm : 1
            let kObj = Math.min(1.5, Math.max(0.6, necesita * medioInv / Math.max(v[li], 1)))
            kVel += (kObj - kVel) * Math.min(1, dt * 2)
        }
        let o = orden
        let s0 = s.slice(), fva = fvAct.slice()
        moverVolcados(dt / 1.4)                 // el vuelco va un 40 % más lento (se aprecia mejor)
        for (let i = 0; i < nAutos; i++) {
            if (chocado[i]) { v[i] = 0; continue }
            // se olvida de frenar: vuelca acá
            if (vuelcoEn[i] >= 0 && s[i] >= vuelcoEn[i]) {
                let q = qs.length === nAutos ? qs[i] : posAuto(i, s[i])
                volcar(i, q, v[i] * kVel * fva[i])
                v[i] = 0; continue
            }
            let meta
            if (!llego[i]) {
                cambio[i] -= dt
                if (cambio[i] <= 0) {
                    objetivo[i] = velBase * (0.88 + 0.24 * Math.random())
                    cambio[i] = 0.5 + Math.random()
                }
                meta = objetivo[i] * (s[i] > largo * 0.85 ? remate[i] : 1)    // remate en la última vuelta y media
            } else {
                // ya cruzó: sigue andando hasta que lleguen todos (así no se le vienen encima), después frena
                meta = o.length < nAutos ? objetivo[i] : 0
            }
            v[i] += (meta - v[i]) * Math.min(1, dt * (meta === 0 ? 0.8 : 1.2))
            // en las curvas va más despacio y en las rectas más rápido (circuito.js: FV)
            // y por adentro de la curva gana terreno (factorLinea)
            // frena antes de las curvas y acelera de a poco al salir (más en marchas bajas)
            let permitido = fvPermitido(s[i])
            let sube = aAcel * (1.25 - 0.13 * marchas[i]) / (velBase * kVel)
            fva[i] = Math.min(permitido, fva[i] + Math.max(0.02, sube) * dt)
            s[i] += v[i] * kVel * fva[i] * factorLinea(s[i], desvios[i]) * factorAcel(s[i]) * rebufo(i, s0, desvios) * (llego[i] ? 1 : ventajaGrilla(i)) * dt
        }
        // nadie pisa al de adelante en su franja: del primero al último, cada uno queda detrás
        let d = desvios.slice(), c = carrilObj.slice(), lv = latVel.slice(), pc = proxCambio.slice()
        // (los volcados quedan "lejos" de todos los carriles: no estorban a nadie)
        for (let i = 0; i < nAutos; i++) if (chocado[i]) { d[i] = 100000 + i * 1000; lv[i] = 0 }
        let porS = idxs().sort((a, b) => s[b] - s[a])
        for (let a = 1; a < nAutos; a++) {
            let i = porS[a]
            for (let b = 0; b < a; b++) {
                let j = porS[b]
                // la distancia se mide sobre la línea del medio: por adentro de una curva cerrada
                // el recorrido real es más corto (1 - curvatura × desvío), así que ahí se pide más
                let k = curva(s[j] - medioAuto), dm = (d[i] + d[j]) / 2
                let segura = distSegura / Math.max(0.35, 1 - k * dm)
                if (Math.abs(d[j] - d[i]) < 48 && s[i] > s[j] - segura) {
                    s[i] = Math.max(s0[i], s[j] - segura)
                    v[i] = Math.min(v[i], v[j])
                }
            }
        }
        // cambios de carril
        for (let i = 0; i < nAutos; i++) {
            if (chocado[i]) continue
            pc[i] -= dt
            let enCambio = Math.abs(d[i] - desvioCarril(c[i])) > 2
            // curva que viene: hacia qué lado está la cuerda (+1 = carriles altos, -1 = bajos, 0 = recta)
            let kAd = curva(s[i] + 260)
            let adentro = Math.abs(kAd) > 1 / 1100 ? (kAd > 0 ? 1 : -1) : 0
            // en las rectas no cambian de carril (solo en las curvas o justo antes de una)
            let enRecta = adentro === 0 && Math.abs(curva(s[i])) <= 1 / 1300
            if (!enCambio && orden.length < nAutos && !enRecta) {
                let ad = adelante(i, s, d)
                // lo frena el de adelante (o lo alcanza): busca pasar por un costado
                let trabado = ad.k >= 0 && ad.gap < largoAuto * 3.5 && (v[i] > v[ad.k] * 0.99 || ad.gap < distSegura + 25)
                // antes de una curva quiere tomar la cuerda
                let cuerda = adentro !== 0 && c[i] + adentro >= 0 && c[i] + adentro <= nCarriles - 1 && Math.random() < dt * 1.5
                // y de vez en cuando cambia "por gusto" (6 de cada 10 veces que lo piensa)
                let quiere = trabado || cuerda || (pc[i] <= 0 && Math.random() < 0.6)
                if (quiere) {
                    // en curva prueba primero por adentro
                    let lados = adentro !== 0 ? [adentro, -adentro] : (Math.random() < 0.5 ? [-1, 1] : [1, -1])
                    if (cuerda && !trabado) lados = [adentro]
                    for (const ld of lados) {
                        let L = c[i] + ld
                        if (carrilLibre(i, L, s, d, c)) {
                            c[i] = L
                            if (trabado && relSilencio > 2.5 && orden.length === 0 && Math.random() < 0.6) {
                                relSilencio = 0
                                let n1 = nombreDe(enCarrera[i]), n2 = nombreDe(enCarrera[ad.k])
                                decir(ld === adentro ? unoDe(["¡" + n1 + " se tira por adentro!", n1 + " busca la cuerda para pasar a " + n2])
                                                     : unoDe([n1 + " busca el sobrepaso", n1 + " se abre para pasar a " + n2]), false, "relato")
                            }
                            break
                        }
                    }
                }
                if (pc[i] <= 0) pc[i] = 2.5 + 3.5 * Math.random()
            }
            // si mientras cambia aparece otro al lado (muy cerca), vuelve a su carril
            if (enCambio) {
                for (let j = 0; j < nAutos; j++) {
                    if (j === i || Math.abs(s[j] - s[i]) >= distSegura) continue
                    let haciaJ = (desvioCarril(c[i]) - d[i]) * (d[j] - d[i]) > 0
                    if (haciaJ && Math.abs(d[j] - d[i]) < 58) {
                        let u = (d[i] - centroCarriles) / anchoCarril + (nCarriles - 1) / 2
                        c[i] = Math.max(0, Math.min(nCarriles - 1, d[j] > d[i] ? Math.floor(u) : Math.ceil(u)))
                        break
                    }
                }
            }
            // se mueve de costado, suave (unos 1,2 s para cambiar de carril)
            let obj = desvioCarril(c[i])
            let lvObj = Math.max(-55, Math.min(55, (obj - d[i]) * 3))
            lv[i] += (lvObj - lv[i]) * Math.min(1, dt * 5)
            let antesD = d[i]
            d[i] += lv[i] * dt
            // sin pasarse del carril
            if ((obj - antesD) * (obj - d[i]) <= 0 || (Math.abs(obj - d[i]) < 0.5 && Math.abs(lv[i]) < 3)) { d[i] = obj; lv[i] = 0 }
        }
        desvios = d; carrilObj = c; latVel = lv; proxCambio = pc; fvAct = fva
        // humo al frenar fuerte (cuando la velocidad que permite la pista baja mucho adelante)
        // y chispas al ir por el carril de afuera o de adentro en una curva (pisa el piano)
        let fr = [], ch = []
        for (let i = 0; i < nAutos; i++) {
            // frenada: cuánto baja la velocidad que permite la pista en los próximos 260
            // (antes era con 140 y desde 0,2: casi nunca pasaba y casi no salía humo)
            let baja = factorVel(s[i]) - factorVel(s[i] + 260)
            let f = orden.length < nAutos ? Math.max(0, Math.min(1, (baja - 0.06) * 4)) * Math.min(1, v[i] / velBase) : 0
            // largada: patinan las gomas el primer segundo y medio
            if (tCarrera < tPatinar) f = Math.max(f, 1 - tCarrera / tPatinar)
            if (chocado[i]) f = chq[i] && !chq[i].quieto && chq[i].vel > 60 ? 1 : 0     // patina mientras vuelca
            fr.push(f)
            // chispas: por el carril de afuera o de adentro (pisa el piano) en cualquier curva
            ch.push(!chocado[i] && Math.abs(d[i] - centroCarriles) >= medioAncho - 30 && Math.abs(curva(s[i])) > (circ.nombre === "galvez" ? 1 / 900 : 1 / 1300) && v[i] > velBase * 0.4 ? 1 : 0)
        }
        frenadas = fr; chispas = ch
        for (let i = 0; i < nAutos; i++) {
            // las ruedas giran según lo que recorre el auto
            g[i] = chocado[i] && chq[i] ? chq[i].rueda % 360 : (g[i] + (s[i] - s0[i]) / radioRueda * 180 / Math.PI) % 360
            if (!llego[i] && s[i] >= largo) {
                llego[i] = true
                o = o.concat([i])
                if (o.length === 1) tGanador = tCarrera
                if (o.length === 1) decir("¡Ganó el número " + enCarrera[i] + ", " + nombreDe(enCarrera[i]) + "!", true)
            }
        }
        if (nChocados > 0 && o.length === nAutos - nChocados) {
            let vol = idxs().filter(i => chocado[i]).sort((a, b) => s[b] - s[a])
            o = o.concat(vol)
        }
        actualizarMotores(s, dtReal)
        ss = s; vs = v; giros = g
        calcularQs()
        if (o.length !== orden.length) orden = o

        // posiciones en vivo
        let idx = idxs()
        let llegados = orden
        idx.sort(function(a, b) {
            let la = llegados.indexOf(a), lb = llegados.indexOf(b)
            if (la >= 0 && lb >= 0) return la - lb
            if (la >= 0) return -1
            if (lb >= 0) return 1
            if (chocado[a] !== chocado[b]) return chocado[a] ? 1 : -1
            return s[b] - s[a]
        })
        let txt = []
        for (let k = 0; k < nAutos; k++) txt.push((k + 1) + "º " + enCarrera[idx[k]])
        ranking = txt.join("  ")
        let pn = idx.map(i => enCarrera[i])
        if (pn.join() !== posiciones.join()) posiciones = pn       // así la tabla no se recalcula en cada cuadro
        relatar(idx, s, 150, dt)
        let punta = Math.max.apply(null, s.filter((x, i) => !chocado[i]))
        metrosFaltan = Math.round(Math.max(0, (largo - punta) * metrosPorUnidad) / 5) * 5    // de a 5 m: el texto no cambia en cada cuadro
        let vu = Math.min(vueltas, Math.floor(punta / largoVuelta) + 1)
        if (vu !== vueltaPuntero) {
            vueltaPuntero = vu
            if (orden.length === 0 && vueltas > 1) decir(vu === vueltas ? "¡Última vuelta!" : "Vuelta " + vu)
        }

        // cámara: sigue al grupo de adelante y se aleja si se estiran. Cada auto pesa menos
        // cuanto más lejos está del puntero (de 1 a 0 entre 600 y 1600 atrás), así no hay
        // saltos cuando uno entra o sale del grupo.
        let mx = punta, suma = 0, sv = 0, pes = 0, mn = mx
        for (let i = 0; i < nAutos; i++) {
            if (chocado[i]) continue
            let w = Math.max(0, Math.min(1, (1600 - (mx - s[i])) / 1000))
            if (w <= 0) continue
            suma += s[i] * w; sv += v[i] * factorVel(s[i]) * w; pes += w
            mn = Math.min(mn, s[i] + (1 - w) * (mx - s[i]))
        }
        let centro = Math.min(largo, suma / pes - medioAuto)
        camS += (sv / pes) * kVel * dt                   // acompaña la velocidad (si no, quedaría atrás)
        camS += (centro - camS) * Math.min(1, dtReal * 1.2)
        camDist += (Math.min(1400, Math.max(camMin, (mx - mn) * 0.9 + 500)) - camDist) * Math.min(1, dtReal * 0.8)

        // último segundo (real, ya en cámara lenta): la cámara se va a la línea de llegada, horizontal
        if (!camaraMeta && orden.length === 0) {
            let li = -1
            for (let i = 0; i < nAutos; i++) if (!chocado[i] && (li < 0 || s[i] > s[li])) li = i
            if ((largo - s[li]) / Math.max(v[li] * kVel * factorVel(s[li]) * factorAcel(s[li]), 1) < segMeta * lento) camaraMeta = true
        }
        // pasa despacio (más o menos en un segundo)
        camK += ((camaraMeta ? 1 : 0) - camK) * Math.min(1, dtReal * 2.6)
        // cámara a bordo: una sola vez por carrera, más o menos al terminar la primera vuelta,
        // 5 s sobre el que va último
        bordoT += dtReal
        let puntaS = Math.max.apply(null, s), listoBordo = !bordoHecho && puntaS > (vueltas > 1 ? largoVuelta * 0.92 : largo * 0.35)
        // (solo cuando el último va más o menos para el mismo lado que mira la cámara: así no gira tanto)
        let giroBordo = 999
        let ultimoVivo = idx[nAutos - 1 - nChocados]
        if (!bordo && listoBordo) { let ys = vistaSeguir(camS, camDist).yaw; giroBordo = Math.abs(girarCerca(vistaBordo(ultimoVivo).yaw, ys) - ys) }
        // (si en 10 s no se dio que vaya para el mismo lado, entra igual)
        if (!bordo && listoBordo && (giroBordo < 75 || puntaS > (vueltas > 1 ? largoVuelta * 1.25 : largo * 0.5)) && !camaraMeta && orden.length === 0) {
            bordo = true; bordoHecho = true; bordoT = 0; bordoCarril = ultimoVivo; bordoVista = null
        } else if (bordo && (bordoT > 5 || camaraMeta || orden.length > 0)) { bordo = false; bordoT = 0 }
        camBordo += ((bordo ? 1 : 0) - camBordo) * Math.min(1, dtReal * 1.2)
        // la vista a bordo también se suaviza (si no, en las curvas cerradas gira de golpe)
        if (bordo || camBordo > 0.001) {
            let vb = vistaBordo(bordoCarril)
            // el giro se "desenrolla": al empezar, cerca del de la cámara que sigue al grupo; después,
            // siempre cerca del anterior (así nunca salta de 179° a -179°)
            vb.yaw = girarCerca(vb.yaw, bordoVista ? bordoVista.yaw : vistaSeguir(camS, camDist).yaw)
            bordoVista = bordoVista ? mezclar(bordoVista, vb, Math.min(1, dtReal * 3), true) : vb
        }
        // ventanita del accidente: 6 s, después se desvanece
        if (camChoque >= 0) {
            camChoqueT += dtReal
            if (camChoqueT > 6 || camaraMeta) { camChoqueK = Math.max(0, camChoqueK - dtReal / 0.6); if (camChoqueK <= 0) camChoque = -1 }
        }
        // vista de largada: termina el humo de las gomas y vuelve suave (en 1,6 s) a la de siempre
        if (camLargada > 0 && tCarrera > tPatinar) {
            camLargadaK = Math.max(0, camLargadaK - dtReal / 1.6)
            if (camLargadaK <= 0) camLargada = 0
        }
        aplicarCamara(dtReal)

        // fin: todos llegaron y frenaron bastante
        if (orden.length === nAutos && Math.max.apply(null, v) < velBase * 0.13) estado = "fin"
    }

    // ---------- Relato en vivo (con los nombres) ----------
    // Se fija en quién va primero y quién lo ataca. Usa la voz en fila con la clave "relato":
    // si hay un comentario pendiente sin leer, lo reemplaza el nuevo (así no se atrasa).
    property int relLider: -1          // carril del que va primero (confirmado)
    property int relCand: -1           // carril que pasó adelante, esperando confirmarse
    property real relCandT: 0
    property int relAsomo: -1          // carril del segundo que ya se anunció que ataca
    property real relSilencio: 0       // segundos sin comentar
    property int relN: 0
    function relatoReiniciar() { relLider = -1; relCand = -1; relCandT = 0; relAsomo = -1; relSilencio = 0; relN = 0 }
    function unoDe(l) { return l[Math.floor(Math.random() * l.length)] }
    function relatar(idx, pos, cerca, dt) {
        if (orden.length > 0 || tCarrera < 1.5) return
        relSilencio += dt
        let p = idx[0], seg = idx[1]
        let np = nombreDe(enCarrera[p]), ns = nombreDe(enCarrera[seg])
        if (relLider < 0) {
            relLider = p; relSilencio = 0
            decir(unoDe([np + " toma la punta", "Sale mejor " + np + ", va primero", np + " arranca adelante"]), false, "relato")
            return
        }
        // cambio de puntero: tiene que sostenerse medio segundo
        if (p !== relLider) {
            if (relCand !== p) { relCand = p; relCandT = 0 }
            relCandT += dt
            if (relCandT >= 0.5) {
                let viejo = nombreDe(enCarrera[relLider])
                relLider = p; relCand = -1; relSilencio = 0
                relAsomo = seg          // el que perdió la punta queda segundo: no anunciar que "se asoma" enseguida
                decir(unoDe(["¡" + np + " gana el primer puesto!", "¡" + np + " pasa al frente!",
                             "¡" + np + " supera a " + viejo + "!", "¡Ahora manda " + np + "!"]), false, "relato")
            }
            return
        }
        relCand = -1
        let dif = pos[p] - pos[seg]
        // el segundo se acerca
        if (dif < cerca && relAsomo !== seg && relSilencio > 2.5 && tCarrera > 4) {
            relAsomo = seg; relSilencio = 0
            decir(unoDe(["Se asoma " + ns, ns + " viene atacando", ns + " se acerca a " + np, "¡Atención con " + ns + "!"]), false, "relato")
            return
        }
        if (dif > cerca * 2.5 && relAsomo === seg) relAsomo = -1
        // si hace rato que no se dice nada, cómo vienen
        if (relSilencio > 7) {
            relSilencio = 0; relN++
            let n3 = nombreDe(enCarrera[idx[2]])
            let frases = [np + " va primero, " + ns + " segundo", np + " sigue adelante",
                          np + " lidera, lo sigue " + ns + " y tercero " + n3]
            if (dif > cerca * 4) frases.push(np + " se escapa", np + " saca ventaja")
            decir(unoDe(frases), false, "relato")
        }
    }

    FrameAnimation {
        running: r.estado === "carrera"
        onTriggered: r.paso(Math.min(frameTime, 0.05))
    }
    // al terminar: la cámara va (en 1 segundo, suave) a enfocar al auto ganador
    FrameAnimation {
        running: r.estado === "fin" && r.camFoco < 0.999
        onTriggered: { r.camFoco += (1 - r.camFoco) * Math.min(1, Math.min(frameTime, 0.05) * 3); r.aplicarCamara(Math.min(frameTime, 0.05)) }
    }

    // ---------- Escena 3D ----------
    // ---------- Ventanita del accidente (20 % de la pantalla, abajo a la derecha) ----------
    // Otra vista de la misma escena con su propia cámara, que mira el vuelco desde afuera de la
    // pista; la vista principal sigue con la carrera.
    readonly property var vistaPip: {
        if (camChoque < 0 || !chq[camChoque] || !choqueVista) return null
        let c = chq[camChoque]
        return vistaHacia(choqueVista.x, 150, choqueVista.z, c.x, 10, c.z)
    }
    Rectangle {
        id: pip
        visible: r.estado === "carrera" && r.camChoque >= 0 && r.vistaPip !== null
        opacity: r.camChoqueK
        // 20 % del área de la pantalla, con su misma forma
        width: r.width * 0.447; height: r.height * 0.447
        anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.rightMargin: r.fs * 0.5
        anchors.bottomMargin: (panelAbajo.visible ? panelAbajo.height : r.SafeArea.margins.bottom) + r.fs * 0.5
        z: 40
        color: "black"; border.color: "white"; border.width: 3; radius: r.fs * 0.3
        View3D {
            anchors.fill: parent; anchors.margins: 3
            importScene: vista3d.scene
            camera: camPip
            environment: vista3d.environment
            // (a la mitad de resolución que la principal: es chica y así pesa poco)
            explicitTextureWidth: Math.max(1, Math.round(width * vista3d.densidad * vista3d.escalaRes * 0.6))
            explicitTextureHeight: Math.max(1, Math.round(height * vista3d.densidad * vista3d.escalaRes * 0.6))
            renderMode: View3D.Offscreen
            PerspectiveCamera {
                id: camPip
                position: r.vistaPip ? Qt.vector3d(r.vistaPip.x, r.vistaPip.y, r.vistaPip.z) : Qt.vector3d(0, 100, 0)
                eulerRotation.y: r.vistaPip ? r.vistaPip.yaw : 0
                eulerRotation.x: r.vistaPip ? r.vistaPip.pitch : 0
                fieldOfView: 45
                clipNear: 5
                clipFar: 9000
            }
        }
        Text {
            anchors.left: parent.left; anchors.top: parent.top; anchors.margins: r.fs * 0.4
            text: "⚠ ¡VOLCÓ " + (r.camChoque >= 0 ? r.nombreDe(r.enCarrera[r.camChoque]).toUpperCase() : "") + "!"
            color: "white"; font.bold: true; font.pixelSize: r.fs * 1.0
            style: Text.Outline; styleColor: "black"
        }
    }
    // a cuánto dibuja la escena 3D (se ve junto a los FPS)
    Binding { target: r.ajustes; property: "resDibujo"; when: r.ajustes !== null; value: vista3d.explicitTextureWidth + "x" + vista3d.explicitTextureHeight }
    View3D {
        id: vista3d
        anchors.fill: parent
        camera: camara
        // se dibuja a una parte de los píxeles reales de la pantalla (Ajustes › Resolución, aparte
        // de la calidad) y se agranda; los textos de encima siguen nítidos. Se multiplica por la
        // densidad de la pantalla: width y height son unidades lógicas, no píxeles.
        readonly property real escalaRes: r.ajustes ? r.ajustes.escalasRes[r.ajustes.resolucion] : 0.5
        readonly property real densidad: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1
        explicitTextureWidth: Math.max(1, Math.round(width * densidad * escalaRes))
        explicitTextureHeight: Math.max(1, Math.round(height * densidad * escalaRes))

        environment: SceneEnvironment {
            clearColor: "#0a1020"
            backgroundMode: SceneEnvironment.Color
            // calidad baja: sin suavizado de bordes; media: MSAA medio (2x); alta: MSAA alto (4x)
            antialiasingMode: r.calidad === 0 ? SceneEnvironment.NoAA : SceneEnvironment.MSAA
            antialiasingQuality: r.calidad === 2 ? SceneEnvironment.High : SceneEnvironment.Medium
        }

        // Cámara única en perspectiva: alta, del lado sur, sigue al grupo (como un helicóptero).
        // En el último segundo pasa (despacio) a una toma horizontal sobre la
        // línea de llegada, y al terminar enfoca al ganador (ver aplicarCamara()).
        PerspectiveCamera {
            id: camara
            position: Qt.vector3d(r.camX, r.camY, r.camZ)
            eulerRotation.y: r.camYaw
            eulerRotation.x: r.camPitch
            fieldOfViewOrientation: r.width < r.height ? PerspectiveCamera.Horizontal : PerspectiveCamera.Vertical
            fieldOfView: r.width < r.height ? 66 : 45
            clipNear: 5
            clipFar: 9000
        }

        // cielo al azar en cada carrera, centrado en la cámara; las luces cambian con él
        Cielo { id: cieloEsc; tipo: r.cielo; radio: 8400; position: camara.position }
        // sol (o luna) con sombras
        DirectionalLight {
            eulerRotation.x: cieloEsc.solAltura; eulerRotation.y: cieloEsc.solGiro
            color: cieloEsc.solColor; brightness: cieloEsc.solBrillo
            castsShadow: r.ajustes ? r.ajustes.sombras : true
            shadowFactor: cieloEsc.sombra
            shadowMapQuality: r.calidad === 0 ? Light.ShadowMapQualityLow : (r.calidad === 2 ? Light.ShadowMapQualityHigh : Light.ShadowMapQualityMedium)
            // la sombra cubre solo hasta un poco más allá del grupo (más nítida y más liviana)
            shadowMapFar: Math.min(3600, r.camDist + 1200)
            csmNumSplits: 1
        }
        // relleno (y la luz suave de arriba que había antes, ahora como luz ambiente: una luz menos por píxel)
        DirectionalLight { eulerRotation.x: -25; eulerRotation.y: 120; color: cieloEsc.rellenoColor; brightness: cieloEsc.rellenoBrillo
                           ambientColor: Qt.rgba(0.11, 0.11, 0.11, 1) }

        // pasto (textura repetida en espejo, así no se notan las uniones; una baldosa = 80 unidades)
        Model {
            source: "#Rectangle"; eulerRotation.x: -90; y: -0.5
            scale: Qt.vector3d(r.circ.suelo / 100, r.circ.suelo / 100, 1)
            materials: PrincipledMaterial {
                baseColor: "#d8d8d8"
                baseColorMap: Texture {
                    source: Qt.resolvedUrl("suelo/pasto.jpg")
                    tilingModeHorizontal: Texture.MirroredRepeat
                    tilingModeVertical: Texture.MirroredRepeat
                    scaleU: r.circ.suelo / 80
                    scaleV: r.circ.suelo / 80
                    generateMipmaps: true
                    mipFilter: Texture.Linear
                }
                roughness: 1
            }
        }
        // asfalto del circuito (ver herramientas/circuito.py)
        Model {
            source: Qt.resolvedUrl("pista/" + r.circ.nombre + (r.circ.abierta ? "/c" + r.nCarriles : "") + "/asfalto.mesh")
            materials: PrincipledMaterial {
                baseColorMap: Texture {
                    source: Qt.resolvedUrl("pista/asfalto.jpg")
                    tilingModeHorizontal: Texture.Repeat
                    tilingModeVertical: Texture.Repeat
                    generateMipmaps: true
                    mipFilter: Texture.Linear
                }
                roughness: 0.95
                cullMode: Material.NoCulling
            }
        }
        // líneas de los carriles
        Model {
            source: Qt.resolvedUrl("pista/" + r.circ.nombre + (r.circ.abierta ? "/c" + r.nCarriles : "") + "/lineas.mesh")
            materials: PrincipledMaterial { baseColor: "#f0f0e8"; roughness: 1; cullMode: Material.NoCulling }
        }
        // pianos rojos y blancos a los dos costados
        Model {
            source: Qt.resolvedUrl("pista/" + r.circ.nombre + (r.circ.abierta ? "/c" + r.nCarriles : "") + "/pianos.mesh")
            materials: PrincipledMaterial {
                baseColorMap: Texture {
                    source: Qt.resolvedUrl("pista/piano.png")
                    tilingModeHorizontal: Texture.Repeat
                    tilingModeVertical: Texture.Repeat
                    magFilter: Texture.Nearest
                }
                roughness: 0.8
                cullMode: Material.NoCulling
            }
        }
        // línea de largada y llegada a cuadros
        Model {
            source: Qt.resolvedUrl("pista/" + r.circ.nombre + (r.circ.abierta ? "/c" + r.nCarriles : "") + "/llegada.mesh")
            materials: PrincipledMaterial {
                baseColorMap: Texture {
                    source: Qt.resolvedUrl("pista/cuadros.png")
                    tilingModeHorizontal: Texture.Repeat
                    tilingModeVertical: Texture.Repeat
                    magFilter: Texture.Nearest
                }
                roughness: 1
                cullMode: Material.NoCulling
            }
        }
        // grilla de largada: un recuadro blanco detrás de cada auto (con más de 5: en filas)
        Repeater3D {
            model: r.nAutos
            delegate: Node {
                required property int index
                readonly property var p: r.punto(-60 + r.sInicial(index))
                readonly property real o: r.desvioCarril(r.carrilInicial(index))
                x: p.x + p.tz * o; z: p.z - p.tx * o; y: 0.4
                eulerRotation.y: Math.atan2(p.tx, p.tz) * 180 / Math.PI
                Model { source: "#Rectangle"; eulerRotation.x: -90; z: -62; scale: Qt.vector3d(0.56, 0.03, 1)
                        materials: PrincipledMaterial { baseColor: "white"; roughness: 1 } }
                Model { source: "#Rectangle"; eulerRotation.x: -90; x: -27; z: -46; scale: Qt.vector3d(0.025, 0.34, 1)
                        materials: PrincipledMaterial { baseColor: "white"; roughness: 1 } }
                Model { source: "#Rectangle"; eulerRotation.x: -90; x: 27; z: -46; scale: Qt.vector3d(0.025, 0.34, 1)
                        materials: PrincipledMaterial { baseColor: "white"; roughness: 1 } }
            }
        }
        // arco de llegada (x = hacia la izquierda de la pista)
        Node {
            readonly property var p: r.punto(r.circ.meta)
            x: p.x; z: p.z
            eulerRotation.y: Math.atan2(p.tx, p.tz) * 180 / Math.PI
            Model { source: "#Cube"; x: r.centroCarriles - r.medioAncho - 26; y: 70; scale: Qt.vector3d(0.06, 1.4, 0.06); materials: PrincipledMaterial { baseColor: "white" } }
            Model { source: "#Cube"; x: r.centroCarriles + r.medioAncho + 26; y: 70; scale: Qt.vector3d(0.06, 1.4, 0.06); materials: PrincipledMaterial { baseColor: "white" } }
            Model { source: "#Cube"; x: r.centroCarriles; y: 140; scale: Qt.vector3d((2 * r.medioAncho + 58) / 100, 0.18, 0.06); materials: PrincipledMaterial { baseColor: "#d03030" } }
        }
        // torres de luz alrededor
        Repeater3D {
            model: circ.torres.length
            delegate: Node {
                required property int index
                x: circ.torres[index][0]; z: circ.torres[index][1]
                Model { source: "#Cube"; y: 120; scale: Qt.vector3d(0.08, 2.4, 0.08); materials: PrincipledMaterial { baseColor: "#9098a0"; roughness: 0.6 } }
                Model { source: "#Cube"; y: 245; scale: Qt.vector3d(0.4, 0.18, 0.4)
                        materials: PrincipledMaterial { baseColor: "#fffbe0"; emissiveFactor: Qt.vector3d(0.9, 0.9, 0.8) } }
            }
        }

        // ---------- Gradas con público (a la izquierda de la recta principal) ----------
        Model {
            source: Qt.resolvedUrl("pista/" + r.circ.nombre + "/gradas.mesh")
            castsShadows: false
            materials: PrincipledMaterial { baseColor: "#848992"; roughness: 0.9; cullMode: Material.NoCulling }
        }
        Model {
            source: Qt.resolvedUrl("pista/" + r.circ.nombre + "/techo.mesh")
            castsShadows: false
            materials: PrincipledMaterial { baseColor: "#b03030"; roughness: 0.7; cullMode: Material.NoCulling }
        }
        // columnas del techo
        Repeater3D {
            model: 9
            delegate: Model {
                required property int index
                readonly property var p: r.punto(r.circ.meta - 700 + 200 * index)
                source: "#Cube"; x: p.x + p.tz * (r.bordeIzq + 45); y: 80; z: p.z - p.tx * (r.bordeIzq + 45)
                scale: Qt.vector3d(0.04, 1.6, 0.04)
                materials: PrincipledMaterial { baseColor: "white"; roughness: 0.6 }
            }
        }
        // público: personas sentadas mirando la carrera (cuerpo, cabeza y pelo de cada una, con
        // colores distintos), generadas con herramientas/personas.py. FileInstancing dibuja todas de una vez.
        Node {
            Model { castsShadows: false; source: Qt.resolvedUrl("gente/cuerpo_abajo.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/autos_" + r.circ.nombre + "_cuerpos_abajo.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.85; cullMode: Material.NoCulling } }
            Model { castsShadows: false; source: Qt.resolvedUrl("gente/cuerpo_arriba.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/autos_" + r.circ.nombre + "_cuerpos_arriba.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.85; cullMode: Material.NoCulling } }
            Model { castsShadows: false; source: Qt.resolvedUrl("gente/cabeza.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/autos_" + r.circ.nombre + "_cabezas.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.6; cullMode: Material.NoCulling } }
            Model { castsShadows: false; source: Qt.resolvedUrl("gente/pelo.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("gradas/autos_" + r.circ.nombre + "_pelos.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.9; cullMode: Material.NoCulling } }
        }
        // árboles del fondo (tronco y copa redonda o de pino); en calidad baja no se dibujan
        Node {
            visible: r.calidad > 0
            Model { castsShadows: false; source: Qt.resolvedUrl("fondo/tronco.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/autos_" + r.circ.nombre + "_troncos.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.95 } }
            Model { castsShadows: false; source: Qt.resolvedUrl("fondo/copa.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/autos_" + r.circ.nombre + "_copas.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.9; cullMode: Material.NoCulling } }
            Model { castsShadows: false; source: Qt.resolvedUrl("fondo/pino.mesh"); instancing: FileInstancing { source: Qt.resolvedUrl("fondo/autos_" + r.circ.nombre + "_pinos.xml") }
                    materials: PrincipledMaterial { baseColor: "white"; roughness: 0.9; cullMode: Material.NoCulling } }
        }

        // humo de las gomas y chispas (si el módulo de partículas no está, no se carga y no pasa nada)
        Loader3D {
            active: r.ajustes ? r.ajustes.particulas : true
            source: Qt.resolvedUrl("HumoAutos.qml")
            onLoaded: item.carrera = r
            onStatusChanged: if (status === Loader3D.Error) console.warn("[turf] no se pudieron cargar las partículas (HumoAutos.qml): ¿Runik sin QtQuick3D.Particles3D?")
        }
        // fuego y humo negro de los volcados
        Loader3D {
            active: r.ajustes ? r.ajustes.particulas : true
            source: Qt.resolvedUrl("FuegoAutos.qml")
            onLoaded: item.carrera = r
            onStatusChanged: if (status === Loader3D.Error) console.warn("[turf] no se pudo cargar FuegoAutos.qml")
        }
        // los 5 autos de esta carrera
        Repeater3D {
            model: r.nAutos
            delegate: Node {
                id: lugar
                required property int index
                readonly property var q: r.qs.length === nAutos ? r.qs[index] : r.posAuto(index, r.ss[index])
                readonly property var c: r.chocado[index] ? r.chq[index] : null
                x: q.x
                z: q.z
                eulerRotation.y: q.yaw
                Auto {
                    // vuelco: gira sobre su largo (alrededor del medio de su altura) y rebota;
                    // panza arriba queda apoyado en el techo
                    pivot: Qt.vector3d(0, 17, 0)
                    eulerRotation.z: lugar.c ? lugar.c.roll * lugar.c.lado : 0
                    eulerRotation.x: lugar.c ? lugar.c.pitch : 0
                    // (Qt corre el modelo hacia abajo lo que mide el pivote: se compensa con los 17)
                    y: 17 + (lugar.c ? lugar.c.y + Math.max(0, m.techo - 34) * (1 - Math.cos((lugar.c.roll + lugar.c.pitch) * Math.PI / 180)) / 2 : 0)
                    // faros: fuertes de noche, medianos al atardecer, suaves de día (apagados si volcó)
                    faros: lugar.c ? 0 : [0.25, 0.6, 1, 0.35][r.cielo]
                    luzReal: r.calidad === 2          // alta: SpotLight (luz baja); media y baja: haces en el piso
                    numero: r.enCarrera[lugar.index]
                    color: r.colores[r.enCarrera[lugar.index] - 1]
                    giro: r.giros[lugar.index]
                    direccion: lugar.c ? 0 : r.direccionDe(lugar.index)
                    llamaradas: r.llamaradas[lugar.index]
                    conLlamas: r.ajustes ? r.ajustes.particulas : true
                }
            }
        }
    }

    // gestos de la vista libre (abajo de los textos y botones, que se declaran después)
    Item {
        anchors.fill: parent
        enabled: r.vistaLibre
        // 1 dedo: rotar (a los costados gira alrededor del punto, arriba/abajo inclina)
        DragHandler {
            id: arrastre
            target: null
            maximumPointCount: 1
            property point ant: Qt.point(0, 0)
            onActiveChanged: ant = Qt.point(0, 0)
            onTranslationChanged: {
                if (!active) return
                let dx = translation.x - ant.x, dy = translation.y - ant.y
                ant = translation
                r.libreAz -= dx * 0.3
                r.libreElev = Math.max(8, Math.min(89, r.libreElev + dy * 0.2))
                r.aplicarCamara()
            }
        }
        // 2 dedos: mover el circuito (arrastrando) y zoom (pellizcando)
        PinchHandler {
            id: pellizco
            target: null
            minimumPointCount: 2
            maximumPointCount: 2
            property real dist0: 0
            property point ant: Qt.point(0, 0)
            onActiveChanged: if (active) { dist0 = r.libreDist; ant = Qt.point(0, 0) }
            onActiveScaleChanged: {
                if (!active) return
                r.libreDist = Math.max(120, Math.min(4500, dist0 / Math.max(0.05, activeScale)))
                r.aplicarCamara()
            }
            onActiveTranslationChanged: {
                if (!active) return
                r.libreMover(activeTranslation.x - ant.x, activeTranslation.y - ant.y)
                ant = activeTranslation
            }
        }
        // rueda del mouse (en la PC): zoom
        WheelHandler {
            target: null
            onWheel: (ev) => {
                r.libreDist = Math.max(120, Math.min(4500, r.libreDist * (ev.angleDelta.y > 0 ? 0.88 : 1.14)))
                r.aplicarCamara()
            }
        }
    }

    // ---------- Texto de arriba ----------
    Rectangle {
        id: panelArriba
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: arriba.height + r.SafeArea.margins.top + r.fs
        color: "#c0000000"
        Column {
            id: arriba
            y: r.SafeArea.margins.top + r.fs * 0.5
            width: parent.width
            spacing: r.fs * 0.3
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: "white"; font.bold: true
                font.pixelSize: r.estado === "cuenta" ? r.fs * 2.2 : r.fs * 1.2
                text: {
                    if (r.estado === "eligiendo" && !r.partidaIniciada)
                        return "Esperando participantes: escriban yo en el grupo\n" + (r.enLinea.length ? r.enLinea.length + " anotados · tocá Comenzar partida" : "Todavía no se anotó nadie · se puede comenzar igual, de prueba")
                    if (r.estado === "eligiendo") return r.listosTodos ? (r.segLargada > 0 ? "¡Apostaron todos! Largan en " + r.segLargada + "…\nSe puede cambiar la apuesta" : "¡Apostaron todos! Ya largan…") : "Apuestas abiertas" + (r.historial.length ? "\nÚltimos: " + r.historial.slice(0, 5).map(h => h.numero).join(" · ") : "")
                    if (r.estado === "cuenta") return String(r.cuenta)
                    if (r.orden.length > 0) return "¡Ganó el " + r.ganadorNum + "!"
                    if (r.vueltas === 1) return "¡Largaron!  Faltan " + Math.round(r.metrosFaltan) + " m"
                    return r.vueltaPuntero === r.vueltas ? "¡Última vuelta!" : "Vuelta " + r.vueltaPuntero + " de " + r.vueltas
                }
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Text {
                visible: r.estado === "eligiendo" && r.aviso !== ""
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: "#ffb080"
                font.bold: true; font.pixelSize: r.fs
                text: r.aviso
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Text {
                visible: r.estado === "eligiendo" && r.faltanApostar.length > 0
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: "#ffb080"; font.bold: true; font.pixelSize: r.fs
                text: "Falta que apueste: " + r.faltanApostar.join(", ")
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }
    }

    // ---------- Semáforo: del ancho del minimapa, abajo a la izquierda (al lado del mapa) ----------
    Rectangle {
        id: semaforo
        visible: r.luces > 0
        width: mapa.width
        height: width / 3
        anchors.left: mapa.right
        anchors.leftMargin: r.fs * 0.4
        anchors.bottom: mapa.bottom
        z: 50
        radius: height * 0.18
        color: "#ee0c0c0c"
        border.color: "white"; border.width: 4
        Accessible.role: Accessible.StaticText
        Accessible.name: r.luces === 4 ? "Semáforo en verde. ¡Largaron!" : "Semáforo: " + r.luces + " luces encendidas"
        Row {
            anchors.centerIn: parent
            spacing: semaforo.height * 0.2
            Repeater {
                model: 4
                delegate: Rectangle {
                    required property int index
                    readonly property bool roja: r.luces < 4 && index < r.luces
                    readonly property bool verde: r.luces === 4
                    // la 1ª roja, la 2ª y la 3ª amarillas; al largar, todas verdes
                    readonly property bool amarilla: index === 1 || index === 2
                    width: semaforo.height * 0.5; height: width; radius: width / 2
                    color: verde ? "#20e040" : (roja ? (amarilla ? "#ffd000" : "#ff2020") : (amarilla ? "#3a3210" : "#3a1a1a"))
                    border.color: verde ? "#b0ffb0" : (roja ? (amarilla ? "#fff0a0" : "#ffb0b0") : "#555555")
                    border.width: 3
                    // brillo alrededor de la luz encendida
                    Rectangle {
                        visible: parent.roja || parent.verde
                        anchors.centerIn: parent
                        width: parent.width * 1.25; height: width; radius: width / 2
                        color: "transparent"
                        border.color: parent.verde ? "#6020e040" : (parent.amarilla ? "#60ffd000" : "#60ff2020")
                        border.width: parent.width * 0.1
                    }
                }
            }
        }
    }

    // ---------- Minimapa del circuito con los 5 autos ----------
    Rectangle {
        id: mapa
        visible: r.estado !== "fin"
        readonly property real lado: Math.min(r.width, r.height) * 0.36
        readonly property real m: r.fs * 0.5
        width: lado * circ.ancho + m * 2
        height: lado * circ.alto + m * 2
        // abajo a la izquierda (arriba del panel de abajo cuando se ve)
        anchors.left: parent.left
        anchors.leftMargin: r.fs * 0.5
        anchors.bottom: parent.bottom
        anchors.bottomMargin: (panelAbajo.visible ? panelAbajo.height : r.SafeArea.margins.bottom) + r.fs * 0.5
        radius: r.fs * 0.4
        color: "#b0000000"
        border.color: "white"; border.width: 2
        Accessible.role: Accessible.StaticText
        Accessible.name: "Mapa del circuito. " + r.ranking
        Canvas {
            id: lienzo
            anchors.fill: parent
            onWidthChanged: requestPaint()
            Connections { target: r; function onCircChanged() { lienzo.requestPaint() } }
            onHeightChanged: requestPaint()
            onPaint: {
                let c = getContext("2d"); c.reset()
                c.lineJoin = "round"; c.lineCap = "round"
                c.strokeStyle = "white"; c.lineWidth = Math.max(4, r.fs * 0.35)
                c.beginPath()
                for (let i = 0; i <= circ.MX.length - (circ.abierta ? 1 : 0); i++) {
                    let k = i % circ.MX.length, px = mapa.m + circ.MX[k] * mapa.lado, py = mapa.m + circ.MY[k] * mapa.lado
                    if (i === 0) c.moveTo(px, py); else c.lineTo(px, py)
                }
                c.stroke()
                // largada: raya roja
                let p = r.punto(r.circ.meta), lx = mapa.m + (p.x - circ.mx0) / circ.lado * mapa.lado, ly = mapa.m + (p.z - circ.mz0) / circ.lado * mapa.lado
                let n = r.fs * 0.6
                c.strokeStyle = "#ff3030"; c.lineWidth = Math.max(3, r.fs * 0.2)
                c.beginPath(); c.moveTo(lx + p.tz * n, ly - p.tx * n); c.lineTo(lx - p.tz * n, ly + p.tx * n); c.stroke()
            }
        }
        Repeater {
            model: r.nAutos
            delegate: Rectangle {
                required property int index
                readonly property var q: r.punto(r.ss[index])
                readonly property bool punta: r.posiciones[0] === r.enCarrera[index]
                width: r.fs * (punta ? 1.0 : 0.75); height: width; radius: width / 2
                x: mapa.m + (q.x - circ.mx0) / circ.lado * mapa.lado - width / 2
                y: mapa.m + (q.z - circ.mz0) / circ.lado * mapa.lado - height / 2
                z: punta ? 2 : 1
                color: r.colores[r.enCarrera[index] - 1]
                border.color: punta ? "#ffd040" : "white"; border.width: punta ? 3 : 2
            }
        }
    }

    // ---------- Panel de abajo: largar, música y la dirección para apostar ----------
    Rectangle {
        id: panelAbajo
        visible: r.estado === "eligiendo"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: abajo.height + r.fs * 0.5 + r.SafeArea.margins.bottom
        color: "#d0000000"
        Column {
            id: abajo
            x: r.fs * 0.25; y: r.fs * 0.25
            width: parent.width - r.fs * 3.2
            spacing: r.fs * 0.25
            Flow {
                width: parent.width
                spacing: r.fs * 0.25
                BotonG {
                    tam: r.fs * 0.5
                    visible: !r.partidaIniciada
                    // se puede comenzar aunque no haya nadie anotado (para probar sin escribir yo en WhatsApp)
                    texto: "🏁 Comenzar partida"
                    nombre: r.enLinea.length > 0 ? "Comenzar la partida con " + r.enLinea.length + " anotados"
                                                 : "Comenzar la partida sin jugadores, de prueba"
                    onClick: r.comenzarPartida()
                }
                BotonG {
                    tam: r.fs * 0.5
                    visible: r.partidaIniciada
                    texto: "▶ Largar"
                    nombre: r.puedeLargar ? "Largar la carrera" : "Largar, no disponible: falta que apueste " + r.faltanApostar.join(", ")
                    onClick: r.largar(true)
                }
                BotonG {
                    tam: r.fs * 0.5
                    texto: "☰ Menú"
                    nombre: "Volver al menú para elegir carrera de caballos o de autos"
                    onClick: r.volverMenu()
                }
                BotonG { tam: r.fs * 0.5; texto: "Salir"; onClick: Qt.quit() }
            }
            Text {
                visible: r.wa !== null
                width: parent.width
                wrapMode: Text.WrapAnywhere
                color: "#ffd040"; font.bold: true; font.pixelSize: r.fs * 0.7
                // la IP (con el puerto, que el navegador necesita)
                text: r.wa ? r.wa.texto() : ""
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }
    }

    // ---------- Tabla fija: jugadores de esta carrera (filas y columnas, tipo planilla) ----------
    // Jugador | Fichas (las que le quedan) | Auto (votado en esta carrera) | Monto (apostado) | Puesto (en la carrera en curso)
    Rectangle {
        id: tablaJugadores
        z: 20
        anchors.left: parent.left
        anchors.top: panelArriba.bottom
        anchors.leftMargin: r.fs * 0.4 + r.SafeArea.margins.left
        anchors.topMargin: r.fs * 0.4
        // anchos de las columnas
        readonly property real pad: r.fs * 0.4
        // ancho variable: el del nombre más largo (medido con textos ocultos iguales a los de la tabla)
        readonly property real c0: Math.ceil(medidaNombres.width) + pad * 2 + 2
        readonly property real c1: Math.ceil(Math.max(mFichas.implicitWidth, r.fs * 2.4)) + pad * 2 + 2
        readonly property real c2: Math.ceil(Math.max(mNumero.implicitWidth, r.fs * 2.6)) + pad * 2 + 2
        readonly property real c3: Math.ceil(Math.max(mMonto.implicitWidth, r.fs * 2.4)) + pad * 2 + 2
        readonly property real c4: Math.ceil(Math.max(mPuesto.implicitWidth, r.fs * 2.4)) + pad * 2 + 2
        readonly property real c5: r.fs * 2.2
        readonly property real alto: r.fs * 1.7
        width: colJug.width + 4
        height: colJug.height + 4
        color: "#e8000000"
        border.color: "white"; border.width: 2
        Column {
            id: medidaNombres
            visible: false
            Text { id: mFichas; visible: false; text: "Fichas"; font.bold: true; font.pixelSize: r.fs }
            Text { id: mNumero; visible: false; text: "Auto"; font.bold: true; font.pixelSize: r.fs }
            Text { id: mMonto; visible: false; text: "Monto"; font.bold: true; font.pixelSize: r.fs }
            Text { id: mPuesto; visible: false; text: "Puesto"; font.bold: true; font.pixelSize: r.fs }
            Text { text: "Jugador"; font.bold: true; font.pixelSize: r.fs }
            Repeater {
                model: r.enLinea
                delegate: Text { required property string modelData; text: modelData; font.bold: true; font.pixelSize: r.fs }
            }
        }
        Column {
            id: colJug
            x: 2; y: 2
            // encabezado
            Row {
                Celda { ancho: tablaJugadores.c0; texto: "Jugador"; titulo: true; izquierda: true }
                Celda { ancho: tablaJugadores.c1; texto: "Fichas"; titulo: true }
                Celda { ancho: tablaJugadores.c2; texto: "Auto"; titulo: true }
                Celda { ancho: tablaJugadores.c3; texto: "Monto"; titulo: true }
                Celda { ancho: tablaJugadores.c4; texto: "Puesto"; titulo: true }
                Celda { ancho: tablaJugadores.c5; texto: ""; titulo: true }
            }
            Repeater {
                // de mayor a menor por las fichas que le quedan
                model: r.enLinea.slice().sort((a, b) => r.fichasDe(b) - r.fichasDe(a) || a.localeCompare(b))
                delegate: Row {
                    required property string modelData
                    readonly property var ap: r.apuestas.find(a => a.nombre === modelData)
                    readonly property int fichas: r.fichasDe(modelData)
                    readonly property var votado: r.votoNumero[modelData]
                    readonly property var montoVotado: r.votoMonto[modelData]
                    Celda {
                        ancho: tablaJugadores.c0; texto: modelData; izquierda: true
                        color2: fichas <= 0 ? "#ff6060" : "white"
                    }
                    Celda {
                        ancho: tablaJugadores.c1; texto: String(fichas)
                        color2: fichas <= 0 ? "#ff6060" : "white"
                    }
                    Celda {
                        ancho: tablaJugadores.c2; texto: votado !== undefined ? String(votado) : "—"
                        punto: votado !== undefined ? r.colores[votado - 1] : ""
                    }
                    Celda {
                        ancho: tablaJugadores.c3
                        texto: ap ? String(ap.monto) : (montoVotado !== undefined ? (montoVotado === "todo" ? "Todo" : montoVotado) : "—")
                        color2: ap ? "white" : "#909090"        // gris: votado pero sin apuesta válida
                    }
                    Celda {
                        // puesto actual del votado en la carrera en curso (y el final, al terminar)
                        readonly property int puesto: votado !== undefined && (r.estado === "carrera" || r.estado === "fin")
                                                      ? r.posiciones.indexOf(votado) + 1 : 0
                        ancho: tablaJugadores.c4; texto: puesto > 0 ? puesto + "º" : "—"
                        color2: puesto === 1 ? "#80ff80" : "white"
                    }
                    Celda {
                        // ✕: sacar al jugador (por ejemplo, si se desconectó)
                        ancho: tablaJugadores.c5; texto: "✕"; color2: "#ff6060"
                        MouseArea { anchors.fill: parent; onClicked: r.sacarJugador(modelData) }
                        Accessible.role: Accessible.Button
                        Accessible.name: "Sacar a " + modelData
                        Accessible.onPressAction: r.sacarJugador(modelData)
                    }
                }
            }
            Rectangle {
                visible: r.enLinea.length === 0
                width: tablaJugadores.c0 + tablaJugadores.c1 + tablaJugadores.c2 + tablaJugadores.c3 + tablaJugadores.c4 + tablaJugadores.c5
                height: tablaJugadores.alto
                color: "transparent"; border.color: "#808080"; border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: r.partidaIniciada ? "Voten en las encuestas del grupo" : "Escriban yo en el grupo para anotarse"
                    color: "white"; font.bold: true; font.pixelSize: r.fs * 0.8
                    Accessible.role: Accessible.StaticText; Accessible.name: text
                }
            }
        }
    }
    // una celda de la tabla: borde gris, texto blanco en negrita (y un círculo de color opcional)
    component Celda: Rectangle {
        id: ce
        property real ancho: 50
        property string texto: ""
        property bool titulo: false
        property bool izquierda: false
        property color color2: "white"
        property string punto: ""
        width: ancho; height: tablaJugadores.alto
        color: titulo ? "#303030" : "transparent"
        border.color: "#808080"; border.width: 1
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: ce.izquierda ? tablaJugadores.pad : (parent.width - width) / 2
            spacing: r.fs * 0.25
            Rectangle {
                visible: ce.punto !== ""
                width: r.fs * 0.7; height: width; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: ce.punto !== "" ? ce.punto : "transparent"
                border.color: "white"; border.width: 2
            }
            Text {
                text: ce.texto
                color: ce.titulo ? "#ffd040" : ce.color2
                font.bold: true; font.pixelSize: r.fs
                Accessible.ignored: true
            }
        }
        Accessible.role: Accessible.Cell
        Accessible.name: texto
    }

    // (el cuadro de apuestas de la carrera quedó reemplazado por la tabla de jugadores)
    Rectangle {
        visible: false
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: r.fs * 0.5
        anchors.bottomMargin: r.SafeArea.margins.bottom + r.fs * 0.5
        width: Math.min(parent.width - r.fs * 4, colAp.implicitWidth + r.fs * 1.2)
        height: colAp.height + r.fs
        radius: r.fs * 0.4
        color: "#d0000000"
        border.color: "white"
        border.width: 2
        Column {
            id: colAp
            x: r.fs * 0.6; y: r.fs * 0.5
            spacing: r.fs * 0.25
            Text { text: "Apuestas"; color: "#ffd040"; font.bold: true; font.pixelSize: r.fs; Accessible.role: Accessible.Heading; Accessible.name: text }
            Repeater {
                model: r.apuestas
                delegate: Row {
                    required property var modelData
                    readonly property int puesto: r.posiciones.indexOf(modelData.auto) + 1
                    spacing: r.fs * 0.35
                    Rectangle {
                        width: r.fs * 0.8; height: width; radius: width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: r.colores[modelData.auto - 1]; border.color: "white"; border.width: 2
                    }
                    Text {
                        color: "white"; font.bold: true; font.pixelSize: r.fs
                        text: modelData.nombre + " → " + modelData.auto + " (" + modelData.monto + ")"
                              + (r.estado === "carrera" ? "  va " + puesto + "º" : "")
                        Accessible.role: Accessible.StaticText; Accessible.name: text
                    }
                }
            }
        }
    }

    // ---------- Resultado ----------
    Rectangle {
        visible: r.estado === "fin"
        anchors.right: parent.right
        anchors.rightMargin: r.fs * 0.5
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(parent.width * 0.55, r.fs * 20)
        height: res.height + r.fs * 2
        radius: r.fs * 0.6
        color: "black"
        border.color: "white"
        border.width: 3
        Column {
            id: res
            x: r.fs; y: r.fs
            width: parent.width - r.fs * 2
            spacing: r.fs * 0.5
            Text {
                width: parent.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                color: "white"; font.bold: true; font.pixelSize: r.fs * 1.5
                text: r.orden.length > 0 ? "Ganó el " + r.ganadorNum + ", " + r.nombreDe(r.ganadorNum) : ""
                Accessible.role: Accessible.StaticText; Accessible.name: text
            }
            Repeater {
                model: r.orden.length
                delegate: Text {
                    required property int index
                    width: res.width; horizontalAlignment: Text.AlignHCenter
                    color: "white"; font.bold: true; font.pixelSize: r.fs
                    text: (index + 1) + "º  " + r.enCarrera[r.orden[index]] + " " + r.nombreDe(r.enCarrera[r.orden[index]]) + (r.chocado[r.orden[index]] ? "  (volcó)" : "")
                    Accessible.role: Accessible.StaticText; Accessible.name: text
                }
            }
            Repeater {
                model: r.estado === "fin" ? r.apuestas : []
                delegate: Text {
                    required property var modelData
                    readonly property var rr: r.resultados[modelData.nombre]
                    width: res.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                    color: rr && rr.gano ? "#80ff80" : (rr && rr.segundo ? "#80c0ff" : "#ffb080")
                    font.bold: true; font.pixelSize: r.fs
                    text: modelData.nombre + (rr ? (rr.gano ? " cobró " + (modelData.monto + rr.cambio) + " (+" + rr.cambio + ")"
                                                     : (rr.segundo ? " recuperó " + modelData.monto + " (+0, salió 2º)" : " perdió " + (-rr.cambio) + " (−" + (-rr.cambio) + ")")) : "")
                          + (rr ? " · " + rr.antes + " → " + rr.despues : "")
                    Accessible.role: Accessible.StaticText; Accessible.name: text
                }
            }
            // los que quedaron en 0
            Repeater {
                model: r.estado === "fin" ? r.perdieron : []
                delegate: Text {
                    required property var modelData
                    width: res.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                    color: "#ff6060"; font.bold: true; font.pixelSize: r.fs * 1.4
                    text: "\"" + modelData.toUpperCase() + "\" PERDIÓ"
                    Accessible.role: Accessible.StaticText; Accessible.name: modelData + " perdió"
                }
            }
            // campeón del torneo y tabla de posiciones
            Text {
                visible: r.campeon !== ""
                width: res.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                color: "#80ff80"; font.bold: true; font.pixelSize: r.fs * 1.8
                text: "\"" + r.campeon.toUpperCase() + "\" GANÓ"
                Accessible.role: Accessible.StaticText; Accessible.name: r.campeon + " ganó el torneo"
            }
            Text {
                visible: r.campeon !== ""
                width: res.width; horizontalAlignment: Text.AlignHCenter
                color: "#ffd040"; font.bold: true; font.pixelSize: r.fs * 1.1
                text: "Tabla de posiciones"
                Accessible.role: Accessible.Heading; Accessible.name: text
            }
            Repeater {
                model: r.campeon !== "" ? r.tabla : []
                delegate: Text {
                    required property var modelData
                    required property int index
                    width: res.width; horizontalAlignment: Text.AlignHCenter
                    color: "white"; font.bold: true; font.pixelSize: r.fs
                    text: (index + 1) + "º  " + modelData.nombre + "  " + modelData.fichas + " fichas"
                    Accessible.role: Accessible.StaticText; Accessible.name: text
                }
            }
            BotonG {
                anchors.horizontalCenter: parent.horizontalCenter
                texto: "Otra carrera (" + r.segOtra + ")"
                nombre: "Otra carrera. Empieza sola en " + r.segOtra + " segundos"
                onClick: r.reiniciar()
            }
        }
    }

    onEstadoChanged: {
        if (estado !== "fin") return
        motor.stop()
        liquidar()
        if (orden.length > 0 && apuestas.length > 0) {
            let g = apuestas.filter(a => a.auto === ganadorNum).map(a => a.nombre)
            let t = g.length > 0 ? "Ganaron: " + g.join(", ") + "." : "Nadie le acertó al ganador."
            let rec = apuestas.filter(a => a.auto === segundoNum && a.auto !== ganadorNum).map(a => a.nombre)
            if (rec.length > 0) t += " Recuperan lo apostado: " + rec.join(", ") + "."
            for (const n of perdieron) t += " " + n + " perdió."
            if (campeon !== "") t += " ¡" + campeon + " ganó el torneo!"
            decir(t)
        }
        segOtra = 10
        otraTimer.restart()
    }
    Timer {
        // "Otra carrera" sola a los 10 segundos
        id: otraTimer
        interval: 1000; repeat: true
        onTriggered: {
            r.segOtra--
            if (r.segOtra <= 0) r.reiniciar()
        }
    }

    component BotonG: Rectangle {
        id: b
        property string texto: ""
        property string nombre: texto
        property string muestra: ""
        property bool marcado: false
        property bool activo: true
        property real tam: r.fs                 // tamaño de letra (la botonera de abajo usa la mitad)
        signal click()
        opacity: activo ? 1 : 0.35
        width: Math.max(fila.implicitWidth + tam * 1.2, height)
        height: tam * 2.4
        radius: tam * 0.4
        color: marcado ? "#303030" : (ma.pressed ? "#404040" : "black")
        border.color: marcado ? "#ffd040" : "white"
        border.width: marcado ? 5 : 2
        Row {
            id: fila
            anchors.centerIn: parent
            spacing: b.tam * 0.35
            Rectangle {
                visible: b.muestra !== ""
                width: b.tam * 0.9; height: width; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: b.muestra || "transparent"
                border.color: "white"; border.width: 2
            }
            Text { text: b.texto; color: "white"; font.pixelSize: b.tam; font.bold: true; Accessible.ignored: true }
        }
        MouseArea { id: ma; anchors.fill: parent; enabled: b.activo; onClicked: b.click() }
        Accessible.role: Accessible.Button
        Accessible.name: b.nombre
        Accessible.onPressAction: if (b.activo) b.click()
    }
}
