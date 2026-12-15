// La transición de la D al abrir una herramienta: que la herramienta no se encoja ni se deforme
// (está a pantalla completa y en su sitio en TODOS los fotogramas), que el fotograma caro del
// principio no haga saltar la animación, y que al acabar no quede nada encima ni se recoloque.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirdaily_app/variantes/d_seda/ruta_seda.dart';

const _tarjeta = Rect.fromLTWH(30, 400, 160, 120);

/// Cuenta cuántas veces se crea y se recoloca: si al acabar la transición la herramienta se cambia
/// de sitio en el árbol, `activate` se llama.
class _Herramienta extends StatefulWidget {
  const _Herramienta();

  static int creada = 0;
  static int recolocada = 0;

  @override
  State<_Herramienta> createState() => _HerramientaState();
}

class _HerramientaState extends State<_Herramienta> {
  @override
  void initState() {
    super.initState();
    _Herramienta.creada++;
  }

  @override
  void activate() {
    super.activate();
    _Herramienta.recolocada++;
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(key: ValueKey('herramienta'), color: Colors.teal);
}

Future<void> _montar(WidgetTester tester) async {
  _Herramienta.creada = 0;
  _Herramienta.recolocada = 0;
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () => abrirEnSeda(context, const _Herramienta(), desde: _tarjeta, vistaPrevia: const Text('Cara')),
          child: const Text('abrir'),
        ),
      ),
    ),
  ));
}

Rect _rectHerramienta(WidgetTester tester) => tester.getRect(find.byKey(const ValueKey('herramienta')));

void main() {
  testWidgets('la herramienta está a pantalla completa y en su sitio en cada fotograma', (tester) async {
    await _montar(tester);
    final pantalla = Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tap(find.text('abrir'));
    // El primer fotograma Flutter monta la ruta fuera de escena (para medirla): ahí se construye.
    await tester.pump();
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_rectHerramienta(tester), pantalla, reason: 'fotograma $i: ni encogida ni desplazada');
      // Tampoco escalada por un Transform encima.
      final transformada = tester
          .widgetList<Transform>(find.ancestor(of: find.byType(_Herramienta), matching: find.byType(Transform)))
          .where((t) => t.transform != Matrix4.identity());
      expect(transformada, isEmpty, reason: 'fotograma $i');
    }
  });

  testWidgets('la cara de la tarjeta no se amplía: viaja a su tamaño y se funde', (tester) async {
    await _montar(tester);
    await tester.tap(find.text('abrir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final alEmpezar = tester.getSize(find.text('Cara'));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.getSize(find.text('Cara')), alEmpezar);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Cara'), findsNothing, reason: 'al acabar ya no está');
  });

  testWidgets('el primer fotograma (fuera de escena) no manda la portada al fondo ni hace vibrar', (tester) async {
    final vibraciones = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') vibraciones.add('${call.arguments}');
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    await _montar(tester);
    // Todos los valores por los que pasa, no solo el de cada fotograma: el salto iba a 1 y volvía a
    // 0 dentro del mismo fotograma (y ese fotograma ya se pintaba con la portada al fondo).
    final valores = <double>[];
    void apuntar() => valores.add(profundidadSeda.value);
    profundidadSeda.addListener(apuntar);
    addTearDown(() => profundidadSeda.removeListener(apuntar));
    await tester.tap(find.text('abrir'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 8));
    }
    expect(valores, isNotEmpty);
    expect(valores.first, lessThan(0.05), reason: 'nada de saltar al final en el fotograma de medir: $valores');
    for (var i = 1; i < valores.length; i++) {
      expect(valores[i], greaterThanOrEqualTo(valores[i - 1]), reason: 'solo avanza: $valores');
    }
    expect(vibraciones.where((v) => v.contains('lightImpact')), isEmpty, reason: 'el toque de posarse aún no');
    await tester.pumpAndSettle();
    expect(vibraciones.where((v) => v.contains('lightImpact')), hasLength(1), reason: 'una vez, al posarse');
  });

  testWidgets('un primer fotograma lento no hace saltar la animación', (tester) async {
    await _montar(tester);
    await tester.tap(find.text('abrir'));
    await tester.pump(); // El fotograma que monta la herramienta.
    await tester.pump(const Duration(milliseconds: 150)); // Llega tarde, como en un móvil.
    expect(profundidadSeda.value, lessThan(0.05), reason: 'sigue casi en la tarjeta: los 150 ms no cuentan');
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(profundidadSeda.value, greaterThan(0), reason: 'y desde ahí se mueve');
    await tester.pumpAndSettle();
    expect(profundidadSeda.value, 1);
  });

  testWidgets('al acabar no se recoloca ni queda nada encima, y al cerrar vuelve', (tester) async {
    await _montar(tester);
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(_Herramienta.creada, 1);
    expect(_Herramienta.recolocada, 0, reason: 'no se cambia de sitio en el árbol al posarse');

    final encima = find.ancestor(of: find.byType(_Herramienta), matching: find.byType(BackdropFilter));
    expect(encima, findsNothing, reason: 'en reposo no hay desenfoque');
    final opacidades = tester.widgetList<Opacity>(find.ancestor(of: find.byType(_Herramienta), matching: find.byType(Opacity)));
    expect(opacidades.every((o) => o.opacity == 1), isTrue, reason: 'ni capas de opacidad');
    final recortes = tester.widgetList<ClipRRect>(find.ancestor(of: find.byType(_Herramienta), matching: find.byType(ClipRRect)));
    expect(recortes.every((c) => c.clipBehavior == Clip.none), isTrue, reason: 'ni recortes');
    expect(find.byType(BackdropFilter), findsNothing);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_Herramienta.recolocada, 0, reason: 'al empezar a cerrar tampoco');
    expect(find.byWidgetPredicate((w) => w is BackdropFilter && w.filter is ui.ImageFilter), findsOneWidget,
        reason: 'mientras se cierra, lo de detrás vuelve a verse desenfocado');
    await tester.pumpAndSettle();
    expect(find.byType(_Herramienta), findsNothing);
    expect(profundidadSeda.value, 0);
  });
}
