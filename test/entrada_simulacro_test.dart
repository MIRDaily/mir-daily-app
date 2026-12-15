// La entrada al examen del simulacro: cuándo da paso a la primera pregunta.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirdaily_app/shared/animaciones/entrada_simulacro.dart';

Widget _entrada({
  required bool listo,
  required ValueChanged<SalidaHoja?> alTerminar,
  VoidCallback? alCancelar,
  bool quieto = false,
}) =>
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: quieto),
        child: Scaffold(
          body: EntradaSimulacro(
            listo: listo,
            alTerminar: alTerminar,
            alCancelar: alCancelar,
            titulo: 'Preparando tu simulacro',
          ),
        ),
      ),
    );

/// Cuánto se ve el aviso de que la entrada tarda (0 = nada).
double _aviso(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(
      find.ancestor(of: find.text('Está tardando más de lo normal'), matching: find.byType(AnimatedOpacity)).first,
    )
    .opacity;

/// Avanza [ms] milisegundos a 60 fps.
Future<void> _avanza(WidgetTester tester, int ms) async {
  for (var hecho = 0; hecho < ms; hecho += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  testWidgets('con las preguntas ya en casa, espera a la primera marca y sale en ~1 s', (tester) async {
    var avisos = 0;
    SalidaHoja? hoja;
    await tester.pumpWidget(_entrada(
      listo: true,
      alTerminar: (h) {
        avisos++;
        hoja = h;
      },
    ));
    await _avanza(tester, 700);
    expect(avisos, 0, reason: 'antes de la primera burbuja no sale');
    await _avanza(tester, 500);
    expect(avisos, 1, reason: 'primera marca (0,75 s) + salida (0,32 s)');
    await _avanza(tester, 600);
    expect(avisos, 1, reason: 'se avisa una sola vez');

    // Dice dónde ha quedado la hoja alzada, dentro de la pantalla y con la
    // proporción de la hoja, y con la primera burbuja ya marcada.
    final pantalla = Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(hoja, isNotNull);
    expect(pantalla.contains(hoja!.rect.topLeft) && pantalla.contains(hoja!.rect.bottomRight), isTrue);
    expect(hoja!.rect.width / hoja!.rect.height, closeTo(104 / 136, 0.01));
    expect(hoja!.t, greaterThanOrEqualTo(0.72));
  });

  testWidgets('si las preguntas tardan, la hoja sigue en bucle y sale al llegar', (tester) async {
    var avisos = 0;
    void alTerminar(SalidaHoja? _) => avisos++;
    await tester.pumpWidget(_entrada(listo: false, alTerminar: alTerminar));
    await _avanza(tester, 2000);
    expect(avisos, 0);
    await tester.pumpWidget(_entrada(listo: true, alTerminar: alTerminar));
    await _avanza(tester, 400);
    expect(avisos, 1, reason: 'a los 2 s del bucle la hoja no se está entregando: sale ya');
  });

  testWidgets('no sale mientras la hoja de arriba se entrega; espera a la vuelta', (tester) async {
    var avisos = 0;
    void alTerminar(SalidaHoja? _) => avisos++;
    await tester.pumpWidget(_entrada(listo: false, alTerminar: alTerminar));
    await _avanza(tester, 3400); // dentro de la entrega (3,25 – 4 s)
    await tester.pumpWidget(_entrada(listo: true, alTerminar: alTerminar));
    await _avanza(tester, 400);
    expect(avisos, 0, reason: 'aún se está entregando la hoja');
    await _avanza(tester, 600);
    expect(avisos, 1, reason: 'vuelta nueva: hoja en blanco arriba, ya puede salir');
  });

  testWidgets('un toque se salta la espera mínima en cuanto hay preguntas', (tester) async {
    var avisos = 0;
    await tester.pumpWidget(_entrada(listo: true, alTerminar: (_) => avisos++));
    await _avanza(tester, 100);
    await tester.tap(find.byType(EntradaSimulacro));
    await _avanza(tester, 400);
    expect(avisos, 1);
  });

  testWidgets('sin preguntas, tocar no hace nada', (tester) async {
    var avisos = 0;
    await tester.pumpWidget(_entrada(listo: false, alTerminar: (_) => avisos++));
    await tester.tap(find.byType(EntradaSimulacro));
    await _avanza(tester, 1500);
    expect(avisos, 0);
  });

  testWidgets('con «reducir movimiento» no hay entrada: pasa en cuanto llegan', (tester) async {
    var avisos = 0;
    SalidaHoja? hoja = const SalidaHoja(Rect.zero, 0);
    void alTerminar(SalidaHoja? h) {
      avisos++;
      hoja = h;
    }

    await tester.pumpWidget(_entrada(listo: false, alTerminar: alTerminar, quieto: true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(avisos, 0);
    await tester.pumpWidget(_entrada(listo: true, alTerminar: alTerminar, quieto: true));
    await tester.pump();
    expect(avisos, 1);
    expect(hoja, isNull, reason: 'sin movimiento no hay morph');
  });

  testWidgets('a los 8 s sin preguntas avisa y deja cancelar', (tester) async {
    var cancelada = 0;
    await tester.pumpWidget(_entrada(listo: false, alTerminar: (_) {}, alCancelar: () => cancelada++));
    final dondeEstaba = tester.getCenter(find.text('Preparando tu simulacro'));
    await _avanza(tester, 7500);
    expect(_aviso(tester), 0);
    await tester.tap(find.text('Cancelar'), warnIfMissed: false);
    expect(cancelada, 0, reason: 'antes de los 8 s el botón no se puede pulsar');

    await _avanza(tester, 1000);
    expect(_aviso(tester), 1);
    expect(tester.getCenter(find.text('Preparando tu simulacro')), dondeEstaba,
        reason: 'el aviso tenía su sitio reservado: no se mueve nada');
    await tester.tap(find.text('Cancelar'));
    expect(cancelada, 1);
  });

  testWidgets('si las preguntas llegan antes, no avisa', (tester) async {
    await tester.pumpWidget(_entrada(listo: true, alTerminar: (_) {}, alCancelar: () {}));
    await _avanza(tester, 9000);
    expect(_aviso(tester), 0);
  });

  testWidgets('con «reducir movimiento» también avisa', (tester) async {
    await tester.pumpWidget(_entrada(listo: false, alTerminar: (_) {}, alCancelar: () {}, quieto: true));
    await tester.pump(const Duration(seconds: 8));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_aviso(tester), 1);
  });
}
