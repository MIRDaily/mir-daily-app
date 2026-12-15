/* ════════════════════════════════════════════════════════════════════════
   MIRElectro Academia — tramo2.js
   Pasos y visuales del tramo 2 («Leer con método»):
     · visual 'metodo'      tira sinusal recorrida con los 5 pasos de lectura.
     · paso 'lectura'       lee tú un ECG en 5 preguntas cortas.
     · visual 'proyeccion'  el vector gira dejando su bucle y las 6 derivaciones
                            de miembros dibujan su proyección (Einthoven).
     · paso 'eje'           arrastra el vector: los 6 QRS cambian en vivo.
     · figuras de pregunta  complejos de varias derivaciones, tiras de ritmo y
                            la cara inferior.
   Todo con huecos de tamaño fijo: nada cambia de alto mientras se anima.
═══════════════════════════════════════════════════════════════════════════ */
import { EJES, ORDEN, vector, voltaje, latidoD, tipoEje, isodifasica } from './derivaciones.js';
import { stripSVG } from './strips.js';
import { SILUETA } from './corazon.js';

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

function aviso(body, ok, msg) {
  let fb = body.querySelector('.step-fb');
  if (!fb) { fb = document.createElement('div'); body.appendChild(fb); }
  fb.className = 'step-fb show ' + (ok ? 'ok' : 'no');
  fb.innerHTML = `<span class="material-symbols-outlined">${ok ? 'check_circle' : 'info'}</span><p>${msg}</p>`;
}

const ga = (t, c, a, w) => a * Math.exp(-0.5 * ((t - c) / w) ** 2);

/* ── Tira de una derivación II con marcas de lectura ─────────────────────
   Latido: P centrada en pc, R en rc (s desde el inicio del latido).
   PR ≈ rc − pc + 0,013 s · QRS ≈ 0,07 s · QT ≈ 0,35 s (Bazett normal a 75 lpm). */
