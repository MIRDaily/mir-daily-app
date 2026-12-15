import 'dart:math' as math;

import '../../core/models/models.dart';
import '../../core/models/progress.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/daily_provider.dart';

// Lo que dice la carga de la D cuando todo está listo: una frase de ánimo con el nombre, elegida
// según lo que se sabe de quien entra (su perfil, su racha, el daily de hoy, la hora y lo que falta
// para el MIR). Todo aquí es de lectura y sin red: la carga ya ha traído el perfil y el sobre, y el
// progreso se usa solo si ha llegado a tiempo.
//
// Reglas de las frases:
//  - `{name}` sale una vez en cada una;
//  - caben en una línea encima de «Continuar» (las más largas, unos 34 caracteres sin el nombre);
//  - sin género: nada de «listo/lista», «bienvenido/a» ni «médico/a», porque no lo sabemos.

/// Fecha del próximo MIR. Es la misma que la de la web (`src/lib/examDate.ts`, `NEXT_MIR_DATE`): si
/// cambia allí, se cambia aquí. La cuenta atrás, como la del Studio web, llega a cero la VÍSPERA.
final DateTime kFechaMirSeda = DateTime(2027, 1, 23);

/// Las frases de siempre: las del Studio de la web, más cortas. Sirven para cualquiera.
const List<String> kSaludosCargaSeda = [
  'A por tu plaza, {name}.',
  'Cada bloque suma, {name}.',
  'Un paso más, {name}.',
  '¿Seguimos, {name}?',
  'Con calma y constancia, {name}.',
  'Buen día para avanzar, {name}.',
  'Sesión a sesión, {name}.',
  'A seguir puliendo, {name}.',
  'Un poco cada día, {name}.',
  '{name}, hoy sumas ventaja.',
  '{name}, hoy toca afinar.',
  '{name}, hoy marcas la diferencia.',
];

