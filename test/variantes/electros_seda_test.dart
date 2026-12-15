// La pantalla de Electros de la D · Seda cabe entera de un vistazo, sin scroll, en los móviles de
// siempre (con la barra de estado y la de navegación del sistema), también con la letra al 130 %.
// Por debajo de eso (un móvil muy bajo) se desplaza en vez de cortarse. Las animaciones en bucle de
// las tarjetas llenan el hueco que sobra sin cambiar nada de eso, y dan vueltas enteras sin errores.
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirdaily_app/core/diseno/orden_nuevo.dart';
import 'package:mirdaily_app/core/theme/app_theme.dart';
import 'package:mirdaily_app/features/electros/animaciones_pasos.dart';
import 'package:mirdaily_app/features/electros/electros_hub_screen.dart';

import 'fuentes.dart';

Future<ScrollPosition> _montar(
  WidgetTester tester,
  Size tam, {
  required double arriba,
  required double abajo,
  double letra = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = tam;
  tester.view.padding = FakeViewPadding(top: arriba, bottom: abajo);
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = letra;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(OrdenNuevo(
    activo: true,
    child: MaterialApp(theme: AppTheme.lightTheme, home: const ElectrosHubScreen()),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  final lista = find.descendant(of: find.byType(ElectrosHubScreen), matching: find.byType(Scrollable));
  return tester.state<ScrollableState>(lista.first).position;
}

void main() {
  setUpAll(cargarFuentes);

  // (nombre, pantalla, barra de estado, barra de navegación, letra, si caben las animaciones)
  const moviles = <(String, Size, double, double, double, bool)>[
    ('360×740 con botones', Size(360, 740), 24, 48, 1, false),
    // El OnePlus CPH2791 a densidad 480: 1080×2354 px, barra de estado de 40 y gestos de 16.
    ('360×785 (OnePlus)', Size(360, 785), 40, 16, 1, true),
    ('360×800', Size(360, 800), 24, 24, 1, true),
    ('390×844', Size(390, 844), 24, 24, 1, true),
    ('412×915', Size(412, 915), 24, 24, 1, true),
    ('390×844 con la letra al 130 %', Size(390, 844), 24, 24, 1.3, false),
  ];

  for (final (nombre, tam, arriba, abajo, letra, conAnimacion) in moviles) {
    testWidgets('cabe sin scroll en $nombre', (tester) async {
      final pos = await _montar(tester, tam, arriba: arriba, abajo: abajo, letra: letra);
      expect(pos.maxScrollExtent, 0, reason: 'todo de un vistazo');
      // Lo último de la pantalla, los botones del Explorador, queda por encima de la barra de navegación.
      for (final boton in ['Explorar', 'Examen']) {
        expect(tester.getRect(find.text(boton)).bottom, lessThanOrEqualTo(tam.height - abajo));
      }
      expect(find.byType(LeccionOndas), findsOneWidget);
      expect(find.byType(LecturaDoceDerivaciones), findsOneWidget);
      if (conAnimacion) {
        for (final a in [LeccionOndas, LecturaDoceDerivaciones]) {
          expect(tester.getSize(find.byType(a)).height, greaterThanOrEqualTo(huecoMinimoAnimaciones),
              reason: 'a $a le queda sitio para pintarse');
        }
      }
      // Una vuelta entera de las dos (la del Explorador es la larga, 10,8 s), cambio de bucle incluido.
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      expect(pos.maxScrollExtent, 0, reason: 'las animaciones no cambian el alto');
      await tester.pumpWidget(const SizedBox());
    });
  }

  // Los píxeles de una animación, para ver si se mueve.
  Future<List<int>> foto(WidgetTester tester, Type animacion) async {
    final caja = tester.renderObject<RenderRepaintBoundary>(
      find.descendant(of: find.byType(animacion), matching: find.byType(RepaintBoundary)).first,
    );
    final bytes = await tester.runAsync(() async => (await caja.toImage()).toByteData());
    return bytes!.buffer.asUint8List();
  }

  for (final quietas in [false, true]) {
    testWidgets(quietas ? 'con «reducir movimiento» se quedan quietas' : 'sin él, se mueven', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(OrdenNuevo(
        activo: true,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: quietas),
            child: child!,
          ),
          home: const ElectrosHubScreen(),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      for (final animacion in [LeccionOndas, LecturaDoceDerivaciones]) {
        final antes = await foto(tester, animacion);
        await tester.pump(const Duration(milliseconds: 1500));
        final despues = await foto(tester, animacion);
        expect(listEquals(antes, despues), quietas, reason: '$animacion');
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('en un móvil muy bajo se desplaza en vez de cortarse', (tester) async {
    final pos = await _montar(tester, const Size(360, 640), arriba: 24, abajo: 48);
    expect(pos.maxScrollExtent, greaterThan(0));
    expect(tester.takeException(), isNull, reason: 'sin desbordes');
    await tester.pumpWidget(const SizedBox());
  });
}