function tiraLectura({ pc = 0.06, rc = 0.205, segundos = 4, rr = 0.8, inicio = 0.12, idSuf = 'a' } = {}) {
  const W = 320, H = 124, pxs = W / segundos, mm = pxs / 25;
  const base = 78, esc = mm * 10;
  const v = (t) => {
    let y = 0;
    for (let b = inicio - rr; b < segundos + rr; b += rr) {
      const u = t - b;
      if (u < -0.1 || u > 0.75) continue;
      y += ga(u, pc, 0.14, 0.022) + ga(u, rc - 0.015, -0.08, 0.008) + ga(u, rc, 1.15, 0.01) + ga(u, rc + 0.017, -0.25, 0.01) + ga(u, rc + 0.225, 0.3, 0.045);
    }
    return y;
  };
  let d = '';
  for (let i = 0; i <= W; i++) { const t = i / pxs; d += (i ? 'L' : 'M') + i + ' ' + (base - v(t) * esc).toFixed(1) + ' '; }
  const X = (t) => +(t * pxs).toFixed(1);
  const latidos = [];
  for (let b = inicio; b + 0.6 < segundos; b += rr) latidos.push(b);
  const b2 = latidos[1];
  const yR = base - 1.15 * esc;
  const pr = rc - pc + 0.013;
  const coma = (n) => n.toFixed(2).replace('.', ',');
  const fino = mm.toFixed(3), grueso = (mm * 5).toFixed(3);
  const marcas = {
    1: latidos.map((b) => `<circle class="lm-anillo" cx="${X(b + pc)}" cy="${base - 0.14 * esc - 2}" r="7"/>`).join('')
      + latidos.slice(0, -1).map((b) => `<path class="lm-rr" d="M${X(b + rc)} 12 L${X(b + rc + rr)} 12"/><path class="lm-tic" d="M${X(b + rc)} 8 L${X(b + rc)} 16 M${X(b + rc + rr)} 8 L${X(b + rc + rr)} 16"/>`).join('')
      + `<text class="lm-txt" x="${X(latidos[0] + rc) + 4}" y="26">R-R iguales</text>`,
    2: `<rect class="lm-banda" x="${X(b2 + rc)}" y="4" width="${X(rr)}" height="${H - 8}"/>`
      + Array.from({ length: Math.round(rr / 0.2) }, (_, k) => `<rect class="lm-cuadro" x="${X(b2 + rc + k * 0.2)}" y="${base - 5 * mm * 4}" width="${(mm * 5).toFixed(1)}" height="${(mm * 5).toFixed(1)}"/>`).join('')
      + `<text class="lm-txt" x="${X(b2 + rc) + 3}" y="${H - 8}">${Math.round(rr / 0.2)} cuadros → ${Math.round(300 / (rr / 0.2))} lpm</text>`,
    3: `<g class="lm-ejes" transform="translate(${W - 104} 4)"><rect width="100" height="50" rx="8"/>`
      + `<text x="8" y="13">I</text><path d="${latidoD('I', 60, 4, 6, 44, 44, { f0: 0.2, f1: 0.34, n: 40 })}"/>`
      + `<text x="56" y="13">aVF</text><path d="${latidoD('aVF', 60, 52, 6, 44, 44, { f0: 0.2, f1: 0.34, n: 40 })}"/></g>`,
    4: (() => {
      const pOn = b2 + pc - 0.044, qOn = b2 + rc - 0.031, sOff = b2 + rc + 0.037, tOff = b2 + rc + 0.315;
      const fila = (a, b, y, txt, cls = '') => `<path class="lm-cota ${cls}" d="M${X(a)} ${y - 4} L${X(a)} ${y + 4} M${X(a)} ${y} L${X(b)} ${y} M${X(b)} ${y - 4} L${X(b)} ${y + 4}"/><text class="lm-txt ${cls}" x="${X(b) + 4}" y="${y + 3.5}">${txt}</text>`;
      return fila(pOn, qOn, base + 20, `PR ${coma(pr)}`, pr > 0.2 ? 'mal' : '') + fila(qOn, sOff, base + 34, 'QRS 0,07') + fila(qOn, tOff, 14, 'QT 0,35');
    })(),
    5: `<rect class="lm-st" x="${X(b2 + rc + 0.037)}" y="${base - 7}" width="${X(0.09)}" height="14" rx="4"/>`
      + `<ellipse class="lm-t" cx="${X(b2 + rc + 0.225)}" cy="${base - 0.3 * esc / 2}" rx="${X(0.1)}" ry="${(0.3 * esc / 2 + 5).toFixed(1)}"/>`
      + `<text class="lm-txt" x="${X(b2 + rc + 0.04)}" y="${base + 26}">ST plano · T positiva</text>`,
  };
  const svg = `<svg viewBox="0 0 ${W} ${H}" class="scene-svg lm-svg" xmlns="http://www.w3.org/2000/svg">
    <defs><pattern id="lmf${idSuf}" width="${fino}" height="${fino}" patternUnits="userSpaceOnUse"><path d="M${fino} 0 L0 0 0 ${fino}" fill="none" stroke="rgba(212,151,140,0.18)" stroke-width=".6"/></pattern>
    <pattern id="lmg${idSuf}" width="${grueso}" height="${grueso}" patternUnits="userSpaceOnUse"><rect width="${grueso}" height="${grueso}" fill="url(#lmf${idSuf})"/><path d="M${grueso} 0 L0 0 0 ${grueso}" fill="none" stroke="rgba(212,151,140,0.45)" stroke-width="1"/></pattern></defs>
    <rect width="${W}" height="${H}" fill="#FFF7F4"/><rect width="${W}" height="${H}" fill="url(#lmg${idSuf})"/>
    ${[1, 2, 3, 4, 5].map((k) => `<g class="lm-capa" data-paso="${k}">${marcas[k]}</g>`).join('')}
    <path d="${d}" fill="none" stroke="#241c1a" stroke-width="1.9" stroke-linejoin="round"/>
    <text class="lm-der" x="6" y="${H - 8}">II</text></svg>`;
  return svg;
}

const PASOS = [
  ['Ritmo', 'P antes de cada QRS, R-R iguales.'],
  ['Frecuencia', '300 ÷ cuadros grandes de R a R.'],
  ['Eje', 'I y aVF positivos: normal.'],
  ['Intervalos', 'PR, QRS y QT en rango.'],
  ['Morfología', 'Q, ST y T normales.'],
];
const pasosHTML = (id) => `<div class="met-pasos" id="${id}">${PASOS.map((p, i) => `<span class="met-paso" data-i="${i}">${i + 1}</span>`).join('<i></i>')}</div>`;

