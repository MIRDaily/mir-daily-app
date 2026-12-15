/* ════════════════════════════════════════════════════════════════════════
   MIRElectro Academia — doce.js
   Un ECG de 12 derivaciones en miniatura (un latido por derivación).
   · Miembros: proyección del vector frontal (derivaciones.js).
   · Precordiales: progresión normal de la R (V1 rS → V6 qR); V4R como V1
     (derecha) y V8 como una lateral pequeña (posterior).
   · ST: elevación convexa desde el punto J hasta el final de la T, o
     descenso; se le pasa por derivación en mV (1 mm = 0,1 mV).
═══════════════════════════════════════════════════════════════════════════ */
import { voltaje as frontal } from './derivaciones.js';

const g = (t, c, a, w) => a * Math.exp(-0.5 * ((t - c) / w) ** 2);
const sm = (a, b, x) => { const k = Math.max(0, Math.min(1, (x - a) / (b - a))); return k * k * (3 - 2 * k); };
const MIEMBROS = ['I', 'II', 'III', 'aVR', 'aVL', 'aVF'];

const PRECORDIALES = {
  V1: { q: 0, r: 0.25, s: -1.0, t: -0.04 },
  V2: { q: 0, r: 0.45, s: -1.1, t: 0.32 },
  V3: { q: 0, r: 0.75, s: -0.8, t: 0.38 },
  V4: { q: 0, r: 1.25, s: -0.45, t: 0.36 },
  V5: { q: -0.07, r: 1.3, s: -0.22, t: 0.3 },
  V6: { q: -0.07, r: 1.05, s: -0.12, t: 0.26 },
  V4R: { q: 0, r: 0.2, s: -0.7, t: 0.04 },
  V8: { q: -0.05, r: 0.5, s: -0.22, t: 0.14 },
};

function precordial(d, f, mod = {}) {
  const p = { ...PRECORDIALES[d], ...mod };
  return g(f, 0.09, 0.08, 0.022) + g(f, 0.25, p.q, 0.007) + g(f, 0.266, p.r, 0.01) + g(f, 0.286, p.s, 0.011) + g(f, 0.52, p.t, 0.042);
}

/* ST: sube (o baja) en el punto J y vuelve al final de la T; si sube, algo convexo. */
function st(f, a) {
  if (!a) return 0;
  const forma = a > 0 ? 1 + 0.25 * Math.sin(Math.PI * sm(0.3, 0.55, f)) : 1;
  return a * sm(0.288, 0.305, f) * (1 - sm(0.5, 0.6, f)) * forma;
}

export function voltaje12(d, f, op = {}) {
  const base = MIEMBROS.includes(d) ? frontal(d, f, op.eje ?? 60) : precordial(d, f, op.mod?.[d]);
  return base + st(f, op.st?.[d] || 0);
}

function trazo(d, op, x0, y0, w, h) {
  const base = y0 + h * 0.56, esc = h * 0.3;
  let s = '';
  for (let i = 0; i <= 90; i++) {
    const f = 0.03 + 0.63 * (i / 90);
    s += (i ? 'L' : 'M') + (x0 + w * (i / 90)).toFixed(1) + ' ' + (base - voltaje12(d, f, op) * esc).toFixed(1) + ' ';
  }
  return { d: s, base };
}

export const DISPOSICION = [['I', 'aVR', 'V1', 'V4'], ['II', 'aVL', 'V2', 'V5'], ['III', 'aVF', 'V3', 'V6']];

/** ECG de 12 derivaciones (3 × 4). op: { st, mod, eje, marcar: [derivs], espejo: [derivs] }. */
export function panel12(op = {}, id = 'p12') {
  const W = 320, cw = 80, ch = 46, H = ch * 3;
  const marcar = new Set(op.marcar || []), espejo = new Set(op.espejo || []);
  let celdas = '';
  DISPOSICION.forEach((fila, r) => fila.forEach((d, c) => {
    const x = c * cw, y = r * ch;
    const { d: path, base } = trazo(d, op, x + 4, y + 4, cw - 8, ch - 4);
    const cls = marcar.has(d) ? ' marca' : espejo.has(d) ? ' espejo' : '';
    celdas += `<g class="p12-celda${cls}" data-d="${d}"><rect class="p12-fondo" x="${x + 1}" y="${y + 1}" width="${cw - 2}" height="${ch - 2}" rx="6"/>
      <line class="p12-base" x1="${x + 4}" x2="${x + cw - 4}" y1="${base.toFixed(1)}" y2="${base.toFixed(1)}"/>
      <path class="p12-traza" d="${path}"/><text class="p12-lbl" x="${x + 6}" y="${y + 12}">${d}</text></g>`;
  }));
  return `<svg viewBox="0 0 ${W} ${H}" class="scene-svg p12" xmlns="http://www.w3.org/2000/svg" id="${id}">${celdas}</svg>`;
}

/** Unas pocas derivaciones en fila (incluidas V4R o V8). */
export function fila12(derivs, op = {}) {
  const marcar = new Set(op.marcar || []);
  return `<div class="info-visual compl">${derivs.map((d) => {
    const { d: path, base } = trazo(d, op, 2, 2, 86, 66);
    return `<div class="compl-d${marcar.has(d) ? ' marca' : ''}"><span>${d}</span><svg viewBox="0 0 90 70"><line class="compl-base" x1="0" x2="90" y1="${base.toFixed(1)}" y2="${base.toFixed(1)}"/><path d="${path}"/></svg></div>`;
  }).join('')}</div>`;
}

/* Patrones del curso, con su base: */
export const PATRONES = {
  // SCACEST inferior: ST↑ en II, III, aVF (más en III que en II: sugiere CD) y descenso recíproco en I y aVL.
  inferior: { st: { II: 0.3, III: 0.42, aVF: 0.36, I: -0.12, aVL: -0.22, V2: -0.06 }, marcar: ['II', 'III', 'aVF'], espejo: ['I', 'aVL'] },
  // SCACEST anterior: ST↑ en V2-V4 (DA), algo en V1 y V5; recíproco leve inferior.
  anterior: { st: { V1: 0.15, V2: 0.35, V3: 0.45, V4: 0.4, V5: 0.18, III: -0.1, aVF: -0.08 }, marcar: ['V2', 'V3', 'V4'], espejo: ['III', 'aVF'] },
  // Posterior: imagen especular en V1-V2 (R alta, ST↓, T positiva) y ST↑ en V8.
  posterior: { st: { V1: -0.2, V2: -0.26, V8: 0.15 }, mod: { V1: { r: 0.8, s: -0.35, t: 0.28 }, V2: { r: 1.0, s: -0.35, t: 0.36 } }, marcar: ['V1', 'V2', 'V8'] },
  // VD: ST↑ en V4R (≥ 1 mm) junto al inferior.
  vd: { st: { II: 0.3, III: 0.42, aVF: 0.36, V4R: 0.18, V1: 0.08 }, marcar: ['V4R', 'III'] },
};
