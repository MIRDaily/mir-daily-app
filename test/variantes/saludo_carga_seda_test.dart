// La frase de ánimo de la carga de la D: según el perfil, la racha, el daily, la hora y lo que falta
// para el MIR.
//
//   flutter test test/variantes/saludo_carga_seda_test.dart
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:mirdaily_app/core/models/models.dart';
import 'package:mirdaily_app/core/models/progress.dart';
import 'package:mirdaily_app/core/providers/daily_provider.dart';
import 'package:mirdaily_app/variantes/d_seda/saludo_carga_seda.dart';

// Un lunes cualquiera a media mañana, 47 días antes del MIR (víspera a 46).
final _lunes = DateTime(2026, 12, 7, 10);

UserProfile _perfil({String? objetivo, int? curso, String? especialidad, DateTime? alta}) => UserProfile(
      id: 'u',
      displayName: 'Ana',
      mainGoal: objetivo,
      medicalYear: curso,
      mirSpecialty: especialidad,
      createdAt: alta,
    );

UserProgress _progreso({int racha = 0, int mejor = 0, String? ultimoDia}) => UserProgress.fromJson({
      'level': 3,
      'maxLevel': 100,
      'xpTotal': 300,
      'xpIntoLevel': 10,
      'xpForNext': 100,
      'currentStreak': racha,
      'longestStreak': mejor,
      'streakFreezes': 0,
      'streakMultiplier': 1.0,
      'lastActiveDay': ultimoDia,
      'xpToday': 0,
      'xpTodayTotal': 0,
      'dailyCap': 300,
    });

/// Todas las frases que pueden salir (las únicas, si las hay, y si no las de los montones).
List<String> _todas(ContextoSaludoSeda c) {
  final p = saludosPosiblesSeda(c);
  return p.unicas.isNotEmpty ? p.unicas : [for (final m in p.montones) ...m.frases];
}

Set<String> _motivos(ContextoSaludoSeda c) => {for (final m in saludosPosiblesSeda(c).montones) m.motivo};

