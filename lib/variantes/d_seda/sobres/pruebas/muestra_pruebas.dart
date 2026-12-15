import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'modelo_pruebas.dart';

// MAQUETA: las preguntas de ejemplo del sobre de Pruebas complementarias. Diez casos escritos para
// la maqueta (no son preguntas del MIR ni de ningún libro), uno por prueba, para ver cómo se lee
// cada forma: informes de laboratorio y curvas de espirometría. Cada semana salen cinco.
//
// Cuando las preguntas reales estén en la BD (marcadas por tipo de prueba), esto se cambia por la
// petición al backend y la corrección pasa al servidor, como en el resto de modos.

const List<PreguntaPrueba> preguntasDeMuestra = [
  PreguntaPrueba(
    id: 'muestra.gasometria',
    tipo: 'Gasometría',
    icono: Icons.bloodtype_outlined,
    caso: 'Mujer de 19 años con diabetes tipo 1 que acude por vómitos y dolor abdominal de 24 horas. '
        'Está taquipneica y con mucosas secas.',
    vistas: [
      TablaPrueba(titulo: 'Gasometría arterial y bioquímica', filas: [
        FilaPrueba('pH', '7,18', rango: '7,35–7,45', marca: Marca.baja),
        FilaPrueba('pCO₂', '22', unidad: 'mmHg', rango: '35–45', marca: Marca.baja),
        FilaPrueba('HCO₃⁻', '9', unidad: 'mEq/L', rango: '22–26', marca: Marca.baja),
        FilaPrueba('Na⁺', '134', unidad: 'mEq/L', rango: '135–145', marca: Marca.baja),
        FilaPrueba('Cl⁻', '98', unidad: 'mEq/L', rango: '98–107'),
        FilaPrueba('Glucosa', '486', unidad: 'mg/dL', rango: '70–110', marca: Marca.alta),
        FilaPrueba('β-hidroxibutirato', '5,8', unidad: 'mmol/L', rango: '< 0,6', marca: Marca.alta),
      ]),
    ],
    pregunta: '¿Cómo interpretas el equilibrio ácido-base?',
    opciones: [
      'Acidosis metabólica con anión GAP elevado y compensación respiratoria adecuada.',
      'Acidosis metabólica con anión GAP normal y acidosis respiratoria asociada.',
      'Acidosis respiratoria aguda con compensación metabólica.',
      'Acidosis metabólica con anión GAP elevado y alcalosis respiratoria primaria asociada.',
    ],
    correcta: 0,
    clave: 'Anión GAP = Na⁺ − (Cl⁻ + HCO₃⁻) = 134 − 107 = 27: elevado, por los cetoácidos. La pCO₂ '
        'esperada (fórmula de Winter) es 1,5 × 9 + 8 = 21,5 ± 2, y la medida es 22: la compensación '
        'es la adecuada y no hay un segundo trastorno respiratorio.',
  ),
  PreguntaPrueba(
    id: 'muestra.espirometria.obstructiva',
    tipo: 'Espirometría',
    icono: Icons.air_rounded,
    caso: 'Varón de 64 años, fumador de 45 paquetes-año, con disnea de esfuerzo progresiva y tos con '
        'expectoración casi todas las mañanas. Espirometría tras broncodilatador:',
    vistas: [
      CurvaEspirometria(PatronEspirometria.obstructivo),
      TablaPrueba(titulo: 'Espirometría (posbroncodilatador)', filas: [
        FilaPrueba('FEV₁', '1,42 L', rango: '49 % del teórico', marca: Marca.baja),
        FilaPrueba('FVC', '3,10 L', rango: '82 % del teórico'),
        FilaPrueba('FEV₁/FVC', '0,46', rango: '> 0,70', marca: Marca.baja),
        FilaPrueba('Prueba broncodilatadora', '+4 %', unidad: '+60 mL', rango: 'positiva: ≥ 12 % y ≥ 200 mL'),
      ]),
    ],
    pregunta: '¿Qué muestra la espirometría?',
    opciones: [
      'Obstrucción no reversible, compatible con EPOC.',
      'Restricción, compatible con fibrosis pulmonar.',
      'Obstrucción reversible, compatible con asma.',
      'Una espirometría normal para su edad.',
    ],
    correcta: 0,
    clave: 'Un FEV₁/FVC < 0,70 tras el broncodilatador confirma la obstrucción, y la prueba '
        'broncodilatadora es negativa. En un fumador con clínica, es una EPOC; con el FEV₁ al 49 %, '
        'obstrucción grave (GOLD 3: 30–49 %). La curva lo dice de un vistazo: la rama espiratoria '
        'cae cóncava, «excavada».',
  ),
  PreguntaPrueba(
    id: 'muestra.espirometria.restrictiva',
    tipo: 'Pruebas funcionales',
    icono: Icons.air_rounded,
    caso: 'Mujer de 71 años con tos seca y disnea de un año de evolución. Se auscultan crepitantes '
        'secos, tipo «velcro», en ambas bases.',
    vistas: [
      CurvaEspirometria(PatronEspirometria.restrictivo),
      TablaPrueba(titulo: 'Pruebas funcionales respiratorias', filas: [
        FilaPrueba('FEV₁', '1,52 L', rango: '68 % del teórico', marca: Marca.baja),
        FilaPrueba('FVC', '1,78 L', rango: '62 % del teórico', marca: Marca.baja),
        FilaPrueba('FEV₁/FVC', '0,85', rango: '> 0,70'),
        FilaPrueba('TLC', '58 %', rango: '80–120 %', marca: Marca.baja),
        FilaPrueba('DLCO', '41 %', rango: '> 80 %', marca: Marca.baja),
      ]),
    ],
    pregunta: '¿Qué indican las pruebas funcionales?',
    opciones: [
      'Restricción parenquimatosa, con la difusión disminuida.',
      'Restricción extraparenquimatosa, con la difusión normal.',
      'Obstrucción con atrapamiento aéreo.',
      'Un patrón mixto, de predominio obstructivo.',
    ],
    correcta: 0,
    clave: 'El cociente está conservado (incluso alto) con la FVC y la TLC bajas: restricción. Si '
        'además cae la DLCO, el problema está en el parénquima, como en la fibrosis pulmonar que '
        'sugieren los crepitantes. En las restricciones de la pared o neuromusculares, la DLCO es '
        'normal.',
  ),
  PreguntaPrueba(
    id: 'muestra.hemograma',
    tipo: 'Hemograma',
    icono: Icons.water_drop_outlined,
    caso: 'Mujer de 58 años con astenia de meses, glositis y hormigueo en ambos pies.',
    vistas: [
      TablaPrueba(titulo: 'Hemograma y bioquímica', filas: [
        FilaPrueba('Hemoglobina', '8,6', unidad: 'g/dL', rango: '12–16', marca: Marca.baja),
        FilaPrueba('VCM', '118', unidad: 'fL', rango: '80–100', marca: Marca.alta),
        FilaPrueba('Leucocitos', '3.400', unidad: '/µL', rango: '4.000–11.000', marca: Marca.baja),
        FilaPrueba('Plaquetas', '112.000', unidad: '/µL', rango: '150.000–400.000', marca: Marca.baja),
        FilaPrueba('Reticulocitos', '0,4', unidad: '%', rango: '0,5–2', marca: Marca.baja),
        FilaPrueba('LDH', '1.850', unidad: 'U/L', rango: '< 250', marca: Marca.alta),
        FilaPrueba('Bilirrubina indirecta', '1,6', unidad: 'mg/dL', rango: '< 1', marca: Marca.alta),
        FilaPrueba('Vitamina B12', '85', unidad: 'pg/mL', rango: '200–900', marca: Marca.baja),
      ]),
    ],
    pregunta: '¿Cuál es la causa más probable?',
    opciones: [
      'Anemia perniciosa.',
      'Anemia hemolítica autoinmune.',
      'Síndrome mielodisplásico.',
      'Déficit de folato por alcoholismo.',
    ],
    correcta: 0,
    clave: 'Pancitopenia macrocítica con reticulocitos bajos: la médula no da abasto. La LDH tan alta '
        'y la bilirrubina indirecta no son de una hemólisis periférica (habría reticulocitosis), sino '
        'de la eritropoyesis ineficaz. Con la B12 baja y parestesias (el folato no da clínica '
        'neurológica), lo más probable es la anemia perniciosa: se confirma con anticuerpos '
        'anti-factor intrínseco.',
  ),
  PreguntaPrueba(
    id: 'muestra.liquido_pleural',
    tipo: 'Líquido pleural',
    icono: Icons.science_outlined,
    caso: 'Varón de 26 años con fiebre, sudoración nocturna y dolor pleurítico de tres semanas. '
        'Derrame pleural derecho. Toracocentesis:',
    vistas: [
      TablaPrueba(titulo: 'Líquido pleural', filas: [
        FilaPrueba('Proteínas LP/suero', '0,72', rango: 'exudado: > 0,5', marca: Marca.alta),
        FilaPrueba('LDH LP/suero', '0,9', rango: 'exudado: > 0,6', marca: Marca.alta),
        FilaPrueba('Glucosa', '62', unidad: 'mg/dL'),
        FilaPrueba('pH', '7,35'),
        FilaPrueba('Células', '2.800', unidad: '/µL'),
        FilaPrueba('Linfocitos', '88', unidad: '%', marca: Marca.alta),
        FilaPrueba('ADA', '78', unidad: 'U/L', rango: '< 40', marca: Marca.alta),
        FilaPrueba('Células mesoteliales', '< 1', unidad: '%', marca: Marca.baja),
      ]),
    ],
    pregunta: '¿Cuál es el diagnóstico más probable?',
    opciones: [
      'Tuberculosis pleural.',
      'Derrame paraneumónico complicado.',
      'Trasudado por insuficiencia cardiaca.',
      'Derrame pleural maligno.',
    ],
    correcta: 0,
    clave: 'Es un exudado (criterios de Light), linfocitario, con ADA > 40 U/L y casi sin células '
        'mesoteliales: en un joven con fiebre y sudores, tuberculosis pleural. El cultivo del líquido '
        'rinde poco; la biopsia pleural (granulomas) es la prueba más rentable. El paraneumónico '
        'complicado sería neutrofílico, con pH < 7,2 y glucosa < 60.',
  ),
  PreguntaPrueba(
    id: 'muestra.lcr',
    tipo: 'LCR',
    icono: Icons.psychology_outlined,
    caso: 'Varón de 40 años con fiebre de 39,5 °C, cefalea intensa y rigidez de nuca de 12 horas. '
        'Sin focalidad. Punción lumbar:',
    vistas: [
      TablaPrueba(titulo: 'Líquido cefalorraquídeo', filas: [
        FilaPrueba('Presión de apertura', '32', unidad: 'cmH₂O', rango: '10–20', marca: Marca.alta),
        FilaPrueba('Aspecto', 'Turbio'),
        FilaPrueba('Leucocitos', '2.400', unidad: '/µL', rango: '< 5', marca: Marca.alta),
        FilaPrueba('Neutrófilos', '92', unidad: '%', marca: Marca.alta),
        FilaPrueba('Glucosa LCR/sangre', '0,16', rango: '> 0,6', marca: Marca.baja),
        FilaPrueba('Proteínas', '310', unidad: 'mg/dL', rango: '15–45', marca: Marca.alta),
        FilaPrueba('Gram', 'Diplococos grampositivos'),
      ]),
    ],
    pregunta: '¿Cuál es el agente más probable?',
    opciones: [
      'Streptococcus pneumoniae.',
      'Neisseria meningitidis.',
      'Listeria monocytogenes.',
      'Virus herpes simple tipo 1.',
    ],
    correcta: 0,
    clave: 'LCR bacteriano de libro: turbio, miles de neutrófilos, glucosa muy baja y proteínas '
        'altas. Los diplococos grampositivos son el neumococo, la causa más frecuente en el adulto. '
        'El meningococo es un diplococo gramnegativo, y la Listeria, un bacilo grampositivo.',
  ),
  PreguntaPrueba(
    id: 'muestra.funcion_renal',
    tipo: 'Función renal',
    icono: Icons.opacity_rounded,
    caso: 'Varón de 78 años con diarrea abundante de cuatro días. Tensión arterial 92/55 mmHg. '
        'Analítica de sangre y orina:',
    vistas: [
      TablaPrueba(titulo: 'Sangre y orina', filas: [
        FilaPrueba('Creatinina', '2,4', unidad: 'mg/dL', rango: 'basal: 0,9', marca: Marca.alta),
        FilaPrueba('Urea', '142', unidad: 'mg/dL', rango: '10–50', marca: Marca.alta),
        FilaPrueba('Na⁺ en orina', '8', unidad: 'mEq/L'),
        FilaPrueba('Excreción fraccional de Na⁺', '0,4', unidad: '%'),
        FilaPrueba('Osmolalidad en orina', '610', unidad: 'mOsm/kg'),
        FilaPrueba('Sedimento', 'Cilindros hialinos'),
      ]),
    ],
    pregunta: '¿Qué tipo de fracaso renal agudo presenta?',
    opciones: [
      'Prerrenal.',
      'Necrosis tubular aguda.',
      'Obstructivo.',
      'Nefritis intersticial aguda.',
    ],
    correcta: 0,
    clave: 'El túbulo funciona y retiene sodio y agua: Na⁺ en orina < 20, excreción fraccional < 1 %, '
        'orina concentrada (> 500 mOsm/kg) y sedimento anodino. En la necrosis tubular el túbulo ya '
        'no concentra: excreción fraccional > 2 %, osmolalidad cercana a 300 y cilindros granulosos.',
  ),
  PreguntaPrueba(
    id: 'muestra.tiroides',
    tipo: 'Tiroides',
    icono: Icons.biotech_outlined,
    caso: 'Mujer de 34 años con dolor cervical anterior que se irradia a la mandíbula, febrícula y '
        'palpitaciones, dos semanas después de un cuadro catarral. El tiroides duele al palparlo.',
    vistas: [
      TablaPrueba(titulo: 'Función tiroidea y gammagrafía', filas: [
        FilaPrueba('TSH', '< 0,01', unidad: 'mUI/L', rango: '0,4–4,0', marca: Marca.baja),
        FilaPrueba('T4 libre', '3,1', unidad: 'ng/dL', rango: '0,8–1,8', marca: Marca.alta),
        FilaPrueba('VSG', '78', unidad: 'mm/h', rango: '< 20', marca: Marca.alta),
        FilaPrueba('Anticuerpos anti-TPO', 'Negativos'),
        FilaPrueba('Captación gammagráfica', 'Muy disminuida', marca: Marca.baja),
      ]),
    ],
    pregunta: '¿Cuál es el diagnóstico?',
    opciones: [
      'Tiroiditis subaguda de De Quervain.',
      'Enfermedad de Graves.',
      'Bocio multinodular tóxico.',
      'Tiroiditis de Hashimoto.',
    ],
    correcta: 0,
    clave: 'Tirotoxicosis con la captación baja: los folículos rotos liberan hormona ya hecha, no hay '
        'hiperproducción. El dolor, la VSG alta y el catarro previo son de la tiroiditis subaguda '
        'granulomatosa. Graves y el bocio tóxico captan mucho.',
  ),
  PreguntaPrueba(
    id: 'muestra.coagulacion',
    tipo: 'Coagulación',
    icono: Icons.timelapse_rounded,
    caso: 'Mujer de 31 años, sin antecedentes de sangrado, estudiada tras dos abortos espontáneos '
        'en el primer trimestre.',
    vistas: [
      TablaPrueba(titulo: 'Estudio de coagulación', filas: [
        FilaPrueba('Plaquetas', '190.000', unidad: '/µL', rango: '150.000–400.000'),
        FilaPrueba('Tiempo de protrombina', '95', unidad: '%', rango: '70–120'),
        FilaPrueba('TTPa', '52', unidad: 's', rango: '25–35', marca: Marca.alta),
        FilaPrueba('TTPa con plasma normal (1:1)', '49', unidad: 's', rango: 'no corrige', marca: Marca.alta),
        FilaPrueba('Veneno de víbora de Russell diluido', 'Alargado', rango: 'corrige con fosfolípidos', marca: Marca.alta),
      ]),
    ],
    pregunta: '¿Qué explica el TTPa alargado?',
    opciones: [
      'Un anticoagulante lúpico.',
      'Una hemofilia A.',
      'Una enfermedad de von Willebrand.',
      'Un déficit de factor VII.',
    ],
    correcta: 0,
    clave: 'Si el TTPa no corrige al mezclarlo con plasma normal, hay un inhibidor, no un déficit de '
        'factor. Que el veneno de víbora de Russell se corrija con exceso de fosfolípidos confirma el '
        'anticoagulante lúpico. Con abortos de repetición, síndrome antifosfolípido (hay que repetir '
        'los anticuerpos a las 12 semanas). Alarga el TTPa en el tubo, pero trombosa en el paciente.',
  ),
  PreguntaPrueba(
    id: 'muestra.hierro',
    tipo: 'Metabolismo del hierro',
    icono: Icons.grain_rounded,
    caso: 'Mujer de 42 años con menstruaciones abundantes desde hace un año y cansancio.',
    vistas: [
      TablaPrueba(titulo: 'Hemograma y hierro', filas: [
        FilaPrueba('Hemoglobina', '9,8', unidad: 'g/dL', rango: '12–16', marca: Marca.baja),
        FilaPrueba('VCM', '71', unidad: 'fL', rango: '80–100', marca: Marca.baja),
        FilaPrueba('HCM', '22', unidad: 'pg', rango: '27–33', marca: Marca.baja),
        FilaPrueba('ADE', '18', unidad: '%', rango: '11,5–14,5', marca: Marca.alta),
        FilaPrueba('Ferritina', '6', unidad: 'ng/mL', rango: '15–150', marca: Marca.baja),
        FilaPrueba('Sideremia', '28', unidad: 'µg/dL', rango: '60–170', marca: Marca.baja),
        FilaPrueba('Transferrina', '410', unidad: 'mg/dL', rango: '200–360', marca: Marca.alta),
        FilaPrueba('Índice de saturación', '5', unidad: '%', rango: '20–45', marca: Marca.baja),
      ]),
    ],
    pregunta: '¿Qué dato la distingue mejor de la anemia de trastorno crónico?',
    opciones: [
      'La ferritina baja.',
      'El VCM bajo.',
      'La sideremia baja.',
      'La hemoglobina baja.',
    ],
    correcta: 0,
    clave: 'Las dos pueden ser microcíticas y con la sideremia baja. La ferritina es la que las '
        'separa: baja en la ferropenia (depósitos vacíos), normal o alta en el trastorno crónico (el '
        'hierro está secuestrado y, además, la ferritina sube como reactante de fase aguda). La '
        'transferrina también ayuda: alta en la ferropenia, baja en el trastorno crónico.',
  ),
];

/// Cuántas preguntas trae el sobre cada semana.
const int preguntasPorSobre = 5;

/// Las cinco de la semana: siempre las mismas para la misma semana (se sortean con la semana como
/// semilla) y con las opciones en otro orden que el de la muestra (donde la buena va la primera).
List<PreguntaPrueba> preguntasDeLaSemana(String semana) {
  // Un hash propio y estable (el `hashCode` de String no promete serlo entre ejecuciones).
  final semilla = semana.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0x7fffffff);
  final azar = math.Random(semilla);
  final todas = [...preguntasDeMuestra]..shuffle(azar);
  return [
    for (final p in todas.take(preguntasPorSobre)) _barajarOpciones(p, azar),
  ];
}

PreguntaPrueba _barajarOpciones(PreguntaPrueba p, math.Random azar) {
  final orden = List<int>.generate(p.opciones.length, (i) => i)..shuffle(azar);
  return PreguntaPrueba(
    id: p.id,
    tipo: p.tipo,
    icono: p.icono,
    caso: p.caso,
    vistas: p.vistas,
    pregunta: p.pregunta,
    opciones: [for (final i in orden) p.opciones[i]],
    correcta: orden.indexOf(p.correcta),
    clave: p.clave,
  );
}
