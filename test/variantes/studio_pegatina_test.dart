// Los dos Studio de la D: el liso de siempre y el de pegatina, y el interruptor del Perfil que los
// cambia. Los dos cumplen lo mismo: las anclas del tutorial, las diez tarjetas con su clave y la
// herramienta que crece desde su tarjeta.
//
// Las capturas de los dos (arriba y abajo, a 390 y a 360 de ancho) no corren en la batería normal:
// solo con la variable CAPTURAS_STUDIO, que dice dónde dejarlas.
//
//   CAPTURAS_STUDIO=<carpeta> flutter test test/variantes/studio_pegatina_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/models/tutoriales.dart';
import 'package:mirdaily_app/features/decks/decks_screen.dart';
import 'package:mirdaily_app/features/medguess/medguess_screen.dart';
import 'package:mirdaily_app/variantes/comun/destinos.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/estilo_studio_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/medguess/medguess_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/portadas_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/ruta_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/studio_pegatina_seda.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

final String? _carpeta = Platform.environment['CAPTURAS_STUDIO'];

Type _tipo(EstiloStudio e) => e == EstiloStudio.pegatina ? PortadaStudioPegatina : PortadaStudioSeda;

Map<String, Object> _prefs(EstiloStudio e) => {EstiloStudioSeda.clave: e.name};

