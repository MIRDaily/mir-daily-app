/* ════════════════════════════════════════════════════════════════════════
   MIRElectro Academia — curriculum.js
   Ruta de aprendizaje. Cada módulo agrupa pasos; cada paso tiene un `type`
   que academia.js sabe renderizar como una tarjeta interactiva.

   Tipos de paso:
     info        texto + ilustración (onda o icono)
     conduction  animación impulso ↔ ECG (con reproducción y barra de avance)
     hotspot     tocar la zona correcta de una escena ('heart' | 'waves')
     choice      pregunta de opción múltiple con explicación
     caliper     medir un intervalo con el compás
     rate        calcular la frecuencia con la regla de los cuadros grandes
     axis        rotar el eje eléctrico y leer I / aVF
     reveal      desplegar una lista (aprendizaje por descubrimiento)
     summary     cierre del módulo
═══════════════════════════════════════════════════════════════════════════ */

export const MODULES = [
  /* ─── MÓDULO 0 ──────────────────────────────────────────────────────── */
  {
    id: 'm0', icon: 'bolt', color: '#D4978C',
    title: 'El corazón eléctrico',
    subtitle: 'La mecánica que hay detrás del trazo',
    steps: [
      {
        type: 'info', kicker: 'Idea base', title: 'Primero la chispa, luego el latido',
        visual: 'corazon-latido',
        body: 'Cada latido empieza con una onda eléctrica y, justo detrás, el músculo se contrae. El ECG dibuja la electricidad, no el bombeo.',
        points: [
          'La electricidad siempre va por delante de la contracción',
          'Puede haber ECG sin pulso: actividad eléctrica sin pulso (AESP)',
        ],
      },
      {
        type: 'conduction', kicker: 'Obsérvalo latir', title: 'El viaje del impulso',
        focus: 'struct',
        body: 'Del nodo sinusal a los ventrículos. El nodo AV frena el impulso; el His y el Purkinje lo aceleran.',
      },
      {
        type: 'hotspot', kicker: 'Tú lo diriges', title: '¿Dónde nace el impulso normal?',
        scene: 'corazon', target: 'sa',
        prompt: 'Toca la estructura donde se origina el latido en un corazón sano.',
        ok: '¡Exacto! El nodo sinusal, en la aurícula derecha junto a la cava superior, es el marcapasos fisiológico: 60–100 disparos por minuto.',
        hint: 'Está en la aurícula derecha, arriba. Ojo: en el dibujo, la derecha del paciente queda a tu izquierda.',
      },
      {
        type: 'choice', kicker: 'Comprende el porqué', title: 'El freno del nodo AV',
        prompt: '¿Para qué sirve que el nodo AV retrase el impulso unos milisegundos?',
        options: [
          { text: 'Para que las aurículas terminen de vaciarse antes de que se contraigan los ventrículos', correct: true },
          { text: 'Para acelerar la frecuencia cardíaca', correct: false },
          { text: 'Para generar la onda T', correct: false },
        ],
        why: 'Ese retraso (el segmento PR) da tiempo a que la sangre pase de aurículas a ventrículos. Y tiene un segundo trabajo: hace de filtro. En una fibrilación auricular, con las aurículas a 400 por minuto, el nodo AV deja pasar solo una parte y salva a los ventrículos.',
      },
      {
        type: 'marcapasos', kicker: 'Experimenta', title: 'Apaga el marcapasos',
        body: 'Manda siempre el marcapasos más rápido. Apágalos de uno en uno.',
      },
      {
        type: 'choice', kicker: 'Pregunta tipo MIR', title: '¿De dónde sale este ritmo?',
        prompt: 'En el monitor de un paciente mareado ves un ritmo regular a 30 lpm, sin ondas P y con QRS ancho. ¿Dónde nace con más probabilidad el impulso?',
        tira: 'ventricular',
        options: [
          { text: 'En el nodo sinusal: es una bradicardia sinusal', correct: false },
          { text: 'En la unión AV: es un ritmo de la unión', correct: false },
          { text: 'En el ventrículo: es un escape ventricular', correct: true },
        ],
        why: 'Entre 20 y 40 lpm y con QRS ancho, el impulso nace por debajo del His y avanza despacio por el músculo. Si naciera en la unión bajaría por el His: QRS estrecho y 40–60 lpm. Si fuera sinusal, cada QRS tendría su P delante.',
      },
    ],
  },

  /* ─── MÓDULO 1 ──────────────────────────────────────────────────────── */
  {
    id: 'm1', icon: 'ecg_heart', color: '#B87A6F',
    title: 'El nacimiento de las ondas',
    subtitle: 'Cada fase eléctrica deja su huella',
    steps: [
      {
        type: 'info', kicker: 'Conecta causa y efecto', title: 'De la electricidad al dibujo',
        visual: 'wave-labeled',
        body: 'Cada tramo del ECG es la huella de una fase del impulso. Si sabes qué está pasando en el corazón, sabes qué onda esperar.',
        points: ['P = despolarización auricular', 'QRS = despolarización ventricular', 'T = repolarización ventricular'],
      },
      {
        type: 'conduction', kicker: 'Míralo en sincronía', title: 'La onda se escribe sola',
        focus: 'wave',
        body: 'Cada fase del impulso deja su huella en el trazo.',
      },
      {
        type: 'hotspot', kicker: 'Reconócelas', title: 'La huella de las aurículas',
        scene: 'waves', target: 'P',
        prompt: 'Toca la onda que produce la despolarización de las aurículas.',
        ok: 'Correcto: la onda P. Pequeña, redondeada y siempre antes del QRS.',
        hint: 'Es la primera deflexión, justo antes del gran pico.',
      },
      {
        type: 'hotspot', kicker: 'Reconócelas', title: 'La huella de los ventrículos',
        scene: 'waves', target: 'QRS',
        prompt: 'Toca el complejo de la despolarización ventricular.',
        ok: '¡Eso es! El QRS: alto y estrecho porque el His-Purkinje activa los ventrículos muy deprisa.',
        hint: 'La deflexión más grande y puntiaguda.',
      },
      {
        type: 'choice', kicker: 'Afiánzalo', title: '¿Y la onda T?',
        prompt: 'La onda T representa…',
        options: [
          { text: 'La repolarización (recuperación) de los ventrículos', correct: true },
          { text: 'La repolarización de las aurículas', correct: false },
          { text: 'La contracción de las aurículas', correct: false },
        ],
        why: 'La repolarización auricular queda oculta dentro del QRS. La T que ves es la recuperación ventricular.',
      },
    ],
  },

  /* ─── MÓDULO 2 ──────────────────────────────────────────────────────── */
  {
    id: 'm2', icon: 'grid_on', color: '#C9A24A',
    title: 'El papel y la medida',
    subtitle: 'Convertir cuadros en tiempo y voltaje',
    steps: [
      {
        type: 'info', kicker: 'La regla del papel', title: '25 mm/s · 10 mm/mV',
        visual: 'grid',
        body: 'Papel a 25 mm/s y ganancia de 10 mm/mV: cada cuadro vale siempre lo mismo.',
        points: ['1 cuadradito (1 mm) = 0,04 s   y   0,1 mV', '1 cuadro grande (5 mm) = 0,20 s   y   0,5 mV'],
      },
      {
        type: 'caliper', kicker: 'Mide tú', title: 'Mide la anchura del QRS',
        prompt: 'Abarca el QRS con el compás. Normal: menos de 0,12 s (3 cuadraditos).',
        trueMs: 100, tolMs: 22, normalMax: 120,
      },
      {
        type: 'rate', kicker: 'Calcula la frecuencia', title: 'La regla 300',
        prompt: '300 entre los cuadros grandes que separan dos R. Busca una frecuencia normal (60–100 lpm).',
        targetMin: 60, targetMax: 100,
      },
      {
        type: 'choice', kicker: 'Aplica la medida', title: 'Un PR largo',
        prompt: 'Mides un intervalo PR de 6 cuadraditos (0,24 s). Eso es…',
        options: [
          { text: 'Prolongado (> 0,20 s): sugiere bloqueo AV de 1.er grado', correct: true },
          { text: 'Normal', correct: false },
          { text: 'Corto: sugiere preexcitación', correct: false },
        ],
        why: 'El PR normal es 0,12–0,20 s (3–5 cuadraditos). 0,24 s supera el límite: BAV de 1.er grado.',
      },
    ],
  },

  /* ─── MÓDULO 3 ──────────────────────────────────────────────────────── */
  {
    id: 'm3', icon: 'checklist', color: '#8BA888',
    title: 'Lectura sistemática',
    subtitle: 'Un orden fijo para no perderte',
    steps: [
      {
        type: 'info', kicker: 'La clave del método', title: 'Siempre el mismo orden',
        visual: 'metodo',
        body: 'Mirar solo lo llamativo hace que se escape lo sutil. Recorre siempre los cinco pasos, aunque el ECG parezca normal.',
        points: ['Ritmo → frecuencia → eje → intervalos → morfología'],
      },
      {
        type: 'lectura', kicker: 'Léelo tú', title: 'Paso a paso',
        prompt: 'Aplica el método a este ECG.',
        pc: 0.05, rc: 0.277,
        preguntas: [
          { q: '¿Cada QRS lleva su P delante, a ritmo regular?', ops: ['Sí: sinusal', 'No'], ok: 0, r: 'Sinusal', pista: 'Busca la onda pequeña antes de cada QRS.' },
          { q: 'De R a R hay 4 cuadros grandes.', ops: ['75 lpm', '150 lpm', '50 lpm'], ok: 0, r: '75 lpm', pista: '300 entre 4.' },
          { q: 'I y aVF son positivos.', ops: ['Normal', 'Izquierdo', 'Derecho'], ok: 0, r: 'Eje normal', pista: 'Los dos positivos: entre 0° y +90°.' },
          { q: 'El PR mide 6 cuadraditos.', ops: ['0,24 s: largo', '0,12 s: normal', '0,04 s: corto'], ok: 0, r: 'PR 0,24 s', pista: 'Cada cuadradito son 0,04 s.' },
          { q: '¿Cómo están el ST y la T?', ops: ['Normales', 'ST elevado'], ok: 0, r: 'ST-T normales', pista: 'El ST está a la altura de la línea de base.' },
        ],
        conclusion: 'ritmo sinusal a 75 lpm con bloqueo AV de 1.er grado.',
      },
      {
        type: 'choice', kicker: 'Paso 1 en acción', title: '¿Qué ritmo es?',
        tira: 'af',
        prompt: 'Sin ondas P claras y con R-R sin ningún patrón. Es…',
        options: [
          { text: 'Fibrilación auricular', correct: true },
          { text: 'Flutter auricular', correct: false },
          { text: 'Ritmo sinusal', correct: false },
        ],
        why: 'Sin P y con R-R irregularmente irregulares: fibrilación auricular. El flutter tiene ondas F en dientes de sierra y suele ser regular.',
      },
      {
        type: 'choice', kicker: 'Paso 4 en acción', title: 'Rápida y ancha',
        tira: 'vt',
        prompt: 'Taquicardia regular con QRS ancho (> 0,12 s). Tu primera sospecha es…',
        options: [
          { text: 'Taquicardia ventricular', correct: true },
          { text: 'Taquicardia sinusal', correct: false },
          { text: 'Fibrilación auricular', correct: false },
        ],
        why: 'Una taquicardia regular de QRS ancho es una TV mientras no se demuestre lo contrario, sobre todo si hay cardiopatía.',
      },
    ],
  },

  /* ─── MÓDULO 4 ──────────────────────────────────────────────────────── */
  {
    id: 'm4', icon: 'explore', color: '#7CA3C9',
    title: '12 miradas y el eje',
    subtitle: 'El mismo vector visto desde 12 ángulos',
    steps: [
      {
        type: 'info', kicker: 'Por qué 12', title: 'Un vector, muchas miradas',
        visual: 'proyeccion',
        body: 'Cada derivación mira el mismo vector desde su ángulo: si se acerca, la onda sube; si se aleja, baja; si pasa de lado, queda isodifásica.',
        points: ['Miembros (I, II, III, aVR, aVL, aVF): plano frontal', 'Precordiales (V1–V6): plano horizontal'],
      },
      {
        type: 'eje', kicker: 'Gíralo tú', title: 'El eje eléctrico',
        prompt: 'Arrastra el vector hasta una desviación izquierda.',
        objetivo: 'izq',
        ok: 'Desviación izquierda: I positivo y aVF negativo. El eje es perpendicular a la derivación isodifásica.',
      },
      {
        type: 'choice', kicker: 'El atajo', title: 'Mira I y aVF',
        complejos: { eje: -60, derivs: ['I', 'II', 'aVF'] },
        prompt: 'I positivo, aVF negativo y II también negativo. El eje está…',
        options: [
          { text: 'Desviado a la izquierda, más allá de −30°', correct: true },
          { text: 'Normal', correct: false },
          { text: 'Desviado a la derecha', correct: false },
        ],
        why: 'I positivo y aVF negativo: eje izquierdo. Si II también es negativo, pasa de −30°: desviación izquierda patológica, típica del hemibloqueo anterior izquierdo.',
      },
      {
        type: 'choice', kicker: 'Localiza', title: 'La cara inferior',
        figura: 'cara-inferior',
        prompt: '¿Qué derivaciones miran la cara inferior?',
        options: [
          { text: 'II, III y aVF', correct: true },
          { text: 'V1, V2, V3 y V4', correct: false },
          { text: 'I y aVL', correct: false },
        ],
        why: 'II, III y aVF apuntan hacia abajo (+60°, +120° y +90°): miran la cara inferior, que suele irrigar la coronaria derecha.',
      },
    ],
  },

  /* ─── MÓDULO: TAQUICARDIAS (algoritmo) ──────────────────────────────── */
  {
    id: 'm5t', icon: 'bolt', color: '#C45B4E',
    title: 'Algoritmo: taquicardias',
    subtitle: 'Dos preguntas ordenan el diagnóstico',
    steps: [
      {
        type: 'info', kicker: 'El método', title: 'Primero, mira el QRS',
        visual: 'qrs',
        body: 'Toda taquicardia (> 100 lpm) se ordena con dos preguntas: ¿QRS estrecho o ancho? y ¿regular o irregular?',
        points: ['Estrecho (< 0,12 s): supraventricular', 'Ancho: trátala como TV hasta demostrar lo contrario'],
      },
      {
        type: 'algorithm', kicker: 'Rama 1 · QRS estrecho', title: 'Taquicardia de QRS estrecho',
        tree: 'taqui_narrow',
      },
      {
        type: 'algorithm', kicker: 'Rama 2 · QRS ancho', title: 'Taquicardia de QRS ancho',
        tree: 'taqui_wide',
      },
      {
        type: 'choice', kicker: 'Aplícalo', title: 'Regular a 150',
        tira: 'flutter',
        prompt: 'QRS estrecho, regular a 150 lpm y dientes de sierra entre los QRS. Es…',
        options: [
          { text: 'Flúter auricular con conducción 2:1', correct: true },
          { text: 'Taquicardia sinusal', correct: false },
          { text: 'Fibrilación auricular', correct: false },
        ],
        why: 'Ondas F a ~300/min y ventrículo a 150: flúter 2:1. Ante toda taquicardia regular a 150, descártalo.',
      },
      {
        type: 'choice', kicker: 'Trampa clásica', title: 'FA preexcitada',
        tira: 'af_wide',
        prompt: 'Joven con taquicardia irregular, muy rápida y de QRS anchos que cambian. ¿Qué NO debes usar?',
        options: [
          { text: 'Frenadores del nodo AV (verapamilo, digoxina, adenosina)', correct: true },
          { text: 'Cardioversión eléctrica si hay inestabilidad', correct: false },
          { text: 'Procainamida', correct: false },
        ],
        why: 'Es una FA por una vía accesoria. Frenar el nodo AV deja todo el paso a la vía y puede acabar en fibrilación ventricular. Si hay inestabilidad, cardioversión.',
      },
    ],
  },

  /* ─── MÓDULO: BRADICARDIAS Y BLOQUEOS ───────────────────────────────── */
  {
    id: 'm6b', icon: 'stairs', color: '#8BA888',
    title: 'Bradicardias y bloqueos AV',
    subtitle: 'Dónde y cómo se rompe la conducción',
    steps: [
      {
        type: 'info', kicker: 'El mapa', title: 'Cuando la conducción falla',
        visual: 'bloqueos',
        body: 'Ante un corazón lento, mira si cada P conduce y con qué PR. El patrón dice qué bloqueo es.',
        points: ['1.er grado: todo conduce, PR > 0,20 s', '2.º grado: alguna P no conduce', '3.er grado: ninguna conduce'],
      },
      {
        type: 'ladder', kicker: 'Míralo funcionar', title: 'La escalera de conducción',
        prompt: 'Cambia de patrón y mira cómo baja (o no) cada impulso de la aurícula (A) al ventrículo (V).',
        kinds: ['normal', 'mobitz1', 'mobitz2', 'av3'],
      },
      {
        type: 'algorithm', kicker: 'Recórrelo tú', title: 'Árbol de las bradicardias',
        tree: 'bradi',
      },
      {
        type: 'choice', kicker: 'Distingue al peligroso', title: 'Mobitz I o Mobitz II',
        tiras: [['mobitz1', 'Mobitz I'], ['mobitz2', 'Mobitz II']],
        prompt: '¿Cuál de los dos suele progresar a bloqueo completo y necesitar marcapasos?',
        options: [
          { text: 'Mobitz II: PR fijo y caída súbita del QRS', correct: true },
          { text: 'Mobitz I (Wenckebach): PR que se alarga', correct: false },
          { text: 'Los dos por igual', correct: false },
        ],
        why: 'El Mobitz II suele ser infrahisiano e impredecible: marcapasos. El Wenckebach suele estar en el nodo AV y ser benigno.',
      },
    ],
  },

  /* ─── MÓDULO: LOCALIZA EL INFARTO ───────────────────────────────────── */
  {
    id: 'm7i', icon: 'target', color: '#B87A6F',
    title: 'Localiza el infarto',
    subtitle: 'De las derivaciones a la arteria',
    steps: [
      {
        type: 'info', kicker: 'La lógica', title: 'Cada cara, sus derivaciones',
        visual: 'caras',
        body: 'El ST se eleva en las derivaciones que miran la zona infartada. Con ellas sabes la cara y, de ahí, la arteria.',
        points: ['Enfrente, a menudo, un descenso «en espejo»'],
      },
      {
        type: 'territory', kicker: 'Señálalo', title: '¿Qué cara es?',
        doce: 'inferior', ocultarMarcas: true,
        prompt: 'Mira dónde sube el ST y toca la pared.',
        target: 'inferior',
        ok: 'Cara inferior (II, III, aVF): casi siempre la coronaria derecha. Pide V4R para descartar el ventrículo derecho.',
      },
      {
        type: 'territory', kicker: 'Señálalo', title: '¿Y esta?',
        doce: 'anterior', ocultarMarcas: true,
        prompt: 'Ahora el ST sube aquí. Toca la pared.',
        target: 'anterior',
        ok: 'Cara anterior (V3-V4): descendente anterior. Si sube también en V1-V2, es anteroseptal.',
      },
      {
        type: 'choice', kicker: 'El detalle que salva', title: 'Infarto de ventrículo derecho',
        derivs12: { patron: 'vd', derivs: ['III', 'V1', 'V4R'], marcar: ['V4R'] },
        prompt: 'Infarto inferior con hipotensión y ST elevado en V4R. ¿Qué es clave?',
        options: [
          { text: 'Evitar nitratos y diuréticos: el VD depende de la precarga', correct: true },
          { text: 'Nitroglicerina en dosis altas', correct: false },
          { text: 'Forzar la diuresis', correct: false },
        ],
        why: 'El VD infartado vive de la precarga: nitratos y diuréticos la bajan y hunden la presión. Se trata con sueroterapia.',
      },
      {
        type: 'choice', kicker: 'La cara que no se ve', title: 'Infarto posterior',
        derivs12: { patron: 'posterior', derivs: ['V1', 'V2', 'V8'], marcar: ['V8'] },
        prompt: 'R alta y ST descendido en V1-V2; en V8 el ST sube. Piensa en…',
        options: [
          { text: 'Infarto posterior: V1-V2 son su imagen en espejo', correct: true },
          { text: 'Hipertrofia ventricular izquierda', correct: false },
          { text: 'Pericarditis', correct: false },
        ],
        why: 'La cara posterior no tiene derivaciones de rutina: se ve en espejo en V1-V2. V7-V9 la confirman.',
      },
    ],
  },

  /* ─── MÓDULO 5 ──────────────────────────────────────────────────────── */
  {
    id: 'm5', icon: 'stethoscope', color: '#C45B4E',
    title: 'Del trazo al diagnóstico',
    subtitle: 'Junta todo en un árbol de decisión',
    steps: [
      {
        type: 'info', kicker: 'El momento de unirlo', title: 'De hallazgos a diagnóstico',
        visual: 'arbol',
        body: 'Con la sistemática, el diagnóstico sale de tres preguntas.',
        points: [],
      },
      {
        type: 'choice', kicker: 'Pregunta 1', title: 'Estrecha y muy rápida',
        tira: 'svt',
        prompt: 'QRS estrecho, regular, sin P visibles, a unos 180 lpm. Piensa en…',
        options: [
          { text: 'Taquicardia supraventricular paroxística', correct: true },
          { text: 'Taquicardia ventricular', correct: false },
          { text: 'Flúter con conducción variable', correct: false },
        ],
        why: 'Estrecho, regular, muy rápido y sin P: TPSV. Primer paso: maniobras vagales.',
      },
      {
        type: 'choice', kicker: 'Pregunta 2', title: 'Irregular sin P',
        tira: 'af',
        prompt: 'QRS estrecho, R-R irregularmente irregulares y sin ondas P. Es…',
        options: [
          { text: 'Fibrilación auricular', correct: true },
          { text: 'Taquicardia sinusal', correct: false },
          { text: 'Bloqueo AV completo', correct: false },
        ],
        why: 'Irregular y sin P: FA. Valora la anticoagulación (CHA₂DS₂-VASc).',
      },
      {
        type: 'choice', kicker: 'Pregunta 3', title: 'El segmento ST',
        doce: 'inferior', ocultarMarcas: true,
        prompt: 'Dolor torácico y este ECG. Es…',
        options: [
          { text: 'Un infarto agudo inferior (SCACEST)', correct: true },
          { text: 'Pericarditis', correct: false },
          { text: 'Un hallazgo normal', correct: false },
        ],
        why: 'ST elevado en dos derivaciones contiguas (II, III, aVF) con descenso en espejo en I y aVL: SCACEST. Reperfusión urgente.',
      },
      {
        type: 'summary', kicker: '¡Lo lograste!', title: 'Ya lees un ECG con método',
        body: 'De la chispa del nodo sinusal a un diagnóstico razonado. Ahora míralo latir en el simulador de 12 derivaciones.',
        cta: 'Practicar en el simulador',
      },
    ],
  },
];
