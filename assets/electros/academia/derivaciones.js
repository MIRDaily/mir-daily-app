/* ════════════════════════════════════════════════════════════════════════
   MIRElectro Academia — derivaciones.js
   El vector cardíaco en el plano frontal y lo que ve cada derivación.

   Física (Einthoven): en cada instante el corazón es un dipolo, un vector.
   Una derivación registra la PROYECCIÓN de ese vector sobre su eje:
   positiva si el vector apunta hacia su polo positivo, negativa si se aleja
   y casi nula (isodifásica) si va perpendicular. El trazado de cada
   derivación sale de aquí, así que la rueda y las ondas siempre cuadran.

   Ejes del sistema hexaxial (ángulos en grados, positivo hacia abajo):
   I 0°, II +60°, III +120°, aVF +90°, aVL −30°, aVR −150°.

   El latido es la suma de unos pocos vectores con su curso temporal:
   · P: hacia +60° (de la aurícula derecha a la izquierda y abajo).
   · QRS: fuerzas iniciales del tabique (de izquierda a derecha → q en I y
     aVL), la principal hacia el eje y las terminales hacia la base
     (arriba y a la derecha → s pequeña).
   · T: en el mismo sentido general que el QRS (concordante), pero su eje
     varía menos: se queda a medio camino de +45°.
   Tiempos en fracción de un latido de 0,8 s, como beatVoltage (ecgmini.js).
═══════════════════════════════════════════════════════════════════════════ */

export const EJES = { I: 0, II: 60, III: 120, aVR: -150, aVL: -30, aVF: 90 };
export const ORDEN = ['I', 'II', 'III', 'aVR', 'aVL', 'aVF'];

const rad = (g) => (g * Math.PI) / 180;
const g = (t, c, w) => Math.exp(-0.5 * ((t - c) / w) ** 2);

/** Componentes del latido para un eje del QRS dado: [centro, anchura, amplitud, ángulo]. */
function componentes(eje) {
  return [
    [0.09, 0.022, 0.16, 60],          // P
    [0.247, 0.007, 0.14, eje + 105],  // fuerzas iniciales (tabique)
    [0.268, 0.011, 1.15, eje],        // fuerza principal
    [0.291, 0.009, 0.3, eje - 165],   // fuerzas terminales (base)
    [0.52, 0.042, 0.32, 0.5 * eje + 22],   // T: su eje varía menos que el del QRS
  ];
}

/** Vector (x, y) del corazón en el instante f del latido; y positivo = hacia abajo. */
export function vector(f, eje = 60) {
  let x = 0, y = 0;
  for (const [c, w, a, ang] of componentes(eje)) {
    const k = a * g(f, c, w);
    x += k * Math.cos(rad(ang)); y += k * Math.sin(rad(ang));
  }
  return { x, y };
}

/** Voltaje (mV) que ve la derivación [d] en el instante f: la proyección del vector. */
export function voltaje(d, f, eje = 60) {
  const a = rad(EJES[d]);
  const v = vector(f, eje);
  return v.x * Math.cos(a) + v.y * Math.sin(a);
}

/** Trazado SVG de un latido de la derivación [d] dentro de un rectángulo. */
export function latidoD(d, eje, x0, y0, w, h, { f0 = 0.02, f1 = 0.68, n = 120 } = {}) {
  const base = y0 + h * 0.6, esc = h * 0.38;
  let s = '';
  for (let i = 0; i <= n; i++) {
    const f = f0 + (f1 - f0) * (i / n);
    s += (i ? 'L' : 'M') + (x0 + w * (i / n)).toFixed(1) + ' ' + (base - voltaje(d, f, eje) * esc).toFixed(1) + ' ';
  }
  return s;
}

/** Nombre clínico del eje. */
export function tipoEje(a) {
  const x = ((a + 180) % 360 + 360) % 360 - 180;
  if (x >= -30 && x <= 90) return { nombre: 'Eje normal', clase: 'normal' };
  if (x < -30 && x >= -90) return { nombre: 'Desviación izquierda', clase: 'izq' };
  if (x > 90 && x <= 180) return { nombre: 'Desviación derecha', clase: 'dcha' };
  return { nombre: 'Eje extremo', clase: 'extremo' };
}

/** La derivación más perpendicular al eje (la isodifásica). */
export function isodifasica(a) {
  let mejor = null, min = 9;
  for (const d of ORDEN) {
    const c = Math.abs(Math.cos(rad(a - EJES[d])));
    if (c < min) { min = c; mejor = d; }
  }
  return mejor;
}
