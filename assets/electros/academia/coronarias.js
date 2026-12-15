/* ════════════════════════════════════════════════════════════════════════
   MIRElectro Academia — coronarias.js
   El corazón por fuera, con sus coronarias, para localizar el infarto.

   Anatomía (dominancia derecha, ~85 % de la población):
   · Coronaria derecha (CD): nace del seno aórtico derecho, baja por el surco
     AV derecho entre aurícula y ventrículo derechos, da la marginal aguda al
     VD, rodea el borde inferior y en la cruz da la descendente posterior
     (DP), que riega la cara inferior y el tercio inferior del tabique.
   · Tronco común izquierdo: se divide en
     – descendente anterior (DA), por el surco interventricular anterior
       hasta la punta, con diagonales (cara anterior y anterolateral) y
       septales (dos tercios anteriores del tabique);
     – circunfleja (Cx), por el surco AV izquierdo, con obtusas marginales
       hacia la cara lateral y la posterolateral.
   Dos vistas: anterior (esternocostal) y posteroinferior (diafragmática),
   con un giro del corazón entre ellas.

   La sangre corre por las arterias. En un infarto, un trombo corta el flujo
   en el sitio típico de la oclusión: la arteria queda gris más allá y su
   territorio se oscurece.
═══════════════════════════════════════════════════════════════════════════ */

const NS = 'http://www.w3.org/2000/svg';

/* Catmull-Rom → Bézier. */
function curva(p, cerrada = true) {
  const n = p.length;
  let d = `M${p[0][0]} ${p[0][1]}`;
  const lim = cerrada ? n : n - 1;
  for (let i = 0; i < lim; i++) {
    const p0 = cerrada ? p[(i - 1 + n) % n] : p[Math.max(0, i - 1)];
    const p1 = p[i], p2 = p[(i + 1) % n];
    const p3 = cerrada ? p[(i + 2) % n] : p[Math.min(n - 1, i + 2)];
    d += ` C${(p1[0] + (p2[0] - p0[0]) / 6).toFixed(1)} ${(p1[1] + (p2[1] - p0[1]) / 6).toFixed(1)} ${(p2[0] - (p3[0] - p1[0]) / 6).toFixed(1)} ${(p2[1] - (p3[1] - p1[1]) / 6).toFixed(1)} ${p2[0]} ${p2[1]}`;
  }
  return cerrada ? d + ' Z' : d;
}

/* ── Vista anterior (marco 200 × 220; la punta, abajo a la derecha del dibujo) ── */
const ANT = {
  silueta: curva([[62, 58], [46, 72], [36, 96], [34, 122], [42, 148], [58, 172], [84, 191], [116, 204], [146, 210], [162, 200], [174, 178], [181, 150], [181, 120], [173, 96], [161, 82], [150, 73], [136, 75], [120, 81], [100, 81], [84, 75], [72, 62]]),
  auriculaD: curva([[62, 58], [46, 72], [36, 96], [34, 122], [42, 146], [54, 150], [56, 120], [64, 96], [80, 82], [84, 75], [72, 62]]),
  orejuelaI: curva([[150, 73], [164, 70], [172, 80], [168, 92], [156, 92], [148, 84]]),
  aorta: 'M84 80 L82 40 C82 22 96 14 112 14 C128 14 140 22 142 36 L142 50 L132 50 L132 38 C130 30 122 26 112 26 C102 26 94 32 94 42 L96 80 Z',
  // Tronco pulmonar: sale del infundíbulo del VD, delante y a la izquierda de la aorta, y se bifurca.
  pulmonar: 'M104 86 C104 72 106 60 112 50 C116 44 124 42 132 44 C140 42 150 44 156 50 L152 56 C146 52 140 52 136 54 C130 60 126 70 126 86 Z',
  cava: 'M48 64 L46 10 L64 10 L66 60 Z',
  vasos: {
    cd: { d: 'M90 82 C76 90 66 104 58 124 C52 142 52 160 60 176 C64 184 70 190 76 194', sale: 0.22 },          // CD por el surco AV derecho
    marg: { d: 'M58 150 C70 162 86 172 104 178', padre: 'cd', en: 0.62 },                                       // marginal aguda (VD)
    tci: { d: 'M120 82 C126 82 132 84 136 86', sale: 0 },                                                       // tronco común
    da: { d: 'M136 86 C134 104 134 124 138 146 C141 166 145 188 150 208', padre: 'tci', en: 1 },                // descendente anterior
    d1: { d: 'M135 108 C146 116 158 124 170 132', padre: 'da', en: 0.2 },
    d2: { d: 'M137 142 C148 150 160 160 170 168', padre: 'da', en: 0.5 },
    cx: { d: 'M136 86 C148 88 162 92 172 100 C177 104 180 110 181 116', padre: 'tci', en: 1 },                  // circunfleja
    om: { d: 'M176 104 C181 120 182 136 180 152', padre: 'cx', en: 0.78 },                                      // obtusa marginal
  },
  septales: 'M134 98 l-7 4 M134 112 l-7 4 M134 126 l-7 4',
  /* Territorios que se ven por delante. */
  zonas: {
    anterior: curva([[136, 88], [160, 96], [172, 126], [168, 164], [156, 196], [146, 208], [140, 180], [134, 140], [132, 104]]),
    septal: curva([[126, 86], [140, 86], [142, 128], [144, 160], [134, 160], [128, 126]]),
    lateral: curva([[164, 86], [176, 100], [182, 128], [181, 156], [174, 180], [166, 160], [170, 128], [164, 100]]),
    vd: curva([[90, 84], [122, 84], [130, 120], [138, 170], [132, 200], [108, 198], [80, 188], [62, 170], [58, 146], [62, 116], [74, 94]]),
  },
};

