// El MedGuess de la D · Seda (lib/variantes/d_seda/medguess/), rehecho para el móvil, y el
// enganche que lo pone solo en la D (core/diseno/medguess_alternativo.dart).
//
//   flutter test test/variantes/medguess_seda_test.dart
//
// Las capturas (antes y después, a 390×844 con las zonas seguras de un móvil) no corren en la
// batería normal: solo con la variable CAPTURAS_MEDGUESS, que dice dónde dejarlas.
//
//   CAPTURAS_MEDGUESS=<carpeta> flutter test test/variantes/medguess_seda_test.dart --update-goldens
//
// `_Servidor` reproduce la lógica de src/services/medguessService.js del backend (la misma que el
// de test/medguess_test.dart): máscaras, found / known / absent, una pista por fallo, 6 intentos.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:mirdaily_app/core/diseno/medguess_alternativo.dart';
import 'package:mirdaily_app/core/models/medguess.dart';
import 'package:mirdaily_app/core/services/medguess_api.dart';
import 'package:mirdaily_app/core/theme/app_theme.dart';
import 'package:mirdaily_app/features/medguess/medguess_screen.dart';
import 'package:mirdaily_app/variantes/d_seda/medguess/medguess_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/medguess/piezas_medguess_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/tema_seda.dart' show relojSeda;

import 'fuentes.dart';

final String? _carpeta = Platform.environment['CAPTURAS_MEDGUESS'];

class _Servidor {
  final List<String> terminos;
  final List<String> pistas = const ['Sibilancias espiratorias', 'Responde a broncodilatadores', 'Eosinofilia'];
  final Set<String> diccionario = const {
    'casas', 'malas', 'sabio', 'perro', 'lunes', 'gordo', 'cupid', 'tribu', 'dulce', 'hielo', 'feliz', //
  };
  final List<Map<String, dynamic>> intentos = [];
  bool resuelto = false;

  _Servidor({this.terminos = const ['Asma', 'Broncoespasmo']});

  static String _sinTildes(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u')
      .replaceAll('ñ', 'n')
      .replaceAll(RegExp('[^a-z]'), '');

  Set<String> get _objetivo => {for (final t in terminos) ..._sinTildes(t).split('')};

  Set<String> get _descubiertas => {
        for (final a in intentos)
          for (var i = 0; i < 5; i++)
            if ((a['result'] as List)[i] != 'absent') (a['guess'] as String)[i],
      };

  bool get _terminado => resuelto || intentos.length >= 6;

  Map<String, dynamic> _estado() {
    final d = _descubiertas;
    final fallos = resuelto ? intentos.length - 1 : intentos.length;
    return {
      'category': 'Neumología',
      'maxAttempts': 6,
      'attemptsUsed': intentos.length,
      'solved': resuelto,
      'isFinished': _terminado,
      'discoveredLetters': d.toList(),
      'cluesUnlocked': pistas.take(fallos.clamp(0, pistas.length)).toList(),
      'totalClues': pistas.length,
      'terms': [
        for (final t in terminos)
          {
            'display': t,
            'mask': t.split('').map((c) {
              final l = _sinTildes(c);
              return l.isEmpty ? c : (d.contains(l) ? c : '_');
            }).join(),
          },
      ],
      'attempts': intentos,
    };
  }

  http.Response _json(Object o, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(o)), status, headers: {'content-type': 'application/json'});

  Future<http.Response> responder(http.Request r) async {
    if (r.url.path.endsWith('/today')) return _json(_estado());
    final palabra = _sinTildes((jsonDecode(r.body) as Map)['guess'] as String);
    if (resuelto) return _json({'error': 'Already solved'}, 400);
    if (palabra.length != 5) return _json({'error': 'Guess must be exactly 5 letters'}, 400);
    if (!diccionario.contains(palabra)) return _json({'error': 'INVALID_WORD'}, 400);
    final antes = _descubiertas;
    final obj = _objetivo;
    final res = [
      for (final l in palabra.split('')) obj.contains(l) ? (antes.contains(l) ? 'known' : 'found') : 'absent',
    ];
    intentos.add({'guess': palabra, 'result': res, 'attempt_number': intentos.length + 1});
    final d = _descubiertas;
    resuelto = terminos.any((t) => _sinTildes(t).split('').every(d.contains));
    return _json({
      'attempt': {'guess': palabra, 'result': res, 'attemptNumber': intentos.length},
      ..._estado(),
      'finished': _terminado ? {'success': resuelto, 'answer': terminos.first, 'terms': terminos} : null,
    });
  }

