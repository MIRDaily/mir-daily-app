// El orden nuevo de las pantallas de dentro de Studio (core/diseno/orden_nuevo.dart): solo en Seda,
// y con él nada cambia de sitio mientras llegan los datos.
//
// Datos realistas (datos_studio.dart) que llegan con retraso, como en el móvil.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirdaily_app/core/diseno/orden_nuevo.dart';
import 'package:mirdaily_app/core/diseno/piezas_orden.dart';
import 'package:mirdaily_app/shared/sticker/sticker.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'datos_studio.dart';
import 'fuentes.dart';

/// Monta la D con los datos de Studio servidos con [retraso] y abre la herramienta [id].
Future<Montaje> _abrir(WidgetTester tester, String id, {bool? ordenNuevo, Duration retraso = const Duration(milliseconds: 700)}) async {
  final m = await montarVariantes(tester, variante: Variante.d, ordenNuevo: ordenNuevo);
  final previa = m.red.respuesta;
  m.red.respuesta = (req) => datosStudio(req) ?? previa?.call(req);
  await irA(tester, Variante.d, Seccion.studio);
  await bajarHasta(tester, clave('d.her.$id'), lista: listaDe(Variante.d, Seccion.studio));
  await bombear(tester, 8);
  m.red.retraso = retraso;
  await tester.tap(clave('d.her.$id'));
  // Los tiempos de estas pruebas cuentan desde que se abre la herramienta, no desde el toque.
  await esperarHerramienta(tester, id);
  return m;
}

/// Avanza [ms] en fotogramas de 20 ms.
Future<void> _durante(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 20) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// La posición de [f] en cada momento de [momentos] (ms desde ahora), para ver si se mueve.
Future<List<Rect>> _seguir(WidgetTester tester, Finder f, List<int> momentos) async {
  final rects = <Rect>[];
  var t = 0;
  for (final m in momentos) {
    await _durante(tester, m - t);
    t = m;
    rects.add(tester.getRect(f.first));
  }
  return rects;
}

void main() {
  // Las fuentes de verdad: con las de prueba (cuadrados) algún texto de la portada desborda, y las
  // posiciones que se comparan aquí son las del móvil.
  setUpAll(cargarFuentes);
  setUp(() {
    RecuerdoOrden.olvidarTodo();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  test('sin interruptor encima, el orden de siempre', () {
    // `OrdenNuevo.de` sin ancestro devuelve false: la app oficial no lo monta.
    expect(const OrdenNuevo(activo: false, child: SizedBox()).activo, isFalse);
  });

  testWidgets('en las demás variantes (y sin el interruptor) las pantallas no cambian', (tester) async {
    await _abrir(tester, 'mazos', ordenNuevo: false);
    await _durante(tester, 1600);
    expect(find.byType(StickerHero), findsOneWidget, reason: 'la cabecera de siempre');
    expect(find.byType(CabeceraOrden), findsNothing);
    await cerrarArriba(tester);
  });

  group('con el orden nuevo (Seda)', () {
    testWidgets('Mazos: cabecera corta y la lista no se mueve al llegar ni después', (tester) async {
      await _abrir(tester, 'mazos');
      // La transición (620 ms) ha acabado; los datos (700 ms desde que se piden, con la herramienta
      // ya montada) aún no.
      await _durante(tester, 660);
      expect(find.byType(CabeceraOrden), findsOneWidget);
      expect(find.byType(StickerHero), findsNothing);
      expect(find.byType(EsperaOrden), findsOneWidget, reason: 'el sitio de la lista, vacío mientras carga');

      final cabecera = await _seguir(tester, find.byType(CabeceraOrden), [0, 400, 1500]);
      expect(cabecera.toSet(), hasLength(1), reason: 'la cabecera no se mueve al llegar los datos');

      final mazo = await _seguir(tester, find.text('Cardiología · arritmias'), [0, 120, 600, 1500]);
      expect(mazo.toSet(), hasLength(1), reason: 'el primer mazo aparece en su sitio y ahí se queda (sin cascada)');
      expect(find.text('¡En construcción!'), findsNothing, reason: 'sin la tarjeta de relleno');
      await cerrarArriba(tester);
    });

    testWidgets('Flashcards: la previsión llega debajo y no empuja la lista', (tester) async {
      await _abrir(tester, 'flashcards');
      await _durante(tester, 640); // Las asignaturas ya están; la previsión y el estado, no.
      expect(find.text('Fármacos'), findsOneWidget);
      final antes = tester.getRect(find.text('Fármacos'));
      final buscadorAntes = tester.getRect(find.text('Buscar asignatura…'));
      await _durante(tester, 1200); // Llegan la previsión y el estado.
      expect(tester.getRect(find.text('Fármacos')), antes, reason: 'la lista no se mueve');
      expect(tester.getRect(find.text('Buscar asignatura…')), buscadorAntes);
      await cerrarArriba(tester);
    });

    for (final (id, primero) in const [
      ('resumenes', 'Cardiología'),
      ('simulacros', 'Asignaturas'),
      ('mapas', 'Insuficiencia cardiaca'),
      ('biblioteca', 'Cardiología'),
    ]) {
      testWidgets('$id: aparece de una vez y luego no se mueve', (tester) async {
        await _abrir(tester, id);
        await _durante(tester, 1000);
        final r = await _seguir(tester, find.text(primero), [0, 300, 1500]);
        expect(r.toSet(), hasLength(1), reason: '«$primero» se queda donde apareció');
        await cerrarArriba(tester);
      });
    }

    testWidgets('al volver a abrir, lo de esta sesión se ve al instante', (tester) async {
      await _abrir(tester, 'mazos');
      await _durante(tester, 1600);
      await cerrarArriba(tester);
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(clave('d.her.mazos'));
      await esperarHerramienta(tester, 'mazos');
      await _durante(tester, 200); // En plena transición, sin datos nuevos todavía.
      expect(find.byType(EsperaOrden), findsNothing, reason: 'sin espera');
      expect(find.text('Cardiología · arritmias'), findsOneWidget, reason: 'los mazos de antes, ya');
      await _durante(tester, 1500);
      await cerrarArriba(tester);
    });
  });
}