/* ── Vista posteroinferior (el corazón girado: ahora la punta queda abajo a la izquierda) ── */
const POS = {
  silueta: curva([[138, 58], [154, 72], [164, 96], [166, 122], [158, 148], [142, 172], [116, 191], [84, 204], [54, 210], [38, 200], [26, 178], [19, 150], [19, 120], [27, 96], [39, 82], [52, 70], [70, 62], [96, 58], [120, 56]]),
  auriculas: curva([[39, 82], [52, 70], [70, 62], [96, 58], [120, 56], [138, 58], [154, 72], [164, 96], [150, 100], [120, 98], [90, 100], [60, 100], [36, 98]]),
  venasPulm: 'M58 70 l-14 -10 M66 64 l-6 -16 M88 60 l-2 -16 M100 58 l4 -14',
  cavaInf: 'M146 96 C150 104 150 114 146 120 L162 118 C164 110 162 100 156 94 Z',
  vasos: {
    cd: { d: 'M165 112 C162 104 156 101 148 100 C136 100 122 100 112 102', sale: 0 },                          // CD rodeando hasta la cruz
    dp: { d: 'M112 102 C104 124 92 150 76 174 C68 186 60 198 54 208', padre: 'cd', en: 1 },                    // descendente posterior
    pl: { d: 'M112 102 C100 104 88 108 76 116', padre: 'cd', en: 1 },                                           // posterolateral de la CD
    cx: { d: 'M21 112 C27 105 38 100 54 100 C66 100 76 100 86 101', sale: 0 },                                  // final de la Cx
    olp: { d: 'M44 102 C38 120 34 140 34 158', padre: 'cx', en: 0.3 },                                         // marginal posterolateral
  },
  seno: 'M40 104 C70 104 100 104 140 104',
  zonas: {
    inferior: curva([[112, 104], [150, 104], [158, 130], [144, 160], [118, 184], [90, 200], [60, 208], [74, 176], [96, 140]]),
    posterior: curva([[30, 104], [80, 104], [100, 106], [92, 130], [70, 150], [44, 158], [26, 146], [22, 122]]),
  },
};

/* Qué se ocluye en cada infarto: vista, arteria culpable, dónde está el trombo (0–1 del recorrido)
   y qué zona se oscurece. Para «cara» sin trombo se enciende la arteria que la riega. */
export const INFARTOS = {
  inferior: { vista: 'pos', arteria: 'cd', trombo: 0.25, zona: 'inferior', ramas: ['cd', 'dp'], nombre: 'Coronaria derecha' },
  posterior: { vista: 'pos', arteria: 'cx', trombo: 0.25, zona: 'posterior', ramas: ['cx', 'olp'], nombre: 'Circunfleja' },
  septal: { vista: 'ant', arteria: 'da', trombo: 0.06, zona: 'septal', ramas: ['tci', 'da'], nombre: 'Descendente anterior' },
  anterior: { vista: 'ant', arteria: 'da', trombo: 0.3, zona: 'anterior', ramas: ['tci', 'da', 'd1', 'd2'], nombre: 'Descendente anterior' },
  lateral: { vista: 'ant', arteria: 'cx', trombo: 0.25, zona: 'lateral', ramas: ['tci', 'cx', 'om'], nombre: 'Circunfleja' },
  vd: { vista: 'ant', arteria: 'cd', trombo: 0.12, zona: 'vd', ramas: ['cd', 'marg'], nombre: 'Coronaria derecha proximal' },
};

