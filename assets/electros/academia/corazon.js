/* ════════════════════════════════════════════════════════════════════════
   MIRElectro Academia — corazon.js
   Corazón en lienzo (canvas) con la activación CALCULADA, no dibujada:
   la onda se propaga por una rejilla del músculo con la velocidad de cada
   tejido (camino más rápido, Dijkstra), así que los frentes se doblan
   alrededor de las cavidades como en los mapas de activación reales.

   Fisiología (fuentes en corazon.js y en PHASES de ecgmini.js):
   · Aurículas desde el nodo SA a 0,8 m/s, con el haz de Bachmann y la vía
     del tabique más rápidos. Llega al nodo AV a mitad de la P.
   · Nodo AV ~60 ms; His-Purkinje dentro del PR; los puntos de salida del
     Purkinje y su orden siguen a Durrer (1970): tabique y zonas paraseptales
     del VI primero, el VD 5–10 ms después.
   · Músculo ventricular a 0,5 m/s; capa subendocárdica con Purkinje a
     1,5 m/s salvo en la base (que no tiene): de dentro afuera y la base, lo
     último.
   · Recuperación = activación + duración del potencial de acción, más corta
     en el epicardio y en la punta: la recuperación va de fuera adentro y la T
     sale en el sentido del QRS. En el escape ventricular, sin gradiente útil:
     se recupera en el orden en que se activó (T contraria).
   · Mecánica: válvulas AV con valvas, cuerdas tendinosas y músculos
     papilares; la base baja hacia la punta; sangre azul en el corazón
     derecho y roja en el izquierdo, que entra por las venas y sale por los
     tractos de salida.

   API compatible con CorazonVivo: update(f, ritmo), apagados(), rotular(),
   mecanico; con { tocable: true } añade zonas [data-hit] en un SVG encima.
   Acabados: 'tejido', 'neon', 'pegatina'.
═══════════════════════════════════════════════════════════════════════════ */

const NS = 'http://www.w3.org/2000/svg';
const MUNDO_W = 262, MUNDO_H = 282, DX = 11, DY = 10;
const GIRO = -8 * Math.PI / 180;
const CG = [124, 150];
const CEL = 1.5, GW = 160, GH = 175, N = GW * GH;
const PX_POR_MM = 1 / 0.46;                 // el dibujo mide ~12 cm de alto
const V = (mps) => mps * PX_POR_MM;          // m/s → px/ms

/* ── Geometría (marco vertical 240×262; luego se gira 8°) ─────────────── */
const anillo = (x) => 132.8 - (x - 40) * 0.0369;     // plano AV, algo inclinado
/* Silueta única (el surco AV es una leve cintura) y cavidades derecha e izquierda: cada aurícula
   comunica con su ventrículo por el orificio de la válvula. Aurículas y ventrículos solo quedan
   separados por el anillo fibroso, que no conduce. */
const GEO = {
  corazon: [[44, 126], [38, 111], [39, 95], [46, 81], [56, 73], [80, 70], [96, 64], [110, 66], [121, 71], [138, 62], [162, 57], [185, 61], [201, 71], [209, 90], [208, 110], [205, 124], [207, 133], [210, 156], [209, 183], [201, 209], [187, 231], [169, 245], [148, 251], [122, 247], [94, 235], [69, 217], [51, 197], [41, 174], [39, 152], [41, 134]],
  derecha: [[49, 124], [44, 109], [47, 92], [57, 82], [76, 78], [96, 74], [109, 79], [113, 97], [113, 125], [112, 137], [115, 158], [119, 183], [126, 206], [133, 225], [116, 231], [94, 229], [74, 214], [57, 193], [46, 166], [46, 140]],
  izquierda: [[123, 125], [123, 96], [128, 77], [146, 68], [168, 64], [188, 69], [201, 87], [202, 108], [198, 125], [195, 140], [195, 158], [192, 182], [183, 205], [170, 223], [157, 236], [148, 233], [141, 212], [135, 188], [131, 162], [131, 138]],
};
const elipse = (cx, cy, rx, ry, th, n = 14) => Array.from({ length: n }, (_, i) => {
  const a = (i / n) * Math.PI * 2;
  const x = Math.cos(a) * rx, y = Math.sin(a) * ry;
  return [+(cx + x * Math.cos(th) - y * Math.sin(th)).toFixed(1), +(cy + x * Math.sin(th) + y * Math.cos(th)).toFixed(1)];
});
const PAPILARES = [
  { pts: elipse(186, 191, 5.5, 15, -0.42), punta: [179.9, 177.3] },   // anterolateral (VI)
  { pts: elipse(153, 220, 5, 11, 0.3), punta: [156.3, 209.5] },       // posteromedial (VI)
  { pts: elipse(60, 192, 4.5, 9, 0.6), punta: [65.1, 184.6] },        // anterior (VD)
];
const BANDA_MODERADORA = [[121, 187.5], [104, 190], [86, 191.2], [66, 192], [58, 192.5], [58, 195.5], [66, 195], [86, 194.2], [104, 193], [121, 190.5]];

/* Válvulas: bisagras sobre el anillo (la tricúspide, algo más baja en el tabique), puntas
   abiertas y cerradas, y a qué papilares tiran sus cuerdas. */
const VALVAS = [
  { b: [46, anillo(46)], abierta: [53, 158], cerrada: [80, 138], cuerdas: [[65.1, 184.6]] },
  { b: [112, anillo(112) + 3], abierta: [108, 156], cerrada: [82, 138], cuerdas: [[118, 168], [65.1, 184.6]] },
  { b: [131, anillo(131)], abierta: [139, 161], cerrada: [163, 134], cuerdas: [[156.3, 209.5], [179.9, 177.3]] },
  { b: [196, anillo(196)], abierta: [190, 151], cerrada: [165, 134], cuerdas: [[179.9, 177.3]] },
];
const SEGMENTOS_ANILLO = [[37, 46], [112, 131], [196, 210]];

const CAVA = 'M55 84 L54 24 Q54 17 67 17 Q80 17 80 24 L80 80 Z';
const AORTA = 'M124 78 C122 58 124 34 142 24 C160 14 186 16 198 30 C206 40 207 58 205 80 L189 80 C190 62 190 50 185 42 C177 32 160 31 152 37 C143 44 141 60 142 78 Z';
const RAMAS = ['M146 31 L144 7 L155 6 L157 28 Z', 'M163 25 L163 4 L170 4 L170 25 Z', 'M178 27 L181 6 L188 7 L185 30 Z'];
const LUCES_RAMAS = [[149.5, 6.5, 5.5, 2], [166.5, 4, 3.5, 1.5], [184.5, 6.5, 3.5, 1.5]];
const VENAS_PULM = ['M204 80 L228 73 L230 81 L206 89 Z', 'M206 100 L231 104 L229 112 L205 108 Z'];

const SA = [64, 76.5], AV = [118, 120], FOCO_V = [201, 152];
const VIA_INTERNODAL = [[64, 76.5], [84, 73], [102, 71.5], [112, 78], [117, 96], [118, 120]];
const VIA_BACHMANN = [[64, 76.5], [96, 69], [130, 66], [160, 61], [188, 65], [204, 84]];
const HIS = [[118, 124], [121, 140]];
/* Ramas desde el final del His: puntos, salida al músculo y ms desde que empieza el His (Durrer). */
const RAMAS_CONDUCCION = [
  { pts: [[121, 140], [127, 146], [130, 158], [130, 168]], ms: 47 },                       // fibras septales
  { pts: [[121, 140], [127, 146], [129, 146]], ms: 47 },                                   // paraseptal anterior
  { pts: [[121, 140], [127, 146], [133, 176], [137, 206]], ms: 49 },                       // paraseptal posterior
  { pts: [[121, 140], [127, 146], [152, 150], [176, 168], [190, 201]], ms: 50 },           // fascículo anterior → papilar AL
  { pts: [[121, 140], [127, 146], [134, 176], [145, 210], [151, 227]], ms: 49 },           // fascículo posterior → papilar PM
  { pts: [[151, 227], [152, 241]], ms: 53, desde: 4 },
  { pts: [[176, 168], [199, 166]], ms: 54, desde: 3 },
  { pts: [[121, 140], [118, 160], [120, 182], [121, 189], [95, 191], [70, 192], [56, 196]], ms: 55 },   // rama derecha + banda moderadora
  { pts: [[121, 189], [125, 202], [131, 214]], ms: 56, desde: 7 },
];

/* ── Ciclo cardíaco (diagrama de Wiggers), en ms desde el inicio de cada ciclo ──
   Sinusal a 75 lpm (0,8 s), con el QRS empezando a 188 ms:
   · Contracción auricular (onda A del llenado) tras la P: 100–205 ms.
   · Cierre mitral (1.er ruido) ~25 ms tras el inicio del QRS; la tricúspide, ~12 ms después.
   · Contracción isovolumétrica ~55 ms: todo cerrado, el volumen NO cambia.
   · Eyección ~250 ms, rápida al principio; cierre aórtico (2.º ruido) al final de la T.
   · Relajación isovolumétrica ~80 ms; se abre la tricúspide y ~10 ms después la mitral.
   · Llenado rápido (onda E), diástasis con semicierre de las valvas, y la contracción auricular
     aporta el ~20 % final (onda A): la mitral dibuja la «M» del modo M.
   · Fracción de eyección ~60 %: no sale toda la sangre.
   · Las aurículas se llenan desde las venas mientras el ventrículo expulsa (la base baja y las
     estira) y se vacían en el llenado; las venas no tienen válvula: si la aurícula se contrae con
     la válvula cerrada (ritmo de la unión), la sangre vuelve a las venas (ondas a «en cañón»). */
