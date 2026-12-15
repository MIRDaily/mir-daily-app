// Capturas fotograma a fotograma de las pantallas de dentro de Studio mientras cargan, con el orden
// de siempre («antes») y con el orden nuevo («despues»), para ver qué salta, qué cambia de tamaño y
// qué deja huecos. Datos realistas (datos_studio.dart) que llegan con 700 ms de retraso.
//
// No corre en la batería normal: solo con la variable CAPTURAS_ORDEN, que dice dónde dejarlas.
//
//   CAPTURAS_ORDEN=<carpeta> [HERRAMIENTAS=mazos,flashcards] flutter test test/variantes/orden_capturas_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirdaily_app/core/theme/app_theme.dart';
import 'package:mirdaily_app/variantes/comun/destinos.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'datos_studio.dart';
import 'fuentes.dart';

final String? _carpeta = Platform.environment['CAPTURAS_ORDEN'];
final List<String> _herramientas = (Platform.environment['HERRAMIENTAS'] ?? 'mazos,flashcards').split(',');

/// Momentos (ms desde el toque) en los que se fotografía.
const List<int> _momentos = [120, 400, 680, 760, 900, 1200, 1700, 2600];

ThemeData _temaComoEnElMovil() {
  final t = AppTheme.lightTheme;
  ButtonStyle? conRoboto(ButtonStyle? s) {
    final estilo = s?.textStyle?.resolve(const {});
    if (s == null || estilo == null) return s;
    return s.copyWith(textStyle: WidgetStatePropertyAll(estilo.copyWith(fontFamily: 'Roboto')));
  }

  final titulo = t.appBarTheme.titleTextStyle;
  return t.copyWith(
    appBarTheme: t.appBarTheme.copyWith(titleTextStyle: titulo?.copyWith(fontFamily: titulo.fontFamily ?? 'Roboto')),
    elevatedButtonTheme: ElevatedButtonThemeData(style: conRoboto(t.elevatedButtonTheme.style)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: conRoboto(t.outlinedButtonTheme.style)),
    textButtonTheme: TextButtonThemeData(style: conRoboto(t.textButtonTheme.style)),
  );
}

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  for (final id in _herramientas) {
    for (final nuevo in [false, true]) {
      final nombre = '${id}_${nuevo ? 'despues' : 'antes'}';
      testWidgets('capturas de $nombre', skip: _carpeta == null, (tester) async {
        final m = await montarVariantes(tester, variante: Variante.d, tema: _temaComoEnElMovil(), ordenNuevo: nuevo);
        final previa = m.red.respuesta;
        m.red.respuesta = (req) => datosStudio(req) ?? previa?.call(req);
        await irA(tester, Variante.d, Seccion.studio);
        await bajarHasta(tester, clave('d.her.$id'), lista: listaDe(Variante.d, Seccion.studio));
        await bombear(tester, 8);
        m.red.retraso = const Duration(milliseconds: 700);

        await tester.tap(clave('d.her.$id'));
        // Los momentos cuentan desde que se abre la herramienta (antes se ve la pulsación).
        await esperarHerramienta(tester, id);
        var t = 0;
        for (final momento in _momentos) {
          while (t < momento) {
            await tester.pump(const Duration(milliseconds: 20));
            t += 20;
          }
          await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/$nombre/${momento.toString().padLeft(4, '0')}.png')));
        }
        expect(herramientaPorId(id), isNotNull);
        await cerrarArriba(tester);
        await tester.pump(const Duration(seconds: 3));
      });
    }
  }
}
