/* ════════════════════════════════════════════════════════════════════════
   MIRElectro Academia — mapa.js
   El mapa de la ruta como un sendero, en estilo pegatina (borde de tinta y
   sombra dura, como el kit sticker de la app):

     · un HITO por módulo, en zigzag suave, agrupados en tres tramos;
     · entre hito e hito, un sendero de PUNTOS que se va encendiendo a medida
       que se hacen los pasos del módulo (lleno = módulo terminado);
     · «LATIDO», un corazoncito que espera encima del módulo en curso;
     · el recorrido se SUBE: la salida está abajo y la meta arriba;
     · la META es el corazón anatómico (Lottie «Lub Dub», corazon-lubdub.json):
       un logro en blanco y negro y quieto hasta desbloquearlo, y a color y
       latiendo después.
   Al entrar en la Academia, un barrido corto deja a Latido en el centro.

   Al volver al mapa se compara lo que se vio la última vez (guardado aparte
   en localStorage) con el progreso de ahora y se cuenta animado: se
   encienden los puntos de los pasos nuevos y, si se acabó un módulo, su hito
   se sella, Latido salta de punto en punto hasta el siguiente hito y este se
   desbloquea. Con «reducir movimiento» se pinta directamente el final.
═══════════════════════════════════════════════════════════════════════════ */

const TINTA = '#2C3E50';
const CLAVE_VISTO = 'mirelectro_academia_mapa_v1';

/* Los tramos agrupan módulos por id; un id que no esté aquí cae en el último. */
const TRAMOS = [
  { titulo: 'Los cimientos', color: '#E8A598', icono: 'bolt', ids: ['m0', 'm1', 'm2'] },
  { titulo: 'Leer con método', color: '#7CA3C9', icono: 'checklist', ids: ['m3', 'm4'] },
  { titulo: 'A diagnosticar', color: '#E2B84F', icono: 'stethoscope', ids: ['m5t', 'm6b', 'm7i', 'm5'] },
];

/* Medidas del dibujo, en px CSS. */
const R = 34;            // radio de un hito
const R_META = 64;       // radio de la meta (el medallón del corazón)
const PASO = 150;        // entre dos hitos del mismo tramo
const ANTES_TRAMO = 122; // del último hito de un tramo al cartel del siguiente
const ALTO_TRAMO = 72;   // alto del cartel
const TRAS_TRAMO = 96;   // del cartel al primer hito (cabe Latido encima)
const ANTES_META = 170;
const HUECO_PUNTOS = 17; // distancia entre dos puntos del sendero
const ALTO_SALIDA = 176; // el bloque de la salida, abajo del todo
const ENCIMA_META = 86;  // sitio sobre la meta para Latido cuando llega

const reducido = () => window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
const espera = (ms) => new Promise((r) => setTimeout(r, reducido() ? 0 : ms));

/** Anima con la Web Animations API y espera a que acabe. */
function anima(el, frames, opciones) {
  if (reducido() || !el.animate) return Promise.resolve();
  return el.animate(frames, opciones).finished.catch(() => {});
}

