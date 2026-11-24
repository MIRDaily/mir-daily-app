// Las capturas de las tres variantes a tamaño de móvil (390×844), para el README y el informe:
// inicio, salida del daily, portada de Studio, Panel, Perfil y una herramienta abierta (más un par
// de extras que enseñan el paradigma y una en tablet apaisada).
//
//   flutter test test/variantes/capturas_test.dart --update-goldens
//
// Sin --update-goldens comparan con las guardadas (docs/variantes-navegacion/capturas/), así que
// también vigilan que nada cambie sin querer. Datos: los dobles sin red de arnes.dart.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirdaily_app/core/theme/app_theme.dart';
import 'package:mirdaily_app/features/electros/electros_hub_screen.dart';
import 'package:mirdaily_app/variantes/c_hoy/tema_hoy.dart';
import 'package:mirdaily_app/variantes/comun/destinos.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

final String _carpeta = '${Directory.current.path}/docs/variantes-navegacion/capturas';

Future<void> _foto(WidgetTester tester, String nombre) async {
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/$nombre.png')));
}

/// El tema de la app, con una sola diferencia: los botones del tema llevan su estilo de letra SIN
/// familia, y en el móvil eso es la del sistema (Roboto); en un test sería la de pruebas (cajas).
ThemeData _temaComoEnElMovil() {
  final t = AppTheme.lightTheme;
  ButtonStyle? conRoboto(ButtonStyle? s) {
    final estilo = s?.textStyle?.resolve(const {});
    if (s == null || estilo == null) return s;
    return s.copyWith(textStyle: WidgetStatePropertyAll(estilo.copyWith(fontFamily: 'Roboto')));
  }

  final titulo = t.appBarTheme.titleTextStyle;
  return t.copyWith(
    appBarTheme: t.appBarTheme.copyWith(
      titleTextStyle: titulo?.copyWith(fontFamily: titulo.fontFamily ?? 'Roboto'),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(style: conRoboto(t.elevatedButtonTheme.style)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: conRoboto(t.outlinedButtonTheme.style)),
    textButtonTheme: TextButtonThemeData(style: conRoboto(t.textButtonTheme.style)),
  );
}

Future<void> _irAlInicio(WidgetTester tester, Variante v) async {
  await irA(tester, v, Seccion.daily);
  await bombear(tester, 6);
}

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    relojHoy = () => DateTime(2026, 11, 22, 10);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });
  tearDown(() => relojHoy = DateTime.now);

  for (final v in Variante.values) {
    testWidgets('capturas de la ${v.letra}', (tester) async {
      await montarVariantes(tester, variante: v, tema: _temaComoEnElMovil());
      await bombear(tester, 10);
      await _foto(tester, '${v.letra}_1_inicio');

      // Salida del daily: la cartera, el anillo o la portada de hoy.
      switch (v) {
        case Variante.a:
          await tocar(tester, clave('a.asa'), veces: 14);
          await _foto(tester, 'A_2_salida_cartera');
          await tocar(tester, clave('a.cartera.cerrar'), veces: 12);
        case Variante.b:
          await tocar(tester, clave('b.orbe'), veces: 8);
          await _foto(tester, 'B_2_salida_anillo');
          await tocar(tester, clave('b.sat.studio'), veces: 8);
          await _foto(tester, 'B_2b_arco_herramientas');
          await tocar(tester, clave('b.velo'), veces: 8);
        case Variante.c:
          await tocar(tester, clave('c.hoy'), veces: 10);
          await _foto(tester, 'C_2_salida_hoy');
          await tocar(tester, clave('c.buscar'), veces: 6);
          await tester.enterText(clave('c.paleta.campo'), 'ecg');
          await bombear(tester, 4);
          await _foto(tester, 'C_2b_paleta');
          await tocar(tester, clave('c.paleta.cerrar'), veces: 6);
          await tocar(tester, clave('c.daily'), veces: 10);
        case Variante.d:
          // La lente a medio arrastre (con su rótulo), y los atajos de Studio.
          final isla = tester.getRect(clave('d.isla'));
          final g = await tester.startGesture(Offset(isla.center.dx, isla.center.dy));
          await g.moveBy(const Offset(-20, 0));
          await tester.pump();
          for (var i = 0; i < 6; i++) {
            await g.moveBy(const Offset(-16, 0));
            await tester.pump(const Duration(milliseconds: 16));
          }
          await bombear(tester, 3, 40);
          await _foto(tester, 'D_2_salida_arrastre');
          await g.moveBy(const Offset(40, 0));
          await g.up();
          await bombear(tester, 12);
          await _irAlInicio(tester, v);
          await tester.longPress(clave('d.tab.studio'));
          await bombear(tester, 8);
          await _foto(tester, 'D_2b_atajos');
          // Fuera del menú (el centro del velo cae encima del menú y elegiría un atajo).
          await tester.tapAt(const Offset(30, 120));
          await bombear(tester, 8);
      }
      await _irAlInicio(tester, v);

      await irA(tester, v, Seccion.studio);
      await bombear(tester, 12);
      await _foto(tester, '${v.letra}_3_studio');

      await irA(tester, v, Seccion.panel);
      await bombear(tester, 12);
      await _foto(tester, '${v.letra}_4_panel');

      await irA(tester, v, Seccion.perfil);
      await bombear(tester, 12);
      await _foto(tester, '${v.letra}_5_perfil');

      await abrirHerramientaEn(tester, v, herramientaPorId('electros'));
      await bombear(tester, 8);
      expect(find.byType(ElectrosHubScreen), findsOneWidget);
      await _foto(tester, '${v.letra}_6_herramienta');
      await cerrarArriba(tester);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('captura en tablet apaisada de la ${v.letra}', (tester) async {
      await montarVariantes(tester, variante: v, tamano: const Size(1280, 800), tema: _temaComoEnElMovil());
      await irA(tester, v, Seccion.studio);
      await bombear(tester, 12);
      await _foto(tester, '${v.letra}_7_tablet_studio');
      await tester.pump(const Duration(seconds: 3));
    });
  }
}
