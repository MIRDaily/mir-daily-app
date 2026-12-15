/* ════════════════════════════════════════════════════════════════════════
   MIRElectro Academia — tramo3.js
   Visuales y figuras del tramo 3 («A diagnosticar»):
     · visual 'qrs'       taquicardia estrecha frente a ancha, con el QRS medido.
     · visual 'bloqueos'  1.er grado, Mobitz I, Mobitz II y 3.er grado: cada P
                          marcada, el PR medido y las P que no conducen tachadas.
     · visual 'caras'     las caras del VI se encienden en el ECG de 12 y en la
                          diana, cada una con su arteria.
     · visual 'arbol'     las tres preguntas del diagnóstico, una tras otra.
     · figuras            varias tiras con nombre, ECG de 12 y derivaciones sueltas.
   Huecos de tamaño fijo: nada cambia de alto mientras se anima.
═══════════════════════════════════════════════════════════════════════════ */
import { stripSVG, latidosTira, xTira } from './strips.js';
import { panel12, fila12, PATRONES } from './doce.js';
import { CorazonCoronario, INFARTOS } from './coronarias.js';

class Bucle {
  constructor(cb) { this.cb = cb; this.vivo = false; }
  start() {
    if (this.vivo) return;
    this.vivo = true;
    const t0 = performance.now();
    const paso = (ts) => { if (!this.vivo) return; this.cb((ts - t0) / 1000); requestAnimationFrame(paso); };
    requestAnimationFrame(paso);
  }
  stop() { this.vivo = false; }
}
const coma = (n) => n.toFixed(2).replace('.', ',');

/* Una tira con su capa de marcas encima (mismo viewBox: 320 × 104, base de la línea a 60). */
const capa = (contenido, extra = '') => `<svg viewBox="0 0 320 104" class="t3-capa ${extra}" xmlns="http://www.w3.org/2000/svg">${contenido}</svg>`;

/* QRS medido sobre el segundo latido de la tira. */
function medidaQRS(kind, ancho, texto) {
  const b = latidosTira(kind)[1];
  const w = ancho ? [0.075, 0.15] : [0.035, 0.06];
  const x0 = xTira(b.t - w[0]), x1 = xTira(b.t + w[1]);
  return capa(`<rect class="t3-banda" x="${x0}" y="6" width="${(x1 - x0).toFixed(1)}" height="92" rx="4"/>
    <path class="t3-cota" d="M${x0} 92 L${x0} 100 M${x0} 96 L${x1} 96 M${x1} 92 L${x1} 100"/>
    <text class="t3-txt" x="${(x1 + 5).toFixed(1)}" y="99">${texto}</text>`);
}

/* Marcas de los bloqueos: P (círculo), PR medido y P bloqueada (✕). */
function marcasBloqueo(kind) {
  const L = latidosTira(kind);
  const ps = [], qrs = [];
  for (const b of L) {
    if (b.soloP) ps.push(b.t);
    else { qrs.push(b.t); if (b.conP) ps.push(b.t - b.pr); }
  }
  let s = '';
  const yP = 54;
  for (const tp of ps) {
    if (tp < 0 || tp > 3.95) continue;
    const conduce = kind !== 'av3' && qrs.find((tq) => tq > tp && tq - tp < 0.45);
    if (kind === 'av3') { s += `<circle class="t3-p libre" cx="${xTira(tp)}" cy="${yP}" r="5.5"/>`; continue; }
    if (conduce) {
      const x0 = xTira(tp - 0.04), x1 = xTira(conduce - 0.03);
      s += `<circle class="t3-p" cx="${xTira(tp)}" cy="${yP}" r="5.5"/>
        <path class="t3-cota pr" d="M${x0} 76 L${x0} 82 M${x0} 79 L${x1} 79 M${x1} 76 L${x1} 82"/>
        <text class="t3-txt pr" x="${x0}" y="92">${coma(conduce - tp)}</text>`;
    } else {
      s += `<circle class="t3-p bloq" cx="${xTira(tp)}" cy="${yP}" r="5.5"/><text class="t3-x" x="${xTira(tp)}" y="${yP - 10}">✕</text>`;
    }
  }
  if (kind === 'av3') for (const tq of qrs) s += `<circle class="t3-q" cx="${xTira(tq)}" cy="26" r="5.5"/>`;
  return capa(s);
}

const BLOQUEOS = [
  ['av1', '1.er grado', 'PR > 0,20 s; todas conducen.'],
  ['mobitz1', 'Mobitz I', 'El PR crece hasta que una P falla.'],
  ['mobitz2', 'Mobitz II', 'PR fijo y una P bloqueada de golpe.'],
  ['av3', '3.er grado', 'P y QRS, cada uno a su ritmo.'],
];

const CARAS = [
  ['inferior', 'Inferior', ['II', 'III', 'aVF'], 'coronaria derecha'],
  ['septal', 'Septal', ['V1', 'V2'], 'descendente anterior'],
  ['anterior', 'Anterior', ['V3', 'V4'], 'descendente anterior'],
  ['lateral', 'Lateral', ['I', 'aVL', 'V5', 'V6'], 'circunfleja'],
];
const ARBOL = [
  ['¿QRS estrecho o ancho?', 'Supraventricular o ventricular'],
  ['¿Regular o irregular?', 'Fibrilación si es irregular y sin P'],
  ['¿Hay P? ¿Cómo está el ST?', 'Bloqueos, preexcitación, isquemia'],
];