/** Luminancia relativa (WCAG) de un color #RRGGBB. */
function luminancia(hex) {
  const n = parseInt(hex.slice(1), 16);
  const [r, g, b] = [(n >> 16) & 255, (n >> 8) & 255, n & 255].map((v) => {
    const c = v / 255;
    return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

/** Mezcla un color con blanco: 0 = blanco, 1 = el color. */
function tenir(hex, cantidad) {
  const n = parseInt(hex.slice(1), 16);
  const c = [(n >> 16) & 255, (n >> 8) & 255, n & 255].map((v) => Math.round(255 + (v - 255) * cantidad));
  return `rgb(${c[0]},${c[1]},${c[2]})`;
}

/* ─── Geometría del sendero ────────────────────────────────────────────── */

function bezier(a, b, c, d, t) {
  const u = 1 - t;
  return {
    x: u * u * u * a.x + 3 * u * u * t * b.x + 3 * u * t * t * c.x + t * t * t * d.x,
    y: u * u * u * a.y + 3 * u * u * t * b.y + 3 * u * t * t * c.y + t * t * t * d.y,
  };
}

/** Curva suave (Catmull-Rom pasada a Bézier) por los centros de los hitos,
 *  un tramo por par, con muestras para medir distancias a lo largo. */
function trazar(puntos) {
  const segs = [];
  for (let i = 0; i < puntos.length - 1; i++) {
    const p0 = puntos[i - 1] || puntos[i];
    const p1 = puntos[i];
    const p2 = puntos[i + 1];
    const p3 = puntos[i + 2] || p2;
    const c1 = { x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6 };
    const c2 = { x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6 };
    const muestras = [{ s: 0, x: p1.x, y: p1.y }];
    let s = 0;
    let prev = p1;
    for (let k = 1; k <= 160; k++) {
      const q = bezier(p1, c1, c2, p2, k / 160);
      s += Math.hypot(q.x - prev.x, q.y - prev.y);
      muestras.push({ s, x: q.x, y: q.y });
      prev = q;
    }
    segs.push({ muestras, largo: s });
  }
  return segs;
}

/** El punto del tramo [seg] a la distancia [s] de su inicio. */
function enLargo(seg, s) {
  const m = seg.muestras;
  if (s <= 0) return { x: m[0].x, y: m[0].y };
  if (s >= seg.largo) return { x: m[m.length - 1].x, y: m[m.length - 1].y };
  let lo = 0;
  let hi = m.length - 1;
  while (hi - lo > 1) {
    const mid = (lo + hi) >> 1;
    if (m[mid].s < s) lo = mid; else hi = mid;
  }
  const a = m[lo];
  const b = m[hi];
  const f = (s - a.s) / (b.s - a.s || 1);
  return { x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f };
}

/** Distancia a lo largo del tramo hasta la primera muestra que baja de [y]. */
function largoHastaY(seg, y) {
  for (const q of seg.muestras) if (q.y >= y) return q.s;
  return seg.largo;
}

/** Lo mismo subiendo: distancia hasta la primera muestra que sube por encima de [y]. */
function largoHastaYArriba(seg, y) {
  for (const q of seg.muestras) if (q.y <= y) return q.s;
  return seg.largo;
}

/* ─── Dibujos (SVG en línea) ────────────────────────────────────────────── */

const SVG_LATIDO = `<svg viewBox="0 0 46 42" aria-hidden="true">
  <path d="M23 39 C10 30 3 22 3 14 C3 7.5 8 3 13.5 3 C17.5 3 21 5.5 23 9 C25 5.5 28.5 3 32.5 3 C38 3 43 7.5 43 14 C43 22 36 30 23 39 Z"
    fill="${TINTA}" opacity=".22" transform="translate(0 3)"/>
  <path d="M23 39 C10 30 3 22 3 14 C3 7.5 8 3 13.5 3 C17.5 3 21 5.5 23 9 C25 5.5 28.5 3 32.5 3 C38 3 43 7.5 43 14 C43 22 36 30 23 39 Z"
    fill="#E8A598" stroke="${TINTA}" stroke-width="2.6" stroke-linejoin="round"/>
  <ellipse cx="12.5" cy="11" rx="4" ry="2.4" fill="#fff" opacity=".9" transform="rotate(-32 12.5 11)"/>
  <ellipse class="ojo" cx="17.5" cy="18" rx="2.2" ry="3" fill="${TINTA}"/>
  <ellipse class="ojo" cx="28.5" cy="18" rx="2.2" ry="3" fill="${TINTA}"/>
  <path d="M19.5 24.2 Q23 27.8 26.5 24.2" fill="none" stroke="${TINTA}" stroke-width="2" stroke-linecap="round"/>
  <ellipse cx="13.6" cy="23.6" rx="2.7" ry="1.6" fill="#E46F6F" opacity=".45"/>
  <ellipse cx="32.4" cy="23.6" rx="2.7" ry="1.6" fill="#E46F6F" opacity=".45"/>
</svg>`;

/** Pegatinas que adornan los márgenes del sendero. */
const DECOS = {
  // Tira de ECG con su cuadrícula y un latido.
  tira: `<svg viewBox="0 0 78 46" width="78" height="46" aria-hidden="true">
    <rect x="2" y="2" width="74" height="42" rx="6" fill="#FFF7F4" stroke="${TINTA}" stroke-width="2.2"/>
    <g stroke="#F0C9C0" stroke-width="1">
      <path d="M14 3v40M26 3v40M38 3v40M50 3v40M62 3v40M3 14h72M3 25h72M3 36h72"/></g>
    <path d="M5 28 H17 l3 -4 3 4 h5 l2 4 4 -22 4 26 3 -8 h6 l4 -5 4 5 H74" fill="none" stroke="${TINTA}"
      stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round"/></svg>`,
  // Monitor de constantes.
  monitor: `<svg viewBox="0 0 64 56" width="64" height="56" aria-hidden="true">
    <rect x="2" y="2" width="60" height="40" rx="8" fill="#DDE7EF" stroke="${TINTA}" stroke-width="2.2"/>
    <rect x="8" y="8" width="48" height="28" rx="4" fill="${TINTA}"/>
    <path d="M11 24 h9 l3 -6 4 12 4 -16 3 10 h4 l2 -3 2 3 h9" fill="none" stroke="#9BE0A8" stroke-width="2.2"
      stroke-linejoin="round" stroke-linecap="round"/>
    <path d="M26 42 l-4 10 h20 l-4 -10" fill="#C9D4DE" stroke="${TINTA}" stroke-width="2.2" stroke-linejoin="round"/></svg>`,
  // Compás para medir intervalos.
  compas: `<svg viewBox="0 0 52 60" width="52" height="60" aria-hidden="true">
    <path d="M26 12 L10 56 M26 12 L42 56" stroke="${TINTA}" stroke-width="6" stroke-linecap="round"/>
    <path d="M26 12 L10 56 M26 12 L42 56" stroke="#C9D1D8" stroke-width="2.6" stroke-linecap="round"/>
    <path d="M16 38 Q26 44 36 38" fill="none" stroke="${TINTA}" stroke-width="2.2" stroke-linecap="round"/>
    <circle cx="26" cy="11" r="8" fill="#E2B84F" stroke="${TINTA}" stroke-width="2.2"/>
    <circle cx="26" cy="11" r="2.4" fill="${TINTA}"/></svg>`,
  // Electrodo con su cable.
  electrodo: `<svg viewBox="0 0 64 54" width="64" height="54" aria-hidden="true">
    <path d="M40 27 C52 27 50 44 60 46" fill="none" stroke="${TINTA}" stroke-width="5" stroke-linecap="round"/>
    <path d="M40 27 C52 27 50 44 60 46" fill="none" stroke="#7CA3C9" stroke-width="2" stroke-linecap="round"/>
    <circle cx="25" cy="27" r="22" fill="#fff" stroke="${TINTA}" stroke-width="2.2"/>
    <circle cx="25" cy="27" r="14" fill="#F4EEE8" stroke="${TINTA}" stroke-width="1.6" stroke-dasharray="3 3"/>
    <circle cx="25" cy="27" r="6.5" fill="#C9D1D8" stroke="${TINTA}" stroke-width="2.2"/>
    <circle cx="23" cy="25" r="1.8" fill="#fff"/></svg>`,
};
const ORDEN_DECOS = ['tira', 'compas', 'monitor', 'electrodo'];

/* Adornos en los márgenes del sendero. Se quitaron un rato (09/12) para acotar los tirones, que
   resultaron ser del WebView compuesto como textura en Flutter, no del mapa. */
const CON_ADORNOS = true;

const SVG_CHISPA = (color) => `<svg viewBox="0 0 20 20" width="18" height="18" aria-hidden="true">
  <path d="M10 1 L12.3 7.7 L19 10 L12.3 12.3 L10 19 L7.7 12.3 L1 10 L7.7 7.7 Z" fill="${color}" stroke="${TINTA}"
    stroke-width="1.6" stroke-linejoin="round"/></svg>`;

/* ─── Lo visto la última vez ───────────────────────────────────────────── */

function leerVisto() {
  try { return JSON.parse(localStorage.getItem(CLAVE_VISTO)); } catch { return null; }
}
function guardarVisto(modulos, hechos) {
  const v = {};
  modulos.forEach((m, i) => { v[m.id] = hechos[i]; });
  try { localStorage.setItem(CLAVE_VISTO, JSON.stringify(v)); } catch {}
}

/* ════════════════════════════════════════════════════════════════════════
   El mapa
═══════════════════════════════════════════════════════════════════════════ */

/**
 * @param {object} op
 * @param {Array}  op.modulos     los módulos del currículo (id, icon, color, title, steps)
 * @param {(i:number)=>number} op.hechos  pasos hechos del módulo i (= steps.length si está terminado)
 * @param {(i:number)=>void}   op.abrir   abre el módulo i
 * @param {(()=>void)|null}    op.cerrar  salir de la Academia (solo dentro de la app)
 * @param {(()=>void)|null}    op.abrirSimulador  lo que hace la meta al tocarla
 * @param {number}       op.ancho    ancho disponible
 * @param {HTMLElement}  op.scroller el contenedor que hace scroll
 * @returns {{nodo: HTMLElement, arrancar: () => void}}
 */
export function crearMapa(op) {
  const { modulos, abrir, cerrar, abrirSimulador, scroller } = op;
  const N = modulos.length;
  const total = modulos.map((m) => m.steps.length);
  const ahora = modulos.map((_, i) => Math.max(0, Math.min(op.hechos(i), total[i])));

  // De dónde se parte: lo visto la última vez. Si no hay nada guardado, o el
  // progreso ha ido hacia atrás (se borró), se pinta lo de ahora sin contar.
  const visto = leerVisto();
  let antes = visto ? modulos.map((m, i) => Math.max(0, Math.min(visto[m.id] ?? 0, total[i]))) : null;
  if (!antes || antes.some((v, i) => v > ahora[i])) antes = ahora.slice();
  const hay = antes.some((v, i) => v !== ahora[i]);
  const H = antes.slice(); // estado que se está pintando, avanza con la animación

  const terminado = (i) => H[i] >= total[i];
  const desbloqueado = (i) => i === 0 || terminado(i - 1);
  const actual = () => { for (let i = 0; i < N; i++) if (!terminado(i)) return i; return N; };

  /* ── Maqueta ── */
  const anchoUtil = Math.max(300, Math.min(op.ancho || 360, 460)) - 32;
  const cx = anchoUtil / 2;
  const A = Math.min(74, anchoUtil * 0.2);
  const tramoDe = (m) => {
    const t = TRAMOS.findIndex((tr) => tr.ids.includes(m.id));
    return t === -1 ? TRAMOS.length - 1 : t;
  };

  // Se maqueta en «distancia desde la salida» (crece hacia la meta) y luego se le da la vuelta:
  // la salida queda abajo y la meta arriba. Todo lo demás (puntos, saltos, cámara) sale de estas
  // posiciones, así que sube solo.
  const hitos = []; // {x, y, r}
  const carteles = []; // {t: tramo, y: borde de arriba, primero}
  let d = ALTO_SALIDA;
  let tramoPrevio = -1;
  modulos.forEach((m, i) => {
    const t = tramoDe(m);
    if (t !== tramoPrevio) {
      if (i > 0) d += ANTES_TRAMO - PASO;
      carteles.push({ t, y: d, primero: i });
      d += ALTO_TRAMO + TRAS_TRAMO;
      tramoPrevio = t;
    }
    hitos.push({ x: cx + A * Math.sin(i * 0.95), y: d, r: R });
    d += PASO;
  });
  d += ANTES_META - PASO;
  // La meta, centrada: el rótulo a un lado y el bocadillo al otro.
  hitos.push({ x: cx, y: d, r: R_META });
  const altoRuta = d + R_META + ENCIMA_META;
  for (const h of hitos) h.y = altoRuta - h.y;
  for (const c of carteles) c.y = altoRuta - (c.y + ALTO_TRAMO);
  const segs = trazar(hitos);

  // El cartel que corta el tramo i → i+1, si lo hay.
  const cartelTras = (i) => carteles.find((c) => c.primero === i + 1);

  // Puntos del tramo i, seguidos de hito a hito (o hasta el cartel que lo corta).
  const puntosDe = modulos.map((_, i) => {
    const seg = segs[i];
    const ini = hitos[i].r + 14;
    const cartel = cartelTras(i);
    const hasta = i + 1 === N ? hitos[N].r + 32 : hitos[i + 1].r + 14;
    const fin = cartel ? largoHastaYArriba(seg, cartel.y + ALTO_TRAMO + 16) : seg.largo - hasta;
    const n = Math.max(total[i], Math.round((fin - ini) / HUECO_PUNTOS) + 1);
    return Array.from({ length: n }, (_, j) => enLargo(seg, ini + ((fin - ini) * j) / (n - 1)));
  });
  /** Cuántos puntos del tramo i se encienden con [h] pasos hechos. */
  const encendidos = (i, h) => Math.round((puntosDe[i].length * h) / total[i]);

  /* ── DOM ── */
  const nodo = document.createElement('div');
  nodo.className = 'mapa';
  nodo.innerHTML = `
    <header class="mapa-cab">
      ${cerrar ? '<button class="boton-tinta" id="mapa-volver" aria-label="Volver"><span class="material-symbols-outlined">arrow_back</span></button>' : ''}
      <div class="mapa-tit">
        <h1>Academia ECG</h1>
        <div class="mapa-barra"><i id="mapa-relleno"></i></div>
      </div>
      <span class="mapa-cuenta" id="mapa-cuenta"></span>
    </header>
    <div class="ruta" style="width:${anchoUtil}px;height:${altoRuta}px"></div>`;
  const ruta = nodo.querySelector('.ruta');
  nodo.querySelector('#mapa-volver')?.addEventListener('click', () => cerrar());
  const relleno = nodo.querySelector('#mapa-relleno');
  const cuenta = nodo.querySelector('#mapa-cuenta');

  const crear = (tag, cls, html) => {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (html != null) e.innerHTML = html;
    ruta.appendChild(e);
    return e;
  };

  // La salida, abajo del todo: tres puntos que suben al primer cartel, el cartel y la idea.
  const salida = crear('div', 'salida-pie');
  salida.style.top = `${altoRuta - ALTO_SALIDA + 6}px`;
  salida.innerHTML = `<span class="salida-puntos" aria-hidden="true"><i></i><i></i><i></i></span>
    <span class="salida-cartel"><span class="material-symbols-outlined" aria-hidden="true">flag</span>Salida</span>
    <p class="mapa-intro">Del chispazo del nodo sinusal al diagnóstico, un módulo cada vez. El camino se ilumina con cada paso que das.</p>`;

  // Adornos en el margen contrario a la curva, a media altura entre hitos.
  let nDeco = 0;
  for (let i = 0; i < (CON_ADORNOS ? N : 0); i++) {
    if (cartelTras(i)) continue;
    const medio = enLargo(segs[i], segs[i].largo / 2);
    const izquierda = medio.x > cx;
    const tipo = ORDEN_DECOS[nDeco++ % ORDEN_DECOS.length];
    const e = crear('div', 'deco', DECOS[tipo]);
    e.style.top = `${medio.y}px`;
    e.style[izquierda ? 'left' : 'right'] = '2px';
    e.style.setProperty('--giro', `${izquierda ? -8 : 8}deg`);
    e.style.animationDelay = `${-i * 0.7}s`;
  }

  // Carteles de tramo.
  const cartelesEl = carteles.map((c, k) => {
    const tr = TRAMOS[c.t];
    const e = crear('div', 'tramo');
    e.style.top = `${c.y}px`;
    e.style.setProperty('--cb', tenir(tr.color, 0.42));
    e.style.setProperty('--ci', tr.color);
    e.innerHTML = `<span class="tramo-ic" aria-hidden="true"><span class="material-symbols-outlined">${tr.icono}</span></span>
      <span class="tramo-txt"><small>Tramo ${k + 1} · <span class="tramo-n"></span></small><b>${tr.titulo}</b></span>
      <span class="tramo-ok" aria-hidden="true"><span class="material-symbols-outlined">check</span></span>`;
    return e;
  });
  const modulosDeTramo = (k) => modulos.map((m, i) => i).filter((i) => tramoDe(modulos[i]) === carteles[k].t);

  // Puntos.
  const puntosEl = puntosDe.map((lista, i) => lista.map((p) => {
    const e = crear('span', 'punto');
    e.style.left = `${p.x}px`;
    e.style.top = `${p.y}px`;
    e.style.setProperty('--c', modulos[i].color);
    return e;
  }));

  // Hitos y sus rótulos.
  const hitosEl = modulos.map((m, i) => {
    const h = hitos[i];
    const e = crear('button', 'hito');
    e.style.left = `${h.x}px`;
    e.style.top = `${h.y}px`;
    e.style.setProperty('--c', m.color);
    // Icono de tinta sobre los colores claros y blanco sobre los oscuros, lo que contraste más.
    e.style.setProperty('--ic', luminancia(m.color) < 0.27 ? '#FFFFFF' : TINTA);
    e.innerHTML = `<span class="relleno"></span>
      <span class="material-symbols-outlined ic" aria-hidden="true">${m.icon}</span>
      <span class="material-symbols-outlined candado" aria-hidden="true">lock</span>
      <span class="insignia" aria-hidden="true"><span class="material-symbols-outlined">check</span></span>`;
    e.addEventListener('click', () => tocarHito(i));
    // Rótulo al lado con más sitio, fuera del aro que lleva el hito en curso.
    const etq = crear('div', 'etq');
    const aLaIzquierda = h.x > cx + 4;
    const hueco = h.r + 19;
    etq.style.top = `${h.y}px`;
    if (aLaIzquierda) {
      etq.style.right = `${anchoUtil - (h.x - hueco)}px`;
      etq.style.textAlign = 'right';
      etq.style.maxWidth = `${h.x - hueco - 2}px`;
    } else {
      etq.style.left = `${h.x + hueco}px`;
      etq.style.maxWidth = `${anchoUtil - (h.x + hueco) - 2}px`;
    }
    etq.innerHTML = `<small>Módulo ${i + 1}</small><b>${m.title}</b>`;
    return { e, etq };
  });

  // Meta: el corazón, como logro. Bloqueado, en blanco y negro y quieto; al desbloquearlo se
  // colorea, late y aparece su ritmo.
  const metaH = hitos[N];
  const meta = crear('button', 'hito meta');
  meta.style.left = `${metaH.x}px`;
  meta.style.top = `${metaH.y}px`;
  meta.innerHTML = `<span class="meta-medalla" aria-hidden="true">
      <span class="material-symbols-outlined salida-fijo">cardiology</span>
      <span class="salida-lottie"></span>
    </span>
    <span class="meta-candado" aria-hidden="true"><span class="material-symbols-outlined">lock</span></span>`;
  meta.addEventListener('click', () => tocarHito(N));
  const metaRitmo = crear('span', 'meta-ritmo', 'Ritmo sinusal · 72 lpm');
  metaRitmo.style.left = `${metaH.x}px`;
  metaRitmo.style.top = `${metaH.y + metaH.r - 6}px`;
  const metaEtq = crear('div', 'etq');
  metaEtq.style.top = `${metaH.y}px`;
  // Fuera del aro de puntos que lleva cuando está activa.
  metaEtq.style.right = `${anchoUtil - (metaH.x - metaH.r - 24)}px`;
  metaEtq.style.textAlign = 'right';
  metaEtq.style.maxWidth = `${metaH.x - metaH.r - 26}px`;
  metaEtq.innerHTML = '<small>Meta</small><b>Lector de ECG</b>';
  /** Si la meta ya está desbloqueada: entonces, y solo entonces, el corazón late. */
  let metaViva = false;
  let latirMeta = null;

  // Latido y su bocadillo.
  const latido = crear('div', 'latido', `<div class="latido-cuerpo late">${SVG_LATIDO}</div>`);
  const cuerpo = latido.firstElementChild;
  latido.addEventListener('click', () => { const a = actual(); if (a < N) abrir(a); else tocarHito(N); });
  const bocadillo = crear('button', 'bocadillo');
  bocadillo.addEventListener('click', () => { const a = actual(); if (a < N) abrir(a); else tocarHito(N); });

  /* ── Pintar un estado ── */

  const pies = (i) => ({ x: hitos[i].x, y: hitos[i].y - hitos[i].r + 3 });

  function colocarLatido(p) {
    latido.style.transform = `translate(${p.x - 23}px, ${p.y - 39}px)`;
    latido.dataset.x = p.x;
    latido.dataset.y = p.y;
  }

  function pintarHito(i) {
    const { e, etq } = hitosEl[i];
    const bloq = !desbloqueado(i);
    const hecho = terminado(i);
    e.classList.toggle('bloqueado', bloq);
    e.classList.toggle('hecho', hecho);
    e.classList.toggle('actual', !bloq && !hecho);
    etq.classList.toggle('bloqueada', bloq);
    const estado = bloq ? 'bloqueado' : hecho ? 'completado' : `en curso, ${H[i]} de ${total[i]} pasos`;
    e.setAttribute('aria-label', `Módulo ${i + 1}: ${modulos[i].title}. ${estado}`);
  }

  function pintarMeta() {
    const abierta = actual() === N;
    meta.classList.toggle('bloqueado', !abierta);
    meta.classList.toggle('actual', abierta);
    metaEtq.classList.toggle('bloqueada', !abierta);
    metaRitmo.classList.toggle('visible', abierta);
    meta.setAttribute('aria-label', abierta ? 'Meta: ruta completada, corazón desbloqueado' : 'Meta: corazón bloqueado');
    if (abierta !== metaViva) {
      metaViva = abierta;
      latirMeta?.(abierta);
    }
  }

  function pintarCabecera() {
    const hechos = modulos.filter((_, i) => terminado(i)).length;
    relleno.style.width = `${(hechos / N) * 100}%`;
    cuenta.textContent = `${hechos}/${N}`;
    cuenta.setAttribute('aria-label', `${hechos} de ${N} módulos`);
    carteles.forEach((c, k) => {
      const ids = modulosDeTramo(k);
      const n = ids.filter(terminado).length;
      cartelesEl[k].querySelector('.tramo-n').textContent = `${n}/${ids.length}`;
      cartelesEl[k].classList.toggle('completo', n === ids.length);
    });
  }

  function pintarBocadillo() {
    const a = actual();
    const p = pies(a);
    let texto;
    if (a === N) texto = '¡Ruta completa!';
    else if (H[a] === 0) texto = a === 0 ? '¡Empieza aquí!' : '¡Siguiente!';
    else texto = `Sigue · ${H[a]}/${total[a]}`;
    bocadillo.textContent = texto;
    // Al lado contrario del rótulo del hito, para no taparlo (la meta lo lleva debajo: a la
    // derecha). Si ahí no cabe, encima de Latido.
    const ancho = bocadillo.offsetWidth || 120;
    const margen = 12; // puede asomar sobre el margen de la página
    const derecha = a === N || hitos[a].x > cx + 4; // el rótulo va a la izquierda
    const cabe = derecha ? p.x + 27 + ancho <= anchoUtil + margen : p.x - 27 - ancho >= -margen;
    bocadillo.classList.remove('a-la-izquierda', 'arriba');
    bocadillo.style.right = '';
    if (!cabe) {
      const izq = Math.max(-margen, Math.min(anchoUtil + margen - ancho, p.x - ancho / 2));
      bocadillo.classList.add('arriba');
      bocadillo.style.left = `${izq}px`;
      bocadillo.style.top = `${p.y - 39 - 44}px`;
      bocadillo.style.setProperty('--cola', `${p.x - izq}px`);
    } else if (derecha) {
      bocadillo.style.left = `${p.x + 27}px`;
      bocadillo.style.top = `${p.y - 24}px`;
    } else {
      bocadillo.classList.add('a-la-izquierda');
      bocadillo.style.left = `${p.x - 27 - ancho}px`;
      bocadillo.style.top = `${p.y - 24}px`;
    }
    bocadillo.classList.add('visible');
  }

  function pintarTodo() {
    for (let i = 0; i < N; i++) {
      pintarHito(i);
      const n = encendidos(i, H[i]);
      puntosEl[i].forEach((e, j) => e.classList.toggle('hecho', j < n));
    }
    pintarMeta();
    pintarCabecera();
    colocarLatido(pies(actual()));
    pintarBocadillo();
  }

  pintarTodo();

  /* ── Tocar ── */

  let pista = null;
  function avisar(i, texto) {
    pista?.remove();
    const p = hitos[i];
    pista = crear('div', 'pista', texto);
    pista.style.left = `${p.x}px`;
    pista.style.top = `${p.y + p.r + 16}px`;
    const esta = pista;
    setTimeout(() => esta.remove(), 1800);
  }

  function tocarHito(i) {
    if (animando) return;
    const el = i === N ? meta : hitosEl[i].e;
    if (i === N) {
      if (actual() === N && abrirSimulador) { abrirSimulador(); return; }
      anima(el, [{ translate: '0 0' }, { translate: '-6px 0' }, { translate: '6px 0' }, { translate: '-4px 0' }, { translate: '0 0' }],
        { duration: 360, easing: 'ease-out' });
      avisar(i, actual() === N ? 'Abre el Explorador desde Electros' : 'Acaba todos los módulos');
      return;
    }
    if (!desbloqueado(i)) {
      anima(el, [{ translate: '0 0' }, { translate: '-6px 0' }, { translate: '6px 0' }, { translate: '-4px 0' }, { translate: '0 0' }],
        { duration: 360, easing: 'ease-out' });
      avisar(i, 'Termina antes el módulo anterior');
      return;
    }
    abrir(i);
  }

  /* ── Cámara ── */

  /** Lleva la altura [yRuta] del sendero a algo menos de media pantalla. Hace scroll quien
   *  pueda: el contenedor si tiene contenido de sobra; si no, la página. */
  function enfocar(yRuta, suave = true) {
    const propio = scroller && scroller.scrollHeight > scroller.clientHeight + 2;
    const behavior = suave && !reducido() ? 'smooth' : 'auto';
    if (propio) {
      const base = ruta.getBoundingClientRect().top - scroller.getBoundingClientRect().top + scroller.scrollTop;
      scroller.scrollTo({ top: Math.max(0, base + yRuta - scroller.clientHeight * 0.45), behavior });
    } else {
      const base = ruta.getBoundingClientRect().top + window.scrollY;
      window.scrollTo({ top: Math.max(0, base + yRuta - window.innerHeight * 0.45), behavior });
    }
  }

  /* ── Piezas de la animación ── */

  function encenderPunto(i, j) {
    const e = puntosEl[i][j];
    e.classList.add('hecho');
    return anima(e, [{ scale: 0.3 }, { scale: 1.55, offset: 0.55 }, { scale: 1 }],
      { duration: 340, easing: 'cubic-bezier(.3,1.4,.6,1)' });
  }

  function aplastar() {
    return anima(cuerpo, [{ scale: '1.2 0.78' }, { scale: '0.94 1.08', offset: 0.45 }, { scale: '1 1' }],
      { duration: 300, easing: 'ease-out' });
  }

  function botecito() {
    const x = +latido.dataset.x;
    const yy = +latido.dataset.y;
    return saltar({ x, y: yy }, { x, y: yy }, 14, 300);
  }

  async function saltar(desde, hasta, altura, dur) {
    if (!reducido() && latido.animate) {
      const fr = [];
      for (let k = 0; k <= 10; k++) {
        const f = k / 10;
        const xx = desde.x + (hasta.x - desde.x) * f;
        const yy = desde.y + (hasta.y - desde.y) * f - 4 * altura * f * (1 - f);
        fr.push({ transform: `translate(${xx - 23}px, ${yy - 39}px)` });
      }
      const a = latido.animate(fr, { duration: dur, easing: 'linear' });
      await a.finished.catch(() => {});
      colocarLatido(hasta);
      a.cancel();
    } else {
      colocarLatido(hasta);
    }
    await aplastar();
  }

  function chispas(x, yy, n, colores, radio) {
    if (reducido()) return;
    for (let k = 0; k < n; k++) {
      const e = crear('span', 'chispa', SVG_CHISPA(colores[k % colores.length]));
      e.style.left = `${x}px`;
      e.style.top = `${yy}px`;
      const ang = (k / n) * Math.PI * 2 + Math.random() * 0.4;
      const r = radio * (0.75 + Math.random() * 0.5);
      anima(e, [
        { transform: 'translate(-50%,-50%) translate(0,0) scale(.2) rotate(0deg)', opacity: 1 },
        { transform: `translate(-50%,-50%) translate(${Math.cos(ang) * r}px, ${Math.sin(ang) * r}px) scale(1.1) rotate(160deg)`, opacity: 1, offset: 0.65 },
        { transform: `translate(-50%,-50%) translate(${Math.cos(ang) * r * 1.15}px, ${Math.sin(ang) * r * 1.15 + 10}px) scale(.6) rotate(220deg)`, opacity: 0 },
      ], { duration: 720, easing: 'cubic-bezier(.2,.8,.3,1)', fill: 'forwards' }).then(() => e.remove());
    }
  }

  async function sellar(i) {
    const { e } = hitosEl[i];
    pintarHito(i);
    const ins = e.querySelector('.insignia');
    anima(ins, [{ scale: 0, rotate: '-40deg' }, { scale: 1.35, rotate: '8deg', offset: 0.6 }, { scale: 1, rotate: '0deg' }],
      { duration: 420, easing: 'ease-out' });
    chispas(hitos[i].x, hitos[i].y, 9, [modulos[i].color, '#FFFFFF', '#E2B84F'], 58);
    await anima(e, [{ scale: 1 }, { scale: 1.16, offset: 0.35 }, { scale: 0.95, offset: 0.7 }, { scale: 1 }],
      { duration: 460, easing: 'ease-out' });
  }

  async function caminar(i) {
    bocadillo.classList.remove('visible');
    const lista = puntosDe[i];
    const cada = lista.length > 6 ? 2 : 1;
    const paradas = [...lista.filter((_, j) => j % cada === cada - 1).map((p) => ({ x: p.x, y: p.y + 4 })), pies(i + 1)];
    let desde = pies(i);
    for (const p of paradas) {
      const dist = Math.hypot(p.x - desde.x, p.y - desde.y);
      enfocar(p.y);
      await saltar(desde, p, Math.max(10, Math.min(70, dist * 0.42)), Math.max(200, Math.min(560, 150 + dist * 1.6)));
      desde = p;
    }
  }

  /** Un único salto largo del hito [i] al siguiente (cuando se cuentan varios módulos de golpe). */
  async function saltarHito(i) {
    bocadillo.classList.remove('visible');
    const desde = pies(i), hasta = pies(i + 1);
    const dist = Math.hypot(hasta.x - desde.x, hasta.y - desde.y);
    enfocar(hasta.y);
    await saltar(desde, hasta, Math.max(40, Math.min(110, dist * 0.38)), Math.max(380, Math.min(720, 260 + dist * 1.3)));
  }

  async function desbloquear(k) {
    if (k === N) return desbloquearMeta();
    const el = hitosEl[k].e;
    const candado = el.querySelector('.candado');
    const caida = anima(candado, [
      { transform: 'translate(0,0) rotate(0deg)', opacity: 1 },
      { transform: 'translate(10px,-26px) rotate(28deg)', opacity: 1, offset: 0.45 },
      { transform: 'translate(22px,30px) rotate(70deg)', opacity: 0 },
    ], { duration: 520, easing: 'ease-in' });
    await espera(160);
    if (k === N) pintarMeta(); else pintarHito(k);
    const r = el.querySelector('.relleno');
    anima(r, [{ scale: 0 }, { scale: 1.08, offset: 0.7 }, { scale: 1 }], { duration: 420, easing: 'ease-out' });
    anima(el.querySelector('.ic'), [{ scale: 0, rotate: '-30deg' }, { scale: 1.25, rotate: '6deg', offset: 0.65 }, { scale: 1, rotate: '0deg' }],
      { duration: 460, easing: 'ease-out', delay: 120, fill: 'backwards' });
    await caida;
  }

  /** El logro: cae el candado, el corazón pasa de gris a color (transición en CSS), empieza a
   *  latir y salen el ritmo y las chispas. */
  async function desbloquearMeta() {
    const candado = meta.querySelector('.meta-candado');
    anima(candado, [
      { transform: 'translate(0,0) rotate(0deg)', opacity: 1 },
      { transform: 'translate(12px,-30px) rotate(28deg)', opacity: 1, offset: 0.45 },
      { transform: 'translate(26px,34px) rotate(70deg)', opacity: 0 },
    ], { duration: 560, easing: 'ease-in' });
    await espera(200);
    pintarMeta();
    anima(metaRitmo, [{ scale: 0, opacity: 0 }, { scale: 1.15, opacity: 1, offset: 0.65 }, { scale: 1, opacity: 1 }],
      { duration: 460, easing: 'ease-out', delay: 380, fill: 'backwards' });
    chispas(hitos[N].x, hitos[N].y, 18, ['#E2B84F', '#E8A598', '#7CA3C9', '#8BA888', '#FFFFFF'], 104);
    await anima(meta, [{ scale: 1 }, { scale: 1.14, offset: 0.4 }, { scale: 0.96, offset: 0.75 }, { scale: 1 }],
      { duration: 620, easing: 'ease-out' });
  }

  function aparecerBocadillo() {
    pintarBocadillo();
    return anima(bocadillo, [{ scale: 0.4, opacity: 0 }, { scale: 1.1, opacity: 1, offset: 0.65 }, { scale: 1, opacity: 1 }],
      { duration: 340, easing: 'ease-out' });
  }

  /** Al entrar: un barrido corto que deja a Latido en el centro. Empieza una pantalla por debajo
   *  y sube (el recorrido se sube); si abajo no hay sitio, baja desde arriba. Se corta si se
   *  toca la pantalla, y con «reducir movimiento» se coloca sin más. */
  let barriendo = false;
  let ultimoBarrido = -1e9;
  function barrido() {
    ultimoBarrido = performance.now();
    const p = pies(actual());
    const propio = scroller && scroller.scrollHeight > scroller.clientHeight + 2;
    const alto = propio ? scroller.clientHeight : window.innerHeight;
    const base = propio
      ? ruta.getBoundingClientRect().top - scroller.getBoundingClientRect().top + scroller.scrollTop
      : ruta.getBoundingClientRect().top + window.scrollY;
    const max = propio
      ? scroller.scrollHeight - scroller.clientHeight
      : document.documentElement.scrollHeight - window.innerHeight;
    const ir = (v) => { if (propio) scroller.scrollTop = v; else window.scrollTo(0, v); };
    const objetivo = Math.max(0, Math.min(max, base + p.y - 18 - alto * 0.5));
    let inicio = Math.min(max, objetivo + alto * 0.8);
    if (inicio - objetivo < alto * 0.3) inicio = Math.max(0, objetivo - alto * 0.8);
    if (reducido() || Math.abs(inicio - objetivo) < 4) { ir(objetivo); return Promise.resolve(); }
    ir(inicio);
    barriendo = true;
    return new Promise((fin) => {
      const ok = () => { barriendo = false; fin(); };
      let cortado = false;
      const blanco = propio ? scroller : window;
      const cortar = () => { cortado = true; };
      blanco.addEventListener('touchstart', cortar, { passive: true, once: true });
      blanco.addEventListener('wheel', cortar, { passive: true, once: true });
      const t0 = performance.now();
      const dur = 850;
      const paso = (ahora) => {
        if (cortado) { ok(); return; }
        const f = Math.min(1, (ahora - t0) / dur);
        ir(inicio + (objetivo - inicio) * (1 - (1 - f) ** 3));
        if (f < 1) requestAnimationFrame(paso);
        else { blanco.removeEventListener('touchstart', cortar); blanco.removeEventListener('wheel', cortar); ok(); }
      };
      requestAnimationFrame(paso);
    });
  }

  /* ── El cuento: de lo visto a lo de ahora ── */

  let animando = false;

  async function contar(entrando) {
    animando = true;
    if (entrando) {
      await barrido();
      await espera(220);
    } else {
      enfocar(hitos[actual()].y, false);
      await espera(420);
    }
    // Varios módulos terminados de golpe: para no eternizarse, los puntos se encienden en una ola
    // y el corazón salta de hito en hito sin pararse en cada punto.
    const deGolpe = ahora.filter((v, i) => v > H[i] && v >= total[i]).length >= 2;
    for (let i = 0; i < N; i++) {
      if (ahora[i] <= H[i]) continue;
      enfocar(hitos[i].y);
      const desde = encendidos(i, H[i]);
      const hasta = encendidos(i, ahora[i]);
      H[i] = ahora[i];
      if (deGolpe) {
        for (let j = desde; j < hasta; j++) setTimeout(() => encenderPunto(i, j), (j - desde) * 24);
        await espera(Math.min(280, (hasta - desde) * 24 + 60));
      } else {
        for (let j = desde; j < hasta; j++) {
          encenderPunto(i, j);
          await espera(Math.max(55, 420 / (hasta - desde)));
        }
      }
      if (terminado(i)) {
        bocadillo.classList.remove('visible');
        await espera(deGolpe ? 60 : 120);
        await sellar(i);
        pintarCabecera();
        await (deGolpe ? saltarHito(i) : caminar(i));
        await desbloquear(i + 1);
        if (i + 1 < N) pintarHito(i + 1);
      } else {
        pintarHito(i);
        await botecito();
      }
    }
    pintarMeta();
    pintarCabecera();
    await aparecerBocadillo();
    animando = false;
  }

  /* ── La salida: el corazón que late (Lottie) ── */

  let vigia = null;
  let reloj = null;
  let quietoTras = null;
  let parado = false;
  let alDeslizar = null;
  let deslizable = null;

  /* Lottie solo trabaja al cargar: pinta una vez los 20 dibujos del latido, se guardan como
     lienzos y se libera. A partir de ahí cada fotograma es copiar un dibujo ya hecho, con un reloj
     corriente a 24 por segundo (20 dibujos en 0,83 s = 72 lpm). Mientras se desliza el mapa, el
     corazón se queda quieto, para que el scroll no tenga que compartir nada con él. Antes, en SVG y
     luego en un lienzo redibujado en cada fotograma, la parte de arriba iba a tirones al
     deslizar en el móvil. */
  function montarCorazon() {
    const caja = nodo.querySelector('.salida-lottie');
    if (!caja || !window.lottie) return; // sin la librería queda el medallón vacío
    fetch('corazon-lubdub.json')
      .then((r) => r.json())
      .then((datos) => {
        if (!nodo.isConnected) return;
        const capa = document.createElement('div');
        capa.className = 'salida-anim';
        caja.append(capa);
        const anim = window.lottie.loadAnimation({
          container: capa, renderer: 'canvas', loop: false, autoplay: false, animationData: datos,
          rendererSettings: { dpr: Math.min(window.devicePixelRatio || 1, 2), clearCanvas: true, preserveAspectRatio: 'xMidYMid meet' },
        });
        const fuente = capa.querySelector('canvas');
        const total = anim.totalFrames;
        if (!fuente || !total) { anim.destroy(); capa.remove(); return; }
        const w = fuente.width;
        const h = fuente.height;
        const k = w / (fuente.clientWidth || w);
        const dibujos = [];
        for (let f = 0; f < total; f++) {
          anim.goToAndStop(f, true);
          const copia = document.createElement('canvas');
          copia.width = w;
          copia.height = h;
          copia.getContext('2d').drawImage(fuente, 0, 0);
          dibujos.push(copia);
        }
        anim.destroy();
        capa.remove();

        const fondo = document.createElement('canvas');
        const vivo = document.createElement('canvas');
        fondo.width = vivo.width = w;
        fondo.height = vivo.height = h;
        caja.append(fondo, vivo);
        pegatina(fondo, dibujos, k);
        const ctx = vivo.getContext('2d');
        const pintar = (i) => { ctx.clearRect(0, 0, w, h); ctx.drawImage(dibujos[i], 0, 0); };
        pintar(0);
        if (reducido()) return;

        let i = 0;
        const paso = () => {
          reloj = setTimeout(paso, 1000 / 24);
          if (parado) return;
          i = (i + 1) % total;
          pintar(i);
        };
        let visible = false;
        const latir = (si) => {
          clearTimeout(reloj);
          reloj = si && metaViva ? setTimeout(paso, 1000 / 24) : null;
          // Bloqueada, se queda en el primer dibujo (y en gris, por CSS).
          if (!metaViva) { i = 0; pintar(0); }
        };
        latirMeta = (si) => latir(si && visible);
        // Quieto mientras se desliza; vuelve a latir un momento después de parar.
        deslizable = scroller && scroller.scrollHeight > scroller.clientHeight + 2 ? scroller : window;
        alDeslizar = () => {
          parado = true;
          clearTimeout(quietoTras);
          quietoTras = setTimeout(() => { parado = false; }, 180);
        };
        deslizable.addEventListener('scroll', alDeslizar, { passive: true });
        // Solo late mientras se ve: fuera de pantalla no gasta batería.
        if ('IntersectionObserver' in window) {
          vigia = new IntersectionObserver(([e]) => { visible = e.isIntersecting; latir(visible); },
            { root: deslizable === window ? null : deslizable });
          vigia.observe(caja);
        } else {
          visible = true;
          latir(true);
        }
      })
      .catch(() => {});
  }

  /** La pegatina de detrás, pintada una sola vez: la silueta de todos los dibujos juntos, en
   *  blanco y con el borde y la sombra dura de tinta. El corazón late encima sin ningún filtro. */
  function pegatina(fondo, dibujos, k) {
    const w = fondo.width;
    const h = fondo.height;
    const union = document.createElement('canvas');
    union.width = w;
    union.height = h;
    const u = union.getContext('2d');
    for (const d of dibujos) u.drawImage(d, 0, 0);
    u.globalCompositeOperation = 'source-in';
    u.fillStyle = '#fff';
    u.fillRect(0, 0, w, h);
    const g = fondo.getContext('2d');
    const b = 2.5 * k;
    g.filter = `drop-shadow(${b}px 0 0 #fff) drop-shadow(${-b}px 0 0 #fff) drop-shadow(0 ${b}px 0 #fff) `
      + `drop-shadow(0 ${-b}px 0 #fff) drop-shadow(0 ${3 * k}px 0 rgba(44,62,80,.85))`;
    g.drawImage(union, 0, 0);
  }

  /** Los adornos flotan solo mientras se ven: fuera de pantalla no gastan. */
  let vigiaDecos = null;
  function vigilarDecos() {
    const decos = ruta.querySelectorAll('.deco');
    if (!('IntersectionObserver' in window) || reducido()) return;
    vigiaDecos = new IntersectionObserver((entradas) => {
      for (const e of entradas) e.target.classList.toggle('viva', e.isIntersecting);
    }, { root: scroller && scroller.scrollHeight > scroller.clientHeight + 2 ? scroller : null, rootMargin: '60px 0px' });
    decos.forEach((d) => vigiaDecos.observe(d));
  }

  /** Al salir del mapa: que no siga latiendo en un nodo que ya no está. */
  function destruir() {
    vigiaDecos?.disconnect();
    vigiaDecos = null;
    vigia?.disconnect();
    vigia = null;
    clearTimeout(reloj);
    reloj = null;
    clearTimeout(quietoTras);
    if (alDeslizar && deslizable) deslizable.removeEventListener('scroll', alDeslizar);
    alDeslizar = null;
  }

  /** Lo que se puede dejar listo aunque el mapa aún no se vea (precarga de la app): el corazón y
   *  los vigías de los adornos. */
  let preparado = false;
  function preparar() {
    if (preparado) return;
    preparado = true;
    montarCorazon();
    vigilarDecos();
  }

  /** Ya a la vista. [entrando]: se acaba de entrar en la Academia (no se vuelve de una lección),
   *  así que va el barrido que deja a Latido en el centro. */
  let arrancado = false;
  function arrancar({ entrando = false } = {}) {
    preparar();
    arrancado = true;
    guardarVisto(modulos, ahora);
    if (!hay || reducido()) {
      for (let i = 0; i < N; i++) H[i] = ahora[i];
      pintarTodo();
      if (entrando) barrido(); else enfocar(hitos[actual()].y, false);
      return;
    }
    contar(entrando);
  }

  /** La página vuelve a verse con el mapa ya puesto (la app la guarda al salir y la enseña al
   *  volver a entrar): otro barrido hasta Latido. */
  function reaparecer() {
    // Una sola vez por entrada: ni con otro barrido en marcha ni justo después de uno (la app
    // recoloca la vista al acabar la transición y la página «reaparece» un instante).
    if (!arrancado || animando || barriendo || performance.now() - ultimoBarrido < 2500) return;
    barrido();
  }

  return { nodo, preparar, arrancar, reaparecer, destruir };
}
