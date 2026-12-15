// El Panel de la D en tablero, y el interruptor del Perfil que lo cambia por el de siempre.
//
// Las capturas (el tablero arriba, a media altura y abajo, a 390 y a 360 de ancho, las dos hojas y el
// Panel de siempre para comparar) no corren en la batería normal: solo con la variable
// CAPTURAS_PANEL, que dice dónde dejarlas.
//
//   CAPTURAS_PANEL=<carpeta> flutter test test/variantes/panel_tablero_test.dart --update-goldens
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/models/analytics.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/estilo_panel_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/panel_tablero_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/portadas_seda.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

final String? _carpeta = Platform.environment['CAPTURAS_PANEL'];

Finder _texto(String t) => find.text(t, skipOffstage: false);

Finder get _lista => listaDe(Variante.d, Seccion.panel);

/// Lleva [f] a media pantalla, lejos de la isla (que flota sobre el borde de abajo), y espera.
Future<void> _alCentro(WidgetTester tester, Finder f) async {
  await Scrollable.ensureVisible(tester.element(f), alignment: 0.45);
  await bombear(tester, 8);
}

/// Con el Perfil bajado, la isla está recogida en una píldora: se sube para que vuelva entera.
Future<void> _subirPerfil(WidgetTester tester) async {
  await tester.fling(listaDe(Variante.d, Seccion.perfil), const Offset(0, 3000), 4000);
  await bombear(tester, 12);
}

