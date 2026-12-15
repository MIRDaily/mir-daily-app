// Modo examen del simulacro: la cuenta atrás, empezar, quedarse sin tiempo, la corrección y el historial. La hora es
// la de la prueba (conHoraDePrueba), así que 4 h 30 pasan con un `pump`.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirdaily_app/core/models/models.dart';
import 'package:mirdaily_app/core/models/simulacro_examen.dart';
import 'package:mirdaily_app/features/simulacro/simulacro_historial_screen.dart';
import 'package:mirdaily_app/features/simulacro/widgets/correccion.dart';
import 'package:mirdaily_app/features/simulacro/widgets/examen.dart';
import 'package:mirdaily_app/features/simulacro/widgets/mapa_preguntas.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo/servidor_simulacro.dart';
import 'variantes/fuentes.dart';

/// Del creador a la primera pregunta de un examen.
Future<void> _empezar(WidgetTester t, ServidorSimulacro s, {Size tam = const Size(400, 860)}) async {
  await abrir(t, s, tam: tam);
  await t.tap(find.text('Modo examen'));
  await asentar(t);
  await t.tap(find.text('Empezar el examen'));
  await asentar(t, 40);
}

Map<String, dynamic> _guardado(String id, {double? netas, String kind = 'exam', int dia = 1}) => {
      'id': id,
      'mode': 'deferred',
      'total_questions': 210,
      'correct_count': 150,
      'wrong_count': 30,
      'blank_count': 30,
      'time_spent_seconds': 9000,
      'started_at': '2026-12-${'$dia'.padLeft(2, '0')}T09:00:00Z',
      'finished_at': '2026-12-${'$dia'.padLeft(2, '0')}T13:05:00Z',
      'subjects': ['A', 'B'],
      'kind': kind,
      'netas': netas,
      'nota': netas == null ? null : netas / 21,
    };