  /// Juega [palabras] por detrás, para abrir la pantalla con la partida ya empezada.
  Future<void> jugar(List<String> palabras) async {
    for (final p in palabras) {
      await responder(http.Request('POST', Uri.parse('https://api.test/api/medguess/attempt'))..body = jsonEncode({'guess': p}));
    }
  }

  MedGuessApi api() => MedGuessApi(token: () async => 'tok', baseUrl: 'https://api.test', client: MockClient(responder));
}

const _movilBajo = Size(360, 640);
const _movil = Size(360, 780);
const _iphone = Size(390, 844);
const _tablet = Size(1024, 768);

/// Monta la app con una portada y abre MedGuess encima (como se abre de verdad, en el Navigator
/// raíz). Con [seda], con el enganche de la D encima del MaterialApp, como en main_variantes.dart.
Future<void> _montar(WidgetTester tester, Size size, _Servidor s, {bool seda = true, bool zonasSeguras = false}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  if (zonasSeguras) {
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
  }
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MedGuessAlternativo(
    pantalla: seda ? medGuessSeda : null,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const Scaffold(body: Center(child: Text('portada'))),
    ),
  ));
  tester.state<NavigatorState>(find.byType(Navigator)).push(MaterialPageRoute<void>(
    builder: (_) => MedGuessScreen(api: s.api()),
  ));
  await tester.pumpAndSettle();
}

