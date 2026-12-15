// La cabecera compacta de las herramientas de Studio en la D (core/diseno/cabecera_compacta.dart) y
// el interruptor del Perfil que la cambia por la de siempre. Las capturas, en
// cabecera_capturas_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/diseno/piezas_orden.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/estilo_cabecera_seda.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'datos_studio.dart';
import 'fuentes.dart';

/// El título de cada herramienta en su cabecera.
const Map<String, String> _titulos = {
  'mazos': 'Mazos',
  'flashcards': 'Flashcards',
  'simulacros': 'Diseña tu simulacro',
  'electros': 'Electros',
  'mapas': 'Mapas mentales',
  'resumenes': 'Resúmenes',
  'biblioteca': 'Biblioteca',
  'minijuegos': 'Minijuegos',
};

Future<void> _abrir(WidgetTester tester, Montaje m, String id) async {
  final previa = m.red.respuesta;
  m.red.respuesta = (req) => datosStudio(req) ?? previa?.call(req);
  await irA(tester, Variante.d, Seccion.studio);
  await bajarHasta(tester, clave('d.her.$id'), lista: listaDe(Variante.d, Seccion.studio));
  await bombear(tester, 6);
  await tester.tap(clave('d.her.$id'));
  await esperarHerramienta(tester, id);
  await bombear(tester, 20);
}

/// El título en la barra de arriba (con la cabecera compacta), si está.
Finder _enBarra(String titulo) =>
    find.descendant(of: find.byType(AppBar), matching: find.widgetWithText(TituloBarraOrden, titulo));

/// La cabecera de dentro de la herramienta.
CabeceraOrden _cabecera(WidgetTester tester) => tester.widget<CabeceraOrden>(find.byType(CabeceraOrden));

Future<void> _subirPerfil(WidgetTester tester) async {
  await tester.fling(listaDe(Variante.d, Seccion.perfil), const Offset(0, 3000), 4000);
  await bombear(tester, 12);
}

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  for (final MapEntry(key: id, value: titulo) in _titulos.entries) {
    testWidgets('sin elegir nada, $id lleva el título en la barra, junto a la flecha', (tester) async {
      final m = await montarVariantes(tester, variante: Variante.d);
      await _abrir(tester, m, id);
      expect(_enBarra(titulo), findsOneWidget);
      // La flecha sigue en la barra, a la izquierda del título.
      final barra = find.byType(AppBar);
      final flecha = find.descendant(of: barra, matching: find.byIcon(id == 'simulacros' ? Icons.arrow_back_rounded : Icons.arrow_back));
      expect(flecha, findsOneWidget);
      expect(tester.getCenter(flecha).dx, lessThan(tester.getTopLeft(_enBarra(titulo)).dx));
      // Y dentro no se repite: la cabecera solo deja la frase.
      expect(_cabecera(tester).enBarra, isTrue);
      expect(find.text(titulo), findsOneWidget);
      // La flecha cierra la herramienta, como siempre.
      await tester.tap(flecha);
      await bombear(tester, 12);
      expect(find.byType(CabeceraOrden), findsNothing);
    });

    testWidgets('con la de siempre guardada, $id lleva el título debajo de la barra', (tester) async {
      final m = await montarVariantes(tester, variante: Variante.d, cabeceraCompacta: false);
      await _abrir(tester, m, id);
      expect(find.byType(TituloBarraOrden), findsNothing);
      expect(_cabecera(tester).enBarra, isFalse);
      expect(find.descendant(of: find.byType(CabeceraOrden), matching: find.text(titulo)), findsOneWidget);
    });
  }

  testWidgets('el interruptor del Perfil cambia de cabecera, y se guarda', (tester) async {
    final m = await montarVariantes(tester, variante: Variante.d);
    await tocarAjuste(tester, Variante.d, 'estilo_cabecera');
    expect((await SharedPreferences.getInstance()).getBool(EstiloCabeceraSeda.clave), isFalse);
    expect(
      tester.widget<Switch>(find.descendant(of: clave('ajuste.estilo_cabecera'), matching: find.byType(Switch))).value,
      isFalse,
    );
    await _subirPerfil(tester);
    await _abrir(tester, m, 'mazos');
    expect(find.byType(TituloBarraOrden), findsNothing);
    expect(_cabecera(tester).enBarra, isFalse);
    await cerrarArriba(tester);
    // Studio se quedó bajado y la isla recogida en su píldora: se sube para que vuelva entera.
    await tester.fling(listaDe(Variante.d, Seccion.studio), const Offset(0, 3000), 4000);
    await bombear(tester, 12);

    await tocarAjuste(tester, Variante.d, 'estilo_cabecera');
    expect((await SharedPreferences.getInstance()).getBool(EstiloCabeceraSeda.clave), isTrue);
    await _subirPerfil(tester);
    await _abrir(tester, m, 'mazos');
    expect(_enBarra('Mazos'), findsOneWidget);
  });

  for (final v in [Variante.a, Variante.b, Variante.c]) {
    testWidgets('el interruptor solo está en la D (no en la ${v.letra})', (tester) async {
      await montarVariantes(tester, variante: v);
      await irA(tester, v, Seccion.perfil);
      expect(find.byKey(const ValueKey('ajuste.estilo_cabecera'), skipOffstage: false), findsNothing);
    });
  }
}
