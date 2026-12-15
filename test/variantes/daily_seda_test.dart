// El daily renovado de la D (cartas, quiz, resultados y daily hecho) y el interruptor del Perfil que
// lo cambia por el de siempre. El sobre es el de siempre: el gesto lo hace Flame, que no se pinta en
// un test, así que se llama a lo que pasa al terminar de abrirlo (`onComplete`), como en destinos.
//
// Las capturas no corren en la batería normal: solo con la variable CAPTURAS_DAILY, que dice dónde
// dejarlas.
//
//   CAPTURAS_DAILY=<carpeta> flutter test test/variantes/daily_seda_test.dart --update-goldens
import 'dart:io';
import 'dart:math' show Random;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/providers/daily_provider.dart';
import 'package:mirdaily_app/features/daily/daily_quiz_screen.dart';
import 'package:mirdaily_app/features/quiz/game/pack_game_base.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/daily/barra_tramos_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/daily/flujo_daily_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/daily/hecho_daily_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/daily/quiz_daily_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/daily/resultados_daily_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/estilo_daily_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/tema_seda.dart' show azarSeda, relojSeda;

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

final String? _carpeta = Platform.environment['CAPTURAS_DAILY'];

Future<void> _foto(WidgetTester tester, String nombre) async {
  if (_carpeta == null) return;
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/$nombre.png')));
}

/// Lo que pasa al terminar de abrir el sobre (el gesto lo hace Flame; el resto es la app).
Future<void> _abrirSobre(WidgetTester tester) async {
  final juego = (tester.widget(find.byWidgetPredicate((w) => w is GameWidget)) as GameWidget).game as PackGameBase;
  expect(juego.soloApertura, isTrue, reason: 'con el daily renovado, el sobre solo hace el gesto');
  juego.onComplete(juego.specialties);
  await tester.pump();
}

const int _semilla = 7;

/// El orden en que deben salir las preguntas con la semilla de los tests.
List<String> _ordenBarajado() => ['q0', 'q1', 'q2', 'q3', 'q4']..shuffle(Random(_semilla));

/// Pulsa «Barajar y empezar» y espera a que el mazo se baraje y vuele: hasta el quiz.
Future<void> _empezar(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('daily.seda.empezar')));
  for (var i = 0; i < 40 && find.byType(QuizDailySeda).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await bombear(tester, 6);
  expect(find.byType(QuizDailySeda), findsOneWidget);
}

/// Contesta la pregunta que se ve con la opción [i] y pasa a la siguiente.
Future<void> _contestar(WidgetTester tester, int i) async {
  await tocar(tester, find.byKey(ValueKey('daily.seda.opcion.$i')).last, veces: 3);
  await tocar(tester, find.byKey(const ValueKey('daily.seda.siguiente')), veces: 7);
}