void main() {
  test('quien prepara el MIR ya con el título: plaza y cuenta atrás (hasta la víspera, como la web)', () {
    final c = ContextoSaludoSeda(ahora: _lunes, perfil: _perfil(objetivo: 'prepare_mir', curso: 0));
    final frases = _todas(c);
    expect(frases, contains('Del título a la plaza, {name}.'));
    expect(frases, contains('{name}, 46 días para el MIR.'));
    expect(frases.where((f) => f.contains('carrera')), isEmpty);
  });

  test('en 6º el MIR de este año no es el suyo: sin cuenta atrás, pero con el MIR a la vista', () {
    final c = ContextoSaludoSeda(ahora: _lunes, perfil: _perfil(objetivo: 'prepare_mir', curso: 6));
    expect(_motivos(c), isNot(contains('mir')));
    expect(_todas(c), contains('Sexto y el MIR a la vista, {name}.'));
  });

  test('reforzar la carrera en 2º: cimientos, nada de plaza ni de cuenta atrás', () {
    final frases = _todas(ContextoSaludoSeda(ahora: _lunes, perfil: _perfil(objetivo: 'reinforce_degree', curso: 2)));
    expect(frases, contains('{name}, las bases lo son todo.'));
    expect(frases.where((f) => f.contains('días para el MIR') || f.contains('título')), isEmpty);
  });

  test('ya médico sin preparar el MIR (residentes): entre guardias', () {
    final frases = _todas(ContextoSaludoSeda(ahora: _lunes, perfil: _perfil(objetivo: 'explore', curso: 0)));
    expect(frases, contains('Un repaso entre guardias, {name}.'));
  });

  test('el día del MIR y la víspera mandan sobre todo lo demás', () {
    final perfil = _perfil(objetivo: 'prepare_mir', curso: 0, alta: DateTime(2025, 1, 23));
    final volver = _progreso(ultimoDia: '2027-01-10');
    expect(
      _todas(ContextoSaludoSeda(ahora: DateTime(2027, 1, 23, 7), perfil: perfil, progreso: volver)),
      ['Hoy es el día, {name}. Suerte.'],
    );
    expect(
      _todas(ContextoSaludoSeda(ahora: DateTime(2027, 1, 22, 20), perfil: perfil, progreso: volver)),
      ['Mañana es el día, {name}. Descansa.'],
    );
    // Dos días antes: queda 1 para la víspera, en singular.
    expect(_todas(ContextoSaludoSeda(ahora: DateTime(2027, 1, 21, 9), perfil: perfil)), contains('{name}, 1 día. Ya casi.'));
  });

  test('tras días sin estudiar, un «has vuelto»; con racha, la racha', () {
    final perfil = _perfil();
    final vuelve = _todas(ContextoSaludoSeda(ahora: _lunes, perfil: perfil, progreso: _progreso(ultimoDia: '2026-12-01')));
    expect(vuelve, contains('Cuánto tiempo, {name}.'));

    final conRacha = ContextoSaludoSeda(ahora: _lunes, perfil: perfil, progreso: _progreso(racha: 9, mejor: 9, ultimoDia: '2026-12-06'));
    expect(_todas(conRacha), containsAll(['{name}, 9 días seguidos.', 'Tu mejor racha, {name}: 9 días.']));
  });

  test('el sobre de hoy, la hora y el aniversario de la cuenta', () {
    final porAbrir = _todas(ContextoSaludoSeda(ahora: _lunes, perfil: _perfil(), daily: DailyStatus.ready));
    expect(porAbrir, containsAll(['Tu sobre te espera, {name}.', 'Buenos días, {name}.', 'Semana nueva, {name}.']));
    expect(
      _todas(ContextoSaludoSeda(ahora: _lunes, perfil: _perfil(), daily: DailyStatus.completed)),
      contains('Daily hecho, {name}. ¿Seguimos?'),
    );
    final madrugada = saludosPosiblesSeda(ContextoSaludoSeda(ahora: DateTime(2026, 12, 8, 3), perfil: _perfil()));
    expect(madrugada.montones.firstWhere((m) => m.motivo == 'momento').frases, contains('{name}, no olvides descansar.'));
    expect(
      _todas(ContextoSaludoSeda(ahora: _lunes, perfil: _perfil(alta: DateTime(2025, 12, 7, 18)))),
      ['Un año en MIRDaily, {name}.'],
    );
  });

  test('una especialidad que no cabe en la línea no se menciona', () {
    expect(_todas(ContextoSaludoSeda(ahora: _lunes, perfil: _perfil(especialidad: 'Cardiología'))),
        contains('{name}, rumbo a Cardiología.'));
    expect(
      _motivos(ContextoSaludoSeda(ahora: _lunes, perfil: _perfil(especialidad: 'Medicina Familiar y Comunitaria'))),
      isNot(contains('especialidad')),
    );
  });

  test('no repite la frase de la vez anterior si hay otra', () {
    final c = ContextoSaludoSeda(ahora: _lunes, perfil: _perfil(objetivo: 'prepare_mir', curso: 0));
    final azar = math.Random(7);
    var anterior = elegirSaludoSeda(c, azar: azar);
    for (var i = 0; i < 200; i++) {
      final nueva = elegirSaludoSeda(c, azar: azar, evitar: anterior);
      expect(nueva, isNot(anterior));
      anterior = nueva;
    }
  });

  test('todas las frases: el nombre una vez, sin huecos y cortas', () {
    final contextos = [
      for (final objetivo in [null, 'prepare_mir', 'reinforce_degree', 'explore'])
        for (final curso in [null, 0, 1, 2, 3, 4, 5, 6])
          for (final ahora in [_lunes, DateTime(2027, 1, 16, 22), DateTime(2027, 1, 27, 3), DateTime(2026, 12, 12, 17)])
            ContextoSaludoSeda(
              ahora: ahora,
              perfil: _perfil(objetivo: objetivo, curso: curso, especialidad: 'Medicina Interna'),
              daily: DailyStatus.ready,
              progreso: _progreso(racha: 120, mejor: 120, ultimoDia: '2026-12-06'),
            ),
    ];
    final vistas = <String>{};
    for (final c in contextos) {
      final p = saludosPosiblesSeda(c);
      vistas.addAll([...p.unicas, for (final m in p.montones) ...m.frases]);
    }
    for (final f in vistas) {
      expect('{name}'.allMatches(f), hasLength(1), reason: f);
      expect(f.contains(RegExp(r'\{(?!name\})')), isFalse, reason: f);
      expect(f.replaceFirst('{name}', '').length, lessThanOrEqualTo(36), reason: f);
    }
    expect(vistas.length, greaterThan(50));
  });
}