Future<void> _escribir(WidgetTester tester, String palabra) async {
  for (final l in palabra.toUpperCase().split('')) {
    await tester.tap(find.bySemanticsLabel(l).last);
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// Envía y espera a que se volteen las casillas (y, si acaba, a que salga el resultado).
Future<void> _enviar(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('Enviar intento'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
  // Sin vibrador en el test, la celebración cae a golpes separados con `Future.delayed`.
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _foto(WidgetTester tester, String nombre) async {
  if (_carpeta == null) return;
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/$nombre.png')));
}

void main() {
  setUpAll(cargarFuentes);
  setUp(() => relojSeda = () => DateTime(2026, 12, 10, 18, 40));
  tearDown(() => relojSeda = DateTime.now);

  group('el enganche', () {
    testWidgets('sin la D, MedGuess es el de siempre', (tester) async {
      await _montar(tester, _movil, _Servidor(), seda: false);
      expect(find.byType(MedGuessSeda), findsNothing);
      expect(find.text('RETO DEL DÍA'), findsOneWidget, reason: 'la pantalla de siempre');
    });

    testWidgets('con la D, MedGuess es el de Seda', (tester) async {
      await _montar(tester, _movil, _Servidor());
      expect(find.byType(MedGuessSeda), findsOneWidget);
      expect(find.text('RETO DEL DÍA'), findsNothing);
    });
  });

  group('lo que destapa cada intento', () {
    test('cada casilla nueva se enciende cuando se voltea la letra que la destapa', () {
      const antes = EstadoMedGuess(
        categoria: '',
        intentosUsados: 0,
        resuelto: false,
        terminado: false,
        intentos: [],
        terminos: [TerminoMedGuess('____')],
        pistas: [],
        totalPistas: 0,
      );
      const intento = IntentoMedGuess('SALUD', [
        LetraMedGuess.encontrada,
        LetraMedGuess.encontrada,
        LetraMedGuess.ausente,
        LetraMedGuess.ausente,
        LetraMedGuess.ausente,
      ]);
      const ahora = EstadoMedGuess(
        categoria: '',
        intentosUsados: 1,
        resuelto: false,
        terminado: false,
        intentos: [intento],
        terminos: [TerminoMedGuess('AS_a')],
        pistas: [],
        totalPistas: 0,
      );
      final d = destapadasPorIntento(antes, ahora, intento);
      expect(d.keys, unorderedEquals(['0:0', '0:1', '0:3']), reason: 'las dos A y la S');
      expect(d['0:0'], retrasoLetraMedGuess(1), reason: 'la A es la 2.ª letra de SALUD');
      expect(d['0:3'], retrasoLetraMedGuess(1), reason: 'también la minúscula');
      expect(d['0:1'], retrasoLetraMedGuess(0));
    });

    test('mientras se voltea el último intento, el término no se enseña entero', () {
      const t = TerminoMedGuess('A__A', completo: 'ASMA');
      final jugando = fichasDeTermino(t, jugando: true).expand((p) => p).map((f) => f.caracter).toList();
      final final_ = fichasDeTermino(t).expand((p) => p).map((f) => f.caracter).toList();
      expect(jugando, ['A', null, null, 'A']);
      expect(final_, ['A', 'S', 'M', 'A']);
      expect(fichasDeTermino(t).expand((p) => p).map((f) => f.descubierta), [true, false, false, true]);
    });
  });

  for (final (nombre, size) in [
    ('móvil bajo', _movilBajo),
    ('móvil', _movil),
    ('iPhone', _iphone),
    ('tablet', _tablet),
  ]) {
    group(nombre, () {
      testWidgets('una partida ganada, de principio a fin y sin desbordes', (tester) async {
        final s = _Servidor();
        await _montar(tester, size, s, zonasSeguras: size == _iphone);
        expect(find.text('NEUMOLOGÍA'), findsOneWidget);
        expect(find.text('o también'), findsOneWidget);
        expect(find.text('Cómo se juega'), findsOneWidget, reason: 'antes del primer intento, en lugar de la pista');
        expect(find.text('Quedan 6'), findsOneWidget);
        expect(find.text('Escribe una palabra de 5 letras'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // LUNES: la N, la E y la S están (en BRONCOESPASMO y en ASMA).
        await _escribir(tester, 'lunes');
        expect(find.text('Pulsa Enviar para probarla'), findsOneWidget);
        await tester.tap(find.bySemanticsLabel('Enviar intento'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Destapando…'), findsOneWidget);
        expect(find.text('Quedan 6'), findsOneWidget, reason: 'mientras se voltea, la partida se ve como estaba');
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(s.intentos.single['guess'], 'lunes');
        expect(find.bySemanticsLabel('Intento 1: LUNES'), findsOneWidget);
        expect(find.text('¡3 letras nuevas en el término!'), findsOneWidget);
        expect(find.text('Quedan 5'), findsOneWidget);
        expect(find.text('Sibilancias espiratorias'), findsOneWidget, reason: 'la primera pista, a la vista');
        expect(find.text('Nueva'), findsOneWidget);
        expect(find.bySemanticsLabel('Término: _S__'), findsOneWidget, reason: 'de ASMA, LUNES destapa la S');
        expect(find.bySemanticsLabel('Sinónimo: ___N__ES__S__'), findsOneWidget, reason: 'y en BRONCOESPASMO, N, E y S');
        expect(tester.takeException(), isNull);

        // Una palabra que no existe: aviso, la fila tiembla y no gasta intento.
        await _escribir(tester, 'casxx');
        await tester.tap(find.bySemanticsLabel('Enviar intento'));
        await tester.pumpAndSettle();
        expect(find.text('Esa palabra no está en el diccionario'), findsOneWidget);
        expect(s.intentos, hasLength(1));
        for (var i = 0; i < 5; i++) {
          await tester.tap(find.bySemanticsLabel('Borrar'));
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(find.text('Esa palabra no está en el diccionario'), findsNothing, reason: 'el aviso se va al teclear');

        // MALAS destapa ASMA entera.
        await _escribir(tester, 'malas');
        await _enviar(tester);
        expect(s.resuelto, isTrue);
        expect(find.text('Resuelto en 2 de 6 intentos'), findsOneWidget);
        expect(find.text('Nuevo MedGuess en 5 h 20 min'), findsOneWidget);
        expect(find.bySemanticsLabel('Término: ASMA'), findsOneWidget);
        expect(find.bySemanticsLabel('Enviar intento'), findsNothing, reason: 'sin teclado al terminar');
        expect(find.text('2 de 6'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('medguess.seda.volver')));
        await tester.pumpAndSettle();
        expect(find.text('portada'), findsOneWidget);
        expect(find.byType(MedGuessSeda), findsNothing);
      });

      testWidgets('una partida perdida se abre con el resultado y el término entero', (tester) async {
        final s = _Servidor(terminos: const ['Asma']);
        await s.jugar(['perro', 'gordo', 'cupid', 'tribu', 'dulce', 'hielo']);
        await _montar(tester, size, s, zonasSeguras: size == _iphone);
        expect(find.text('Intentos agotados'), findsOneWidget);
        expect(find.textContaining('Era ASMA', findRichText: true), findsOneWidget);
        expect(find.bySemanticsLabel('Término: ASMA'), findsOneWidget);
        expect(find.bySemanticsLabel('Enviar intento'), findsNothing);
        expect(find.text('6 de 6'), findsOneWidget);
        expect(find.text('Pista 3 de 3'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('la hoja de «Cómo se juega» se abre y se cierra', (tester) async {
    await _montar(tester, _movil, _Servidor());
    await tester.tap(find.byKey(const ValueKey('medguess.seda.ayuda')));
    await tester.pumpAndSettle();
    expect(find.text('Sus letras destapan el término'), findsOneWidget);
    expect(find.textContaining('no es un Wordle'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('medguess.seda.entendido')));
    await tester.pumpAndSettle();
    expect(find.text('Sus letras destapan el término'), findsNothing);
  });

  testWidgets('las pistas abiertas se pueden volver a ver', (tester) async {
    final s = _Servidor();
    await s.jugar(['perro', 'gordo']);
    await _montar(tester, _movil, s);
    expect(find.text('Pista 2 de 3'), findsOneWidget);
    expect(find.text('Responde a broncodilatadores'), findsOneWidget);
    await tester.fling(find.text('Responde a broncodilatadores'), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Pista 1 de 3'), findsOneWidget);
    expect(find.text('Sibilancias espiratorias'), findsOneWidget);
  });

  group('capturas', skip: _carpeta == null, () {
    testWidgets('antes: la pantalla de siempre en un móvil', (tester) async {
      final s = _Servidor();
      await _montar(tester, _iphone, s, seda: false, zonasSeguras: true);
      await _foto(tester, 'MG_0_antes_inicio');
      await _escribir(tester, 'lunes');
      await tester.tap(find.bySemanticsLabel('Enviar intento'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      await _escribir(tester, 'perro');
      await tester.tap(find.bySemanticsLabel('Enviar intento'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      await _foto(tester, 'MG_0b_antes_dos_intentos');
    });

    testWidgets('después: la de Seda', (tester) async {
      final s = _Servidor();
      await _montar(tester, _iphone, s, zonasSeguras: true);
      await _foto(tester, 'MG_1_inicio');
      await _escribir(tester, 'lun');
      await tester.pumpAndSettle();
      await _foto(tester, 'MG_2_escribiendo');
      await _escribir(tester, 'es');
      await tester.tap(find.bySemanticsLabel('Enviar intento'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 420));
      await _foto(tester, 'MG_3_destapando');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      await _foto(tester, 'MG_4_tras_un_intento');
      await _escribir(tester, 'perro');
      await _enviar(tester);
      await _escribir(tester, 'casxx');
      await tester.tap(find.bySemanticsLabel('Enviar intento'));
      await tester.pumpAndSettle();
      await _foto(tester, 'MG_5_palabra_no_valida');
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.bySemanticsLabel('Borrar'));
        await tester.pump();
      }
      await _escribir(tester, 'malas');
      await _enviar(tester);
      await _foto(tester, 'MG_6_ganada');
      // La celebración sigue vibrando (sin vibrador, con `Future.delayed`) mientras se guarda la foto.
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('después: perdida', (tester) async {
      final s = _Servidor();
      await s.jugar(['perro', 'gordo', 'cupid', 'tribu', 'dulce', 'hielo']);
      await _montar(tester, _iphone, s, zonasSeguras: true);
      await _foto(tester, 'MG_7_perdida');
    });

    testWidgets('después: cómo se juega', (tester) async {
      await _montar(tester, _iphone, _Servidor(), zonasSeguras: true);
      await tester.tap(find.byKey(const ValueKey('medguess.seda.ayuda')));
      await tester.pumpAndSettle();
      await _foto(tester, 'MG_8_como_se_juega');
    });

    testWidgets('después: móvil bajo', (tester) async {
      final b = _Servidor();
      await b.jugar(['lunes', 'perro']);
      await _montar(tester, _movilBajo, b);
      await _foto(tester, 'MG_9_movil_bajo_360x640');
    });
  });
}
