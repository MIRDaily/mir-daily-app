// Capturas del arranque de la transición de la D al tocar una tarjeta de Studio, fotograma a
// fotograma (cada 8 ms, como a 120 Hz) y con el dedo como en el móvil: apretar, mantener y soltar.
// Sirve para ver cualquier salto entre la tarjeta de la portada y la ventana que crece.
//
// No corre en la batería normal: solo con la variable CAPTURAS_TRANSICION, que dice dónde dejarlas.
//
//   CAPTURAS_TRANSICION=<carpeta> flutter test test/variantes/transicion_capturas_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

final String? _carpeta = Platform.environment['CAPTURAS_TRANSICION'];

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  testWidgets('la tira continua: arrastre a medias y salto lejano', skip: _carpeta == null, (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await bombear(tester, 25); // Deja que la precarga construya todas las secciones.
    Future<void> foto(String nombre) =>
        expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/tira/$nombre.png')));

    // Del daily hacia el Panel, con el dedo a medio camino.
    final dedo = await tester.startGesture(const Offset(330, 300));
    for (var i = 1; i <= 10; i++) {
      await dedo.moveBy(const Offset(-17, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await foto('0_arrastre_a_medias');
    await dedo.up();
    await bombear(tester, 8);

    // De Perfil a Studio tocando la isla: pasa por todas las de en medio.
    await irA(tester, Variante.d, Seccion.perfil);
    await bombear(tester, 6);
    await tester.tap(clave('d.tab.studio'));
    for (var t = 50; t <= 700; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      await foto('salto_${t.toString().padLeft(3, '0')}ms');
    }
  });

  for (final id in const ['mazos', 'flashcards']) {
    testWidgets('arranque de la transición desde $id', skip: _carpeta == null, (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await irA(tester, Variante.d, Seccion.studio);
      await bajarHasta(tester, clave('d.her.$id'), lista: listaDe(Variante.d, Seccion.studio));
      await bombear(tester, 8);

      Future<void> foto(String nombre) =>
          expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/$id/$nombre.png')));

      await foto('00_quieta');
      final dedo = await tester.startGesture(tester.getCenter(clave('d.her.$id')));
      for (var t = 8; t <= 120; t += 8) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      await foto('01_apretada');
      await dedo.up();
      var n = 2;
      for (var t = 0; t <= 96; t += 8) {
        await tester.pump(const Duration(milliseconds: 8));
        await foto('${(n++).toString().padLeft(2, '0')}_soltada_${t.toString().padLeft(3, '0')}ms');
      }
      await bombear(tester, 10);
      await cerrarArriba(tester);
      await tester.pump(const Duration(seconds: 2));
    });
  }
}