const CICLOS = {
  sinusal:     { C: 800,  cierraM: 213, cierraT: 225, ejeIni: 268, ejeFin: 518, abreM: 598, abreT: 588, llenFin: 718, aIni: 100, aPico: 152, aFin: 205, patada: true },
  union:       { C: 1333, cierraM: 72,  cierraT: 84,  ejeIni: 130, ejeFin: 420, abreM: 500, abreT: 490, llenFin: 640, aIni: 62,  aPico: 112, aFin: 170, patada: false },
  ventricular: { C: 2000, cierraM: 40,  cierraT: 52,  ejeIni: 135, ejeFin: 445, abreM: 525, abreT: 515, llenFin: 670, aIni: null, patada: false },
};

const tramo = (f, a, b) => Math.max(0, Math.min(1, (f - a) / (b - a)));
const suave = (k) => k * k * (3 - 2 * k);
const desde = (t, t0, C) => (((t - t0) % C) + C) % C;

/** Vaciado del ventrículo: 0 = lleno (telediastólico), 1 = lo más vacío (telesistólico). */
function vaciado(t, c) {
  const u = desde(t, c.cierraM, c.C);
  const e0 = c.ejeIni - c.cierraM, e1 = c.ejeFin - c.cierraM, ab = c.abreM - c.cierraM, ll = c.llenFin - c.cierraM;
  if (u < e0) return 0;                                                   // isovolumétrica
  if (u < e1) return 1 - (1 - (u - e0) / (e1 - e0)) ** 2;                  // eyección
  if (u < ab) return 1;                                                    // relajación isovolumétrica
  const resto = c.patada ? 0.27 : 0.1;
  if (u < ll) return resto + (1 - resto) * (1 - (u - ab) / (ll - ab)) ** 2;   // llenado rápido (E)
  if (c.patada) {
    const k0 = desde(c.aIni, c.cierraM, c.C);
    if (u < k0) return resto - 0.05 * (u - ll) / (k0 - ll);               // diástasis
    return (resto - 0.05) * (1 - suave(Math.min(1, (u - k0) / (c.C - 8 - k0))));   // contracción auricular (A)
  }
  return resto * (1 - (u - ll) / (c.C - ll));
}
/** Tensión activa del ventrículo (la presión): sube en la isovolumétrica y cae en la relajación. */
function tension(t, c) {
  const s0 = c.cierraM - 14, pk = c.ejeIni + 0.4 * (c.ejeFin - c.ejeIni);
  const u = desde(t, s0, c.C), a = pk - s0, b = c.ejeFin - s0, d = c.abreM - s0;
  if (u < a) return 1 - (1 - u / a) ** 3;
  if (u < b) return 1 - 0.22 * (u - a) / (b - a);
  if (u < d) return 0.78 * (1 - (u - b) / (d - b)) ** 1.6;
  return 0;
}
/** Contracción auricular activa (0–1). */
function auricula(t, c) {
  if (c.aIni == null) return 0;
  const u = desde(t, c.aIni, c.C), a = c.aPico - c.aIni, b = c.aFin - c.aIni;
  if (u < a) return suave(u / a);
  if (u < b) return 1 - suave((u - a) / (b - a));
  return 0;
}
/** Apertura de una válvula AV (0 cerrada, 1 abierta del todo). */
function apertura(t, c, cierra, abre) {
  const C = c.C, u = desde(t, abre, C), abierta = desde(cierra, abre, C);
  if (u >= abierta) return 0;
  let o;
  if (u < 40) o = suave(u / 40);                                   // se abre de golpe (onda E)
  else if (u < 160) o = 1 - 0.58 * suave((u - 40) / 120);           // semicierre al frenarse el flujo
  else o = 0.42;
  if (c.patada) {
    const k0 = desde(c.aIni, abre, C), k1 = k0 + 45;
    if (u >= k0 && u < k1) o = 0.42 + 0.43 * suave((u - k0) / 45);    // se reabre con la onda A
    else if (u >= k1) o = 0.85 - 0.5 * suave(Math.min(1, (u - k1) / Math.max(1, abierta - 18 - k1)));
  } else if (u >= 160) o = 0.42 - 0.12 * (u - 160) / Math.max(1, abierta - 160);
  if (u > abierta - 18) o *= (abierta - u) / 18;                    // cierre
  return Math.max(0, Math.min(1, o));
}
const deriva = (fn, t, c) => (fn(t + 2, c) - fn(t - 2, c)) / 4;

/** Curva de contracción del latido sinusal (aurícula y tensión ventricular), para el doble trazado. */
export function contraccionSinusal(x) { const c = CICLOS.sinusal, t = x * c.C; return Math.max(0.3 * auricula(t, c), tension(t, c)); }
/** Fracción del ciclo en que empieza la sístole mecánica (justo después del QRS). */
export const INICIO_SISTOLE = (CICLOS.sinusal.cierraM - 14) / CICLOS.sinusal.C;

/* Catmull-Rom → curvas Bézier en formato de trazado SVG. */
function curva(p, cerrada = true) {
  const n = p.length;
  let d = `M${p[0][0]} ${p[0][1]}`;
  const lim = cerrada ? n : n - 1;
  for (let i = 0; i < lim; i++) {
    const p0 = cerrada ? p[(i - 1 + n) % n] : p[Math.max(0, i - 1)];
    const p1 = p[i];
    const p2 = p[(i + 1) % n];
    const p3 = cerrada ? p[(i + 2) % n] : p[Math.min(n - 1, i + 2)];
    d += ` C${(p1[0] + (p2[0] - p0[0]) / 6).toFixed(1)} ${(p1[1] + (p2[1] - p0[1]) / 6).toFixed(1)} ${(p2[0] - (p3[0] - p1[0]) / 6).toFixed(1)} ${(p2[1] - (p3[1] - p1[1]) / 6).toFixed(1)} ${p2[0]} ${p2[1]}`;
  }
  return cerrada ? d + ' Z' : d;
}

const D = {
  corazon: curva(GEO.corazon), derecha: curva(GEO.derecha), izquierda: curva(GEO.izquierda),
  papilares: PAPILARES.map((p) => curva(p.pts)), moderadora: curva(BANDA_MODERADORA),
};
/* Mitades por el plano AV, para que aurículas y ventrículos se muevan cada uno a su manera. */
// Se solapan 0,8 px para que no quede una raya en la costura.
const ARRIBA = `M-20 -20 L280 -20 L280 ${anillo(280) + 0.8} L-20 ${anillo(-20) + 0.8} Z`;
const ABAJO = `M-20 ${anillo(-20) - 0.8} L280 ${anillo(280) - 0.8} L280 300 L-20 300 Z`;

/* ── Rejilla y campos (se calculan una vez y se comparten entre corazones) ─ */
class Monton {
  constructor() { this.i = []; this.k = []; }
  get size() { return this.i.length; }
  push(i, k) {
    const a = this.i, b = this.k; a.push(i); b.push(k);
    let n = a.length - 1;
    while (n > 0) { const p = (n - 1) >> 1; if (b[p] <= b[n]) break; [a[p], a[n]] = [a[n], a[p]]; [b[p], b[n]] = [b[n], b[p]]; n = p; }
  }
  pop() {
    const a = this.i, b = this.k; const ri = a[0], rk = b[0];
    const li = a.pop(), lk = b.pop();
    if (a.length) {
      a[0] = li; b[0] = lk; let n = 0;
      for (;;) {
        const l = 2 * n + 1, r = l + 1; let m = n;
        if (l < a.length && b[l] < b[m]) m = l;
        if (r < a.length && b[r] < b[m]) m = r;
        if (m === n) break;
        [a[m], a[n]] = [a[n], a[m]]; [b[m], b[n]] = [b[n], b[m]]; n = m;
      }
    }
    return [ri, rk];
  }
}
const VECINOS = [[1, 0, 1], [-1, 0, 1], [0, 1, 1], [0, -1, 1], [1, 1, 1.4142], [1, -1, 1.4142], [-1, 1, 1.4142], [-1, -1, 1.4142]];

function propaga(tejido, vel, fuentes) {
  const T = new Float32Array(N).fill(Infinity);
  const h = new Monton();
  for (const [i, t] of fuentes) if (i >= 0 && t < T[i]) { T[i] = t; h.push(i, t); }
  while (h.size) {
    const [i, t] = h.pop();
    if (t > T[i] + 1e-3) continue;   // T es Float32: sin tolerancia, el redondeo descartaba casi todo
    const x = i % GW, y = (i / GW) | 0;
    for (const [dx, dy, d] of VECINOS) {
      const nx = x + dx, ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= GW || ny >= GH) continue;
      const j = ny * GW + nx;
      if (!tejido[j]) continue;
      const nt = t + d * CEL * 0.5 * (1 / vel[i] + 1 / vel[j]);
      if (nt < T[j]) { T[j] = nt; h.push(j, nt); }
    }
  }
  return T;
}

function rellena(ds, umbral = 110) {
  const c = document.createElement('canvas');
  c.width = GW; c.height = GH;
  const x = c.getContext('2d');
  x.scale(1 / CEL, 1 / CEL);
  x.fillStyle = '#000';
  for (const d of [].concat(ds)) x.fill(new Path2D(d));
  const px = x.getImageData(0, 0, GW, GH).data;
  const m = new Uint8Array(N);
  for (let i = 0; i < N; i++) m[i] = px[i * 4 + 3] > umbral ? 1 : 0;
  return m;
}

