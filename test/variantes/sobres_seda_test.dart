// Los sobres semanales de la D: tres sobres en vertical en la pantalla del daily (Electros arriba,
// el daily en medio y Pruebas complementarias abajo). Pruebas es una MAQUETA con preguntas de
// ejemplo (se abre despegando la etiqueta, cinco preguntas, una vez por semana) y Electros, una
// maqueta que no se abre. Solo en la D.
//
// Las capturas no corren en la batería normal: solo con la variable CAPTURAS_SOBRES, que dice dónde
// dejarlas.
//
//   CAPTURAS_SOBRES=<carpeta> flutter test test/variantes/sobres_seda_test.dart --update-goldens
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/features/quiz/screens/quiz_screen.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/sobres/carrusel_sobres_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/sobres/electros/sobre_electros_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/sobres/pruebas/flujo_pruebas_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/sobres/pruebas/modelo_pruebas.dart';
import 'package:mirdaily_app/variantes/d_seda/sobres/pruebas/muestra_pruebas.dart';
import 'package:mirdaily_app/variantes/d_seda/sobres/pruebas/resultados_pruebas_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/sobres/pruebas/sobre_pruebas_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/sobres/semana_sobres.dart';
import 'package:mirdaily_app/variantes/d_seda/tema_seda.dart' show relojSeda;

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

final String? _carpeta = Platform.environment['CAPTURAS_SOBRES'];

Future<void> _foto(WidgetTester tester, String nombre) async {
  if (_carpeta == null) return;
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/$nombre.png')));
}

/// Sábado 28/11/2026 por la noche: semana 48, el lunes a 1 día y 2 h.
final DateTime _ahora = DateTime(2026, 11, 28, 21, 17);

CarruselSobresSedaState _carrusel(WidgetTester tester) =>
    tester.state<CarruselSobresSedaState>(find.byType(CarruselSobresSeda));

Future<void> _irAlSobre(WidgetTester tester, SobreSeda s) async {
  _carrusel(tester).irA(s);
  await bombear(tester, 8);
  expect(_carrusel(tester).actual, s);
}

/// Dónde está, en pantalla, la esquina de la etiqueta que se agarra.
Offset _esquinaEtiqueta(WidgetTester tester) {
  final caja = tester.getRect(find.byKey(const ValueKey('pruebas.etiqueta.0')));
  return caja.bottomRight - const Offset(19, 19);
}

/// Agarra la esquina y tira de ella hacia dentro [cuanto] (en px a lo largo de la diagonal).
Future<TestGesture> _tirarDeLaEtiqueta(WidgetTester tester, double cuanto, {bool soltar = true}) async {
  final g = await tester.startGesture(_esquinaEtiqueta(tester));
  await tester.pump(const Duration(milliseconds: 16));
  const pasos = 12;
  final paso = const Offset(-150, -69) / 165 * (cuanto / pasos);
  for (var i = 0; i < pasos; i++) {
    await g.moveBy(paso);
    await tester.pump(const Duration(milliseconds: 16));
  }
  if (soltar) await g.up();
  return g;
}

/// De despegar la etiqueta a la mano de informes: el vuelo, la solapa y la ruta.
Future<void> _abrirPruebas(WidgetTester tester) async {
  await _tirarDeLaEtiqueta(tester, 220);
  for (var i = 0; i < 40 && find.byType(ActoInformes).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.byType(ActoInformes), findsOneWidget, reason: 'tras despegar la etiqueta, salen los informes');
}