/// Con el Perfil bajado, la isla está recogida en una píldora: se sube para que vuelva entera.
Future<void> _subirPerfil(WidgetTester tester) async {
  await tester.fling(listaDe(Variante.d, Seccion.perfil), const Offset(0, 3000), 4000);
  await bombear(tester, 12);
}

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    EstiloStudioSeda.olvidar();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  testWidgets('sin elegir nada, Studio sale con pegatina', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await irA(tester, Variante.d, Seccion.studio);
    expect(find.byType(PortadaStudioPegatina), findsOneWidget);
    expect(find.byType(PortadaStudioSeda, skipOffstage: false), findsNothing);
  });

  testWidgets('con el liso guardado, el de siempre', (tester) async {
    await montarVariantes(tester, variante: Variante.d, prefs: _prefs(EstiloStudio.liso));
    await irA(tester, Variante.d, Seccion.studio);
    expect(find.byType(PortadaStudioSeda), findsOneWidget);
    expect(find.byType(PortadaStudioPegatina, skipOffstage: false), findsNothing);
  });

  testWidgets('el interruptor del Perfil cambia de Studio, y se guarda', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await tocarAjuste(tester, Variante.d, 'estilo_studio');
    expect((await SharedPreferences.getInstance()).getString(EstiloStudioSeda.clave), 'liso');
    expect(tester.widget<Switch>(find.descendant(of: clave('ajuste.estilo_studio'), matching: find.byType(Switch))).value, isFalse);
    await _subirPerfil(tester);
    await irA(tester, Variante.d, Seccion.studio);
    expect(find.byType(PortadaStudioSeda), findsOneWidget);

    // Y de vuelta, con el interruptor (no la fila).
    await irA(tester, Variante.d, Seccion.perfil);
    await bajarHasta(tester, clave('ajuste.estilo_studio'), lista: listaDe(Variante.d, Seccion.perfil));
    // A media pantalla, lejos de la isla (que flota sobre el borde de abajo).
    final sw = find.descendant(of: clave('ajuste.estilo_studio'), matching: find.byType(Switch));
    await Scrollable.ensureVisible(tester.element(sw), alignment: 0.5);
    await bombear(tester, 8);
    expect(tester.widget<Switch>(sw).value, isFalse);
    await tocar(tester, sw);
    expect(tester.widget<Switch>(sw).value, isTrue);
    expect((await SharedPreferences.getInstance()).getString(EstiloStudioSeda.clave), 'pegatina');
    await _subirPerfil(tester);
    await irA(tester, Variante.d, Seccion.studio);
    expect(find.byType(PortadaStudioPegatina), findsOneWidget);
  });

  for (final v in [Variante.a, Variante.b, Variante.c]) {
    testWidgets('el interruptor solo está en la D (no en la ${v.letra})', (tester) async {
      await montarVariantes(tester, variante: v);
      await irA(tester, v, Seccion.perfil);
      expect(find.byKey(const ValueKey('ajuste.estilo_studio'), skipOffstage: false), findsNothing);
    });
  }

  for (final estilo in EstiloStudio.values) {
    testWidgets('${estilo.name}: anclas del tutorial, una vez, y las diez tarjetas', (tester) async {
      final m = await montarVariantes(tester, variante: Variante.d, prefs: _prefs(estilo));
      await irA(tester, Variante.d, Seccion.studio);
      expect(find.byType(_tipo(estilo)), findsOneWidget);
      for (final a in [anclaStudioSimulacro, anclaStudioMazos, anclaStudioFlashcards, anclaStudioSimulacros]) {
        expect(m.tutoriales.anclas(a), hasLength(1), reason: a);
      }
      expect(clave('d.amedida'), findsOneWidget);
      for (final h in todasLasHerramientas) {
        expect(find.byKey(ValueKey('d.her.${h.id}'), skipOffstage: false), findsOneWidget, reason: h.id);
      }
    });
  }

  testWidgets('pegatina: primero se ve la pulsación y luego crece la herramienta desde su cara', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await irA(tester, Variante.d, Seccion.studio);
    final cara = tester.getRect(clave('d.her.mazos'));
    final titulo = find.descendant(of: clave('d.her.mazos'), matching: find.text('Mazos'));
    final quieto = tester.getTopLeft(titulo);
    final mazos = find.byType(DecksScreen, skipOffstage: false);

    // Un toque rápido: la tarjeta se hunde y todavía no se abre nada.
    await tester.tap(clave('d.her.mazos'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(titulo), isNot(quieto), reason: 'hundida');
    expect(mazos, findsNothing, reason: 'la pulsación va antes que la apertura');

    // Se abre al volver (entre 100 y 300 ms tras el toque), no antes ni mucho después.
    var ms = 60;
    while (mazos.evaluate().isEmpty && ms < 400) {
      await tester.pump(const Duration(milliseconds: 16));
      ms += 16;
    }
    expect(mazos, findsOneWidget);
    expect(ms, inInclusiveRange(100, 300), reason: 'se abre a los $ms ms');

    // Crece desde la cara (sin su sombra), ya casi de vuelta en su sitio.
    final ruta = ModalRoute.of(tester.element(mazos));
    expect(ruta, isA<RutaSeda<dynamic>>());
    final desde = (ruta! as RutaSeda<dynamic>).desde;
    expect((desde.topLeft - cara.topLeft).distance, lessThan(1.5));
    expect(desde.width, closeTo(cara.width - 3, 1.5));
    await bombear(tester, 10);
    expect(profundidadSeda.value, closeTo(1, 0.01));
  });

  testWidgets('pegatina: un doble toque abre una sola vez', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await irA(tester, Variante.d, Seccion.studio);
    await tester.tap(clave('d.her.mazos'));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(clave('d.her.mazos'));
    await bombear(tester, 10);
    expect(find.byType(DecksScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('pegatina: los juegos rápidos también abren', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await abrirHerramientaPorTarjetaD(tester, herramientaMedGuess);
    expect(find.byType(MedGuessScreen), findsOneWidget);
    expect(find.byType(MedGuessSeda), findsOneWidget, reason: 'en la D, el MedGuess para el móvil');
  });

  testWidgets('pegatina: las tarjetas hermanas miden lo mismo y alinean sus textos', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await irA(tester, Variante.d, Seccion.studio);
    await bombear(tester, 10);
    final tamanos = {for (final h in herramientasStudio) h.id: tester.getSize(find.byKey(ValueKey('d.her.${h.id}'), skipOffstage: false))};
    expect(tamanos.values.toSet(), hasLength(1), reason: '$tamanos');
    final juegos = {
      for (final h in [herramientaGramSwipe, herramientaMedGuess]) tester.getSize(find.byKey(ValueKey('d.her.${h.id}'), skipOffstage: false)),
    };
    expect(juegos, hasLength(1), reason: '$juegos');
    // Ningún texto de la portada se corta con «…».
    final textos = tester.widgetList<Text>(find.descendant(of: find.byType(PortadaStudioPegatina), matching: find.byType(Text)));
    for (final t in textos) {
      expect(t.overflow, isNot(TextOverflow.ellipsis), reason: t.data ?? t.textSpan?.toPlainText());
    }
  });

  group('capturas', skip: _carpeta == null, () {
    testWidgets('pegatina: la pulsación, con el dedo apoyado', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await irA(tester, Variante.d, Seccion.studio);
      await bombear(tester, 20);
      for (final k in ['d.amedida', 'd.her.mazos']) {
        final dedo = await tester.startGesture(tester.getCenter(clave(k)));
        await tester.pump(const Duration(milliseconds: 200));
        await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/pulsada_$k.png')));
        await dedo.cancel();
        await bombear(tester, 5);
      }
    });


    for (final ancho in const [390.0, 360.0]) {
      for (final estilo in EstiloStudio.values) {
        testWidgets('${estilo.name} a ${ancho.round()}', (tester) async {
          await montarVariantes(tester, variante: Variante.d, tamano: Size(ancho, 844), prefs: _prefs(estilo));
          await irA(tester, Variante.d, Seccion.studio);
          await bombear(tester, 20);
          final nombre = 'studio_${estilo.name}_${ancho.round()}';
          await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/${nombre}_1.png')));
          await tester.drag(listaDe(Variante.d, Seccion.studio), const Offset(0, -520));
          await bombear(tester, 20);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/${nombre}_2.png')));
        });
      }
    }
  });
}