function celda(tejido, [px, py]) {
  const cx = Math.round(px / CEL - 0.5), cy = Math.round(py / CEL - 0.5);
  for (let r = 0; r < 8; r++) {
    for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
      const x = cx + dx, y = cy + dy;
      if (x >= 0 && y >= 0 && x < GW && y < GH && tejido[y * GW + x]) return y * GW + x;
    }
  }
  return -1;
}

function densifica(pts, paso = 3) {
  const out = [pts[0]];
  for (let i = 1; i < pts.length; i++) {
    const [a, b] = [pts[i - 1], pts[i]];
    const n = Math.max(1, Math.ceil(Math.hypot(b[0] - a[0], b[1] - a[1]) / paso));
    for (let k = 1; k <= n; k++) out.push([a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n]);
  }
  return out;
}

let MODELO = null;
function modelo() {
  if (MODELO) return MODELO;
  const fuera = (m) => { const r = new Uint8Array(N); for (let i = 0; i < N; i++) r[i] = m[i] ? 0 : 1; return r; };
  const exter = rellena(D.corazon);
  const cavs = rellena([D.derecha, D.izquierda], 200);
  const pap = rellena([...D.papilares, D.moderadora]);
  const mA = new Uint8Array(N), mV = new Uint8Array(N), cav = new Uint8Array(N);
  for (let i = 0; i < N; i++) {
    const x = (i % GW) * CEL + CEL / 2, y = ((i / GW) | 0) * CEL + CEL / 2;
    const ya = anillo(x);
    const musculo = exter[i] && !cavs[i];
    // El anillo fibroso (±2 px del plano AV) no conduce: aísla aurículas de ventrículos.
    mA[i] = musculo && y < ya - 2 ? 1 : 0;
    mV[i] = (musculo && y > ya + 2) || (pap[i] && y > ya + 2) ? 1 : 0;
    cav[i] = cavs[i] && !pap[i] ? 1 : 0;
  }
  const ext = fuera(exter);
  // Distancias al endocardio (cavidad) y al epicardio (fuera, sin contar el plano AV).
  const uno = new Float32Array(N).fill(1);
  const bordes = (m, vecino, cond = () => true) => {
    const f = [];
    for (let i = 0; i < N; i++) {
      if (!m[i] || !cond(i)) continue;
      const x = i % GW, y = (i / GW) | 0;
      for (const [dx, dy] of VECINOS) {
        const nx = x + dx, ny = y + dy;
        if (nx < 0 || ny < 0 || nx >= GW || ny >= GH) continue;
        if (vecino[ny * GW + nx]) { f.push([i, 0]); break; }
      }
    }
    return f;
  };
  const yPx = (i) => ((i / GW) | 0) * CEL + CEL / 2;
  const dEndo = propaga(mV, uno, bordes(mV, cav));
  const dEpi = propaga(mV, uno, bordes(mV, ext, (i) => yPx(i) > 141));
  // Velocidades.
  const velA = new Float32Array(N).fill(V(0.6));
  const marcaVia = (vel, tejido, pts, v, ancho = 2) => {
    for (const [x, y] of densifica(pts, 1)) {
      const cx = Math.round(x / CEL - 0.5), cy = Math.round(y / CEL - 0.5);
      for (let dy = -ancho; dy <= ancho; dy++) for (let dx = -ancho; dx <= ancho; dx++) {
        const j = (cy + dy) * GW + (cx + dx);
        if (j >= 0 && j < N && tejido[j]) vel[j] = Math.max(vel[j], v);
      }
    }
  };
  marcaVia(velA, mA, VIA_BACHMANN, V(1.3));
  marcaVia(velA, mA, VIA_INTERNODAL, V(1.0));
  const velV = new Float32Array(N).fill(V(0.4));
  const velVlenta = new Float32Array(N).fill(V(0.65));   // escape: célula a célula, QRS ~0,2 s
  // Red de Purkinje subendocárdica: dos tercios inferiores (la base no tiene).
  for (let i = 0; i < N; i++) if (mV[i] && dEndo[i] <= 3 && yPx(i) > 165) velV[i] = V(1.0);
  // Fracciones para la duración del potencial de acción.
  const endo = new Float32Array(N), base = new Float32Array(N);
  for (let i = 0; i < N; i++) {
    if (!mV[i]) continue;
    const e = isFinite(dEpi[i]) ? dEpi[i] : 60;
    endo[i] = Math.min(1, e / (e + (isFinite(dEndo[i]) ? dEndo[i] : 0) + 0.001));
    base[i] = Math.max(0, Math.min(1, (235 - yPx(i)) / 100));
  }
  // Ritmo a ritmo: tiempos de activación y de recuperación (ms dentro del ciclo).
  const ritmos = {};
  const terminales = (tHis) => RAMAS_CONDUCCION.map((r) => [celda(mV, r.pts[r.pts.length - 1]), tHis + r.ms]);
  const junta = (TA, TV) => { const t = new Float32Array(N).fill(Infinity); for (let i = 0; i < N; i++) t[i] = mA[i] ? TA[i] : mV[i] ? TV[i] : Infinity; return t; };
  const recupera = (act, apdA, apdV) => {
    const r = new Float32Array(N).fill(Infinity);
    for (let i = 0; i < N; i++) if (isFinite(act[i])) r[i] = act[i] + (mA[i] ? apdA : apdV(i));
    return r;
  };
  {
    const TA = propaga(mA, velA, [[celda(mA, SA), 32]]);
    const tAV = TA[celda(mA, AV)];
    const tHis = tAV + 70;   // retraso en el nodo AV (AH, 50–120 ms)
    const TV = propaga(mV, velV, terminales(tHis));
    const act = junta(TA, TV);
    ritmos.sinusal = { act, rec: recupera(act, 150, (i) => 185 + 45 * endo[i] + 15 * base[i]), tAV, tHis, tSA: 0 };
  }
  {
    const tHis = 0;
    const TA = propaga(mA, velA, [[celda(mA, AV), 12]]);
    const TV = propaga(mV, velV, terminales(tHis));
    const act = junta(TA, TV);
    ritmos.union = { act, rec: recupera(act, 170, (i) => 215 + 45 * endo[i] + 15 * base[i]), tAV: -1, tHis, tSA: -1 };
  }
  {
    const TV = propaga(mV, velVlenta, [[celda(mV, FOCO_V), 0]]);
    const act = junta(new Float32Array(N).fill(Infinity), TV);
    ritmos.ventricular = { act, rec: recupera(act, 0, (i) => 330 + 20 * endo[i]), tAV: -1, tHis: -1, tSA: -1 };
  }
  // Tiempos a lo largo de las vías auriculares (del propio campo).
  const tiempoEn = (T, tejido, pts) => densifica(pts, 3).map((p) => [p[0], p[1], T[celda(tejido, p)]]);
  const TAs = ritmos.sinusal.act;
  MODELO = {
    mA, mV, cav, ritmos,
    vias: { internodal: tiempoEn(TAs, mA, VIA_INTERNODAL), bachmann: tiempoEn(TAs, mA, VIA_BACHMANN) },
  };
  return MODELO;
}

/* ── Acabados ─────────────────────────────────────────────────────────── */
const ACABADOS = {
  tejido: {
    musculo: '#EDB7AB', musculoOscuro: 'rgba(122,48,38,.20)', fibras: 'rgba(122,48,38,.10)', brilloEndo: 'rgba(255,255,255,.45)',
    contorno: '#A2685B', grosor: 1.3,
    sangreD: '#DCE4F1', sangreI: '#F7DCD6', partD: 'rgba(84,118,178,.75)', partI: 'rgba(205,78,70,.75)',
    frente: [255, 246, 196], despol: [104, 150, 214], repol: [146, 208, 140], aDespol: 0.78,
    via: 'rgba(170,118,96,.55)', viaLuz: '#F2B533', cometa: '#FFF4C9', halo: 'rgba(255,200,70,.75)',
    arteria: '#E9A89B', arteriaBorde: '#A9665A', vena: '#C6D3E7', venaBorde: '#7B90B2', luzArt: '#B86F62', luzVen: '#8EA2C2',
    venaPulm: '#E3A296', anillo: '#CDB6AA', valva: '#F6E9E3', valvaBorde: '#9A796D', cuerda: 'rgba(128,96,86,.75)',
    papilar: '#E3A598', texto: '#86561C', textoSuave: '#B49488', nodo: '#E8CFC6', nodoBorde: '#fff',
  },
  neon: {
    fondo: '#0D141C', rejilla: 'rgba(80,140,190,.10)',
    musculo: '#1A2734', musculoOscuro: 'rgba(0,0,0,.35)', fibras: 'rgba(120,190,255,.06)', brilloEndo: 'rgba(130,200,255,.18)',
    contorno: 'rgba(120,196,255,.55)', grosor: 1.1, resplandor: 'rgba(90,170,255,.55)',
    sangreD: '#101A26', sangreI: '#1A121A', partD: 'rgba(90,140,255,.85)', partI: 'rgba(255,80,96,.85)',
    frente: [235, 255, 255], despol: [40, 120, 255], repol: [60, 255, 170], aDespol: 0.62, aditivo: true,
    via: 'rgba(255,210,100,.22)', viaLuz: '#FFD45A', cometa: '#FFFFFF', halo: 'rgba(255,214,90,.9)',
    arteria: '#24161A', arteriaBorde: 'rgba(255,120,130,.55)', vena: '#121C2A', venaBorde: 'rgba(110,160,255,.55)', luzArt: '#3A1E24', luzVen: '#1C2A40',
    venaPulm: '#24161A', anillo: 'rgba(160,190,220,.45)', valva: '#2A3846', valvaBorde: 'rgba(170,210,255,.7)', cuerda: 'rgba(150,190,230,.45)',
    papilar: '#1F2F3E', texto: '#FFD45A', textoSuave: 'rgba(160,190,220,.7)', nodo: '#2A3A4A', nodoBorde: 'rgba(160,200,240,.6)',
  },
  pegatina: {
    tinta: '#2C3E50', sombra: 3.2,
    musculo: '#F6C4B8', musculoOscuro: null, fibras: null, brilloEndo: null,
    contorno: '#2C3E50', grosor: 2.1,
    sangreD: '#DDE8F7', sangreI: '#FCE1DB', partD: '#5E86C6', partI: '#DB5F55', partBorde: '#2C3E50',
    frente: [255, 216, 77], despol: [134, 178, 230], repol: [139, 212, 138], aDespol: 0.95, plano: true, rebote: true,
    via: 'rgba(44,62,80,.35)', viaLuz: '#FFC93C', cometa: '#FFE27A', halo: null,
    arteria: '#F2A99B', arteriaBorde: '#2C3E50', vena: '#B9CDEA', venaBorde: '#2C3E50', luzArt: '#C86F60', luzVen: '#7E9CCB',
    venaPulm: '#F2A99B', anillo: '#2C3E50', valva: '#FFF6EE', valvaBorde: '#2C3E50', cuerda: '#2C3E50',
    papilar: '#F0B2A4', texto: '#2C3E50', textoSuave: '#7D8A96', nodo: '#FFF6EE', nodoBorde: '#2C3E50',
  },
};

