# Genera la página de apuestas (web/caballos/index.html) a partir de la plantilla.
# Uso (desde la raíz del repo): python3 herramientas/paginas.py
JUEGOS = {
    'caballos': dict(K='caballo', Ks='caballos', titulo='Carrera de caballos', emoji='🐎', el='el caballo', tu='tu caballo', Tu='Tu caballo'),
}

PLANTILLA = r'''<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#000000">
<title>Apuestas · @TITULO@</title>
<style>
  * { box-sizing: border-box; }
  body { margin: 0; background: #000; color: #fff; font-family: system-ui, sans-serif; font-weight: 700; font-size: 22px; }
  main { max-width: 640px; margin: 0 auto; padding: 16px 16px 40px; }
  h1 { font-size: 30px; margin: 8px 0 4px; }
  h2 { font-size: 24px; margin: 22px 0 8px; color: #ffd040; }
  .estado { font-size: 28px; padding: 14px; border: 3px solid #fff; border-radius: 12px; margin: 12px 0; text-align: center; }
  .grande { font-size: 64px; }
  .pausa { border-color: #ffd040; color: #ffd040; }
  .banner { font-size: 34px; padding: 18px; border-radius: 12px; margin: 12px 0; text-align: center; border: 4px solid; }
  .banner.bien { border-color: #80ff80; color: #80ff80; }
  .banner.medio { border-color: #80c0ff; color: #80c0ff; }
  .banner.mal { border-color: #ffb080; color: #ffb080; }
  label { display: block; margin: 16px 0 6px; }
  input { width: 100%; font: inherit; padding: 12px; background: #000; color: #fff; border: 2px solid #fff; border-radius: 10px; }
  .fila { display: flex; flex-wrap: wrap; gap: 10px; }
  button { font: inherit; color: #fff; background: #000; border: 2px solid #fff; border-radius: 10px; padding: 14px 16px; cursor: pointer; display: inline-flex; align-items: center; gap: 10px; }
  button.marcado { border: 5px solid #ffd040; background: #303030; }
  button:disabled { opacity: .35; cursor: default; }
  .punto { width: 26px; height: 26px; border-radius: 50%; border: 2px solid #fff; display: inline-block; flex: none; }
  #apostar { width: 100%; justify-content: center; font-size: 28px; margin-top: 18px; padding: 18px; }
  .msg { min-height: 1.4em; margin: 10px 0; color: #ffd040; }
  .miApuesta { border: 3px solid #ffd040; border-radius: 12px; padding: 12px; margin: 12px 0; display: flex; align-items: center; gap: 12px; }
  ul { list-style: none; padding: 0; margin: 6px 0; }
  li { padding: 8px 0; border-bottom: 1px solid #333; display: flex; align-items: center; gap: 10px; }
  li.yo { color: #ffd040; }
  .barra { height: 12px; background: #333; border-radius: 6px; overflow: hidden; margin-top: 4px; }
  .barra > div { height: 100%; background: #ffd040; }
  .nombreFichas { flex: 1; }
  .gris { color: #aaa; }
  .bien { color: #80ff80; } .mal { color: #ffb080; }
</style>
</head>
<body>
<main>
  <h1>@EMOJI@ @TITULO@</h1>
  <div class="estado" id="estado" role="status" aria-live="polite">Conectando…</div>
  <div id="banner" style="display:none" aria-live="assertive"></div>
  <div id="resultado" class="estado" style="display:none" aria-live="polite"></div>

  <div id="login">
    <label for="nombre">Tu nombre</label>
    <div class="fila" style="flex-wrap:nowrap">
      <input id="nombre" maxlength="20" autocomplete="nickname" placeholder="Ej: Nico" enterkeyhint="done">
      <button id="entrar">Entrar</button>
    </div>
  </div>
  <div id="logueado" class="estado bien" style="display:none; text-align:left" role="status">
    ✓ Entraste como <span id="quien"></span>
    <div style="margin-top:10px"><button id="cambiar">Cambiar nombre</button></div>
  </div>
  <div id="fichas" style="margin-top:8px"></div>
  <div id="miApuesta" class="miApuesta" style="display:none" role="status" aria-live="polite"></div>

  <div id="zonaApuesta">
    <label>Elegí @EL@</label>
    <div class="fila" id="opciones"></div>

    <label>¿Cuántas fichas?</label>
    <div class="fila" id="montos"></div>

    <button id="apostar">Apostar</button>
  </div>
  <div class="msg" id="msg" role="alert"></div>

  <div id="faltan" class="msg"></div>
  <div id="vivo" style="display:none">
    <h2>Posiciones</h2>
    <ul id="posiciones"></ul>
  </div>
  <h2>Apuestas de esta carrera</h2>
  <ul id="apuestas"></ul>
  <h2 id="tituloTabla">Torneo</h2>
  <ul id="tabla"></ul>
  <p style="font-size:20px" class="gris">Si @TU@ gana, cobrás 5 veces lo que apostaste; si sale 2º, te devuelven lo apostado. Con 0 fichas quedás afuera; el primero que llega a 500 gana el torneo. Mientras no largue la carrera podés cambiar tu apuesta.</p>
</main>
<script>
const $ = (id) => document.getElementById(id);
const K = "@K@", KS = "@KS@";
let elegido = 0, monto = 20, ultimo = null, enviando = false, estadoAntes = "", ultimoRes = "";
// El nombre solo se manda cuando está confirmado (Entrar, Enter o salir del campo),
// así la carrera no cuenta como "en línea" nombres a medio escribir.
let nombreOk = localStorage.getItem("nombre") || "";
const MONTOS = [20, 40, 60, 100, "todo"];
let misFichas = 100, abiertasAhora = false, d0 = null;

function vibrar(p) { try { if (navigator.vibrate) navigator.vibrate(p); } catch (e) {} }

$("nombre").value = nombreOk;
function mostrarLogin() {
  const ok = nombreOk !== "";
  $("login").style.display = ok ? "none" : "block";
  $("logueado").style.display = ok ? "block" : "none";
  $("quien").textContent = nombreOk;
}
function confirmarNombre() {
  nombreOk = $("nombre").value.trim().substring(0, 20);
  localStorage.setItem("nombre", nombreOk);
  $("msg").textContent = nombreOk ? "Hola " + nombreOk + ", elegí @EL@ y las fichas." : "Escribí tu nombre.";
  mostrarLogin();
  actualizar();
}
$("nombre").addEventListener("keydown", (e) => { if (e.key === "Enter") confirmarNombre(); });
$("cambiar").onclick = () => {
  nombreOk = "";
  localStorage.setItem("nombre", "");
  mostrarLogin();
  $("msg").textContent = "";
  $("nombre").focus();
  actualizar();
};
mostrarLogin();
$("entrar").onclick = confirmarNombre;

function botonesMontos() {
  $("montos").innerHTML = "";
  for (const m of MONTOS) {
    const b = document.createElement("button");
    const alcanza = m === "todo" ? misFichas > 0 : m <= misFichas;
    b.textContent = m === "todo" ? `Todo (${misFichas})` : m;
    b.className = m === monto ? "marcado" : "";
    b.setAttribute("aria-pressed", m === monto);
    b.disabled = !abiertasAhora || !alcanza;
    b.onclick = () => { monto = m; botonesMontos(); };
    $("montos").appendChild(b);
  }
}

function botonesOpciones(lista, abiertas) {
  $("opciones").innerHTML = "";
  for (const c of lista) {
    const b = document.createElement("button");
    b.innerHTML = `<span class="punto" style="background:${c.color}"></span>${c.numero} ${c.nombre}`;
    b.className = c.numero === elegido ? "marcado" : "";
    b.setAttribute("aria-pressed", c.numero === elegido);
    b.setAttribute("aria-label", `${c.numero} ${c.nombre}`);
    b.disabled = !abiertas;
    b.onclick = () => { elegido = c.numero; botonesOpciones(lista, abiertas); };
    $("opciones").appendChild(b);
  }
}

async function apostar() {
  if (!nombreOk && $("nombre").value.trim()) confirmarNombre();
  const nombre = nombreOk;
  if (!nombre) { $("msg").textContent = "Escribí tu nombre."; return; }
  if (!elegido) { $("msg").textContent = "Elegí @EL@."; return; }
  enviando = true;
  try {
    const cuerpo = { nombre, monto }; cuerpo[K] = elegido;
    const r = await fetch("/api/apostar", { method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify(cuerpo) });
    const d = await r.json();
    $("msg").textContent = d.mensaje;
    if (d.ok) vibrar(60);
  } catch (e) { $("msg").textContent = "No se pudo conectar con la carrera."; }
  enviando = false;
  actualizar();
}
$("apostar").onclick = apostar;

async function actualizar() {
  try {
    const nombre = encodeURIComponent(nombreOk);
    const r = await fetch("/api/estado?nombre=" + nombre, { cache: "no-store" });
    const d = await r.json();
    pintar(d);
  } catch (e) {
    $("estado").textContent = "Sin conexión con la carrera…";
  }
}

function dato(d, n) { return (d[KS] || []).find(x => x.numero === n) || { nombre: "", color: "#888" }; }
function punto(d, n) { return `<span class="punto" style="background:${dato(d, n).color}"></span>`; }

function pintar(d) {
  d0 = d;
  const abiertas = d.estado === "eligiendo";
  const yo = d.yo || {};
  const mia = yo.apuesta ? yo.apuesta[K] : 0;

  // ---- estado de arriba ----
  let t, pausa = false;
  if (d.estado === "eligiendo") {
    if (d.segLargada > 0) { t = `¡Apostaron todos!<br><span class="grande">${d.segLargada}</span><br>Todavía podés cambiar tu apuesta`; pausa = true; }
    else t = "Apuestas abiertas";
  }
  else if (d.estado === "cuenta") t = `<span class="grande">${d.cuenta}</span>`;
  else if (d.estado === "carrera") t = d.ganador ? `¡Ganó el ${d.ganador}!`
       : (d.vueltas ? (d.vuelta === d.vueltas ? "¡Última vuelta!" : `Vuelta ${d.vuelta} de ${d.vueltas}`) : `¡Largaron! Faltan ${d.faltan} m`);
  else t = d.ganador ? `Ganó el ${d.ganador}, ${dato(d, d.ganador).nombre}` + (d.segOtra > 0 ? `<br>Otra carrera en ${d.segOtra} s` : "") : "Terminó";
  $("estado").innerHTML = t;
  $("estado").className = "estado" + (pausa ? " pausa" : "");

  // ---- vibra al largar y al terminar ----
  if (d.estado !== estadoAntes) {
    if (d.estado === "carrera") vibrar([80, 60, 80]);
    estadoAntes = d.estado;
  }

  // ---- botones de elegir y montos ----
  if (JSON.stringify(d[KS]) + abiertas !== ultimo) {
    ultimo = JSON.stringify(d[KS]) + abiertas;
    if (!d[KS].some(c => c.numero === elegido)) elegido = 0;   // cambiaron los de la carrera
    if (!elegido && mia) elegido = mia;
    botonesOpciones(d[KS], abiertas);
  }
  if (yo.fichas !== undefined) misFichas = yo.fichas;
  if (abiertasAhora !== abiertas || $("montos").dataset.f !== String(misFichas)) {
    abiertasAhora = abiertas; $("montos").dataset.f = String(misFichas);
    if (monto !== "todo" && monto > misFichas) monto = "todo";
    botonesMontos();
  }
  $("zonaApuesta").style.display = abiertas && !yo.eliminado ? "block" : "none";
  $("apostar").disabled = !abiertas || enviando || !!yo.eliminado;
  $("apostar").textContent = yo.apuesta ? "Cambiar apuesta" : "Apostar";
  $("fichas").textContent = yo.eliminado ? "Te quedaste sin fichas: quedaste afuera de este torneo."
                         : (yo.fichas !== undefined ? `Tenés ${yo.fichas} fichas · gana el primero que llegue a ${d.meta}` : "Empezás con 100 fichas");
  $("fichas").className = yo.eliminado ? "mal" : "";

  // ---- mi apuesta (y en qué puesto va durante la carrera) ----
  const ma = $("miApuesta");
  if (yo.apuesta && d.estado !== "fin") {
    const puesto = (d.posiciones || []).indexOf(mia) + 1;
    let txt = `Apostaste ${yo.apuesta.monto} al ${mia} ${dato(d, mia).nombre}`;
    if ((d.estado === "carrera") && puesto > 0) txt += `<br>@TUM@ va <span style="font-size:36px">${puesto}º</span>`;
    ma.innerHTML = punto(d, mia) + `<div>${txt}</div>`;
    ma.style.display = "flex";
  } else ma.style.display = "none";

  // ---- resultado ----
  const res = $("resultado"), ban = $("banner");
  let html = "", bh = "", bc = "";
  if (d.estado === "fin") {
    if (yo.resultado) {
      if (yo.resultado.gano) { bh = `¡GANASTE ${yo.resultado.cambio} FICHAS!`; bc = "bien"; }
      else if (yo.resultado.segundo) { bh = "Salió 2º: te devolvieron lo apostado"; bc = "medio"; }
      else { bh = `Perdiste ${-yo.resultado.cambio} fichas`; bc = "mal"; }
    }
    html += "<div>Llegada</div><ul>" + (d.orden || []).map((n, i) =>
      `<li${n === mia ? ' class="yo"' : ''}>${i + 1}º ${punto(d, n)} ${n} ${esc(dato(d, n).nombre)}${n === mia ? " ★" : ""}</li>`).join("") + "</ul>";
    for (const n of d.perdieron || []) html += `<div class="mal" style="font-size:32px">"${esc(n.toUpperCase())}" PERDIÓ</div>`;
    if (d.campeon) {
      html += `<div class="bien" style="font-size:40px">"${esc(d.campeon.toUpperCase())}" GANÓ</div><div style="margin-top:8px">Tabla de posiciones</div><ul>`
           + d.tabla.map((x, i) => `<li>${i + 1}º ${esc(x.nombre)} — ${x.fichas} fichas</li>`).join("") + "</ul>";
    }
    const clave = JSON.stringify(d.orden) + bh;
    if (clave !== ultimoRes) { ultimoRes = clave; if (bc === "bien") vibrar([200, 100, 200, 100, 400]); else if (bc) vibrar(150); }
  }
  ban.style.display = bh ? "block" : "none"; ban.className = "banner " + bc; ban.textContent = bh;
  res.style.display = html ? "block" : "none";
  res.innerHTML = html;

  // ---- posiciones en vivo ----
  const enCarrera = d.estado === "carrera";
  $("vivo").style.display = enCarrera ? "block" : "none";
  if (enCarrera) $("posiciones").innerHTML = (d.posiciones || []).map((n, i) =>
    `<li${n === mia ? ' class="yo"' : ''}>${i + 1}º ${punto(d, n)} ${n} ${esc(dato(d, n).nombre)}${n === mia ? " ★" : ""}</li>`).join("");

  // ---- faltan y apuestas ----
  const f = d.faltanApostar || [];
  $("faltan").textContent = abiertas && f.length ? "Para largar falta que apueste: " + f.join(", ")
                          : (abiertas && (d.enLinea || []).length && !(d.segLargada > 0) ? "Ya apostaron todos. ¡Puede largar!" : "");
  $("apuestas").innerHTML = d.apuestas.length ? d.apuestas.map(a =>
    `<li${a.nombre === nombreOk ? ' class="yo"' : ''}>${punto(d, a[K])} ${esc(a.nombre)} → ${a[K]} ${esc(dato(d, a[K]).nombre)} (${a.monto})</li>`).join("")
    : '<li class="gris">Todavía nadie apostó</li>';

  // ---- torneo: fichas de todos, con una barra hasta la meta ----
  const tj = d.jugadores || [];
  $("tabla").innerHTML = tj.length ? tj.map((x, i) =>
    `<li${x.nombre === nombreOk ? ' class="yo"' : ''}><span>${i + 1}º</span><div class="nombreFichas">${esc(x.nombre)}${x.enLinea ? "" : ' <span class="gris">(desconectado)</span>'}`
    + ` — ${x.fichas}<div class="barra"><div style="width:${Math.min(100, x.fichas / d.meta * 100)}%"></div></div></div></li>`).join("")
    : '<li class="gris">Todavía no hay jugadores</li>';
  $("tituloTabla").textContent = `Torneo (meta: ${d.meta} fichas)`;
}
function esc(s) { return String(s).replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c])); }

actualizar();
setInterval(actualizar, 700);
</script>
</body>
</html>
'''

for carpeta, j in JUEGOS.items():
    html = PLANTILLA
    for k, v in (('@TITULO@', j['titulo']), ('@EMOJI@', j['emoji']), ('@EL@', j['el']), ('@TUM@', j['Tu']),
                 ('@TU@', j['tu']), ('@KS@', j['Ks']), ('@K@', j['K'])):
        html = html.replace(k, v)
    open(f'web/{carpeta}/index.html', 'w').write(html)
print('listo')