/* ── Visuales de los pasos de información ── */
export function visualT2(kind) {
  if (kind === 'metodo') {
    return `<div class="info-visual metodo">${tiraLectura({ idSuf: 'm' })}${pasosHTML('met-pasos')}
      <p class="met-txt" id="met-txt"></p></div>`;
  }
  if (kind === 'proyeccion') return `<div class="info-visual proy"><canvas class="proy-c" id="proy-c"></canvas></div>`;
  return '';
}

export function animarT2(kind, body) {
  if (kind === 'metodo') {
    const capas = [...body.querySelectorAll('.metodo .lm-capa')];
    const puntos = [...body.querySelectorAll('#met-pasos .met-paso')];
    const txt = body.querySelector('#met-txt');
    let actual = -1;
    const bucle = new Bucle((t) => {
      const i = Math.floor(t / 2.6) % 5;
      if (i === actual) return;
      actual = i;
      capas.forEach((c, k) => c.classList.toggle('on', k === i));
      puntos.forEach((p, k) => { p.classList.toggle('on', k === i); p.classList.toggle('hecho', k < i); });
      txt.innerHTML = `<b>${PASOS[i][0]}</b> · ${PASOS[i][1]}`;
    });
    bucle.start();
    return () => bucle.stop();
  }
  if (kind === 'proyeccion') return proyeccion(body.querySelector('#proy-c'));
  return null;
}