/* Sangre: partículas que entran por las venas, se reparten por la aurícula, cruzan la válvula
   cuando se abre, bajan hacia la punta y salen por el tracto de salida solo en la eyección.
   Coordenadas del marco vertical. */
const SANGRE = {
  D: { cav: 'derecha', entradas: [[67, 82]], valvula: [80, 135], salida: [101, 147], n: 26 },
  I: { cav: 'izquierda', entradas: [[200, 87], [201, 104]], valvula: [162, 132], salida: [139, 148], n: 26 },
};
const CAMINO_AORTA = [[133, 80], [133, 60], [134, 46], [140, 34], [152, 27], [166, 24], [181, 28], [192, 37], [197, 50], [197, 64], [197, 82]];
const CAMINO_CAVA = [[67, 14], [67, 86]];
const CAMINOS_VENAS = [[[234, 75], [202, 86]], [[234, 109], [203, 104]]];
const FRACCION_EYECCION = 0.6;
const CLAVE_ACABADO = 'mirelectro_corazon_acabado';
const NOMBRES_ACABADO = { tejido: 'Tejido', neon: 'Monitor', pegatina: 'Pegatina' };

function largoDe(pts) { let L = 0; for (let i = 1; i < pts.length; i++) L += Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]); return L; }
function enCamino(pts, s) {
  const L = largoDe(pts) * Math.max(0, Math.min(1, s));
  let acc = 0;
  for (let i = 1; i < pts.length; i++) {
    const d = Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]);
    if (acc + d >= L) { const k = (L - acc) / (d || 1); return [pts[i - 1][0] + (pts[i][0] - pts[i - 1][0]) * k, pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * k]; }
    acc += d;
  }
  return pts[pts.length - 1];
}

let _n = 0;

export class CorazonLienzo {
  constructor(contenedor, op = {}) {
    let guardado = null;
    try { guardado = localStorage.getItem(CLAVE_ACABADO); } catch (e) { /* sin almacenamiento */ }
    this.op = { latido: false, rotulos: true, tocable: false, selector: true, ...op };
    this.fijo = !!op.acabado;
    this.op.acabado = op.acabado || (ACABADOS[guardado] ? guardado : 'tejido');
    this.A = ACABADOS[this.op.acabado];
    this.M = modelo();
    const id = `cl${++_n}`;
    const g = `translate(${DX} ${DY}) rotate(${(GIRO * 180 / Math.PI).toFixed(2)} ${CG[0]} ${CG[1]})`;
    contenedor.innerHTML = `<div class="cz-svg cl-marco">
      <canvas class="cl-lienzo"></canvas>
      <svg class="cl-toques" viewBox="0 0 ${MUNDO_W} ${MUNDO_H}" xmlns="${NS}">${this.op.tocable ? `<defs>
        <clipPath id="${id}-arr"><path d="${ARRIBA}"/></clipPath><clipPath id="${id}-abj"><path d="${ABAJO}"/></clipPath></defs>
        <g transform="${g}">
        <path class="cz-hit" data-hit="ad" d="${D.derecha}" clip-path="url(#${id}-arr)"/><path class="cz-hit" data-hit="ai" d="${D.izquierda}" clip-path="url(#${id}-arr)"/>
        <path class="cz-hit" data-hit="vd" d="${D.derecha}" clip-path="url(#${id}-abj)"/><path class="cz-hit" data-hit="vi" d="${D.izquierda}" clip-path="url(#${id}-abj)"/>
        <path class="cz-hit cz-hit-via" data-hit="his" d="M${HIS[0][0]} ${HIS[0][1]} L${HIS[1][0]} ${HIS[1][1]}"/>
        <circle class="cz-hit" data-hit="av" cx="${AV[0]}" cy="${AV[1]}" r="11"/>
        <circle class="cz-hit" data-hit="sa" cx="${SA[0]}" cy="${SA[1]}" r="13"/></g>` : ''}</svg>
      ${this.op.selector ? `<div class="cl-estilos" role="group" aria-label="Estilo del corazón">${Object.keys(ACABADOS).map((a) =>
        `<button type="button" class="cl-e-${a}${a === this.op.acabado ? ' on' : ''}" data-acabado="${a}" aria-label="Estilo ${NOMBRES_ACABADO[a]}" title="${NOMBRES_ACABADO[a]}"></button>`).join('')}</div>` : ''}
    </div>`;
    this.marco = contenedor.querySelector('.cl-marco');
    this.lienzo = contenedor.querySelector('.cl-lienzo');
    this.ctx = this.lienzo.getContext('2d');
    this.svg = contenedor.querySelector('.cl-toques');
    this.id = id;
    this.P = {};
    for (const k of ['corazon', 'derecha', 'izquierda', 'moderadora']) this.P[k] = new Path2D(D[k]);
    this.P.arriba = new Path2D(ARRIBA); this.P.abajo = new Path2D(ABAJO);
    this.P.papilares = D.papilares.map((d) => new Path2D(d));
    this.P.cava = new Path2D(CAVA); this.P.aorta = new Path2D(AORTA);
    this.P.ramas = RAMAS.map((d) => new Path2D(d)); this.P.venas = VENAS_PULM.map((d) => new Path2D(d));
    // Campo: imagen pequeña que se pinta a escala con suavizado.
    this.campo = document.createElement('canvas');
    this.campo.width = GW; this.campo.height = GH;
    this.cctx = this.campo.getContext('2d');
    this.img = this.cctx.createImageData(GW, GH);
    this.prueba = document.createElement('canvas').getContext('2d');
    this.apagado = { sa: false, av: false };
    this.forzados = new Set();
    this.mecanico = '';
    this._fPrev = null;
    this._ritmoPrev = 'sinusal';
    this._sangre();
    this._ajustar();
    // Selector de estilo: se guarda y lo siguen el resto de corazones abiertos.
    contenedor.querySelectorAll('.cl-estilos button').forEach((b) => b.addEventListener('click', (e) => {
      e.stopPropagation();
      const a = b.dataset.acabado;
      try { localStorage.setItem(CLAVE_ACABADO, a); } catch (er) { /* nada */ }
      window.dispatchEvent(new CustomEvent('corazon-acabado', { detail: a }));
    }));
    this._oyente = (e) => {
      if (!this.marco.isConnected) { window.removeEventListener('corazon-acabado', this._oyente); return; }
      this.cambiarAcabado(e.detail);
    };
    window.addEventListener('corazon-acabado', this._oyente);
    if (window.ResizeObserver) { this._ro = new ResizeObserver(() => this._ajustar()); this._ro.observe(this.marco); }
    this.update(0.8);
  }

  _ajustar() {
    const w = this.marco.clientWidth || 240;
    const dpr = Math.min(3, window.devicePixelRatio || 1);
    this.k = w / MUNDO_W;
    this.lienzo.width = Math.round(w * dpr);
    this.lienzo.height = Math.round(w * MUNDO_H / MUNDO_W * dpr);
    this.dpr = dpr;
    this._texturas();
    // Cambiar el tamaño del lienzo lo borra: se vuelve a pintar el último fotograma (sin avanzar el tiempo).
    if (this._ultimo) { const [f, r] = this._ultimo; this._fPrev = null; this.update(f, r); }
  }

  /* Textura fija del músculo (relleno, sombra junto al epicardio, fibras y brillo del endocardio). */
  _texturas() {
    const A = this.A;
    const esc = this.k * this.dpr;
    const hacer = (exter, cavs, extra = []) => {
      const c = document.createElement('canvas');
      c.width = Math.ceil(240 * esc); c.height = Math.ceil(262 * esc);
      const x = c.getContext('2d');
      x.scale(esc, esc);
      x.save(); x.clip(exter);
      x.fillStyle = A.musculo; x.fill(exter);
      if (A.musculoOscuro) { x.strokeStyle = A.musculoOscuro; x.lineWidth = 9; x.stroke(exter); x.lineWidth = 4; x.stroke(exter); }
      if (A.fibras) {
        x.strokeStyle = A.fibras; x.lineWidth = 0.7; x.setLineDash([5, 4]);
        for (const s of [0.97, 0.93, 0.89, 0.85]) {
          x.save(); x.translate(124, 165); x.scale(s, s); x.translate(-124, -165); x.stroke(exter); x.restore();
        }
        x.setLineDash([]);
      }
      x.restore();
      for (const p of extra) { x.fillStyle = A.papilar; x.fill(p); }
      return c;
    };
    this.tex = hacer(this.P.corazon);
  }