void main() {
  setUpAll(cargarFuentes);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  conHoraDePrueba();

  /// Lo que se le pide a la pantalla del móvil: encendida o no.
  late List<bool> pantalla;
  setUp(() {
    pantalla = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('com.mirdaily.app/pantalla'), (c) async {
      pantalla.add(c.arguments as bool);
      return null;
    });
  });

  group('lógica', () {
    test('avisa al cruzar 1 h, 30 min y 5 min, una vez', () {
      expect(avisoDeTiempo(3601, 3600), 'Queda 1 h');
      expect(avisoDeTiempo(3600, 3599), isNull);
      expect(avisoDeTiempo(1801, 1800), 'Quedan 30 min');
      expect(avisoDeTiempo(301, 299), 'Quedan 5 min');
      expect(avisoDeTiempo(9000, 8999), isNull);
    });

    test('si se ha saltado avisos con la app cerrada, dice lo que queda de verdad', () {
      expect(avisoDeTiempo(9000, 1320), 'Quedan 22 min');
      expect(avisoDeTiempo(400, 110), 'Queda 1 min');
      expect(avisoDeTiempo(400, 0), isNull, reason: 'ya no hay nada que avisar');
    });

    test('el reloj se pone en hora con el servidor, sin dar saltos por el viaje de la petición', () {
      var hora = DateTime(2026, 12, 19, 14);
      RelojExamen.ahora = () => hora;
      final r = RelojExamen(100);
      hora = hora.add(const Duration(seconds: 40));
      expect(r.restantes, 60);
      r.poner(59);
      expect(r.restantes, 60);
      r.poner(30);
      expect(r.restantes, 30);
      hora = hora.add(const Duration(hours: 1));
      expect(r.restantes, 0);
    });

    test('formatos', () {
      expect([for (final s in [16200, 3600, 2700, 59]) formatoQueda(s)], ['4 h 30 min', '1 h', '45 min', 'menos de 1 min']);
      expect(formatoReloj(11528), '3:12:08');
      expect([for (final n in [142.33, 60.0, -20.0, 23.5, 100.0, 0.0]) formatoNetas(n)], ['142,33', '60', '−20', '23,5', '100', '0']);
      expect([formatoNota(3.891), formatoNota(10)], ['3,89', '10,00']);
      expect(netasSobre200(135, 207)!.toStringAsFixed(2), '130.43');
      expect(netasSobre200(0, 0), isNull);
    });

    test('por asignatura: arriba donde más netas se pierden, y las anuladas no cuentan', () {
      SimQuestion q(int id, String s) => SimQuestion(id: id, statement: '', subject: s, options: const ['a', 'b']);
      SimResult r(int id, {bool anulada = false}) =>
          SimResult(questionId: id, correctIndex: 0, isCorrect: false, anulada: anulada);
      final filas = porAsignatura(
        [q(1, 'Digestivo'), q(2, 'Digestivo'), q(3, 'Cardio'), q(4, 'Cardio'), q(5, 'Cardio'), q(6, 'Neuro')],
        [0, 0, 1, -1, 0, 1],
        [r(1), r(2), r(3), r(4), r(5), r(6, anulada: true)],
      );
      expect([for (final f in filas) (f.nombre, f.aciertos, f.fallos, f.blancos)], [('Cardio', 1, 1, 1), ('Digestivo', 2, 0, 0)]);
      expect(filas.first.netas, closeTo(2 / 3, 1e-9));
    });
  });

  testWidgets('empezar: dice la hora de fin, pide un examen y entra sin más que reloj, bandera y mapa', (t) async {
    final s = ServidorSimulacro(estado: 'nada');
    await abrir(t, s, tam: const Size(360, 780));
    await t.tap(find.text('Modo examen'));
    await asentar(t);
    expect(find.text(horaDeFin(kSegundosExamen)), findsOneWidget);
    expect(s.de('start'), isEmpty, reason: 'aún no se ha empezado');
    expect(t.takeException(), isNull);

    await t.tap(find.text('Empezar el examen'));
    await asentar(t, 40);
    expect(s.de('start').single, {'exam': true});
    expect(find.text('1 de 5'), findsOneWidget);
    expect(find.byType(RelojDeExamen), findsOneWidget);
    expect(find.byTooltip('Mapa de preguntas'), findsOneWidget);
    expect(find.byTooltip('Marcar para revisar'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark_add_outlined), findsNothing);
    expect(find.byType(IconButton), findsNWidgets(3), reason: 'atrás, bandera y mapa');
    expect(find.textContaining('CARDIO'), findsNothing, reason: 'sin asignatura');
    expect(pantalla, [true]);
    expect(t.takeException(), isNull);

    // El reloj también está en el mapa.
    await t.tap(find.byTooltip('Mapa de preguntas'));
    await asentar(t);
    expect(find.descendant(of: find.byType(MapaPreguntas), matching: find.byType(RelojDeExamen)), findsOneWidget);
    expect(t.takeException(), isNull);
    await cerrar(t);
    expect(pantalla, [true, false]);
  });

  testWidgets('cancelar mientras se prepara no deja un examen corriendo', (t) async {
    final s = ServidorSimulacro(estado: 'nada')..retraso = const Duration(seconds: 12);
    await abrir(t, s);
    await t.tap(find.text('Modo examen'));
    await asentar(t);
    await t.tap(find.text('Empezar el examen'));
    await asentar(t, 95);
    await t.tap(find.text('Cancelar'));
    await asentar(t, 60);
    expect(s.de('finish').single['abandoned'], true);
    expect(s.estado, 'abandoned');
    expect(find.text('Modo examen'), findsOneWidget);
    await cerrar(t);
  });

  testWidgets('con otro a medias, pregunta antes de descartarlo', (t) async {
    final s = ServidorSimulacro()..respuestas = {1: {'questionId': 1, 'selectedIndex': 0}};
    await abrir(t, s);
    await t.tap(find.text('Modo examen'));
    await asentar(t);
    await t.tap(find.text('Empezar el examen'));
    await asentar(t, 20);
    await t.tap(find.text('Descartar y empezar'));
    await asentar(t, 40);
    expect(s.de('start').last, {'exam': true, 'replace': true});
    expect(find.byType(RelojDeExamen), findsOneWidget);
    await cerrar(t);
  });

  testWidgets('avisa a falta de una hora y, al acabarse el tiempo, cierra el mapa y corrige solo', (t) async {
    final s = ServidorSimulacro(estado: 'nada');
    await _empezar(t, s);
    await toca(t, find.text('A)  A1'));
    await t.pump(const Duration(hours: 3, minutes: 29));
    await asentar(t);
    expect(find.text('Queda 1 h'), findsNothing);
    for (var i = 0; i < 70 && find.text('Queda 1 h').evaluate().isEmpty; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.text('Queda 1 h'), findsOneWidget);
    expect(s.quedan, closeTo(3600, 2));
    await t.pump(const Duration(seconds: 9));
    await asentar(t);
    expect(find.text('Queda 1 h'), findsNothing, reason: 'se quita solo');

    await t.tap(find.byTooltip('Mapa de preguntas'));
    await asentar(t);
    await t.pump(const Duration(hours: 1));
    await asentar(t, 30);
    expect(find.byType(MapaPreguntas), findsNothing);
    expect(s.estado, 'finished');
    expect(find.text('SE ACABÓ EL TIEMPO'), findsOneWidget);
    expect(find.text('Has usado las 4 h 30 min.'), findsOneWidget);
    expect(pantalla, [true, false]);
    await cerrar(t);
  });

  testWidgets('sin red al acabarse el tiempo: lo dice, no deja contestar y corrige en cuanto vuelve', (t) async {
    final s = ServidorSimulacro(quedan: 5)..respuestas = {1: {'questionId': 1, 'selectedIndex': 0}};
    await continuar(t, s);
    s.sinRed = true;
    await t.pump(const Duration(seconds: 5));
    await asentar(t);
    expect(find.text('Se acabó el tiempo'), findsOneWidget);
    expect(find.textContaining('No hay conexión'), findsOneWidget);
    await t.tap(find.text('B)  B1'), warnIfMissed: false);
    await t.pump();
    await t.pump(const Duration(seconds: 40)); // pasada la gracia, lo cierra el servidor
    s.sinRed = false;
    await asentar(t, 80);
    expect(s.porTiempo, true);
    expect(s.corregidas[1]!['selectedIndex'], 0);
    expect(find.text('SE ACABÓ EL TIEMPO'), findsOneWidget);
    await cerrar(t);
  });

  testWidgets('al salir recuerda que el reloj sigue, y el aviso del creador dice hasta cuándo', (t) async {
    final s = ServidorSimulacro(estado: 'nada');
    await _empezar(t, s);
    await toca(t, find.text('C)  C1'));
    final hora = horaDeFin(s.quedan!);
    await t.binding.handlePopRoute();
    await asentar(t);
    expect(find.text('El reloj no se para'), findsOneWidget);
    expect(find.textContaining('El examen acaba a las $hora'), findsOneWidget);
    expect(find.text('Descartar'), findsNothing);
    await t.tap(find.text('Salir'));
    await asentar(t);
    expect(s.estado, 'active');
    expect(s.respuestas[1]!['selectedIndex'], 2);
    expect(find.text('Tienes un examen en marcha'), findsOneWidget);
    expect(find.textContaining('Acaba a las $hora'), findsOneWidget);
    expect(pantalla, [true, false]);

    // Y si se acaba con el aviso delante, pasa a decir que está corregido.
    await t.pump(const Duration(hours: 4, minutes: 31));
    await t.pump(const Duration(seconds: 10));
    await asentar(t);
    expect(find.text('Se acabó el tiempo de tu examen'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.text('Ver corrección'));
    await asentar(t, 20);
    expect(find.text('SE ACABÓ EL TIEMPO'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('simulacro.examen-visto'), kSesion);
    await cerrar(t);
  });

  testWidgets('al volver a la app se pone en hora con el servidor', (t) async {
    final s = ServidorSimulacro(estado: 'nada');
    await _empezar(t, s);
    s.fin = s.fin!.subtract(const Duration(minutes: 10)); // el móvil iba atrasado
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await asentar(t, 15);
    expect(find.textContaining('4:19:'), findsOneWidget);
    await cerrar(t);
  });

  testWidgets('terminar pide confirmación y enseña netas, nota, anuladas, asignaturas y repaso', (t) async {
    final s = ServidorSimulacro(estado: 'nada', n: 6)..anuladas = {6};
    await _empezar(t, s, tam: const Size(360, 780));
    for (final (i, r) in ['A', 'A', 'A', 'B', 'D', 'B'].indexed) {
      await toca(t, find.text('$r)  $r${i + 1}'));
      if (i == 1) await t.tap(find.byTooltip('Marcar para revisar'));
      if (i < 5) await toca(t, find.text('Siguiente'));
    }
    await t.pump(const Duration(hours: 2));
    await t.tap(find.text('Finalizar'));
    await asentar(t);
    expect(find.text('¿Terminar el examen?'), findsOneWidget);
    expect(find.textContaining('Tiempo que te queda: 2 h 29 min'), findsOneWidget);
    await t.tap(find.text('Terminar'));
    await asentar(t, 20);

    expect(find.text('EXAMEN TERMINADO'), findsOneWidget);
    expect(find.text('2,33'), findsWidgets); // 3 − 2/3
    expect(find.text('4,67'), findsOneWidget); // sobre las 5 que puntúan
    expect(find.text('Equivale a 93,2 netas sobre 200, las que puntúan en el MIR.'), findsOneWidget);
    expect(find.text('Has tardado 2 h de 4 h 30 min.'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.scrollUntilVisible(find.byType(TablaAsignaturas), 200);
    expect(find.text('Hay 1 anulada, que no puntúa.'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const ValueKey('repaso-marcadas')), 200);
    expect(find.text('Falladas 2'), findsOneWidget);
    expect(find.text('Marcadas 1'), findsOneWidget);
    expect(find.text('En blanco 0'), findsNothing);

    // El repaso de las falladas va solo por las falladas.
    await t.tap(find.byKey(const ValueKey('repaso-falladas')));
    await asentar(t);
    await toca(t, find.text('4'));
    expect(find.text('Pregunta 4 de 6'), findsOneWidget);
    await t.tap(find.text('Siguiente'));
    await asentar(t);
    expect(find.text('Pregunta 5 de 6'), findsOneWidget);
    expect(t.widget<TextButton>(find.widgetWithText(TextButton, 'Siguiente')).onPressed, isNull);
    expect(t.takeException(), isNull);
    await cerrar(t);
  });

  testWidgets('el historial separa los exámenes, con su evolución, y el repaso trae lo que se respondió', (t) async {
    final s = ServidorSimulacro(n: 3, estado: 'finished')
      ..historial = [
        _guardado('c', netas: 141.67, dia: 12),
        _guardado('b', netas: 120, dia: 5),
        _guardado('n', kind: 'normal', dia: 2),
        _guardado('a', netas: 108.33, dia: 1),
      ];
    s
      ..corrige(1, 0)
      ..corrige(2, 1)
      ..corrige(3, null);
    await abrir(t, s, pantalla: const SimulacroHistorialScreen(), tam: const Size(360, 780));
    expect(find.text('150 de 210 aciertos'), findsOneWidget, reason: 'el normal');
    expect(find.byType(EvolucionNetas), findsNothing);

    await t.tap(find.text('Exámenes'));
    await asentar(t);
    expect(s.urls.last, contains('scope=exam'));
    expect(find.byType(EvolucionNetas), findsOneWidget);
    expect(find.text('12 dic · +21,67 respecto al anterior'), findsOneWidget);
    // Tocar el primer punto enseña el más antiguo.
    await t.tapAt(t.getRect(find.byType(EvolucionNetas)).bottomLeft + const Offset(52, -60));
    await t.pump();
    expect(find.text('1 dic'), findsOneWidget);
    expect(t.takeException(), isNull);

    await toca(t, find.text('141,67 netas').last);
    await asentar(t);
    expect(find.text('EXAMEN TERMINADO'), findsOneWidget);
    expect(find.text('Has tardado 4 h 5 min de 4 h 30 min.'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const ValueKey('repaso-falladas')), 200);
    expect(find.text('Falladas 1'), findsOneWidget, reason: 'las respuestas del repaso se leen bien');
    expect(find.text('En blanco 1'), findsOneWidget);
    await cerrar(t);
  });

  // Capturas: `CAPTURAS=<carpeta> flutter test --update-goldens test/simulacro_examen_test.dart`.
  final carpeta = Platform.environment['CAPTURAS'];
  for (final (nombre, tam, letra) in [
    ('360', const Size(360, 780), 1.0),
    ('letra-grande', const Size(360, 780), 1.6),
    ('tablet', const Size(900, 1200), 1.0),
  ]) {
    testWidgets('capturas $nombre', skip: carpeta == null, (t) async {
      t.platformDispatcher.textScaleFactorTestValue = letra;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      Future<void> foto(String f) => expectLater(
          find.byType(MaterialApp), matchesGoldenFile(Uri.file('$carpeta/examen_${nombre}_$f.png')));
      final s = ServidorSimulacro(estado: 'nada', n: 210)..anuladas = {40, 180};
      await abrir(t, s, tam: tam);
      await foto('1_creador');
      await t.tap(find.text('Modo examen'));
      await asentar(t);
      await foto('2_previa');
      await t.tap(find.text('Empezar el examen'));
      await asentar(t, 40);
      await toca(t, find.text('A)  A1'));
      await t.pump(const Duration(hours: 3, minutes: 30));
      await asentar(t);
      await foto('3_test');
      await t.tap(find.byTooltip('Mapa de preguntas'));
      await asentar(t);
      await foto('4_mapa');
      await t.tap(find.byTooltip('Cerrar el mapa'));
      await asentar(t);
      await t.binding.handlePopRoute();
      await asentar(t);
      await foto('5_salir');
      await t.tap(find.text('Salir'));
      await asentar(t);
      await foto('6_aviso');
      for (var i = 1; i <= 198; i++) {
        s.respuestas[i] = {'questionId': i, 'selectedIndex': (i * 7) % 10 < 7 ? 0 : 1 + i % 3};
      }
      s.marcadas = [3, 12, 77];
      await t.tap(find.text('Continuar'));
      await asentar(t);
      await t.pump(const Duration(minutes: 70));
      await asentar(t, 30);
      await foto('7_resultado');
      await t.drag(find.byType(ListView).first, Offset(0, -tam.height * 0.75));
      await asentar(t);
      await foto('8_resultado_abajo');
      await t.drag(find.byType(ListView).first, Offset(0, -tam.height * 0.75));
      await asentar(t);
      await foto('9_repaso');
      await cerrar(t);

      s.historial = [
        _guardado('d', netas: 146.33, dia: 13),
        _guardado('c', netas: 131.67, dia: 12),
        _guardado('b', netas: 137, dia: 5),
        _guardado('a', netas: 108.33, dia: 1),
      ];
      await abrir(t, s, pantalla: const SimulacroHistorialScreen(), tam: tam);
      await t.tap(find.text('Exámenes'));
      await asentar(t);
      await foto('A_historial');
      await cerrar(t);
    });
  }
}