/// El nombre del saludo, como lo elige el Studio de la web: el nombre visible; si no, el username;
/// si no, lo de antes de la @ del correo. Con la primera letra en mayúscula, porque el nombre
/// visible nace del correo y suele venir en minúsculas. `null` si no hay ninguno (sin perfil y sin
/// correo): entonces la carga dice «Todo listo», como antes.
String? nombreSaludoSeda(AuthProvider auth) {
  final perfil = auth.profile;
  final correo = (perfil?.email ?? auth.apiService.session?.email)?.trim() ?? '';
  for (final candidato in [
    perfil?.displayName,
    perfil?.username,
    if (correo.contains('@')) correo.split('@').first,
  ]) {
    final limpio = (candidato ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (limpio.isNotEmpty) return limpio[0].toUpperCase() + limpio.substring(1);
  }
  return null;
}

/// Lo que se sabe de quien entra al acabar la carga.
class ContextoSaludoSeda {
  const ContextoSaludoSeda({required this.ahora, this.perfil, this.daily, this.progreso});

  final DateTime ahora;
  final UserProfile? perfil;

  /// Cómo ha quedado el sobre de hoy en la precarga (`ready` = por abrir, `completed` = hecho).
  final DailyStatus? daily;

  /// Racha y último día con actividad. Puede no haber llegado aún: entonces no se usa.
  final UserProgress? progreso;
}

/// Un grupo de frases con su peso: cuanto más pesa, más veces sale.
class MontonSaludo {
  const MontonSaludo(this.motivo, this.peso, this.frases);

  /// Por qué está (para los tests y para depurar): «estado», «mir», «racha»…
  final String motivo;
  final int peso;
  final List<String> frases;
}

/// Las frases posibles para este contexto. Si hay [unicas] (un momento que no se repite: el día
/// del MIR, la víspera, volver tras días sin estudiar, el aniversario de la cuenta), se dice una
/// de ellas; si no, se sortea entre los [montones] según su peso.
({List<String> unicas, List<MontonSaludo> montones}) saludosPosiblesSeda(ContextoSaludoSeda c) {
  final hoy = _dia(c.ahora);
  final perfil = c.perfil;
  final objetivo = perfil?.mainGoal;
  final curso = perfil?.medicalYear; // 0 = ya es médico; 1..6 = curso; null = sin decir
  final unicas = <String>[];
  final montones = <MontonSaludo>[];
  String? diaDelMir; // el día del examen y la víspera mandan sobre cualquier otra cosa

  // --- El MIR: solo para quien lo prepara y ya ha acabado la carrera (o no ha dicho el curso). Quien
  // está en 6º ahora se presenta al del año siguiente, no a este.
  final vaAlMir = objetivo == 'prepare_mir' && (curso == null || curso == 0);
  if (vaAlMir) {
    final examen = _dia(kFechaMirSeda);
    final hastaVispera = _entre(hoy, examen) - 1;
    if (hastaVispera == -1) {
      diaDelMir = 'Hoy es el día, {name}. Suerte.';
    } else if (hastaVispera == 0) {
      diaDelMir = 'Mañana es el día, {name}. Descansa.';
    } else if (hastaVispera >= 1 && hastaVispera <= 7) {
      montones.add(MontonSaludo('mir', 5, [
        'Última semana, {name}. Confía.',
        '{name}, ${_dias(hastaVispera)}. Ya casi.',
      ]));
    } else if (hastaVispera >= 8 && hastaVispera <= 30) {
      montones.add(MontonSaludo('mir', 4, [
        'Recta final, {name}: ${_dias(hastaVispera)}.',
        '{name}, ${_dias(hastaVispera)} para el MIR.',
      ]));
    } else if (hastaVispera >= 31 && hastaVispera <= 150) {
      montones.add(MontonSaludo('mir', 2, [
        '{name}, ${_dias(hastaVispera)} para el MIR.',
        'Quedan ${_dias(hastaVispera)}, {name}.',
      ]));
    } else if (hastaVispera <= -2 && hastaVispera >= -8) {
      montones.add(const MontonSaludo('mir', 4, ['{name}, MIR hecho. Respira.', 'Lo difícil ya pasó, {name}.']));
    }
  }

  // --- Su momento: lo que eligió en el perfil (objetivo y curso).
  final estado = <String>[
    if (objetivo == 'prepare_mir') ...[
      '{name}, el MIR se gana día a día.',
      'Hoy también suma para el MIR, {name}.',
      'Tu plaza se construye hoy, {name}.',
      if (curso == 0) ...['Del título a la plaza, {name}.', '{name}, ya solo queda la plaza.'],
      if (curso == 6) ...['Sexto y el MIR a la vista, {name}.', '{name}, último curso, último empujón.'],
      if (curso == 5) '{name}, el MIR ya asoma.',
      if (curso != null && curso >= 1 && curso <= 4) ...[
        'Empezar pronto es ventaja, {name}.',
        '{name}, el MIR de mañana empieza hoy.',
      ],
    ],
    if (objetivo == 'reinforce_degree') ...[
      'Lo de clase se fija aquí, {name}.',
      'A dominar la carrera, {name}.',
      '{name}, repasar también es avanzar.',
      if (curso == 1 || curso == 2) ...['Primero, buenos cimientos, {name}.', '{name}, las bases lo son todo.'],
      if (curso == 3 || curso == 4) 'La clínica empieza aquí, {name}.',
      if (curso == 5 || curso == 6) 'Recta final de carrera, {name}.',
    ],
    if (objetivo == 'explore') ...[
      'A curiosear, {name}.',
      '{name}, hoy toca descubrir algo.',
      'Siempre se aprende algo, {name}.',
    ],
    // Ya médico sin preparar el MIR: residentes y médicos que repasan.
    if (curso == 0 && objetivo != 'prepare_mir') ...[
      'Un repaso entre guardias, {name}.',
      '{name}, nunca se deja de aprender.',
    ],
  ];
  if (estado.isNotEmpty) montones.add(MontonSaludo('estado', 3, estado));

  // --- La especialidad que quiere, si el nombre cabe en la línea.
  final especialidad = perfil?.mirSpecialty?.trim();
  if (especialidad != null && especialidad.isNotEmpty && especialidad.length <= 20 && objetivo != 'explore') {
    montones.add(MontonSaludo('especialidad', 1, [
      '{name}, rumbo a $especialidad.',
      '$especialidad te espera, {name}.',
    ]));
  }

  // --- Su constancia (si el progreso ha llegado a tiempo).
  final progreso = c.progreso;
  if (progreso != null) {
    final ultimo = DateTime.tryParse(progreso.lastActiveDay ?? '');
    final sinEstudiar = ultimo == null ? null : _entre(_dia(ultimo), hoy);
    if (sinEstudiar != null && sinEstudiar >= 4) {
      unicas.addAll(['Cuánto tiempo, {name}.', 'Qué bien verte, {name}.', 'Has vuelto, {name}. Sin prisa.']);
    } else if (progreso.currentStreak >= 2) {
      final n = progreso.currentStreak;
      montones.add(MontonSaludo('racha', 2, [
        '{name}, $n días seguidos.',
        'Racha de $n días, {name}.',
        if (n >= 7 && n >= progreso.longestStreak) 'Tu mejor racha, {name}: $n días.',
      ]));
    }
  }

  // --- El aniversario de la cuenta.
  final alta = perfil?.createdAt?.toLocal();
  if (alta != null && alta.month == hoy.month && alta.day == hoy.day && hoy.year > alta.year) {
    final anios = hoy.year - alta.year;
    unicas.add(anios == 1 ? 'Un año en MIRDaily, {name}.' : '$anios años en MIRDaily, {name}.');
  }

  // --- El sobre de hoy.
  if (c.daily == DailyStatus.ready) {
    montones.add(const MontonSaludo('daily', 2, [
      'Tu sobre te espera, {name}.',
      'Cinco preguntas te esperan, {name}.',
    ]));
  } else if (c.daily == DailyStatus.completed) {
    montones.add(const MontonSaludo('daily', 2, ['Daily hecho, {name}. ¿Seguimos?']));
  }

  // --- La hora y el día de la semana.
  final hora = c.ahora.hour;
  final momento = <String>[
    if (hora >= 6 && hora < 12) ...['Buenos días, {name}.', 'Café y a por ello, {name}.'],
    if (hora >= 14 && hora < 21) 'Buenas tardes, {name}.',
    if (hora >= 21) ...['Buenas noches, {name}.', 'Un repaso antes de dormir, {name}.'],
    if (hora < 6) ...['{name}, dormir también suma.', '{name}, no olvides descansar.'],
    if (hora >= 6 && c.ahora.weekday == DateTime.monday) 'Semana nueva, {name}.',
    if (hora >= 6 && c.ahora.weekday == DateTime.friday) 'Viernes también suma, {name}.',
    if (hora >= 6 && c.ahora.weekday >= DateTime.saturday) 'Fin de semana y aquí, {name}.',
  ];
  // De madrugada, lo primero es que descanse.
  if (momento.isNotEmpty) montones.add(MontonSaludo('momento', hora < 6 ? 6 : 2, momento));

  montones.add(const MontonSaludo('siempre', 2, kSaludosCargaSeda));
  return (unicas: diaDelMir != null ? [diaDelMir] : unicas, montones: montones);
}

/// La frase de hoy para este contexto, con `{name}` aún por poner. [evitar] es la de la vez
/// anterior: si hay otra posible, no se repite.
String elegirSaludoSeda(ContextoSaludoSeda c, {math.Random? azar, String? evitar}) {
  final r = azar ?? math.Random();
  final posibles = saludosPosiblesSeda(c);
  String sortear() {
    if (posibles.unicas.isNotEmpty) return posibles.unicas[r.nextInt(posibles.unicas.length)];
    final total = posibles.montones.fold<int>(0, (s, m) => s + m.peso);
    var tirada = r.nextInt(total);
    for (final m in posibles.montones) {
      if (tirada < m.peso) return m.frases[r.nextInt(m.frases.length)];
      tirada -= m.peso;
    }
    return kSaludosCargaSeda.first;
  }

  var frase = sortear();
  for (var intento = 0; frase == evitar && intento < 6; intento++) {
    frase = sortear();
  }
  return frase;
}

DateTime _dia(DateTime t) => DateTime.utc(t.year, t.month, t.day);

/// Días de calendario de [desde] a [hasta] (los dos ya en [_dia]).
int _entre(DateTime desde, DateTime hasta) => hasta.difference(desde).inDays;

String _dias(int n) => n == 1 ? '1 día' : '$n días';