let _n = 0;

function caraSVG(V, id, vista) {
  const arterias = Object.entries(V.vasos).map(([k, v]) =>
    `<path class="cc-art-borde" d="${v.d}"/><path class="cc-art" data-a="${k}" d="${v.d}"/><path class="cc-art-gris" data-g="${k}" d="${v.d}"/>`).join('');
  const zonas = Object.entries(V.zonas).map(([k, d]) => `<path class="cc-zona" data-z="${k}" d="${d}"/>`).join('');
  const extra = vista === 'ant'
    ? `<path class="cc-vena" d="${V.cava}"/><path class="cc-arteria-gr" d="${V.aorta}"/>
       <path class="cc-aur" d="${V.auriculaD}"/><path class="cc-aur" d="${V.orejuelaI}"/><path class="cc-pulmonar" d="${V.pulmonar}"/>`
    : `<path class="cc-aur" d="${V.auriculas}"/><path class="cc-venita" d="${V.venasPulm}"/><path class="cc-vena" d="${V.cavaInf}"/>`;
  return `<svg viewBox="0 0 200 220" class="cc-svg cc-${vista}" xmlns="${NS}">
    <defs><radialGradient id="${id}-luz" cx="38%" cy="34%" r="70%"><stop offset="0" stop-color="#F6CFC4"/><stop offset=".55" stop-color="#E9A99B"/><stop offset="1" stop-color="#C9796B"/></radialGradient>
      <clipPath id="${id}-clip"><path d="${V.silueta}"/></clipPath></defs>
    ${vista === 'ant' ? `<path class="cc-vena" d="${V.cava}"/><path class="cc-arteria-gr" d="${V.aorta}"/>` : ''}
    <path class="cc-silueta" d="${V.silueta}" fill="url(#${id}-luz)"/>
    <g clip-path="url(#${id}-clip)">${zonas}</g>
    ${vista === 'ant' ? `<path class="cc-aur" d="${V.auriculaD}"/><path class="cc-aur" d="${V.orejuelaI}"/><path class="cc-pulmonar" d="${V.pulmonar}"/>` : extra}
    ${vista === 'ant' ? `<path class="cc-septal" d="${V.septales}"/>` : `<path class="cc-seno" d="${V.seno}"/>`}
    <g class="cc-arterias">${arterias}</g>
    <g class="cc-gotas"></g>
    <g class="cc-trombo" opacity="0"><circle r="6.5" class="cc-trombo-halo"/><circle r="4" class="cc-trombo-n"/></g>
    <text class="cc-vista" x="100" y="216">${vista === 'ant' ? 'vista anterior' : 'vista posteroinferior'}</text>
  </svg>`;
}

export class CorazonCoronario {
  constructor(contenedor) {
    const id = `cc${++_n}`;
    contenedor.innerHTML = `<div class="cc-marco"><div class="cc-giro">
      <div class="cc-cara cc-delante">${caraSVG(ANT, id + 'a', 'ant')}</div>
      <div class="cc-cara cc-detras">${caraSVG(POS, id + 'p', 'pos')}</div></div></div>`;
    this.giro = contenedor.querySelector('.cc-giro');
    this.svgs = { ant: contenedor.querySelector('.cc-delante svg'), pos: contenedor.querySelector('.cc-detras svg') };
    this.vasos = { ant: ANT.vasos, pos: POS.vasos };
    this.vista = 'ant';
    this.estado = null;
    // Gotas de sangre: unas pocas por arteria, recorriendo el vaso.
    this.gotas = { ant: [], pos: [] };
    for (const v of ['ant', 'pos']) {
      const g = this.svgs[v].querySelector('.cc-gotas');
      for (const [k] of Object.entries(this.vasos[v])) {
        const p = this.svgs[v].querySelector(`.cc-art[data-a="${k}"]`);
        const L = p.getTotalLength();
        const n = Math.max(2, Math.round(L / 26));
        for (let i = 0; i < n; i++) {
          const c = document.createElementNS(NS, 'circle');
          c.setAttribute('r', '1.5'); c.setAttribute('class', 'cc-gota');
          g.appendChild(c);
          this.gotas[v].push({ k, p, L, s: i / n, c });
        }
      }
      this.svgs[v].querySelectorAll('.cc-art-gris').forEach((p) => { const L = p.getTotalLength(); p.style.strokeDasharray = `${L} ${L}`; p.style.strokeDashoffset = `${L}`; });
    }
    this.vivo = false;
  }