DailyProvider _daily(WidgetTester tester) =>
    Provider.of<DailyProvider>(tester.element(find.byKey(const ValueKey('quiz'), skipOffstage: false)), listen: false);

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    EstiloDailySeda.olvidar();
    // La hora fija, para que la cuenta atrás de las capturas no cambie; y el barajado, con semilla.
    relojSeda = () => DateTime(2026, 11, 22, 21, 17);
    azarSeda = Random(_semilla);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  testWidgets('sin elegir nada, el daily de la D es el renovado', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    expect(find.byType(HechoDailySeda), findsOneWidget, reason: 'el daily de hoy ya está hecho (doble)');
    expect(find.text('¡Daily completado!'), findsNothing);
    expect(find.text('Nuevo sobre en 2 h 43 min'), findsOneWidget, reason: 'hasta medianoche');
  });

  testWidgets('con el de siempre guardado, el de siempre', (tester) async {
    await montarVariantes(tester, variante: Variante.d, prefs: {EstiloDailySeda.clave: false});
    expect(find.text('¡Daily completado!'), findsOneWidget);
    expect(find.byType(HechoDailySeda), findsNothing);
  });

  testWidgets('el interruptor del Perfil cambia el daily, y se guarda', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await tocarAjuste(tester, Variante.d, 'estilo_daily');
    expect((await SharedPreferences.getInstance()).getBool(EstiloDailySeda.clave), isFalse);
    expect(find.text('¡Daily completado!', skipOffstage: false), findsOneWidget, reason: 'cambia sin volver a montar el sobre');
    expect(find.byType(HechoDailySeda, skipOffstage: false), findsNothing);
  });

  for (final v in [Variante.a, Variante.b, Variante.c]) {
    testWidgets('el interruptor solo está en la D (no en la ${v.letra})', (tester) async {
      await montarVariantes(tester, variante: v);
      expect(find.text('¡Daily completado!'), findsOneWidget, reason: 'su daily, el de siempre');
      await irA(tester, v, Seccion.perfil);
      expect(find.byKey(const ValueKey('ajuste.estilo_daily'), skipOffstage: false), findsNothing);
    });
  }

  testWidgets('apagado, el sobre reparte sus cartas como siempre y abre el quiz de siempre', (tester) async {
    await montarVariantes(tester, variante: Variante.d, daily: EstadoDaily.listo, prefs: {EstiloDailySeda.clave: false});
    final juego = (tester.widget(find.byWidgetPredicate((w) => w is GameWidget)) as GameWidget).game as PackGameBase;
    expect(juego.soloApertura, isFalse);
    juego.onComplete(juego.specialties);
    await bombear(tester, 10);
    expect(find.byType(DailyQuizScreen), findsOneWidget);
    expect(find.byType(FlujoDailySeda), findsNothing);
  });

  testWidgets('del sobre a los resultados: cartas, quiz de cinco y resultados', (tester) async {
    final m = await montarVariantes(tester, variante: Variante.d, daily: EstadoDaily.listo);
    m.api.resultadosDePrueba = true;
    await _abrirSobre(tester);

    // 1 · Las cartas: salen, se dan la vuelta y aparece «Empezar».
    expect(find.byType(ActoCartas), findsOneWidget);
    await bombear(tester, 6, 100);
    await _foto(tester, 'd1_cartas_saliendo');
    await bombear(tester, 6, 100);
    await _foto(tester, 'd2_cartas_girando');
    await bombear(tester, 20, 100);
    await _foto(tester, 'd3_cartas_listas');
    expect(find.text('Tu sobre de hoy'), findsOneWidget);
    expect(find.text('Cardiología'), findsOneWidget, reason: 'al principio sí se ven las asignaturas');
    // Al empezar se dan la vuelta, se juntan y se barajan; luego vuelan a la barra.
    await tester.tap(find.byKey(const ValueKey('daily.seda.empezar')));
    await bombear(tester, 7, 100);
    await _foto(tester, 'd4_barajando');
    expect(find.text('Barajando'), findsOneWidget);
    await bombear(tester, 12, 100);
    await _foto(tester, 'd4b_cartas_volando');
    for (var i = 0; i < 30 && find.byType(QuizDailySeda).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await bombear(tester, 6);

    // 2 · El quiz: las preguntas, barajadas; sin decir de qué asignatura es cada una.
    expect(find.byType(QuizDailySeda), findsOneWidget);
    expect(_daily(tester).status, DailyStatus.playing);
    final orden = _ordenBarajado();
    expect(orden, isNot(['q0', 'q1', 'q2', 'q3', 'q4']), reason: 'la semilla de los tests sí cambia el orden');
    expect([for (final q in _daily(tester).questions) q.id], orden);
    expect(find.text('Pregunta de prueba ${orden.first.substring(1)}'), findsOneWidget, reason: 'sale la primera del orden barajado');
    for (final pista in const ['Cardiología', 'Digestivo', 'Neurología', 'Infecciosas', 'Ginecología', 'CD', 'DG', 'NR', 'IF', 'GC']) {
      expect(find.descendant(of: find.byType(QuizDailySeda), matching: find.text(pista)), findsNothing, reason: 'sin pistas: $pista');
    }
    await _foto(tester, 'd5_quiz_pregunta');
    await tocar(tester, find.byKey(const ValueKey('daily.seda.siguiente')), veces: 3);
    expect(_daily(tester).answers, isEmpty, reason: 'sin elegir, no se avanza');
    await tocar(tester, find.byKey(const ValueKey('daily.seda.opcion.0')).last, veces: 3);
    await _foto(tester, 'd6_quiz_elegida');
    await tocar(tester, find.byKey(const ValueKey('daily.seda.siguiente')), veces: 4);
    await _foto(tester, 'd7_quiz_descarte');
    await bombear(tester, 4);
    for (final i in [1, 2, 0]) {
      await _contestar(tester, i);
    }
    expect(find.text('Terminar'), findsOneWidget, reason: 'la última');
    await _contestar(tester, 0);

    // Se envía igual que siempre: cinco respuestas, cada una con su pregunta (en el orden en que se
    // jugaron), su opción (1-based) y su tiempo.
    expect(m.api.enviados, hasLength(1));
    final enviadas = m.api.enviados.single;
    expect(enviadas, hasLength(5));
    expect([for (final a in enviadas) a.questionId], orden);
    expect([for (final a in enviadas) a.toJson()['selectedOption']], [1, 2, 3, 1, 1]);
    expect(enviadas.every((a) => a.timeSpent >= 1), isTrue);

    // 3 · Los resultados.
    await bombear(tester, 25);
    expect(find.byType(ResultadosDailySeda), findsOneWidget);
    await _foto(tester, 'd8_resultados');
    expect(find.text('4 de 5 bien · en 2 min 41 s'), findsOneWidget);
    final lista = find.descendant(of: find.byType(ResultadosDailySeda), matching: find.byType(Scrollable)).first;
    await tester.drag(lista, const Offset(0, -560));
    await bombear(tester, 15);
    await _foto(tester, 'd9_resultados_2');
    await tester.drag(lista, const Offset(0, -620));
    await bombear(tester, 15);
    await _foto(tester, 'd10_resultados_3');
    // El repaso se abre.
    await bajarHasta(tester, find.byKey(const ValueKey('daily.seda.repaso.2')), lista: lista);
    await tester.drag(lista, const Offset(0, -150));
    await bombear(tester, 6);
    await tocar(tester, find.byKey(const ValueKey('daily.seda.repaso.2')), veces: 6);
    // El repaso va en el orden en que se jugó: la tercera es la tercera del orden barajado.
    expect(find.text('Explicación de prueba de la pregunta ${orden[2].substring(1)}.'), findsOneWidget);
    await _foto(tester, 'd11_repaso');

    // Al salir: de vuelta al daily, ya hecho.
    await tocar(tester, find.byKey(const ValueKey('daily.seda.cerrar')), veces: 10);
    expect(find.byType(ResultadosDailySeda), findsNothing);
    expect(find.byType(HechoDailySeda), findsOneWidget);
    expect(find.text('1040 puntos · 4 de 5 bien'), findsOneWidget);
    await _foto(tester, 'd12_hecho');
  });

  testWidgets('los tramos se llenan: completos los respondidos, el de ahora a medias y vivo', (tester) async {
    await montarVariantes(tester, variante: Variante.d, daily: EstadoDaily.listo);
    await _abrirSobre(tester);
    await bombear(tester, 32);
    await _empezar(tester);
    List<double> rellenos() => tester.state<BarraTramosState>(find.byType(BarraTramos)).rellenos;

    /// Fotogramas de verdad (60 por segundo): la física de la barra va a su ritmo.
    Future<void> segundos(double s) async {
      for (var k = 0; k < (s * 60).round(); k++) {
        await tester.pump(const Duration(microseconds: 16667));
      }
    }

    // Al llegar: el primero, encendido y un poco lleno; los demás, vacíos.
    await segundos(0.6);
    expect(rellenos()[0], inInclusiveRange(0.1, 0.4));
    expect(rellenos().skip(1), everyElement(lessThan(0.01)));
    // Con el tiempo se va llenando solo, sin llegar al final.
    final alLlegar = rellenos()[0];
    await segundos(15);
    final conTiempo = rellenos()[0];
    expect(conTiempo, greaterThan(alLlegar + 0.05));
    expect(conTiempo, lessThan(0.9));
    // Al elegir, da un salto.
    await tester.tap(find.byKey(const ValueKey('daily.seda.opcion.0')).last);
    await segundos(0.8);
    expect(rellenos()[0], greaterThan(conTiempo + 0.08));
    // Al pasar, se completa y el siguiente se enciende.
    await tester.tap(find.byKey(const ValueKey('daily.seda.siguiente')));
    await segundos(1.2);
    expect(rellenos()[0], closeTo(1, 0.03));
    expect(rellenos()[1], inInclusiveRange(0.1, 0.4));
    // El rótulo de arriba: «Pregunta 2 de 5», con el número (que es lo que rueda) ya en 2.
    expect(find.descendant(of: find.byType(RotuloPregunta), matching: find.text('2')), findsOneWidget, reason: 'el rótulo de arriba');
    expect(find.descendant(of: find.byType(RotuloPregunta), matching: find.text(' de 5')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('daily.seda.opcion.1')).last);
    await segundos(0.3);
    await tester.tap(find.byKey(const ValueKey('daily.seda.siguiente')));
    await segundos(1.2);
    expect(rellenos().take(2), everyElement(closeTo(1, 0.03)));
    expect(rellenos()[2], greaterThan(0.1));
    expect(rellenos().skip(3), everyElement(lessThan(0.01)));
  });

  group('tramos, fotograma a fotograma', skip: _carpeta == null, () {
    testWidgets('el vuelo de las cartas y el paso de pregunta', (tester) async {
      await montarVariantes(tester, variante: Variante.d, daily: EstadoDaily.listo);
      await _abrirSobre(tester);
      await bombear(tester, 32);
      await tester.tap(find.byKey(const ValueKey('daily.seda.empezar')));
      // El barajado dura 1,75 s; luego, el vuelo (0,9 s), fotograma a fotograma.
      await bombear(tester, 18, 100);
      for (var t = 0; t <= 960; t += 80) {
        await _foto(tester, 'vuelo_${t.toString().padLeft(4, '0')}');
        await tester.pump(const Duration(milliseconds: 80));
      }
      for (var i = 0; i < 30 && find.byType(QuizDailySeda).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await bombear(tester, 30, 100);
      await _foto(tester, 'paso_0_viva');
      await tester.tap(find.byKey(const ValueKey('daily.seda.opcion.0')).last);
      await bombear(tester, 3, 100);
      await _foto(tester, 'paso_1_elegida');
      await tester.tap(find.byKey(const ValueKey('daily.seda.siguiente')));
      for (final t in const [40, 80, 120, 160, 220, 300, 420, 600]) {
        await tester.pump(Duration(milliseconds: t - (t == 40 ? 0 : 0)));
        await _foto(tester, 'paso_2_${t.toString().padLeft(3, '0')}');
      }
      await bombear(tester, 10);
      // Hasta la última y el envío (la ola y el latido mientras se corrige).
      for (final i in [1, 2, 0]) {
        await _contestar(tester, i);
      }
      await tester.tap(find.byKey(const ValueKey('daily.seda.opcion.0')).last);
      await bombear(tester, 3);
      await tester.tap(find.byKey(const ValueKey('daily.seda.siguiente')));
      for (final t in const [100, 250, 450]) {
        await tester.pump(Duration(milliseconds: t));
        await _foto(tester, 'paso_3_fin_${t.toString().padLeft(3, '0')}');
      }
      await bombear(tester, 30);
    });
  });

  testWidgets('salir del quiz pregunta antes, y «Seguir jugando» no sale', (tester) async {
    await montarVariantes(tester, variante: Variante.d, daily: EstadoDaily.listo);
    await _abrirSobre(tester);
    await bombear(tester, 32);
    await _empezar(tester);
    await tocar(tester, find.byKey(const ValueKey('daily.seda.salir')), veces: 4);
    expect(find.text('¿Abandonar el daily?'), findsOneWidget);
    await tocar(tester, find.text('Seguir jugando'), veces: 4);
    expect(find.byType(QuizDailySeda), findsOneWidget);
    await tocar(tester, find.byKey(const ValueKey('daily.seda.salir')), veces: 4);
    await tocar(tester, find.text('Salir'), veces: 8);
    expect(find.byType(FlujoDailySeda), findsNothing, reason: 'de vuelta al sobre');
  });

  testWidgets('un toque en las cartas las adelanta', (tester) async {
    await montarVariantes(tester, variante: Variante.d, daily: EstadoDaily.listo);
    await _abrirSobre(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tapAt(const Offset(195, 300));
    await bombear(tester, 4);
    final empezar = find.byKey(const ValueKey('daily.seda.empezar'));
    expect(tester.widget<IgnorePointer>(find.ancestor(of: empezar, matching: find.byType(IgnorePointer)).first).ignoring, isFalse,
        reason: '«Empezar», ya disponible');
  });

  testWidgets('«Ver resultados» abre los renovados', (tester) async {
    final m = await montarVariantes(tester, variante: Variante.d);
    m.api.resultadosDePrueba = true;
    await tocar(tester, find.byKey(const ValueKey('daily.seda.ver_resultados')), veces: 25);
    expect(find.byType(ResultadosDailySeda), findsOneWidget);
    expect(find.text('Ranking de hoy', skipOffstage: false), findsOneWidget);
    await _foto(tester, 'd13_ver_resultados');
    // Al salir se da permiso para celebrar (y su rendija se cierra sola al rato).
    await tocar(tester, find.byKey(const ValueKey('daily.seda.cerrar')), veces: 10);
    await bombear(tester, 45, 200);
    expect(find.byType(ResultadosDailySeda), findsNothing);
  });
}
