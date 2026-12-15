// Simulacro con tirada en el servidor (tanda 16) y mapa de preguntas. El servidor de mentira está en
// apoyo/servidor_simulacro.dart; el modo examen, en simulacro_examen_test.dart.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirdaily_app/core/data/mir_weights.dart';
import 'package:mirdaily_app/core/models/models.dart';
import 'package:mirdaily_app/core/models/simulacro_tirada.dart';
import 'package:mirdaily_app/core/services/api_service.dart';
import 'package:mirdaily_app/core/services/auth_service.dart';
import 'package:mirdaily_app/features/simulacro/widgets/mapa_preguntas.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo/servidor_simulacro.dart';
import 'variantes/fuentes.dart';

void main() {
  setUpAll(cargarFuentes);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('lógica', () {
    final qs = [for (var i = 1; i <= 4; i++) SimQuestion(id: i * 10, statement: '$i', options: const ['a', 'b'])];

    test('al borrador solo va lo contestado, con el blanco dicho', () {
      expect(borradorParaEnviar(questions: qs, answers: [1, null, -1, 0], times: [7, 3, null, 0]), [
        {'questionId': 10, 'selectedIndex': 1, 'timeSpent': 7},
        {'questionId': 30, 'selectedIndex': null, 'blank': true},
        {'questionId': 40, 'selectedIndex': 0, 'timeSpent': 0},
      ]);
    });

    test('al continuar vuelve lo respondido, y lo corregido aunque no esté en el borrador', () {
      final r = restaurarBorrador(
        questions: qs,
        borrador: const [
          RespuestaBorrador(questionId: 10, selectedIndex: 1, timeSpent: 9),
          RespuestaBorrador(questionId: 20, blank: true),
          RespuestaBorrador(questionId: 999, selectedIndex: 0),
        ],
        corregidas: const [SimResult(questionId: 40, correctIndex: 0, isCorrect: false, result: 'wrong', selectedIndex: 1)],
      );
      expect(r.answers, [1, -1, null, 1]);
      expect(r.times, [9, null, null, null]);
      expect(r.results.map((e) => e?.questionId), [null, null, null, 40]);
      expect(marcasDesdeIds(qs, [30, 999, 10]), {0, 2});
    });

    test('el mapa: cuentas, filtros y siguiente sin contestar', () {
      final a = [1, null, -1, null];
      final r = ResumenMapa.de(a, {0, 3});
      expect((r.respondidas, r.enBlanco, r.sinResponder, r.marcadas), (1, 1, 2, 2));
      expect(posicionesDelFiltro(FiltroMapa.sinContestar, a, {}), [1, 3]);
      expect(posicionesDelFiltro(FiltroMapa.enBlanco, a, {}), [2]);
      expect(posicionesDelFiltro(FiltroMapa.marcadas, a, {3, 0}), [0, 3]);
      expect(siguientePendiente(a, 1), 3);
      expect(siguientePendiente(a, 3), 1, reason: 'da la vuelta');
      expect(siguientePendiente([0, -1], 0), isNull);
    });

    test('sin preguntas el servidor no manda ni tirada ni turno', () {
      expect(SimTirada.fromJson({'questions': []}).questions, isEmpty);
    });
  });

  group('contrato con el servidor', () {
    late Map<String, dynamic> cuerpo;
    ApiService api(Object respuesta, [int estado = 200]) => ApiService(
          AuthService(),
          client: MockClient((req) async {
            cuerpo = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(jsonEncode(respuesta), estado);
          }),
        )..session = AuthSession(
            accessToken: 't', refreshToken: 'r', expiresAt: DateTime.now().add(const Duration(hours: 1)), userId: 'u1');

    test('el reparto MIR va en una sola petición, sin las cuotas a cero', () async {
      await api({'questions': []}).empezarSimulacro(
        mode: 'deferred',
        showSubject: false,
        subjectIds: const [1, 2],
        count: 5,
        weights: const [
          MirAllocation(subjectId: 1, name: 'Cardiología', count: 5),
          MirAllocation(subjectId: 2, name: 'Neumología', count: 0),
        ],
      );
      expect(cuerpo, {
        'mode': 'deferred',
        'showSubject': false,
        'weights': [
          {'subjectId': 1, 'count': 5}
        ],
      });
    });

    test('«a tu medida» manda su tanda preparada', () async {
      await api({'questions': []}).empezarSimulacro(mode: 'immediate', showSubject: true, prepared: kSesion);
      expect(cuerpo, {'mode': 'immediate', 'showSubject': true, 'prepared': kSesion});
    });

    test('el error lleva el código y el simulacro que estorba', () async {
      final llamada = api({
        'error': 'Tienes otro simulacro a medias',
        'code': 'active_exists',
        'active': {'sessionId': kSesion, 'total': 5, 'answered': 2},
      }, 409)
          .empezarSimulacro(mode: 'deferred', showSubject: false, subjectIds: const [1], count: 5);
      await expectLater(
        llamada,
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', 'active_exists')
            .having((e) => (e.data!['active'] as Map)['answered'], 'answered', 2)),
      );
    });
  });

  for (final (nombre, diseno) in [('clásico', 'classic'), ('deslizar', 'carousel')]) {
    group('continuar en $nombre', () {
      setUp(() => SharedPreferences.setMockInitialValues({'simulacro.layout': diseno}));

      testWidgets('vuelve a su sitio, el mapa salta y lo marcado se guarda', (t) async {
        final s = ServidorSimulacro()
          ..respuestas = {1: {'questionId': 1, 'selectedIndex': 0, 'timeSpent': 12}}
          ..posicion = 2;
        await abrir(t, s, tam: const Size(360, 780));
        expect(find.text('Tienes un simulacro a medias'), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.tap(find.text('Continuar'));
        await asentar(t);
        expect(find.text('3 de 5'), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'la cabecera cabe a 360 px');

        await t.tap(find.byTooltip('Marcar para revisar'));
        await t.pump();
        await t.tap(find.byTooltip('Mapa de preguntas'));
        await asentar(t);
        expect(find.byType(MapaPreguntas), findsOneWidget);
        expect(t.getSize(find.byType(MapaPreguntas)), const Size(360, 780), reason: 'a pantalla completa');
        expect(dice('^Marcadas, 1\$'), findsOneWidget);
        expect(dice('^Sin contestar, 4\$'), findsOneWidget);
        // Filtrar deja solo esas.
        await t.tap(find.byKey(const ValueKey('filtro-marcadas')));
        await asentar(t);
        expect(celda(3), findsOneWidget);
        expect(celda(5), findsNothing);
        await t.tap(find.byKey(const ValueKey('filtro-todas')));
        await asentar(t);
        expect(t.takeException(), isNull);
        await t.tap(celda(5));
        await asentar(t);
        expect(find.text('5 de 5'), findsOneWidget);

        await t.pump(const Duration(seconds: 3));
        final ultimo = s.de('answers').last;
        expect(ultimo['turn'], 2);
        expect(ultimo['position'], 4);
        expect(ultimo['flaggedQuestionIds'], [3]);
        await cerrar(t);
      });

      testWidgets('se puede saltar y «Finalizar» avisa de lo que falta', (t) async {
        final s = ServidorSimulacro(n: 2)..respuestas = {2: {'questionId': 2, 'selectedIndex': 1}};
        await continuar(t, s);
        await t.tap(find.text('Saltar'));
        await asentar(t);
        await t.tap(find.text('Finalizar'));
        await asentar(t);
        expect(find.textContaining('Tienes 1 sin contestar'), findsOneWidget);
        await t.tap(find.text('Seguir revisando'));
        await asentar(t);
        expect(s.de('finish'), isEmpty);

        await t.tap(find.text('Finalizar'));
        await asentar(t);
        await t.tap(find.text('Terminar'));
        await asentar(t, 20);
        expect(find.text('0 / 2 aciertos'), findsOneWidget);
        expect(s.estado, 'finished');
        expect(s.de('check'), isEmpty, reason: 'terminar ya corrige: una sola llamada');
        await cerrar(t);
      });
    });
  }

  testWidgets('inmediata: se corrige con el turno y el mapa dice acierto o fallo', (t) async {
    final s = ServidorSimulacro(modo: 'immediate')..respuestas = {5: {'questionId': 5, 'selectedIndex': 0}};
    await continuar(t, s);
    await toca(t, find.text('B)  B1'));
    await t.tap(find.text('Comprobar'));
    await asentar(t);
    expect(s.de('check').single['turn'], 2);
    await t.tap(find.byTooltip('Mapa de preguntas'));
    await asentar(t);
    expect(dice('Pregunta 1, fallada'), findsOneWidget);
    await cerrar(t);
  });

  testWidgets('al final: el mapa no delata aciertos', (t) async {
    final s = ServidorSimulacro()..respuestas = {1: {'questionId': 1, 'selectedIndex': 0}};
    await continuar(t, s);
    await t.tap(find.byTooltip('Mapa de preguntas'));
    await asentar(t);
    expect(dice('Pregunta 1, contestada'), findsOneWidget);
    await cerrar(t);
  });

  testWidgets('con 210 se abre en la pregunta actual y cabe con la letra grande', (t) async {
    final s = ServidorSimulacro(n: 210)
      ..posicion = 149
      ..respuestas = {for (var i = 1; i <= 149; i++) i: {'questionId': i, 'selectedIndex': 0}};
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await abrir(t, s, tam: const Size(360, 780));
    expect(t.takeException(), isNull, reason: 'el aviso');
    await t.tap(find.text('Continuar'));
    await asentar(t);
    expect(t.takeException(), isNull, reason: 'la cabecera del test');
    await t.tap(find.byTooltip('Mapa de preguntas'));
    await asentar(t);
    expect(t.takeException(), isNull);
    expect(dice('Pregunta 150, sin contestar, la actual'), findsOneWidget);
    expect(celda(1), findsNothing);
    // Atrás cierra el mapa, no el simulacro.
    await t.binding.handlePopRoute();
    await asentar(t);
    expect(find.byType(MapaPreguntas), findsNothing);
    expect(find.text('¿Salir del simulacro?'), findsNothing);
    await cerrar(t);
  });

  testWidgets('si se sigue en otro dispositivo, este avisa y se sale', (t) async {
    final s = ServidorSimulacro()..respuestas = {1: {'questionId': 1, 'selectedIndex': 0}};
    await continuar(t, s);
    s.turno++; // lo ha continuado otro
    await toca(t, find.text('C)  C1'));
    await t.pump(const Duration(seconds: 3));
    await asentar(t);
    expect(find.text('Has seguido este simulacro en otro sitio'), findsOneWidget);
    expect(s.respuestas[1]!['selectedIndex'], 0, reason: 'no pisa lo del otro sitio');
    await t.tap(find.text('Entendido'));
    await asentar(t);
    expect(find.byTooltip('Mapa de preguntas'), findsNothing);
    await cerrar(t);
  });

  testWidgets('si ya se terminó en otro sitio, enseña la corrección', (t) async {
    final s = ServidorSimulacro(n: 2)..respuestas = {1: {'questionId': 1, 'selectedIndex': 0}};
    await continuar(t, s);
    s
      ..corrige(1, 0)
      ..corrige(2, null)
      ..estado = 'finished';
    await toca(t, find.text('C)  C1'));
    await t.pump(const Duration(seconds: 3));
    await asentar(t, 20);
    expect(find.text('1 / 2 aciertos'), findsOneWidget);
    await cerrar(t);
  });

  testWidgets('sin conexión: terminar no pierde nada y salir lo dice', (t) async {
    final s = ServidorSimulacro(n: 1)..respuestas = {1: {'questionId': 1, 'selectedIndex': 0}};
    await continuar(t, s);
    s.sinRed = true;
    await t.tap(find.text('Finalizar'));
    await asentar(t);
    expect(find.textContaining('No se pudo terminar'), findsOneWidget);
    expect(find.text('1 de 1'), findsOneWidget);

    await t.tap(find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.arrow_back_rounded)));
    await asentar(t);
    await t.tap(find.text('Guardar y salir'));
    await asentar(t);
    expect(find.text('No se ha podido guardar'), findsOneWidget);
    await t.tap(find.text('Seguir en el test'));
    await asentar(t);

    s.sinRed = false;
    await t.tap(find.text('Finalizar'));
    await asentar(t, 20);
    expect(find.text('1 / 1 aciertos'), findsOneWidget);
    await cerrar(t);
  });

  testWidgets('al terminar: primero /finish, después se lee el progreso de nuevo y solo entonces se celebra', (t) async {
    final s = ServidorSimulacro(n: 1)..respuestas = {1: {'questionId': 1, 'selectedIndex': 0}};
    final progreso = ProgresoEspia(s);
    await continuar(t, s, progreso: progreso);
    s.sinRed = true;
    await t.tap(find.text('Finalizar'));
    await asentar(t);
    expect(progreso.pasos, isEmpty, reason: 'si no se ha terminado, no hay nada que celebrar');
    s.sinRed = false;
    await asentar(t, 50); // que se vaya el aviso, que tapa el botón
    await t.tap(find.text('Finalizar'));
    await asentar(t, 20);
    expect(progreso.pasos, ['leer tras=true finish=1 finished', 'celebrar']);
    await cerrar(t);
  });

  testWidgets('si la pantalla se cierra mientras se corrige, el progreso se lee igual', (t) async {
    final s = ServidorSimulacro(n: 1)
      ..respuestas = {1: {'questionId': 1, 'selectedIndex': 0}}
      ..retrasoFinish = const Duration(seconds: 2);
    final progreso = ProgresoEspia(s);
    await continuar(t, s, progreso: progreso);
    await t.tap(find.text('Finalizar'));
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
    expect(progreso.pasos, ['leer tras=true finish=1 finished', 'celebrar']);
    expect(t.takeException(), isNull);
    await cerrar(t);
  });

  testWidgets('guardar y salir: queda a medias y el creador lo ofrece', (t) async {
    final s = ServidorSimulacro()..respuestas = {1: {'questionId': 1, 'selectedIndex': 0}};
    await continuar(t, s);
    await toca(t, find.text('D)  D1'));
    await t.tap(find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.arrow_back_rounded)));
    await asentar(t);
    await t.tap(find.text('Guardar y salir'));
    await asentar(t);
    expect(s.respuestas[1]!['selectedIndex'], 3);
    expect(s.estado, 'active');
    expect(find.text('Tienes un simulacro a medias'), findsOneWidget);

    await t.tap(find.text('Descartar'));
    await asentar(t);
    expect(s.estado, 'active', reason: 'antes pregunta');
    await t.tap(find.text('Sí, descartar'));
    await asentar(t);
    expect(s.estado, 'abandoned');
    expect(find.text('Tienes un simulacro a medias'), findsNothing);
    await cerrar(t);
  });

  testWidgets('al dejar la app se guarda en el acto', (t) async {
    final s = ServidorSimulacro()..respuestas = {1: {'questionId': 1, 'selectedIndex': 0}};
    await continuar(t, s);
    await t.ensureVisible(find.text('B)  B1'));
    await t.tap(find.text('B)  B1'));
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    expect(s.respuestas[1]!['selectedIndex'], 1);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await cerrar(t);
  });

  testWidgets('vacío no se ofrece continuar', (t) async {
    await abrir(t, ServidorSimulacro());
    expect(find.text('Tienes un simulacro a medias'), findsNothing);
    await cerrar(t);
  });

  // Capturas: `CAPTURAS=<carpeta> flutter test --update-goldens test/simulacro_tirada_test.dart`.
  final carpeta = Platform.environment['CAPTURAS'];
  for (final diseno in ['classic', 'carousel']) {
    testWidgets('capturas $diseno', skip: carpeta == null, (t) async {
      SharedPreferences.setMockInitialValues({'simulacro.layout': diseno});
      Future<void> foto(String nombre) => expectLater(
          find.byType(MaterialApp), matchesGoldenFile(Uri.file('$carpeta/${diseno}_$nombre.png')));
      final s = ServidorSimulacro(n: 210, modo: diseno == 'classic' ? 'immediate' : 'deferred')
        ..posicion = diseno == 'classic' ? 22 : 145
        ..marcadas = [4, 11, 30, 148, 152]
        ..respuestas = {
          for (var i = 1; i <= (diseno == 'classic' ? 22 : 145); i++)
            i: {'questionId': i, 'selectedIndex': i % 7 == 0 ? null : i % 3, 'blank': i % 7 == 0}
        };
      if (diseno == 'classic') {
        for (var i = 1; i <= 22; i++) {
          s.corrige(i, s.respuestas[i]!['selectedIndex'] as int?);
        }
      }
      await abrir(t, s, tam: const Size(360, 780));
      await foto('1_aviso');
      await t.tap(find.text('Continuar'));
      await asentar(t);
      await t.tap(find.byTooltip('Marcar para revisar'));
      await asentar(t);
      await foto('2_test');
      await t.tap(find.byTooltip('Mapa de preguntas'));
      await asentar(t);
      await foto('3_mapa');
      await t.tap(find.byKey(const ValueKey('filtro-marcadas')));
      await asentar(t);
      await foto('5_marcadas');
      await t.tap(find.byKey(const ValueKey('filtro-todas')));
      await asentar(t);
      await t.drag(find.byType(GridView), const Offset(0, -6000));
      await asentar(t);
      await toca(t, celda(210));
      await t.tap(find.text('Finalizar'));
      await asentar(t);
      await foto('4_terminar');
      await cerrar(t);
    });
  }
}