/* ── El vector y sus seis miradas (canvas) ──────────────────────────────── */
function proyeccion(canvas) {
  const ctx = canvas.getContext('2d');
  let W = 0, H = 0;
  const ajustar = () => {
    const r = canvas.getBoundingClientRect();
    const dpr = Math.min(3, window.devicePixelRatio || 1);
    canvas.width = Math.round(r.width * dpr); canvas.height = Math.round(r.height * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    W = r.width; H = r.height;
  };
  const COL = (f) => (f < 0.18 ? '#D4978C' : f < 0.36 ? '#4F86C6' : '#6FA06C');
  const CICLO = 3.4;
  const pinta = (f) => {
    if (!W) return;
    ctx.clearRect(0, 0, W, H);
    // Rueda hexaxial a la izquierda.
    const R = Math.min(H * 0.42, W * 0.24), cx = R + 16, cy = H / 2;
    const escV = R * 0.78;
    ctx.lineWidth = 1;
    for (const d of ORDEN) {
      const a = EJES[d] * Math.PI / 180;
      const v = voltaje(d, f);
      ctx.strokeStyle = 'rgba(125,138,150,.35)'; ctx.setLineDash([3, 3]);
      ctx.beginPath(); ctx.moveTo(cx - Math.cos(a) * R, cy - Math.sin(a) * R); ctx.lineTo(cx + Math.cos(a) * R, cy + Math.sin(a) * R); ctx.stroke();
      ctx.setLineDash([]);
      const fuerte = v > 0.35;
      ctx.fillStyle = fuerte ? '#B87A6F' : '#9AA3AD';
      ctx.font = `${fuerte ? 700 : 600} ${fuerte ? 10.5 : 9.5}px Lexend, sans-serif`;
      ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
      ctx.fillText(d, cx + Math.cos(a) * (R + 10), cy + Math.sin(a) * (R + 9));
    }
    // Bucle que va dejando la punta del vector, coloreado por fases (P, QRS, T).
    ctx.lineWidth = 2; ctx.lineCap = 'round';
    let prev = null;
    const n = Math.max(2, Math.floor(f * 260));
    for (let i = 0; i <= n; i++) {
      const ff = (f * i) / n;
      const p = vector(ff);
      const pt = [cx + p.x * escV, cy + p.y * escV];
      if (prev) { ctx.strokeStyle = COL(ff); ctx.globalAlpha = 0.55; ctx.beginPath(); ctx.moveTo(prev[0], prev[1]); ctx.lineTo(pt[0], pt[1]); ctx.stroke(); }
      prev = pt;
    }
    ctx.globalAlpha = 1;
    // El vector de este instante.
    const p = vector(f);
    const tx = cx + p.x * escV, ty = cy + p.y * escV;
    ctx.strokeStyle = COL(f); ctx.lineWidth = 2.6;
    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(tx, ty); ctx.stroke();
    const ang = Math.atan2(ty - cy, tx - cx), largo = Math.hypot(tx - cx, ty - cy);
    if (largo > 7) {
      ctx.fillStyle = COL(f); ctx.beginPath();
      ctx.moveTo(tx, ty); ctx.lineTo(tx - Math.cos(ang - 0.45) * 7, ty - Math.sin(ang - 0.45) * 7); ctx.lineTo(tx - Math.cos(ang + 0.45) * 7, ty - Math.sin(ang + 0.45) * 7); ctx.fill();
    }
    ctx.fillStyle = '#2C3E50'; ctx.beginPath(); ctx.arc(cx, cy, 2.4, 0, 7); ctx.fill();
    // Las seis derivaciones a la derecha, en dos columnas.
    const x0 = cx + R + 26, anchoCol = (W - x0 - 6) / 2, altoFila = H / 3;
    const cols = [['I', 'II', 'III'], ['aVR', 'aVL', 'aVF']];
    cols.forEach((col, c) => col.forEach((d, r) => {
      const gx = x0 + c * anchoCol, gy = r * altoFila;
      const base = gy + altoFila * 0.62, esc = altoFila * 0.36;
      const X = (ff) => gx + 16 + (anchoCol - 22) * ((ff - 0.02) / 0.66);
      ctx.fillStyle = '#7D8A96'; ctx.font = '600 9.5px Lexend, sans-serif'; ctx.textAlign = 'left';
      ctx.fillText(d, gx, gy + altoFila * 0.3);
      ctx.strokeStyle = 'rgba(36,28,26,.12)'; ctx.lineWidth = 1.2; ctx.beginPath();
      for (let i = 0; i <= 80; i++) { const ff = 0.02 + 0.66 * i / 80; const y = base - voltaje(d, ff) * esc; i ? ctx.lineTo(X(ff), y) : ctx.moveTo(X(ff), y); }
      ctx.stroke();
      const hasta = Math.min(0.68, f);
      if (hasta > 0.02) {
        ctx.strokeStyle = '#241c1a'; ctx.lineWidth = 1.6; ctx.beginPath();
        const m = Math.max(2, Math.round(80 * (hasta - 0.02) / 0.66));
        for (let i = 0; i <= m; i++) { const ff = 0.02 + (hasta - 0.02) * i / m; const y = base - voltaje(d, ff) * esc; i ? ctx.lineTo(X(ff), y) : ctx.moveTo(X(ff), y); }
        ctx.stroke();
        if (f < 0.68) { ctx.fillStyle = COL(f); ctx.beginPath(); ctx.arc(X(hasta), base - voltaje(d, hasta) * esc, 2.6, 0, 7); ctx.fill(); }
      }
    }));
  };
  setTimeout(ajustar, 40);
  const bucle = new Bucle((t) => pinta((t / CICLO) % 1));
  bucle.start();
  const rz = () => ajustar();
  window.addEventListener('resize', rz);
  return () => { bucle.stop(); window.removeEventListener('resize', rz); };
}

/* ── Figuras para las preguntas ── */
export function figuraT2(step) {
  if (step.complejos) {
    const { eje, derivs } = step.complejos;
    return `<div class="info-visual compl">${derivs.map((d) => `<div class="compl-d"><span>${d}</span>
      <svg viewBox="0 0 90 70"><line x1="0" x2="90" y1="42" y2="42" class="compl-base"/><path d="${latidoD(d, eje, 2, 0, 86, 70, { f0: 0.03, f1: 0.66, n: 90 })}"/></svg></div>`).join('')}</div>`;
  }
  if (step.figura === 'cara-inferior') {
    // La misma silueta anatómica del corazón de las lecciones, apoyada en el diafragma.
    return `<div class="info-visual cara"><svg viewBox="0 0 240 156" class="scene-svg">
      <defs><clipPath id="cara-abajo"><rect x="0" y="196" width="240" height="80"/></clipPath></defs>
      <g transform="translate(60 2) scale(0.5) rotate(-8 124 150)">
        <path class="cara-vaso" d="${SILUETA.aorta}"/><path class="cara-vena" d="${SILUETA.cava}"/>
        <path class="cara-corazon" d="${SILUETA.corazon}"/>
        <path class="cara-inf" d="${SILUETA.corazon}" clip-path="url(#cara-abajo)"/>
        <path class="cara-surco" d="M44 131 Q124 146 206 127"/>
      </g>
      <path class="cara-diafragma" d="M14 140 Q120 120 226 140"/>
      <text class="cara-txt" x="6" y="98">cara inferior</text>
      <path class="cara-guia" d="M60 101 L98 116"/>
      <text class="cara-txt suave" x="226" y="152" text-anchor="end">diafragma</text></svg></div>`;
  }
  if (step.tira && !step.tiraPropia) {
    return `<div class="info-visual tira-holder"><span class="tira-deriv">II</span>${stripSVG(step.tira)}</div>`;
  }
  return '';
}

/* ── Pasos nuevos ── */
export const RENDERERS_T2 = {
  /* Lee tú un ECG: cinco preguntas cortas, una por paso del método. */
  lectura(ctx) {
    const { body, step, unlock } = ctx;
    const P = step.preguntas;
    body.innerHTML = `<p class="prompt">${step.prompt}</p>
      <div class="info-visual lec">${tiraLectura({ pc: step.pc ?? 0.06, rc: step.rc ?? 0.205, idSuf: 'l' })}</div>
      ${pasosHTML('lec-pasos')}
      <div class="lec-panel">
        <p class="lec-q" id="lec-q"></p>
        <div class="lec-ops" id="lec-ops"></div>
        <p class="lec-pista" id="lec-pista"></p>
      </div>`;
    const capas = [...body.querySelectorAll('.lec .lm-capa')];
    const puntos = [...body.querySelectorAll('#lec-pasos .met-paso')];
    const q = body.querySelector('#lec-q'), ops = body.querySelector('#lec-ops'), pista = body.querySelector('#lec-pista');
    let i = 0;
    const mostrar = () => {
      puntos.forEach((p, k) => { p.classList.toggle('on', k === i); p.classList.toggle('hecho', k < i); });
      if (i >= P.length) {
        q.innerHTML = `<b>Conclusión</b> · ${step.conclusion}`;
        capas.forEach((c, k) => c.classList.toggle('on', k === (step.capaFinal ?? 3)));
        ops.innerHTML = `<div class="lec-resumen">${P.map((p) => `<span>${p.r}</span>`).join('')}</div>`;
        pista.textContent = '';
        body.querySelector('.lec-panel').classList.add('fin');
        unlock();
        return;
      }
      const p = P[i];
      q.innerHTML = `<b>${PASOS[i][0]}</b> · ${p.q}`;
      pista.textContent = '';
      ops.innerHTML = p.ops.map((o, k) => `<button class="lec-op" data-k="${k}">${o}</button>`).join('');
      ops.querySelectorAll('.lec-op').forEach((b) => b.addEventListener('click', () => {
        if (+b.dataset.k === p.ok) {
          b.classList.add('ok');
          capas.forEach((c, k) => c.classList.toggle('on', k === i));
          ops.querySelectorAll('.lec-op').forEach((x) => { x.disabled = true; });
          setTimeout(() => { i++; mostrar(); }, 650);
        } else {
          b.classList.add('mal'); b.disabled = true;
          pista.textContent = p.pista || 'Fíjate en la tira.';
        }
      }));
    };
    mostrar();
    return {};
  },

  /* El eje: arrastra el vector y mira los seis QRS. */
  eje(ctx) {
    const { body, step, unlock } = ctx;
    const R = 96;
    const sector = (a0, a1, cls) => {
      const p = (a) => [Math.cos(a * Math.PI / 180) * R, Math.sin(a * Math.PI / 180) * R];
      const [x0, y0] = p(a0), [x1, y1] = p(a1);
      return `<path class="eje-sec ${cls}" d="M0 0 L${x0.toFixed(1)} ${y0.toFixed(1)} A${R} ${R} 0 ${a1 - a0 > 180 ? 1 : 0} 1 ${x1.toFixed(1)} ${y1.toFixed(1)} Z"/>`;
    };
    const ejesSVG = ORDEN.map((d) => {
      const a = EJES[d] * Math.PI / 180;
      return `<line class="eje-der" data-d="${d}" x1="${(-Math.cos(a) * R).toFixed(1)}" y1="${(-Math.sin(a) * R).toFixed(1)}" x2="${(Math.cos(a) * R).toFixed(1)}" y2="${(Math.sin(a) * R).toFixed(1)}"/>
        <text class="eje-lbl" data-d="${d}" x="${(Math.cos(a) * (R + 16)).toFixed(1)}" y="${(Math.sin(a) * (R + 14)).toFixed(1)}">${d}</text>`;
    }).join('');
    body.innerHTML = `<p class="prompt">${step.prompt}</p>
      <div class="eje-caja">
        <svg class="eje-rueda" viewBox="-128 -124 256 248" xmlns="http://www.w3.org/2000/svg">
          ${sector(-30, 90, 'normal')}${sector(-90, -30, 'izq')}${sector(90, 180, 'dcha')}${sector(-180, -90, 'extremo')}
          <circle class="eje-borde" r="${R}"/>
          ${ejesSVG}
          <g id="eje-vec"><line class="eje-flecha" x1="0" y1="0" x2="${R - 8}" y2="0"/><path class="eje-punta" d="M${R - 2} 0 L${R - 14} -6 L${R - 14} 6 Z"/><circle class="eje-asa" cx="${R - 8}" cy="0" r="12"/></g>
          <circle class="eje-centro" r="3"/>
        </svg>
        <div class="eje-derivs">${ORDEN.map((d) => `<div class="eje-d" data-d="${d}"><span>${d}</span><svg viewBox="0 0 90 56"><line class="compl-base" x1="0" x2="90" y1="34" y2="34"/><path id="ed-${d}"/></svg></div>`).join('')}</div>
      </div>
      <div class="eje-lectura"><b id="eje-g">+60°</b><span id="eje-t">Eje normal</span><span class="eje-iso" id="eje-i">isodifásica aVL</span></div>`;
    const svg = body.querySelector('.eje-rueda');
    const vec = body.querySelector('#eje-vec');
    let eje = 60, hecho = false;
    const pon = (a) => {
      eje = Math.round(a / 5) * 5;
      if (eje > 180) eje -= 360;
      if (eje <= -180) eje += 360;
      vec.setAttribute('transform', `rotate(${eje})`);
      const tipo = tipoEje(eje), iso = isodifasica(eje);
      body.querySelector('#eje-g').textContent = `${eje > 0 ? '+' : ''}${eje}°`;
      const t = body.querySelector('#eje-t'); t.textContent = tipo.nombre; t.className = 'eje-t ' + tipo.clase;
      body.querySelector('#eje-i').textContent = `isodifásica ${iso}`;
      body.querySelectorAll('.eje-der').forEach((l) => l.classList.toggle('iso', l.dataset.d === iso));
      body.querySelectorAll('.eje-lbl').forEach((l) => l.classList.toggle('iso', l.dataset.d === iso));
      body.querySelectorAll('.eje-d').forEach((c) => c.classList.toggle('iso', c.dataset.d === iso));
      for (const d of ORDEN) body.querySelector(`#ed-${d}`).setAttribute('d', latidoD(d, eje, 2, 0, 86, 56, { f0: 0.03, f1: 0.66, n: 90 }));
      svg.classList.toggle('logrado', tipo.clase === step.objetivo);
      if (!hecho && tipo.clase === step.objetivo) { hecho = true; aviso(body, true, step.ok); unlock(); }
    };
    const angulo = (e) => {
      const r = svg.getBoundingClientRect();
      const x = (e.clientX - r.left) / r.width * 256 - 128, y = (e.clientY - r.top) / r.height * 248 - 124;
      return Math.atan2(y, x) * 180 / Math.PI;
    };
    let arrastrando = false;
    svg.addEventListener('pointerdown', (e) => { arrastrando = true; svg.setPointerCapture(e.pointerId); pon(angulo(e)); });
    svg.addEventListener('pointermove', (e) => { if (arrastrando) pon(angulo(e)); });
    svg.addEventListener('pointerup', () => { arrastrando = false; });
    svg.addEventListener('pointercancel', () => { arrastrando = false; });
    pon(60);
    return {};
  },
};