/// Una serie con puntuaciones como las de verdad (de 0 a 1.300), para las capturas.
TimeSeriesResponse _serieRealista() => TimeSeriesResponse.fromJson({
      'status': 'ok',
      'totalPoints': 24,
      'avgScore30': 842,
      'avgTime30': 38,
      'points': [
        for (var i = 0; i < 24; i++)
          {
            'date': DateTime(2026, 10, 28).add(Duration(days: i + (i ~/ 5))).toIso8601String().substring(0, 10),
            'score': (790 + 110 * math.sin(i / 2.6) + i * 7 + (i * 53) % 40).round(),
            'avgTime': 32 + (i * 5) % 14,
          },
      ],
    });

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    EstiloPanelSeda.olvidar();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  testWidgets('sin elegir nada, el Panel de la D es el tablero', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await irA(tester, Variante.d, Seccion.panel);
    expect(find.byType(PortadaPanelTablero), findsOneWidget);
    expect(find.byType(PortadaPanelSeda, skipOffstage: false), findsNothing);
  });

  testWidgets('con el de siempre guardado, el de siempre', (tester) async {
    await montarVariantes(tester, variante: Variante.d, prefs: {EstiloPanelSeda.clave: false});
    await irA(tester, Variante.d, Seccion.panel);
    expect(find.byType(PortadaPanelSeda), findsOneWidget);
    expect(find.byType(PortadaPanelTablero, skipOffstage: false), findsNothing);
  });

  testWidgets('el interruptor del Perfil cambia de Panel, y se guarda', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await tocarAjuste(tester, Variante.d, 'estilo_panel');
    expect((await SharedPreferences.getInstance()).getBool(EstiloPanelSeda.clave), isFalse);
    expect(tester.widget<Switch>(find.descendant(of: clave('ajuste.estilo_panel'), matching: find.byType(Switch))).value, isFalse);
    await _subirPerfil(tester);
    await irA(tester, Variante.d, Seccion.panel);
    expect(find.byType(PortadaPanelSeda), findsOneWidget);

    await irA(tester, Variante.d, Seccion.perfil);
    final sw = find.descendant(
      of: find.byKey(const ValueKey('ajuste.estilo_panel'), skipOffstage: false),
      matching: find.byType(Switch, skipOffstage: false),
    );
    await _alCentro(tester, sw);
    await tocar(tester, sw);
    expect((await SharedPreferences.getInstance()).getBool(EstiloPanelSeda.clave), isTrue);
    await _subirPerfil(tester);
    await irA(tester, Variante.d, Seccion.panel);
    expect(find.byType(PortadaPanelTablero), findsOneWidget);
  });

  for (final v in [Variante.a, Variante.b, Variante.c]) {
    testWidgets('el interruptor solo está en la D (no en la ${v.letra})', (tester) async {
      await montarVariantes(tester, variante: v);
      await irA(tester, v, Seccion.perfil);
      expect(find.byKey(const ValueKey('ajuste.estilo_panel'), skipOffstage: false), findsNothing);
    });
  }

  testWidgets('el tablero enseña las métricas del Panel', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await irA(tester, Variante.d, Seccion.panel);
    await bombear(tester, 15);
    // Resumen: la puntuación media (68,4 → 68), racha, dailys y tiempo por pregunta.
    expect(find.descendant(of: clave('tablero.media'), matching: find.text('68')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('tablero.cifra.racha'), skipOffstage: false), matching: _texto('9'), skipOffstage: false), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('tablero.cifra.dailys'), skipOffstage: false), matching: _texto('47'), skipOffstage: false), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('tablero.cifra.tiempo'), skipOffstage: false), matching: _texto('41'), skipOffstage: false), findsOneWidget);
    expect(_texto('Nivel 12'), findsOneWidget);
    expect(_texto('Últimos 30 días'), findsOneWidget);
    // La más fallada, el esfuerzo, las asignaturas y los puntos débiles.
    expect(_texto('Pregunta de prueba: ¿cuál es el tratamiento de primera elección?'), findsOneWidget);
    expect(_texto('Tú la fallaste'), findsOneWidget);
    expect(find.byKey(const ValueKey('tablero.preguntas'), skipOffstage: false), findsOneWidget);
    expect(_texto('640'), findsOneWidget);
    expect(find.descendant(of: find.byType(PortadaPanelTablero), matching: _texto('Simulacros'), skipOffstage: false), findsOneWidget,
        reason: 'por modo');
    for (final a in const ['Cardiología', 'Digestivo', 'Neurología', 'Infecciosas', 'Pediatría', 'Neumología']) {
      expect(_texto(a), findsWidgets, reason: a);
    }
    expect(find.byKey(const ValueKey('tablero.debil.1'), skipOffstage: false), findsOneWidget);
    expect(_texto('Valvulopatías'), findsOneWidget);
  });

  testWidgets('el periodo manda en el esfuerzo y las asignaturas', (tester) async {
    final m = await montarVariantes(tester, variante: Variante.d);
    await irA(tester, Variante.d, Seccion.panel);
    await bombear(tester, 10);
    expect(m.api.ventanasEsfuerzo.last, AnalyticsWindow.month, reason: 'por defecto, 30 días');
    await _alCentro(tester, find.byKey(const ValueKey('tablero.ventana.week'), skipOffstage: false));
    await tocar(tester, clave('tablero.ventana.week'));
    expect(m.api.ventanasEsfuerzo.last, AnalyticsWindow.week);
    await tocar(tester, clave('tablero.ventana.all'));
    expect(m.api.ventanasEsfuerzo.last, AnalyticsWindow.all);
  });

  testWidgets('tocar una asignatura abre sus temas', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await irA(tester, Variante.d, Seccion.panel);
    await bombear(tester, 10);
    final fila = clave('tablero.asignatura.1');
    await _alCentro(tester, find.byKey(const ValueKey('tablero.asignatura.1'), skipOffstage: false));
    await tocar(tester, fila, veces: 12);
    expect(find.text('Arritmias'), findsOneWidget, reason: 'un tema de Cardiología, en la hoja');
  });

  testWidgets('la más fallada se vuelve a intentar: se elige y luego se ve la buena', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await irA(tester, Variante.d, Seccion.panel);
    await bombear(tester, 10);
    await _alCentro(tester, find.byKey(const ValueKey('tablero.fallada'), skipOffstage: false));
    await tocar(tester, clave('tablero.fallada'), veces: 12);
    // Primero se elige: aún no se ve cuál es.
    expect(find.text('¿La acertarías hoy? Elige una.'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
    await tocar(tester, clave('tablero.opcion.2'), veces: 6); // La C, que no es.
    // La buena (la B) con su marca y la elegida (la C) tachada: con icono, no solo con color. La C es
    // también la que marcaste entonces.
    expect(find.descendant(of: clave('tablero.opcion.1'), matching: find.byIcon(Icons.check_circle_rounded)), findsOneWidget);
    expect(find.descendant(of: clave('tablero.opcion.2'), matching: find.byIcon(Icons.cancel_rounded)), findsOneWidget);
    expect(find.descendant(of: clave('tablero.opcion.2'), matching: find.text('Entonces')), findsOneWidget);
    expect(find.text('Esta vez tampoco. La buena está marcada.'), findsOneWidget);
  });

  testWidgets('construido sin verse, llega terminado: las cifras ya en su valor', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await bombear(tester, 25); // La precarga construye el Panel (y pide sus datos) sin verse.
    await tester.tap(clave('d.tab.panel'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.descendant(of: clave('tablero.media'), matching: find.text('68')), findsOneWidget,
        reason: 'no cuenta desde cero a mitad del deslizamiento');
  });

  group('capturas', skip: _carpeta == null, () {
    for (final ancho in const [390.0, 360.0]) {
      testWidgets('tablero a ${ancho.round()}', (tester) async {
        final m = await montarVariantes(tester, variante: Variante.d, tamano: Size(ancho, 844));
        m.api.serie = _serieRealista();
        await irA(tester, Variante.d, Seccion.panel);
        await bombear(tester, 25);
        final n = 'tablero_${ancho.round()}';
        await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/${n}_1.png')));
        for (var i = 2; i <= 4; i++) {
          await tester.drag(_lista, const Offset(0, -620));
          await bombear(tester, 20);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/${n}_$i.png')));
        }
      });
    }

    testWidgets('lectura de la curva, hojas y el Panel de siempre', (tester) async {
      final m = await montarVariantes(tester, variante: Variante.d);
      m.api.serie = _serieRealista();
      await irA(tester, Variante.d, Seccion.panel);
      await bombear(tester, 25);
      // Un toque en la curva: la lectura de ese daily.
      final curva = find.byType(CustomPaint, skipOffstage: false).evaluate().map((e) => e.widget).whereType<CustomPaint>();
      expect(curva, isNotEmpty);
      await tester.tapAt(const Offset(240, 330));
      await bombear(tester, 4);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/tablero_lectura.png')));

      await _alCentro(tester, find.byKey(const ValueKey('tablero.fallada'), skipOffstage: false));
      await tocar(tester, clave('tablero.fallada'), veces: 12);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/tablero_hoja_fallada.png')));
      await tocar(tester, clave('tablero.opcion.2'), veces: 6);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/tablero_hoja_fallada_vista.png')));
      await tester.tapAt(const Offset(20, 40));
      await bombear(tester, 8);

      await _alCentro(tester, find.byKey(const ValueKey('tablero.asignatura.1'), skipOffstage: false));
      await tocar(tester, clave('tablero.asignatura.1'), veces: 12);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/tablero_hoja_temas.png')));
    });

    testWidgets('el Panel de siempre, para comparar', (tester) async {
      await montarVariantes(tester, variante: Variante.d, prefs: {EstiloPanelSeda.clave: false});
      await irA(tester, Variante.d, Seccion.panel);
      await bombear(tester, 25);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/siempre_1.png')));
      await tester.drag(_lista, const Offset(0, -620));
      await bombear(tester, 20);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/siempre_2.png')));
    });
  });
}