Future<void> _empezarQuiz(WidgetTester tester) async {
  await bombear(tester, 16);
  await tester.tap(find.byKey(const ValueKey('pruebas.empezar')));
  for (var i = 0; i < 30 && find.byType(QuizPruebasSeda).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await bombear(tester, 4);
  expect(find.byType(QuizPruebasSeda), findsOneWidget);
}

Future<void> _contestar(WidgetTester tester, int opcion) async {
  // Las opciones van debajo del informe: se baja hasta ellas, como haría cualquiera.
  final f = find.byKey(ValueKey('pruebas.opcion.$opcion')).last;
  await tester.ensureVisible(f);
  await bombear(tester, 3);
  await tocar(tester, f, veces: 3);
  await tocar(tester, find.byKey(const ValueKey('pruebas.siguiente')), veces: 7);
}

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    relojSeda = () => _ahora;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  group('la semana', () {
    test('la clave es la semana ISO (la del jueves)', () {
      expect(claveSemana(DateTime(2026, 11, 28)), '2026-W48');
      expect(claveSemana(DateTime(2026, 11, 23)), '2026-W48', reason: 'el lunes abre la semana');
      expect(claveSemana(DateTime(2026, 11, 30)), '2026-W49');
      expect(claveSemana(DateTime(2027, 1, 1)), '2026-W53', reason: '2026 empieza en jueves: tiene 53 semanas');
      expect(claveSemana(DateTime(2026, 1, 1)), '2026-W01');
    });

    test('la cuenta atrás llega al lunes a medianoche', () {
      expect(proximoLunes(_ahora), DateTime(2026, 11, 30));
      expect(proximoLunes(DateTime(2026, 11, 30, 9)), DateTime(2026, 12, 7), reason: 'un lunes, al siguiente');
      expect(cuentaAtrasSemanal(_ahora), 'Nuevo sobre en 1 día y 2 h');
      expect(cuentaAtrasSemanal(DateTime(2026, 11, 25, 12)), 'Nuevo sobre en 4 días');
      expect(cuentaAtrasSemanal(DateTime(2026, 11, 29, 22, 30)), 'Nuevo sobre en 1 h 30 min');
      expect(quedaSemana(_ahora), 'Queda 1 día');
    });

    test('cada semana, cinco preguntas; las mismas para la misma semana', () {
      final a = preguntasDeLaSemana('2026-W48');
      expect(a, hasLength(preguntasPorSobre));
      expect([for (final p in a) p.id], [for (final p in preguntasDeLaSemana('2026-W48')) p.id]);
      expect({for (final p in a) p.id}, hasLength(preguntasPorSobre), reason: 'sin repetir');
      // Con las opciones barajadas, la buena sigue siendo la misma respuesta.
      for (final p in a) {
        final original = preguntasDeMuestra.firstWhere((m) => m.id == p.id);
        expect(p.opciones[p.correcta], original.opciones[original.correcta]);
      }
    });
  });

  testWidgets('la D tiene tres sobres en vertical, con el daily en medio', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    expect(find.byType(CarruselSobresSeda), findsOneWidget);
    expect(_carrusel(tester).actual, SobreSeda.daily);
    expect(find.byType(QuizScreen), findsOneWidget);
    // Los otros dos ya están construidos (sin verse y sin animar).
    expect(find.byType(PaginaPruebasSeda, skipOffstage: false), findsOneWidget);
    expect(find.byType(PaginaElectrosSeda, skipOffstage: false), findsOneWidget);
    final pruebas = tester.element(find.byType(PaginaPruebasSeda, skipOffstage: false));
    expect(TickerMode.valuesOf(pruebas).enabled, isFalse, reason: 'lo que no se ve no anima');
    await _foto(tester, 'sobres_1_daily_con_riel');
  });

  for (final v in [Variante.a, Variante.b, Variante.c]) {
    testWidgets('la ${v.letra} no tiene sobres semanales', (tester) async {
      await montarVariantes(tester, variante: v);
      expect(find.byType(CarruselSobresSeda, skipOffstage: false), findsNothing);
      expect(find.byType(PaginaPruebasSeda, skipOffstage: false), findsNothing);
      expect(find.byType(PaginaElectrosSeda, skipOffstage: false), findsNothing);
    });
  }

  testWidgets('deslizando: arriba, Pruebas; abajo, Electros', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    final paginas = find.byKey(const ValueKey('sobres.paginas'));
    await tester.fling(paginas, const Offset(0, -320), 1400);
    await bombear(tester, 10);
    expect(_carrusel(tester).actual, SobreSeda.pruebas);
    expect(find.text('Pruebas complementarias'), findsOneWidget);
    // El sobre del daily, sin verse, para su juego.
    expect(sobre(tester).isVisible, isFalse);

    await tester.fling(paginas, const Offset(0, 320), 1400);
    await bombear(tester, 10);
    expect(_carrusel(tester).actual, SobreSeda.daily);
    expect(sobre(tester).isVisible, isTrue);

    await tester.fling(paginas, const Offset(0, 320), 1400);
    await bombear(tester, 10);
    expect(_carrusel(tester).actual, SobreSeda.electros);
    expect(find.text('Electros'), findsWidgets);
  });

  testWidgets('el riel lleva a cada sobre', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await tocar(tester, find.byKey(const ValueKey('sobres.riel.electros')));
    expect(_carrusel(tester).actual, SobreSeda.electros);
    await tocar(tester, find.byKey(const ValueKey('sobres.riel.pruebas')));
    expect(_carrusel(tester).actual, SobreSeda.pruebas);
    await tocar(tester, find.byKey(const ValueKey('sobres.riel.daily')));
    expect(_carrusel(tester).actual, SobreSeda.daily);
  });

  testWidgets('atrás, desde otro sobre, vuelve al daily (no cierra la app)', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await _irAlSobre(tester, SobreSeda.pruebas);
    var cerrada = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') cerrada = true;
      return null;
    });
    await tester.binding.handlePopRoute();
    await bombear(tester, 8);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    expect(cerrada, isFalse);
    expect(_carrusel(tester).actual, SobreSeda.daily);
  });

  group('con el sobre del daily por abrir', () {
    testWidgets('apretando (el de fábrica), un deslizamiento cambia de sobre', (tester) async {
      await montarVariantes(tester, variante: Variante.d, daily: EstadoDaily.listo);
      await tester.flingFrom(const Offset(195, 400), const Offset(0, -300), 1400);
      await bombear(tester, 10);
      expect(_carrusel(tester).actual, SobreSeda.pruebas);
    });

    testWidgets('apretando, un dedo quieto que luego se escurre sigue siendo del sobre', (tester) async {
      await montarVariantes(tester, variante: Variante.d, daily: EstadoDaily.listo);
      final g = await tester.startGesture(const Offset(195, 400));
      await tester.pump(const Duration(milliseconds: 220)); // quieto: es un apretón
      for (var i = 0; i < 10; i++) {
        await g.moveBy(const Offset(0, -30));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await bombear(tester, 8);
      expect(_carrusel(tester).actual, SobreSeda.daily);
      expect(sobre(tester).isVisible, isTrue);
    });

    testWidgets('retorciendo, lo que nace en el sobre es del sobre; fuera de él, de los sobres', (tester) async {
      await montarVariantes(tester, variante: Variante.d, daily: EstadoDaily.listo, prefs: {'settings.pack_opening_style': 'twist'});
      await tester.flingFrom(const Offset(195, 400), const Offset(0, -300), 1400);
      await bombear(tester, 10);
      expect(_carrusel(tester).actual, SobreSeda.daily, reason: 'el giro empieza en cualquier dirección');
      await tester.flingFrom(const Offset(195, 150), const Offset(0, -300), 1400);
      await bombear(tester, 10);
      expect(_carrusel(tester).actual, SobreSeda.pruebas);
    });
  });

  group('Pruebas complementarias (maqueta)', () {
    testWidgets('cerrado: el nombre, la semana y lo que queda', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await _irAlSobre(tester, SobreSeda.pruebas);
      expect(find.text('Semana 48'), findsOneWidget);
      expect(find.text('$preguntasPorSobre preguntas'), findsOneWidget);
      expect(find.text('Queda 1 día'), findsOneWidget);
      expect(find.text('Despega la etiqueta por la esquina'), findsOneWidget);
      await _foto(tester, 'sobres_2_pruebas_cerrado');
    });

    testWidgets('soltada antes de la mitad, la etiqueta vuelve a pegarse', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await _irAlSobre(tester, SobreSeda.pruebas);
      final g = await _tirarDeLaEtiqueta(tester, 70, soltar: false);
      await _foto(tester, 'sobres_3_despegando');
      await g.up();
      await bombear(tester, 12);
      expect(find.byType(ActoInformes), findsNothing);
      expect(find.byKey(const ValueKey('pruebas.etiqueta.0')), findsOneWidget, reason: 'la misma etiqueta, pegada');
      expect(_carrusel(tester).actual, SobreSeda.pruebas, reason: 'tirar de la etiqueta no mueve los sobres');
    });

    testWidgets('tocar fuera de la esquina no agarra la etiqueta: se puede deslizar', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await _irAlSobre(tester, SobreSeda.pruebas);
      final caja = tester.getRect(find.byKey(const ValueKey('pruebas.etiqueta.0')));
      await tester.flingFrom(caja.centerLeft + const Offset(30, 0), const Offset(0, 300), 1400);
      await bombear(tester, 10);
      expect(_carrusel(tester).actual, SobreSeda.daily);
    });

    testWidgets('del sobre al «hecho»: informes, cinco preguntas, resultados y hecho hasta el lunes', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await _irAlSobre(tester, SobreSeda.pruebas);

      // Despegar: la etiqueta vuela, la solapa se abre y salen los informes.
      final g = await _tirarDeLaEtiqueta(tester, 120, soltar: false);
      await _foto(tester, 'sobres_4_despegando_mitad');
      // Un tercio despegado: si se soltara aquí, volvería a pegarse. Se tira hasta pasar la mitad.
      for (var i = 0; i < 6; i++) {
        await g.moveBy(const Offset(-150, -69) / 165 * 17);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await bombear(tester, 9);
      await _foto(tester, 'sobres_5_solapa_abierta');
      for (var i = 0; i < 40 && find.byType(ActoInformes).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(ActoInformes), findsOneWidget);
      await bombear(tester, 16);
      await _foto(tester, 'sobres_6_informes');
      await _empezarQuiz(tester);

      final semana = preguntasDeLaSemana(claveSemana(_ahora));
      final elegidas = <int>[];
      for (var i = 0; i < semana.length; i++) {
        expect(find.text(semana[i].pregunta), findsOneWidget, reason: 'pregunta ${i + 1}');
        if (i == 0) await _foto(tester, 'sobres_7_quiz');
        if (semana[i].vistas.any((v) => v is CurvaEspirometria)) {
          await bombear(tester, 14);
          await _foto(tester, 'sobres_7b_quiz_espirometria');
        }
        // Una bien y una mal, alternando.
        final opcion = i.isEven ? semana[i].correcta : (semana[i].correcta + 1) % 4;
        elegidas.add(opcion);
        await _contestar(tester, opcion);
      }
      for (var i = 0; i < 20 && find.byType(ResultadosPruebasSeda).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(ResultadosPruebasSeda), findsOneWidget);
      await bombear(tester, 14);
      final bien = [for (var i = 0; i < semana.length; i++) if (elegidas[i] == semana[i].correcta) i].length;
      expect(bien, 3);
      expect(find.text('$bien / ${semana.length}', findRichText: true), findsOneWidget, reason: 'el anillo');
      await _foto(tester, 'sobres_8_resultados');

      // Guardado, para esta semana.
      final guardado = jsonDecode((await SharedPreferences.getInstance()).getString(SemanaPruebas.clave)!) as Map<String, dynamic>;
      expect(guardado['semana'], '2026-W48');
      expect(guardado['elegidas'], elegidas);

      await tocar(tester, find.byKey(const ValueKey('pruebas.resultados.cerrar')), veces: 12);
      expect(find.byType(ResultadosPruebasSeda), findsNothing);
      expect(find.text('Pruebas hechas'), findsOneWidget);
      expect(find.text('$bien de ${semana.length} bien'), findsOneWidget);
      expect(find.text('Nuevo sobre en 1 día y 2 h'), findsOneWidget);
      await _foto(tester, 'sobres_9_hecho');

      // «Ver resultados» los vuelve a abrir.
      await tocar(tester, find.byKey(const ValueKey('pruebas.ver_resultados')), veces: 12);
      expect(find.byType(ResultadosPruebasSeda), findsOneWidget);
    });

    testWidgets('salir a mitad no gasta el sobre: se vuelve a cerrar', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await _irAlSobre(tester, SobreSeda.pruebas);
      await _abrirPruebas(tester);
      await _empezarQuiz(tester);
      await _contestar(tester, 0);
      await tocar(tester, find.byKey(const ValueKey('pruebas.salir')), veces: 4);
      await tocar(tester, find.byKey(const ValueKey('pruebas.salir.confirmar')), veces: 8);
      expect(find.byType(QuizPruebasSeda), findsNothing);
      expect(find.byKey(const ValueKey('pruebas.etiqueta.1')), findsOneWidget, reason: 'una etiqueta nueva, pegada');
      expect((await SharedPreferences.getInstance()).getString(SemanaPruebas.clave), isNull);
    });

    testWidgets('hecho la semana pasada, esta vuelve a estar cerrado', (tester) async {
      final semana = preguntasDeLaSemana('2026-W47');
      await montarVariantes(tester, variante: Variante.d, prefs: {
        SemanaPruebas.clave: jsonEncode({'semana': '2026-W47', 'ids': [for (final p in semana) p.id], 'elegidas': [0, 0, 0, 0, 0]}),
      });
      await _irAlSobre(tester, SobreSeda.pruebas);
      expect(find.byKey(const ValueKey('pruebas.etiqueta.0')), findsOneWidget);
      expect(find.text('Pruebas hechas'), findsNothing);
    });

    testWidgets('hecho esta semana, se ve hecho al volver a abrir la app', (tester) async {
      final semana = preguntasDeLaSemana('2026-W48');
      await montarVariantes(tester, variante: Variante.d, prefs: {
        SemanaPruebas.clave: jsonEncode({
          'semana': '2026-W48',
          'ids': [for (final p in semana) p.id],
          'elegidas': [for (final p in semana) p.correcta],
        }),
      });
      await _irAlSobre(tester, SobreSeda.pruebas);
      expect(find.text('Pruebas hechas'), findsOneWidget);
      expect(find.text('5 de 5 bien'), findsOneWidget);
      expect(find.byKey(const ValueKey('pruebas.etiqueta.0')), findsNothing);
    });
  });

  group('Electros (maqueta bloqueada)', () {
    testWidgets('se traza la tira, pero no se abre', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await _irAlSobre(tester, SobreSeda.electros);
      expect(find.text('Muy pronto'), findsOneWidget);
      await _foto(tester, 'sobres_10_electros');

      final caja = tester.getRect(find.byKey(const ValueKey('electros.sobre')));
      final g = await tester.startGesture(Offset(caja.left + caja.width * 0.12, caja.top + caja.height * 0.8));
      for (var i = 0; i < 14; i++) {
        await g.moveBy(Offset(caja.width * 0.04, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await _foto(tester, 'sobres_11_electros_trazando');
      await g.up();
      await bombear(tester, 4);
      expect(find.byKey(const ValueKey('electros.aviso')), findsOneWidget);
      expect(_carrusel(tester).actual, SobreSeda.electros, reason: 'trazar no mueve los sobres');
      expect(find.byType(ActoInformes), findsNothing);
      await _foto(tester, 'sobres_12_electros_aviso');
      // El aviso se va solo.
      await bombear(tester, 36);
      expect(find.byKey(const ValueKey('electros.aviso')), findsNothing);
    });

    testWidgets('el sello también avisa', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await _irAlSobre(tester, SobreSeda.electros);
      await tocar(tester, find.byKey(const ValueKey('electros.sello')), veces: 4);
      expect(find.byKey(const ValueKey('electros.aviso')), findsOneWidget);
      await bombear(tester, 36);
    });
  });

  testWidgets('la primera vez, los sobres se asoman solos (una vez)', (tester) async {
    await montarVariantes(tester, variante: Variante.d, prefs: {CarruselSobresSeda.clavePista: false});
    var maximo = 0.0;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      final p = tester.widget<PageView>(find.byKey(const ValueKey('sobres.paginas'))).controller!.page!;
      if (p > maximo) maximo = p;
    }
    expect(maximo, greaterThan(SobreSeda.daily.index + 0.08), reason: 'se ha asomado el de abajo');
    expect(_carrusel(tester).actual, SobreSeda.daily, reason: 'y ha vuelto');
    expect((await SharedPreferences.getInstance()).getBool(CarruselSobresSeda.clavePista), isTrue);
  });
}