/* ── Visuales de los pasos de información ── */
export function visualT3(kind) {
  if (kind === 'qrs') {
    return `<div class="info-visual t3-qrs">
      <div class="t3-fila" data-i="0"><span class="t3-nombre">Estrecho · supraventricular</span><div class="t3-tira">${stripSVG('svt')}${medidaQRS('svt', false, '0,09 s')}</div></div>
      <div class="t3-fila" data-i="1"><span class="t3-nombre">Ancho · ventricular hasta demostrar lo contrario</span><div class="t3-tira">${stripSVG('vt')}${medidaQRS('vt', true, '0,20 s')}</div></div></div>`;
  }
  if (kind === 'bloqueos') {
    return `<div class="info-visual t3-bloq">
      <div class="t3-pestanas">${BLOQUEOS.map(([, n], i) => `<span data-i="${i}">${n}</span>`).join('')}</div>
      <div class="t3-pila">${BLOQUEOS.map(([k], i) => `<div class="t3-tira apilada" data-i="${i}">${stripSVG(k)}${marcasBloqueo(k)}</div>`).join('')}</div>
      <p class="t3-pie" id="t3-pie"></p></div>`;
  }
  if (kind === 'caras') {
    return `<div class="info-visual t3-caras">
      <div class="t3-cabeza"><div class="t3-cc" id="t3-cc"></div><p class="t3-cara-txt" id="t3-cara"></p></div>
      ${panel12({}, 'p12-caras')}</div>`;
  }
  if (kind === 'arbol') {
    return `<div class="info-visual t3-arbol">${ARBOL.map(([q, a], i) => `<div class="t3-nodo" data-i="${i}"><b>${i + 1}</b><div><span>${q}</span><small>${a}</small></div></div>`).join('<i class="t3-flecha"></i>')}</div>`;
  }
  return '';
}

export function animarT3(kind, body) {
  const ciclo = (n, dur, pinta) => {
    let actual = -1;
    const b = new Bucle((t) => { const i = Math.floor(t / dur) % n; if (i !== actual) { actual = i; pinta(i); } });
    b.start();
    return () => b.stop();
  };
  if (kind === 'qrs') {
    const filas = [...body.querySelectorAll('.t3-qrs .t3-fila')];
    return ciclo(2, 2.8, (i) => filas.forEach((f, k) => f.classList.toggle('on', k === i)));
  }
  if (kind === 'bloqueos') {
    const tiras = [...body.querySelectorAll('.t3-pila .t3-tira')];
    const pest = [...body.querySelectorAll('.t3-pestanas span')];
    const pie = body.querySelector('#t3-pie');
    return ciclo(BLOQUEOS.length, 3.6, (i) => {
      tiras.forEach((t, k) => t.classList.toggle('on', k === i));
      pest.forEach((p, k) => p.classList.toggle('on', k === i));
      pie.innerHTML = `<b>${BLOQUEOS[i][1]}</b> · ${BLOQUEOS[i][2]}`;
    });
  }
  if (kind === 'caras') {
    const celdas = [...body.querySelectorAll('#p12-caras .p12-celda')];
    const txt = body.querySelector('#t3-cara');
    // El corazón gira hasta cada cara y enciende la arteria que la riega.
    const cc = new CorazonCoronario(body.querySelector('#t3-cc'));
    cc.start();
    const parar = ciclo(CARAS.length, 3.2, (i) => {
      const [id, nombre, derivs, arteria] = CARAS[i];
      celdas.forEach((c) => c.classList.toggle('marca', derivs.includes(c.dataset.d)));
      cc.mostrar(id, 'riego');
      txt.innerHTML = `<b>${nombre}</b><span>${derivs.join(', ')}</span><small>${arteria}</small>`;
    });
    return () => { parar(); cc.stop(); };
  }
  if (kind === 'arbol') {
    const nodos = [...body.querySelectorAll('.t3-arbol .t3-nodo')];
    return ciclo(ARBOL.length, 2.2, (i) => nodos.forEach((n, k) => { n.classList.toggle('on', k === i); n.classList.toggle('hecho', k < i); }));
  }
  return null;
}

/* ── Figuras para preguntas y para la diana ── */
export function figuraT3(step) {
  if (step.tiras) {
    return `<div class="info-visual t3-tiras">${step.tiras.map(([k, nombre]) => `<div class="t3-tira-n"><span>${nombre}</span>${stripSVG(k)}</div>`).join('')}</div>`;
  }
  if (step.doce) {
    const p = typeof step.doce === 'string' ? PATRONES[step.doce] : step.doce;
    const op = step.ocultarMarcas ? { ...p, marcar: [], espejo: [] } : p;
    return `<div class="info-visual t3-doce">${panel12(op)}</div>`;
  }
  if (step.derivs12) {
    const p = PATRONES[step.derivs12.patron] || {};
    return fila12(step.derivs12.derivs, { ...p, marcar: step.derivs12.marcar || [] });
  }
  return '';
}

export { CorazonCoronario };