  cambiarAcabado(a) {
    if (!ACABADOS[a]) return;
    this.op.acabado = a;
    this.A = ACABADOS[a];
    this._texturas();
    this.marco.querySelectorAll('.cl-estilos button').forEach((b) => b.classList.toggle('on', b.dataset.acabado === a));
    if (this._ultimo) this.update(...this._ultimo);
  }

  _azar(lado, zona) {
    const t = this.prueba, path = this.P[SANGRE[lado].cav];
    for (let k = 0; k < 400; k++) {
      const x = 42 + Math.random() * 165, y = 66 + Math.random() * 172;
      if (!t.isPointInPath(path, x, y)) continue;
      const ya = anillo(x);
      if (zona === 'A' && y < ya - 6) return [x, y];
      if (zona === 'V' && y > ya + 16) return [x, y];
    }
    return zona === 'A' ? (lado === 'D' ? [80, 100] : [162, 98]) : (lado === 'D' ? [92, 200] : [162, 205]);
  }

  _sangre() {
    this.particulas = [];
    for (const lado of ['D', 'I']) {
      for (let n = 0; n < SANGRE[lado].n; n++) {
        const zona = n < 8 ? 'A' : 'V';
        const [x, y] = this._azar(lado, zona);
        const entra = SANGRE[lado].entradas[n % SANGRE[lado].entradas.length];
        this.particulas.push({ lado, x, y, r: 0.8 + Math.random() * 0.9, fase: Math.random() * 6.28,
          casaA: this._azar(lado, 'A'), casaV: this._azar(lado, 'V'), entra, sale: false, pasa: false, alfa: 1 });
      }
    }
    this.aorta = Array.from({ length: 14 }, () => ({ s: Math.random(), off: (Math.random() - 0.5) * 9, r: 0.9 + Math.random() * 0.7 }));
    this.cava = Array.from({ length: 7 }, () => ({ s: Math.random(), off: (Math.random() - 0.5) * 12, r: 0.9 + Math.random() * 0.7 }));
    this.venas = Array.from({ length: 8 }, (_, i) => ({ v: i % 2, s: Math.random(), off: (Math.random() - 0.5) * 5, r: 0.9 + Math.random() * 0.6 }));
    this._fasePrev = { eje: false, abiertaD: false, abiertaI: false, aur: false };
  }

  apagados({ sa = false, av = false } = {}) { this.apagado = { sa, av }; }
  rotular(clave, si = true) { if (si) this.forzados.add(clave); else this.forzados.delete(clave); }

  /* ── Un fotograma ── */
  update(f, ritmo = 'sinusal') {
    this._ultimo = [f, ritmo];
    const x = ((f % 1) + 1) % 1;
    const R = this.M.ritmos[ritmo] || this.M.ritmos.sinusal;
    const c = CICLOS[ritmo] || CICLOS.sinusal;
    const t = x * c.C;
    // Tiempo simulado transcurrido, para mover la sangre igual a cámara lenta que a tiempo real.
    let dtSim = 0;
    if (this._fPrev !== null && this._ritmoPrev === ritmo) { const df = (x - this._fPrev + 1) % 1; dtSim = df < 0.5 ? Math.min(40, df * c.C) : 0; }
    this._fPrev = x; this._ritmoPrev = ritmo;
    const vivo = this.op.latido;
    let kv = vivo ? vaciado(t, c) : 0;
    const ka = vivo ? auricula(t, c) : 0;
    const tens = vivo ? tension(t, c) : 0;
    this.mecanico = ka > 0.05 && ka >= tens ? 'aurículas' : tens > 0.05 ? 'ventrículos' : '';
    const oT = vivo ? apertura(t, c, c.cierraT, c.abreT) : 0.45;
    const oM = vivo ? apertura(t, c, c.cierraM, c.abreM) : 0.45;
    if (this.A.rebote && vivo) {
      // Pegatina: el ventrículo sigue al volumen con un muelle (pequeño rebote).
      const m = this._muelle || (this._muelle = { y: kv, v: 0 });
      const h = Math.min(dtSim, 30), w = 0.035, z = 0.42;
      m.v += (w * w * (kv - m.y) - 2 * z * w * m.v) * h; m.y += m.v * h;
      kv = m.y;
    }
    this._pintaCampo(t, R);
    if (vivo) this._mueveSangre(dtSim, t, c, oT, oM);
    this._dibuja(t, x, R, ritmo, ka, kv, oT, oM, tens);
  }

  _pintaCampo(t, R) {
    const A = this.A;
    const d = this.img.data;
    const FR = 14, BR = 40, RE = 26;
    const [fr, fg, fb] = A.frente, [dr, dg, db] = A.despol, [rr, rg, rb] = A.repol;
    const act = R.act, rec = R.rec;
    for (let i = 0, p = 0; i < N; i++, p += 4) {
      const a0 = act[i];
      if (!(t >= a0) || t >= rec[i] + RE) { d[p + 3] = 0; continue; }
      const da = t - a0;
      if (t >= rec[i]) {
        const k = (t - rec[i]) / RE;
        d[p] = rr; d[p + 1] = rg; d[p + 2] = rb; d[p + 3] = 255 * (1 - k) * 0.9;
      } else if (da < FR) {
        d[p] = fr; d[p + 1] = fg; d[p + 2] = fb; d[p + 3] = 255;
      } else if (da < FR + BR && !A.plano) {
        const k = (da - FR) / BR;
        d[p] = fr + (dr - fr) * k; d[p + 1] = fg + (dg - fg) * k; d[p + 2] = fb + (db - fb) * k;
        d[p + 3] = 255 * (1 - (1 - A.aDespol) * k);
      } else {
        d[p] = dr; d[p + 1] = dg; d[p + 2] = db; d[p + 3] = 255 * A.aDespol;
      }
    }
    this.cctx.putImageData(this.img, 0, 0);
  }