  start() {
    if (this.vivo) return;
    this.vivo = true;
    let prev = performance.now();
    const paso = (ahora) => {
      if (!this.vivo) return;
      const dt = Math.min(50, ahora - prev); prev = ahora;
      // Flujo coronario sobre todo en diástole: late con el corazón (~75 lpm).
      const fase = (ahora / 800) % 1;
      const empuje = fase > 0.35 ? 1 : 0.25;
      this._mover(dt * empuje);
      requestAnimationFrame(paso);
    };
    requestAnimationFrame(paso);
  }
  stop() { this.vivo = false; }

  /* Las gotas avanzan; si su arteria está ocluida, se paran (y desaparecen) pasado el trombo. */
  _mover(dt) {
    const v = this.vista;
    const e = this.estado;
    for (const g of this.gotas[v]) {
      let limite = 1;
      if (e && e.trombo != null && INFARTOS[e.cara].vista === v) {
        const inf = INFARTOS[e.cara];
        if (g.k === inf.arteria) limite = inf.trombo;
        else if (this._ramaDe(v, g.k) === inf.arteria && this._enRama(v, g.k) > inf.trombo) limite = 0;
      }
      g.s += dt * 0.00032 * (220 / g.L);
      if (g.s > 1) g.s -= 1;
      const visible = g.s <= limite;
      g.c.style.opacity = visible ? '1' : '0';
      if (visible) { const pt = g.p.getPointAtLength(g.s * g.L); g.c.setAttribute('cx', pt.x.toFixed(1)); g.c.setAttribute('cy', pt.y.toFixed(1)); }
    }
  }
  _ramaDe(v, k) { return this.vasos[v][k].padre || null; }
  _enRama(v, k) { return this.vasos[v][k].en ?? 0; }

  /** Gira a la vista que toque (sin animación si [rapido]). */
  girar(vista, rapido = false) {
    this.vista = vista;
    this.giro.classList.toggle('sin-trans', rapido);
    this.giro.classList.toggle('girado', vista === 'pos');
  }

  /**
   * Enseña una cara. [modo]: 'riego' enciende la arteria que la irriga; 'infarto' pone el trombo,
   * apaga la arteria más allá y oscurece el territorio; null deja el corazón sano.
   */
  mostrar(cara, modo = 'riego', rapido = false) {
    for (const v of ['ant', 'pos']) {
      const s = this.svgs[v];
      s.querySelectorAll('.cc-zona').forEach((z) => z.classList.remove('riego', 'infarto'));
      s.querySelectorAll('.cc-art').forEach((a) => a.classList.remove('sola', 'apagada'));
      s.querySelectorAll('.cc-art-gris').forEach((a) => { const L = a.getTotalLength(); a.style.strokeDashoffset = `${L}`; });
      s.querySelector('.cc-trombo').setAttribute('opacity', '0');
      s.classList.toggle('foco', !!cara);
    }
    if (!cara) { this.estado = null; return; }
    const inf = INFARTOS[cara];
    this.girar(inf.vista, rapido);
    const s = this.svgs[inf.vista];
    const zona = s.querySelector(`.cc-zona[data-z="${inf.zona}"]`);
    if (zona) zona.classList.add(modo === 'infarto' ? 'infarto' : 'riego');
    s.querySelectorAll('.cc-art').forEach((a) => a.classList.toggle('sola', inf.ramas.includes(a.dataset.a)));
    this.estado = { cara, trombo: modo === 'infarto' ? inf.trombo : null };
    if (modo === 'infarto') {
      // Trombo y arteria gris desde ahí (y sus ramas posteriores).
      const art = s.querySelector(`.cc-art[data-a="${inf.arteria}"]`);
      const L = art.getTotalLength();
      const pt = art.getPointAtLength(L * inf.trombo);
      const t = s.querySelector('.cc-trombo');
      t.setAttribute('transform', `translate(${pt.x.toFixed(1)} ${pt.y.toFixed(1)})`);
      t.setAttribute('opacity', '1');
      const gris = s.querySelector(`.cc-art-gris[data-g="${inf.arteria}"]`);
      gris.style.strokeDashoffset = `${-L * inf.trombo}`;
      for (const [k, v] of Object.entries(this.vasos[inf.vista])) {
        if (v.padre === inf.arteria && (v.en ?? 0) > inf.trombo) {
          const g = s.querySelector(`.cc-art-gris[data-g="${k}"]`);
          g.style.strokeDashoffset = '0';
        }
      }
    }
  }
}
