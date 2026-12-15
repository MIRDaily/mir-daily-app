/* ════════════════════════════════════════════════════════════════════════
   MIRElectro Academia — ritmos.js
   El trazado (mV) de un latido según dónde nace, en tiempo real (segundos
   desde que dispara el marcapasos), para el monitor de «Apaga el marcapasos»
   y para las tiras fijas de las preguntas.
     · sinusal      75 lpm: P delante de cada QRS, QRS estrecho.
     · union        45 lpm: sin P visible (escondida en el QRS), QRS estrecho.
     · ventricular  30 lpm: sin P, QRS ancho y raro, T contraria al QRS.
   Los tiempos van a juego con las fracciones de CorazonVivo (corazon.js).
═══════════════════════════════════════════════════════════════════════════ */

const g = (t, c, a, w) => a * Math.exp(-0.5 * ((t - c) / w) ** 2);

export const RITMOS = {
  sinusal: {
    nombre: 'Ritmo sinusal', marcapasos: 'Nodo sinusal', lpm: 75, rango: '60–100', ondaP: true, qrs: 'estrecho',
    v: (t) => g(t, 0.06, 0.14, 0.022) + g(t, 0.19, -0.08, 0.008) + g(t, 0.205, 1.15, 0.01) + g(t, 0.222, -0.25, 0.01) + g(t, 0.43, 0.3, 0.045),
  },
  union: {
    nombre: 'Ritmo de la unión', marcapasos: 'Unión AV', lpm: 45, rango: '40–60', ondaP: false, qrs: 'estrecho',
    v: (t) => g(t, 0.052, -0.07, 0.008) + g(t, 0.068, 1.05, 0.01) + g(t, 0.086, -0.22, 0.01) + g(t, 0.34, 0.28, 0.05),
  },
  ventricular: {
    nombre: 'Escape ventricular', marcapasos: 'Ventrículo', lpm: 30, rango: '20–40', ondaP: false, qrs: 'ancho',
    v: (t) => g(t, 0.1, 0.95, 0.036) + g(t, 0.19, -0.42, 0.036) + g(t, 0.52, -0.4, 0.07),
  },
};

export const ciclo = (ritmo) => 60 / RITMOS[ritmo].lpm;

/** Tira fija de varios latidos en SVG (papel milimetrado incluido). */
export function tiraRitmoSVG(ritmo, { segundos = 4.8, ancho = 320, alto = 110, desfase = 0.35 } = {}) {
  const mmPx = ancho / (segundos * 25);
  const base = alto * 0.62;
  const escala = mmPx * 10;
  const T = ciclo(ritmo);
  const v = RITMOS[ritmo].v;
  let d = '';
  const n = Math.round(ancho);
  for (let i = 0; i <= n; i++) {
    const t = (i / n) * segundos;
    let tt = (t - desfase) % T;
    if (tt < 0) tt += T;
    const y = base - v(tt) * escala;
    d += (i ? 'L' : 'M') + ((i / n) * ancho).toFixed(1) + ' ' + y.toFixed(1) + ' ';
  }
  const fino = mmPx.toFixed(3);
  const grueso = (mmPx * 5).toFixed(3);
  const id = 'tr' + Math.random().toString(36).slice(2, 7);
  return `<svg viewBox="0 0 ${ancho} ${alto}" class="scene-svg tira-ritmo" xmlns="http://www.w3.org/2000/svg">
    <defs><pattern id="${id}f" width="${fino}" height="${fino}" patternUnits="userSpaceOnUse"><path d="M${fino} 0 L0 0 0 ${fino}" fill="none" stroke="rgba(212,151,140,0.2)" stroke-width=".6"/></pattern>
    <pattern id="${id}g" width="${grueso}" height="${grueso}" patternUnits="userSpaceOnUse"><rect width="${grueso}" height="${grueso}" fill="url(#${id}f)"/><path d="M${grueso} 0 L0 0 0 ${grueso}" fill="none" stroke="rgba(212,151,140,0.5)" stroke-width="1"/></pattern></defs>
    <rect width="${ancho}" height="${alto}" fill="#FFF7F4"/><rect width="${ancho}" height="${alto}" fill="url(#${id}g)"/>
    <path d="${d}" fill="none" stroke="#241c1a" stroke-width="1.8" stroke-linejoin="round"/></svg>`;
}