  _mueveSangre(dt, t, c, oT, oM) {
    const qv = deriva(vaciado, t, c);                    // >0 eyección, <0 llenado (por ms)
    const eje = Math.max(0, qv), llena = Math.max(0, -qv);
    const qa = deriva(auricula, t, c);                   // >0 la aurícula se está contrayendo
    // Flujo venoso: onda S (en la eyección, la base baja), onda D (llenado rápido) y reflujo
    // con la contracción auricular: las venas no tienen válvula.
    const venoso = 0.0007 + 0.9 * eje + 0.5 * llena - (qa > 0 ? 1.6 * qa : 0);
    this._flujo = { eje, venoso };
    if (!dt) return;
    const abiertaD = oT > 0.12, abiertaI = oM > 0.12;
    const P0 = this._fasePrev;
    // Al empezar cada fase se decide qué sangre se mueve: no se vacía nunca del todo.
    const marca = (lado, zona, campo, frac, hacia) => {
      const ps = this.particulas.filter((p) => p.lado === lado && (p.y < anillo(p.x) - 1 ? 'A' : 'V') === zona && !p[campo]);
      ps.sort((a, b) => Math.hypot(a.x - hacia[0], a.y - hacia[1]) - Math.hypot(b.x - hacia[0], b.y - hacia[1]));
      ps.slice(0, Math.round(ps.length * frac)).forEach((p) => { p[campo] = true; });
    };
    const ejeAhora = eje > 0.0004 && !abiertaD && !abiertaI;
    if (ejeAhora && !P0.eje) for (const l of ['D', 'I']) marca(l, 'V', 'sale', FRACCION_EYECCION, SANGRE[l].salida);
    if (abiertaD && !P0.abiertaD) marca('D', 'A', 'pasa', 0.62, SANGRE.D.valvula);
    if (abiertaI && !P0.abiertaI) marca('I', 'A', 'pasa', 0.62, SANGRE.I.valvula);
    const aurAhora = qa > 0.0015;
    if (aurAhora && !P0.aur) {
      if (abiertaD) marca('D', 'A', 'pasa', 0.6, SANGRE.D.valvula);
      if (abiertaI) marca('I', 'A', 'pasa', 0.6, SANGRE.I.valvula);
    }
    this._fasePrev = { eje: ejeAhora, abiertaD, abiertaI, aur: aurAhora };
    const prueba = this.prueba;
    for (const p of this.particulas) {
      const S = SANGRE[p.lado];
      const abierta = p.lado === 'D' ? abiertaD : abiertaI;
      const enA = p.y < anillo(p.x) - 1;
      let obj = null, vel = 0;
      if (enA) {
        if (abierta && p.pasa) { obj = S.valvula; vel = 0.012 + 55 * llena + 30 * Math.max(0, qa); }
        else if (!abierta && qa > 0) { obj = p.entra; vel = 0.01 + 28 * qa; }          // contra la válvula cerrada: reflujo
        else { obj = p.casaA; vel = 0.004 + 22 * Math.max(0, venoso); }                 // se reparte por la aurícula
      } else if (ejeAhora && p.sale) { obj = S.salida; vel = 0.008 + 48 * eje; }       // eyección
      else if (abierta) { obj = p.casaV; vel = 0.004 + 40 * llena + 20 * Math.max(0, qa); }   // entra y baja hacia la punta
      p.fase += dt * 0.003;
      let nx = p.x + Math.sin(p.fase) * 0.003 * dt, ny = p.y + Math.cos(p.fase * 1.3) * 0.003 * dt;
      let dist = 99;
      if (obj) {
        const ax = obj[0] - p.x, ay = obj[1] - p.y;
        dist = Math.hypot(ax, ay) || 1;
        const paso = Math.min(dist, vel * dt);
        nx += (ax / dist) * paso; ny += (ay / dist) * paso;
      }
      p.alfa = Math.min(1, p.alfa + dt * 0.01);
      // Cruza la válvula: pasa al ventrículo con un sitio nuevo hacia la punta.
      if (enA && abierta && p.pasa && dist < 6) {
        p.pasa = false; p.casaV = this._azar(p.lado, 'V');
        nx = S.valvula[0] + (Math.random() - 0.5) * 16; ny = anillo(nx) + 5;
        p.x = nx; p.y = ny; continue;
      }
      // Sale por el tracto de salida y entra por una vena (lo que expulsa un lado lo recibe el otro).
      if (!enA && p.sale && dist < 6) {
        p.sale = false; p.alfa = 0;
        p.entra = S.entradas[Math.floor(Math.random() * S.entradas.length)];
        p.casaA = this._azar(p.lado, 'A');
        p.x = p.entra[0] + (Math.random() - 0.5) * 6; p.y = p.entra[1] + (Math.random() - 0.5) * 4;
        if (p.lado === 'I' && this.aorta.length < 30) this.aorta.push({ s: 0.17, off: (Math.random() - 0.5) * 9, r: 0.9 + Math.random() * 0.7 });
        continue;
      }
      const nuevoEnA = ny < anillo(nx) - 1;
      if (nuevoEnA !== enA && !abierta) continue;                                          // válvula cerrada: no se cruza
      if (prueba.isPointInPath(this.P[S.cav], nx, ny)) { p.x = nx; p.y = ny; }
      else if (obj) { p.x += (obj[0] - p.x) * 0.03; p.y += (obj[1] - p.y) * 0.03; }
    }
    // Grandes vasos: la aorta corre en la eyección y sigue despacio en diástole (efecto Windkessel);
    // la cava y las pulmonares llevan el flujo venoso (y retroceden con la onda a).
    const LA = largoDe(CAMINO_AORTA), LC = largoDe(CAMINO_CAVA), LV = largoDe(CAMINOS_VENAS[0]);
    for (const q of this.aorta) q.s += ((0.03 + 85 * eje) * dt) / LA;
    this.aorta = this.aorta.filter((q) => q.s < 1);
    while (this.aorta.length < 8) this.aorta.push({ s: Math.random() * 0.3 + 0.17, off: (Math.random() - 0.5) * 9, r: 0.9 + Math.random() * 0.7 });
    const vVen = 40 * venoso * dt;
    for (const q of this.cava) { q.s += vVen / LC; if (q.s > 1) q.s -= 1; if (q.s < 0) q.s += 1; }
    for (const q of this.venas) { q.s += vVen / LV; if (q.s > 1) q.s -= 1; if (q.s < 0) q.s += 1; }
  }

  /* Transformaciones de la contracción: ventrículos hacia la punta, base que baja, aurículas. */
  _formas(ka, kv) {
    const PUNTA = [150, 250];
    const sy = 1 - 0.075 * kv, sx = 1 - 0.035 * kv;
    const baja = (PUNTA[1] - 132) * (1 - sy);
    const alto = 128 - 64;
    const respira = 1 + 0.004 * Math.sin(performance.now() / 700);
    const tv = (c) => { c.translate(PUNTA[0], PUNTA[1]); c.scale(sx * respira, sy * respira); c.translate(-PUNTA[0], -PUNTA[1]); };
    const ta = (c) => {
      if (baja > 0.05) { c.translate(0, 64); c.scale(1, 1 + baja / alto); c.translate(0, -64); }
      if (ka) { c.translate(122, 128); c.scale(1 - 0.05 * ka, 1 - 0.08 * ka); c.translate(-122, -128); }
    };
    const pv = ([x, y]) => [PUNTA[0] + (x - PUNTA[0]) * sx * respira, PUNTA[1] + (y - PUNTA[1]) * sy * respira];
    // El anillo también se cierra un poco en sístole: las aurículas siguen al ventrículo por abajo.
    const taBase = ta;
    const ta2 = (c) => { c.translate(PUNTA[0], 0); c.scale(sx * respira, 1); c.translate(-PUNTA[0], 0); taBase(c); };
    return { tv, ta: ta2, baja, pv };
  }

  _dibuja(t, x, R, ritmo, ka, kv, oT, oM, tens) {
    const c = this.ctx, A = this.A, P = this.P;
    const esc = this.k * this.dpr;
    c.setTransform(1, 0, 0, 1, 0, 0);
    c.clearRect(0, 0, this.lienzo.width, this.lienzo.height);
    c.setTransform(esc, 0, 0, esc, 0, 0);
    if (A.fondo) this._fondo(c);
    c.translate(DX, DY);
    c.translate(CG[0], CG[1]); c.rotate(GIRO); c.translate(-CG[0], -CG[1]);
    const { tv, ta, baja, pv } = this._formas(ka, kv);

    // Sombra dura de pegatina.
    const mitad = (dibujo, zona) => {
      c.save();
      if (zona === 'A') { ta(c); c.clip(P.arriba); } else { tv(c); c.clip(P.abajo); }
      dibujo(zona);
      c.restore();
    };
    if (A.sombra) {
      c.save(); c.translate(A.sombra, A.sombra); c.fillStyle = A.tinta;
      c.fill(P.aorta); for (const r of P.ramas) c.fill(r); c.fill(P.cava); for (const v of P.venas) c.fill(v);
      mitad(() => c.fill(P.corazon), 'A'); mitad(() => c.fill(P.corazon), 'V');
      c.restore();
    }
    this._vasos(c, tens);
    mitad((z) => this._camara(c, z), 'A');
    mitad((z) => this._camara(c, z), 'V');
    // Anillo, valvas y cuerdas.
    this._valvulas(c, baja, pv, oT, oM);
    // Conducción.
    c.save(); ta(c); this._viasAuriculares(c, t, R, ritmo); c.restore();
    c.save(); tv(c); this._viasVentriculares(c, t, R, ritmo); c.restore();
    c.save(); ta(c); this._nodos(c, t, R, ritmo); c.restore();
    if (ritmo === 'ventricular') { c.save(); tv(c); this._foco(c, t); c.restore(); }
    this._rotulos(c, t, R, ritmo);
  }

  _fondo(c) {
    const A = this.A;
    c.save();
    c.fillStyle = A.fondo;
    c.beginPath(); c.roundRect ? c.roundRect(0, 0, MUNDO_W, MUNDO_H, 14) : c.rect(0, 0, MUNDO_W, MUNDO_H); c.fill();
    c.strokeStyle = A.rejilla; c.lineWidth = 0.6;
    c.beginPath();
    for (let gx = 0; gx <= MUNDO_W; gx += 13) { c.moveTo(gx, 0); c.lineTo(gx, MUNDO_H); }
    for (let gy = 0; gy <= MUNDO_H; gy += 13) { c.moveTo(0, gy); c.lineTo(MUNDO_W, gy); }
    c.stroke();
    c.restore();
  }

  _vasos(c, tens) {
    const A = this.A, P = this.P;
    const borde = (path, color) => { c.strokeStyle = color; c.lineWidth = A.tinta ? 1.8 : 1.3; c.stroke(path); };
    const gotas = (lista, camino, color) => {
      c.save(); if (A.aditivo) c.globalCompositeOperation = 'lighter';
      for (const q of lista) {
        const [x0, y0] = enCamino(camino, q.s);
        const [x1, y1] = enCamino(camino, Math.min(1, q.s + 0.02));
        const nx = -(y1 - y0), ny = x1 - x0, L = Math.hypot(nx, ny) || 1;
        c.beginPath(); c.arc(x0 + (nx / L) * q.off, y0 + (ny / L) * q.off, q.r + (A.tinta ? 0.5 : 0.2), 0, 7);
        c.fillStyle = color; c.fill();
        if (A.partBorde) { c.lineWidth = 0.6; c.strokeStyle = A.partBorde; c.stroke(); }
      }
      c.restore();
    };
    // La aorta se ensancha un poco con la presión de la eyección (y la mantiene en diástole).
    c.save();
    const s = 1 + 0.03 * tens;
    c.translate(165, 60); c.scale(s, s); c.translate(-165, -60);
    for (let i = 0; i < 3; i++) {
      c.fillStyle = A.arteria; c.fill(P.ramas[i]); borde(P.ramas[i], A.arteriaBorde);
      const [ex, ey, rx, ry] = LUCES_RAMAS[i];
      c.beginPath(); c.ellipse(ex, ey, rx, ry, 0, 0, 7); c.fillStyle = A.luzArt; c.fill();
    }
    c.fillStyle = A.arteria; c.fill(P.aorta); borde(P.aorta, A.arteriaBorde);
    if (this.op.latido) { c.save(); c.clip(P.aorta); gotas(this.aorta, CAMINO_AORTA, A.partI); c.restore(); }
    if (!A.tinta && !A.fondo) { c.strokeStyle = 'rgba(255,255,255,.55)'; c.lineWidth = 2.4; c.lineCap = 'round'; c.beginPath(); c.moveTo(128.5, 74); c.bezierCurveTo(127, 56, 130, 38, 144, 29); c.stroke(); }
    c.restore();
    for (const v of P.venas) { c.fillStyle = A.venaPulm; c.fill(v); borde(v, A.arteriaBorde); }
    if (this.op.latido) for (let k = 0; k < 2; k++) { c.save(); c.clip(P.venas[k]); gotas(this.venas.filter((q) => q.v === k), CAMINOS_VENAS[k], A.partI); c.restore(); }
    c.fillStyle = A.vena; c.fill(P.cava); borde(P.cava, A.venaBorde);
    if (this.op.latido) { c.save(); c.clip(P.cava); gotas(this.cava, CAMINO_CAVA, A.partD); c.restore(); }
    c.beginPath(); c.ellipse(67, 19, 13, 4, 0, 0, 7); c.fillStyle = A.luzVen; c.fill();
    if (!A.tinta && !A.fondo) { c.strokeStyle = 'rgba(255,255,255,.6)'; c.lineWidth = 2.2; c.beginPath(); c.moveTo(59.5, 80); c.lineTo(59, 27); c.stroke(); }
  }

  _camara(c, zona) {
    const A = this.A, P = this.P;
    const esc = this.k * this.dpr;
    const tex = this.tex;
    c.drawImage(tex, 0, 0, tex.width, tex.height, 0, 0, tex.width / esc, tex.height / esc);
    // Onda calculada, recortada al músculo.
    c.save(); c.clip(P.corazon);
    c.imageSmoothingEnabled = true;
    if (A.aditivo) c.globalCompositeOperation = 'lighter';
    c.drawImage(this.campo, 0, 0, GW, GH, 0, 0, GW * CEL, GH * CEL);
    c.restore();
    // Sangre.
    for (const [p, color] of [[P.derecha, A.sangreD], [P.izquierda, A.sangreI]]) {
      c.fillStyle = color; c.fill(p);
      if (A.brilloEndo) { c.save(); c.clip(p); c.strokeStyle = A.brilloEndo; c.lineWidth = 3; c.stroke(p); c.restore(); }
    }
    c.save();
    if (A.aditivo) c.globalCompositeOperation = 'lighter';
    for (const q of this.particulas) {
      if ((q.y < anillo(q.x) ? 'A' : 'V') !== zona) continue;
      c.globalAlpha = q.alfa;
      c.beginPath(); c.arc(q.x, q.y, A.tinta ? q.r + 0.7 : q.r + 0.3, 0, 7);
      c.fillStyle = q.lado === 'D' ? A.partD : A.partI; c.fill();
      if (A.partBorde) { c.lineWidth = 0.7; c.strokeStyle = A.partBorde; c.stroke(); }
    }
    c.globalAlpha = 1;
    c.restore();
    if (zona === 'V') {
      // Papilares y banda moderadora: músculo dentro de la cavidad, con su propia onda.
      for (const p of [...P.papilares, P.moderadora]) {
        c.fillStyle = A.papilar; c.fill(p);
        c.save(); c.clip(p); if (A.aditivo) c.globalCompositeOperation = 'lighter';
        c.drawImage(this.campo, 0, 0, GW, GH, 0, 0, GW * CEL, GH * CEL); c.restore();
        c.strokeStyle = A.contorno; c.lineWidth = A.grosor * 0.7; c.stroke(p);
      }
    }
    // Contornos.
    if (A.resplandor) { c.save(); c.shadowColor = A.resplandor; c.shadowBlur = 6; }
    c.strokeStyle = A.contorno; c.lineWidth = A.grosor; c.lineJoin = 'round';
    c.stroke(P.corazon);
    c.lineWidth = A.grosor * 0.75;
    c.stroke(P.derecha); c.stroke(P.izquierda);
    if (A.resplandor) c.restore();
  }

  _valvulas(c, baja, pv, oT, oM) {
    const A = this.A;
    // Anillo fibroso: aísla aurículas de ventrículos.
    c.save(); c.translate(0, baja);
    c.strokeStyle = A.anillo; c.lineWidth = A.tinta ? 4 : 4.6; c.lineCap = 'round';
    c.beginPath();
    for (const [a, b] of SEGMENTOS_ANILLO) { c.moveTo(a, anillo(a)); c.lineTo(b, anillo(b)); }
    c.stroke();
    c.restore();
    VALVAS.forEach((v, i) => {
      const o = i < 2 ? oT : oM;
      const cerr = 1 - o;
      const bx = v.b[0], by = v.b[1] + baja;
      const tx = v.cerrada[0] + (v.abierta[0] - v.cerrada[0]) * o;
      const ty = v.cerrada[1] + (v.abierta[1] - v.cerrada[1]) * o + baja;
      // Cuerdas: tensas con la válvula cerrada, flojas (combadas) cuando está abierta.
      c.strokeStyle = A.cuerda; c.lineWidth = A.tinta ? 0.9 : 0.6;
      for (const q of v.cuerdas) {
        const [qx, qy] = pv(q);
        const flojo = (1 - cerr) * 7;
        const mx = (tx + qx) / 2 + flojo, my = (ty + qy) / 2 + flojo * 0.3;
        c.beginPath(); c.moveTo(tx, ty); c.quadraticCurveTo(mx, my, qx, qy); c.stroke();
      }
      // Valva: un pétalo que se afila hacia el borde libre y se abomba hacia la aurícula al cerrarse.
      const L = Math.hypot(tx - bx, ty - by) || 1;
      const ux = (tx - bx) / L, uy = (ty - by) / L;
      const nx = -uy, ny = ux;
      const hacia = ny < 0 ? 1 : -1;            // normal que apunta hacia arriba (aurícula)
      const panza = (cerr > 0.5 ? 3.5 : -2.2) * hacia;
      const mx = (bx + tx) / 2 + nx * panza, my = (by + ty) / 2 + ny * panza;
      const g0 = 2.1, g1 = 1.4;
      c.beginPath();
      c.moveTo(bx + nx * g0, by + ny * g0);
      c.quadraticCurveTo(mx + nx * g1, my + ny * g1, tx, ty);
      c.quadraticCurveTo(mx - nx * g1, my - ny * g1, bx - nx * g0, by - ny * g0);
      c.closePath();
      c.fillStyle = A.valva; c.fill();
      c.lineJoin = 'round'; c.strokeStyle = A.valvaBorde; c.lineWidth = A.tinta ? 1.3 : 0.9; c.stroke();
    });
  }

  /* Vía con estela: lo recorrido se enciende y la cabeza lleva una cola que se apaga. */
  _cometa(c, pts, t, colorLuz, apagado, estela = 22) {
    const A = this.A;
    if (pts.length < 2) return;
    c.lineCap = 'round'; c.lineJoin = 'round';
    c.strokeStyle = A.via; c.lineWidth = A.tinta ? 1.6 : 1.4;
    c.beginPath(); pts.forEach((p, i) => (i ? c.lineTo(p[0], p[1]) : c.moveTo(p[0], p[1]))); c.stroke();
    if (apagado >= 1) return;
    const t0 = pts[0][2], t1 = pts[pts.length - 1][2];
    if (!(t >= t0)) return;
    // Recorrido encendido.
    c.save();
    c.globalAlpha = 1 - apagado;
    if (A.aditivo) c.globalCompositeOperation = 'lighter';
    if (A.halo && !A.tinta) { c.shadowColor = A.halo; c.shadowBlur = 6; }
    c.strokeStyle = colorLuz; c.lineWidth = A.tinta ? 3 : 2.6;
    c.beginPath();
    let cab = null;
    for (let i = 0; i < pts.length; i++) {
      const p = pts[i];
      if (p[2] <= t) { i ? c.lineTo(p[0], p[1]) : c.moveTo(p[0], p[1]); cab = p; }
      else if (i) {
        const q = pts[i - 1]; const k = (t - q[2]) / (p[2] - q[2] || 1);
        const h = [q[0] + (p[0] - q[0]) * k, q[1] + (p[1] - q[1]) * k];
        c.lineTo(h[0], h[1]); cab = [h[0], h[1], t]; break;
      }
    }
    if (A.tinta) { c.save(); c.strokeStyle = A.tinta; c.lineWidth = 5; c.stroke(); c.restore(); }
    c.stroke();
    c.restore();
    // Cabeza con estela.
    if (cab && t < t1 + 2 && apagado < 0.5) {
      c.save();
      if (A.aditivo) c.globalCompositeOperation = 'lighter';
      for (let s = estela; s > 0; s -= 4) {
        const ts = t - s;
        const q = this._punto(pts, ts);
        if (!q) continue;
        c.globalAlpha = (1 - s / estela) * 0.6;
        c.beginPath(); c.arc(q[0], q[1], 2.6 * (1 - s / estela) + 0.8, 0, 7); c.fillStyle = A.halo || colorLuz; c.fill();
      }
      c.globalAlpha = 1;
      if (A.halo && !A.tinta) { c.shadowColor = A.halo; c.shadowBlur = 10; }
      c.beginPath(); c.arc(cab[0], cab[1], A.tinta ? 3.6 : 3.2, 0, 7); c.fillStyle = A.cometa; c.fill();
      if (A.tinta) { c.lineWidth = 1.4; c.strokeStyle = A.tinta; c.stroke(); }
      c.restore();
    }
  }

  _punto(pts, t) {
    if (t < pts[0][2]) return null;
    for (let i = 1; i < pts.length; i++) {
      if (t <= pts[i][2]) {
        const q = pts[i - 1], p = pts[i]; const k = (t - q[2]) / (p[2] - q[2] || 1);
        return [q[0] + (p[0] - q[0]) * k, q[1] + (p[1] - q[1]) * k];
      }
    }
    return null;
  }

  _viasAuriculares(c, t, R, ritmo) {
    const A = this.A;
    const M = this.M;
    if (ritmo === 'sinusal') {
      const apaga = tramo(t, 170, 230);
      this._cometa(c, M.vias.internodal, t, A.viaLuz, apaga);
      this._cometa(c, M.vias.bachmann, t, A.viaLuz, apaga);
    } else if (ritmo === 'union') {
      // Al revés: del nodo AV hacia arriba.
      const pts = M.vias.internodal.slice().reverse().map((p, i, arr) => [p[0], p[1], 12 + (i / (arr.length - 1)) * 40]);
      this._cometa(c, pts, t, A.viaLuz, tramo(t, 140, 200));
      this._cometa(c, M.vias.bachmann.map((p) => [p[0], p[1], Infinity]), t, A.viaLuz, 1);
    } else {
      this._cometa(c, M.vias.internodal.map((p) => [p[0], p[1], Infinity]), t, A.viaLuz, 1);
      this._cometa(c, M.vias.bachmann.map((p) => [p[0], p[1], Infinity]), t, A.viaLuz, 1);
    }
  }

  _viasVentriculares(c, t, R, ritmo) {
    const A = this.A;
    const tHis = R.tHis;
    const activo = tHis >= 0;
    const apaga = activo ? tramo(t, tHis + 120, tHis + 230) : 1;
    const nada = (pts) => pts.map((p) => [p[0], p[1], Infinity]);
    const his = densifica(HIS, 2).map((p, i, a) => [p[0], p[1], activo ? tHis + (i / (a.length - 1)) * 8 : Infinity]);
    this._cometa(c, his, t, A.viaLuz, apaga, 14);
    const fin = [];
    RAMAS_CONDUCCION.forEach((r, i) => {
      const ini = r.desde != null ? fin[r.desde] : tHis + 8;
      const tFin = tHis + r.ms;
      fin[i] = tFin;
      const pts = densifica(r.pts, 3);
      const lon = pts.reduce((s, p, k) => s + (k ? Math.hypot(p[0] - pts[k - 1][0], p[1] - pts[k - 1][1]) : 0), 0) || 1;
      let acc = 0;
      const conT = pts.map((p, k) => { if (k) acc += Math.hypot(p[0] - pts[k - 1][0], p[1] - pts[k - 1][1]); return [p[0], p[1], ini + (tFin - ini) * (acc / lon)]; });
      this._cometa(c, activo ? conT : nada(pts), t, A.viaLuz, apaga, 16);
      // Destello en la salida al músculo.
      if (activo && t >= tFin && t < tFin + 30) {
        const k = (t - tFin) / 30;
        const [px, py] = r.pts[r.pts.length - 1];
        c.save(); if (A.aditivo) c.globalCompositeOperation = 'lighter';
        c.globalAlpha = 1 - k; c.strokeStyle = A.halo || A.viaLuz; c.lineWidth = 1.6;
        c.beginPath(); c.arc(px, py, 3 + k * 9, 0, 7); c.stroke(); c.restore();
      }
    });
  }

  _nodos(c, t, R, ritmo) {
    const A = this.A;
    const halo = (x, y, r, a, color) => {
      if (a <= 0) return;
      c.save(); if (A.aditivo) c.globalCompositeOperation = 'lighter';
      const g = c.createRadialGradient(x, y, 0, x, y, r);
      g.addColorStop(0, color); g.addColorStop(1, 'rgba(255,200,80,0)');
      c.globalAlpha = a; c.fillStyle = g; c.beginPath(); c.arc(x, y, r, 0, 7); c.fill(); c.restore();
    };
    const amarillo = A.halo || 'rgba(255,200,60,.9)';
    // Nodo SA: destello y onda que sale al disparar.
    const saDisp = ritmo === 'sinusal' && !this.apagado.sa ? 1 - tramo(t, 0, 40) : 0;
    if (saDisp > 0) {
      halo(SA[0], SA[1], 16, saDisp, amarillo);
      c.save(); c.globalAlpha = saDisp; c.strokeStyle = A.viaLuz; c.lineWidth = 1.4;
      c.beginPath(); c.arc(SA[0], SA[1], 7 + (1 - saDisp) * 16, 0, 7); c.stroke(); c.restore();
    }
    // Nodo AV: retiene el impulso (late despacio) entre la llegada y el His.
    let avBrillo = 0;
    if (ritmo === 'sinusal' && t >= R.tAV && t < R.tHis) avBrillo = 0.55 + 0.45 * Math.sin((t - R.tAV) / 9);
    if (ritmo === 'union') avBrillo = 1 - tramo(t, 0, 50);
    halo(AV[0], AV[1], 13, avBrillo, amarillo);
    const nodo = (x, y, rx, ry, apag, encendido) => {
      c.beginPath(); c.ellipse(x, y, rx, ry, 0, 0, 7);
      c.fillStyle = apag ? '#8F8884' : encendido ? A.viaLuz : A.nodo; c.fill();
      c.lineWidth = A.tinta ? 1.6 : 1.4; c.strokeStyle = A.nodoBorde; c.stroke();
    };
    nodo(SA[0], SA[1], 6, 6, this.apagado.sa, saDisp > 0.3);
    nodo(AV[0], AV[1], 6.5, 4.6, this.apagado.av, avBrillo > 0.3);
    // El impulso dentro del nodo AV avanza muy despacio.
    if (ritmo === 'sinusal' && t >= R.tAV && t < R.tHis) {
      const k = (t - R.tAV) / (R.tHis - R.tAV);
      c.beginPath(); c.arc(AV[0] - 3 + k * 6, AV[1] - 1 + k * 3, 2, 0, 7); c.fillStyle = A.cometa; c.fill();
    }
  }

  _foco(c, t) {
    const A = this.A;
    const k = tramo(t, 0, 60);
    c.save();
    c.globalAlpha = 1 - k; c.strokeStyle = '#E2574C'; c.lineWidth = 1.6;
    c.beginPath(); c.arc(FOCO_V[0], FOCO_V[1], 5 + k * 16, 0, 7); c.stroke();
    c.restore();
    c.beginPath(); c.arc(FOCO_V[0], FOCO_V[1], 4.6, 0, 7); c.fillStyle = '#D9534A'; c.fill();
    c.lineWidth = 1.4; c.strokeStyle = A.nodoBorde; c.stroke();
  }

  _rotulos(c, t, R, ritmo) {
    const A = this.A;
    const giro = (x, y) => {
      const dx = x - CG[0], dy = y - CG[1];
      return [CG[0] + dx * Math.cos(GIRO) - dy * Math.sin(GIRO) + DX, CG[1] + dx * Math.sin(GIRO) + dy * Math.cos(GIRO) + DY];
    };
    const esc = this.k * this.dpr;
    c.setTransform(esc, 0, 0, esc, 0, 0);
    c.textBaseline = 'middle';
    const texto = (s, x, y, color, peso = 700, tam = 8.6, alfa = 1) => {
      if (alfa <= 0) return;
      const [gx, gy] = giro(x, y);
      c.globalAlpha = alfa;
      c.font = `${peso} ${tam}px Lexend, sans-serif`;
      if (!A.fondo) { c.lineWidth = 3; c.strokeStyle = A.tinta ? '#fff' : 'rgba(255,255,255,.9)'; c.lineJoin = 'round'; c.strokeText(s, gx, gy); }
      c.fillStyle = color; c.fillText(s, gx, gy);
      c.globalAlpha = 1;
    };
    // Cámaras y vasos, siempre.
    texto('AD', 72, 104, A.textoSuave, 700, 9.5); texto('AI', 156, 100, A.textoSuave, 700, 9.5);
    texto('VD', 76, 168, A.textoSuave, 700, 9.5); texto('VI', 160, 178, A.textoSuave, 700, 9.5);
    texto('Cava sup.', 9, 36, A.textoSuave, 600, 7.6); texto('Aorta', 206, 24, A.textoSuave, 600, 7.6);
    texto('V. pulm.', 214, 96, A.textoSuave, 600, 7.2);
    if (!this.op.rotulos && !this.forzados.size) return;
    const on = (k, cond) => (this.forzados.has(k) || (this.op.rotulos && cond) ? 1 : 0);
    const s = ritmo === 'sinusal';
    texto('Nodo SA', 12, 66, A.texto, 700, 8.6, on('sa', s && t < R.tAV));
    texto('Nodo AV', 126, 114, A.texto, 700, 8.6, on('av', (s && t >= R.tAV - 6 && t < R.tHis + 6) || (ritmo === 'union' && t < 60)));
    texto('His', 98, 146, A.texto, 700, 8.6, on('his', (s && t >= R.tHis && t < R.tHis + 20) || (ritmo === 'union' && t < 25)));
    const ram = s && t >= R.tHis + 8 && t < R.tHis + 80;
    texto('Rama derecha', 40, 205, A.texto, 700, 8.2, on('rd', ram));
    texto('Fascículo ant.', 156, 145, A.texto, 700, 8.2, on('fa', ram));
    texto('Fascículo post.', 160, 246, A.texto, 700, 8.2, on('fp', ram));
  }
}

/** Silueta anatómica para otras figuras (marco vertical 240×262). */
export const SILUETA = { corazon: D.corazon, aorta: AORTA, cava: CAVA };

/** Para pruebas: las curvas del ciclo. */
export const _mecanica = { vaciado, tension, auricula, apertura, CICLOS };
