// El selector nuevo de «guardar en un mazo» (core/diseno/selector_mazos_nuevo.dart, hoy solo en la
// D · Seda): el mismo que la web desde el 28/11/2026. Lo que tiene en memoria
// (almacen_selector_mazos.dart) y cómo lo pinta el popup (save_to_deck.dart), con una API de mentira
// que apunta cada petición.
//
//   flutter test test/selector_mazos_nuevo_test.dart
//
// Las capturas (antes y en Seda) solo con la variable CAPTURAS_SELECTOR, que dice dónde dejarlas:
//
//   CAPTURAS_SELECTOR=<carpeta> flutter test test/selector_mazos_nuevo_test.dart --plain-name captura --update-goldens
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:mirdaily_app/core/diseno/selector_mazos_nuevo.dart';
import 'package:mirdaily_app/core/models/models.dart';
import 'package:mirdaily_app/core/providers/saved_questions_provider.dart';
import 'package:mirdaily_app/core/services/api_service.dart';
import 'package:mirdaily_app/core/services/auth_service.dart';
import 'package:mirdaily_app/core/services/reportes_api.dart';
import 'package:mirdaily_app/features/decks/deck_study_screen.dart';
import 'package:mirdaily_app/features/decks/widgets/deck_study_options.dart';
import 'package:mirdaily_app/core/theme/app_theme.dart';
import 'package:mirdaily_app/features/decks/widgets/almacen_selector_mazos.dart';
import 'package:mirdaily_app/features/decks/widgets/save_to_deck.dart';

import 'variantes/fuentes.dart';

final _hoy = DateTime(2026, 12, 10, 12);

Deck _mazo(String id, String nombre, {DateTime? creado, DateTime? guardado, String? auto, String? color}) => Deck(
      id: id,
      name: nombre,
      systemGenerated: false,
      autoType: auto,
      accuracy: 0,
      totalReviews: 0,
      visualState: 'clean',
      createdAt: creado,
      lastSavedAt: guardado,
      bannerGradient: color,
    );

/// Los mazos de la cuenta, en el orden de la galería: «Cardio» es el último en el que se guardó,
/// «Nuevo» no tiene nada pero se creó hoy, «Neumo» hace una semana y «Viejo» no tiene fechas.
List<Deck> _galeria() => [
      _mazo('viejo', 'Viejo'),
      _mazo('neumo', 'Neumo', creado: _hoy.subtract(const Duration(days: 60)), guardado: _hoy.subtract(const Duration(days: 7))),
      _mazo('fallos', 'Mis fallos', creado: _hoy, auto: 'failed_global'),
      _mazo('cardio', 'Cardio', creado: _hoy.subtract(const Duration(days: 90)), guardado: _hoy.subtract(const Duration(hours: 2))),
      _mazo('nuevo', 'Nuevo', creado: _hoy.subtract(const Duration(hours: 5))),
    ];

/// El servidor de mentira: guarda de verdad (en memoria) y apunta cada petición.
class _ApiFalsa extends ApiService {
  _ApiFalsa() : super(AuthService()) {
    entrar('u1');
  }

  void entrar(String cuenta) => session = AuthSession(
        accessToken: 't',
        refreshToken: 'r',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        userId: cuenta,
      );

  List<Deck> mazos = _galeria();

  /// Pregunta -> mazo -> id de la fila.
  final Map<String, Map<String, String>> guardadas = {};
  final List<String> llamadas = [];

  /// Mazos borrados en otro sitio: guardar en ellos da 404.
  Set<String> borrados = {};

  /// Como un backend sin los endpoints nuevos.
  bool sinEndpointsNuevos = false;

  /// Si está, el lote espera a que se complete.
  Completer<void>? frenoLote;

  int _fila = 100;

  @override
  Future<List<Deck>> getDecks() async {
    llamadas.add('mazos');
    return List.of(mazos);
  }

  @override
  Future<({List<Deck> decks, Map<String, String> membership})> getDecksWithSaved(String questionId) async {
    llamadas.add('mazos con $questionId');
    return (decks: List.of(mazos), membership: Map<String, String>.of(guardadas[questionId] ?? const {}));
  }

  @override
  Future<Map<String, String>> getDeckMembership(String questionId) async {
    llamadas.add('pertenencia $questionId');
    if (sinEndpointsNuevos) throw const ApiException(404, 'Not found');
    return Map<String, String>.of(guardadas[questionId] ?? const {});
  }

  @override
  Future<Map<String, Map<String, String>>> getDeckMembershipBatch(List<String> questionIds) async {
    llamadas.add('lote ${questionIds.join(',')}');
    await frenoLote?.future;
    if (sinEndpointsNuevos) throw const ApiException(404, 'Not found');
    return {
      for (final q in questionIds)
        if ((guardadas[q] ?? const {}).isNotEmpty) q: Map.of(guardadas[q]!),
    };
  }

  @override
  Future<Map<String, String>> addDeckItems(String deckId, List<String> questionIds) async {
    llamadas.add('guardar $deckId');
    if (borrados.contains(deckId)) throw const ApiException(404, 'Deck not found');
    return {
      for (final q in questionIds) q: (guardadas[q] ??= {})[deckId] = '${_fila++}',
    };
  }

  @override
  Future<void> removeDeckItem(String deckId, String itemId) async {
    llamadas.add('quitar $deckId');
    for (final m in guardadas.values) {
      m.removeWhere((mazo, fila) => mazo == deckId && fila == itemId);
    }
  }

  @override
  Future<Deck?> crearMazo(String name) async {
    llamadas.add('crear $name');
    final creado = _mazo('m${mazos.length}', name, creado: _hoy);
    mazos = [...mazos, creado];
    return creado;
  }

  @override
  Future<void> createDeck(String name) async {
    llamadas.add('crear (clásico) $name');
    mazos = [...mazos, _mazo('m${mazos.length}', name, creado: _hoy)];
  }

  // Estudiar un mazo: una sola carta, la pregunta 4265.
  @override
  Future<String> startDeckSession(String deckId, int limit) async => 'ses-1';

  @override
  Future<DeckCard?> getNextDeckItem(String deckId, String sessionId,
          {int? subjectId, String? status, String mode = 'normal'}) async =>
      const DeckCard(
        itemId: '11',
        questionId: '4265',
        statement: '¿Qué anticuerpo es más específico del lupus?',
        options: ['Anti-ADN de doble cadena', 'Antinucleares', 'Anti-Ro', 'Factor reumatoide'],
        correctAnswer: 1,
        subject: 'Reumatología',
      );

  @override
  Future<void> endDeckSession(String sessionId) async {}
}

void main() {
  final almacen = AlmacenSelectorMazos.instancia;
  late DateTime reloj;

  setUp(() {
    almacen.reiniciar();
    reloj = _hoy;
    almacen.ahora = () => reloj;
  });

  group('el orden', () {
    test('el último usado arriba; uno sin guardados cuenta desde que se creó; sin fechas, al final', () {
      final orden = ordenarPorUltimoUso(_galeria().where((d) => !d.isAutoManaged).toList());
      expect(orden.map((d) => d.name), ['Cardio', 'Nuevo', 'Neumo', 'Viejo']);
    });

    test('a igualdad de fecha se respeta el orden de la galería', () {
      final orden = ordenarPorUltimoUso([
        _mazo('a', 'A', creado: _hoy),
        _mazo('b', 'B', creado: _hoy),
        _mazo('c', 'C', creado: _hoy),
      ]);
      expect(orden.map((d) => d.name), ['A', 'B', 'C']);
    });

    test('lo guardado desde aquí cuenta aunque el servidor aún no lo haya devuelto', () {
      final orden = ordenarPorUltimoUso(_galeria(), usoLocal: {'viejo': _hoy});
      expect(orden.first.name, 'Viejo');
    });
  });

  group('el almacén', () {
    test('la lista se pide una vez, sin el mazo de fallos, y vale 10 minutos', () async {
      final api = _ApiFalsa();
      await Future.wait([almacen.cargarMazos(api), almacen.cargarMazos(api)]);
      expect(api.llamadas, ['mazos'], reason: 'dos a la vez comparten la petición');
      expect(almacen.ordenados()!.map((d) => d.name), ['Cardio', 'Nuevo', 'Neumo', 'Viejo']);

      reloj = _hoy.add(const Duration(minutes: 9));
      await almacen.cargarMazos(api);
      expect(api.llamadas, ['mazos']);

      reloj = _hoy.add(const Duration(minutes: 11));
      await almacen.cargarMazos(api);
      expect(api.llamadas, ['mazos', 'mazos']);
    });

    test('guardar sube el mazo en la PRÓXIMA apertura, no en la que está abierta', () async {
      final api = _ApiFalsa();
      await almacen.cargarMazos(api);
      final abierta = almacen.ordenados()!;
      almacen.marcarUsado('viejo');
      expect(abierta.map((d) => d.name), ['Cardio', 'Nuevo', 'Neumo', 'Viejo']);
      expect(almacen.ordenados()!.first.name, 'Viejo');
    });

    test('un mazo creado entra arriba sin pedir la lista', () async {
      final api = _ApiFalsa();
      await almacen.cargarMazos(api);
      almacen.anadirCreado(_mazo('x', 'Recién creado', creado: _hoy));
      expect(almacen.ordenados()!.first.name, 'Recién creado');
      expect(api.llamadas, ['mazos']);
    });

    test('caducar (entrar o salir de Mazos) obliga a pedirlo otra vez', () async {
      final api = _ApiFalsa();
      await almacen.cargarMazos(api);
      await almacen.cargarPertenencia(api, '1');
      almacen.caducar();
      expect(almacen.listaAlDia(api), isFalse);
      expect(almacen.pertenenciaConocida(api, '1'), isFalse);
      expect(almacen.ordenados(), isNotNull, reason: 'lo que hay se sigue enseñando mientras');
    });

    test('al cambiar de cuenta se vacía', () async {
      final api = _ApiFalsa();
      await almacen.cargarMazos(api);
      api.guardadas['1'] = {'cardio': '9'};
      await almacen.cargarPertenencia(api, '1');
      api.entrar('u2');
      expect(almacen.listaAlDia(api), isFalse);
      expect(almacen.ordenados(), isNull);
      expect(almacen.pertenenciaDe('1'), isEmpty);
    });

    test('el lote pide de una vez lo que no se sabe y se salta los ids que no son números', () async {
      final api = _ApiFalsa()..guardadas['2'] = {'cardio': '9'};
      await almacen.cargarPertenencia(api, '1');
      api.llamadas.clear();
      await almacen.cargarLote(api, ['1', '2', '3', 'abc', '2']);
      expect(api.llamadas, ['lote 2,3']);
      expect(almacen.pertenenciaDe('2'), {'cardio': '9'});
      expect(almacen.pertenenciaConocida(api, '3'), isTrue, reason: 'no está en ninguno: se sabe vacía');

      api.llamadas.clear();
      await almacen.cargarLote(api, ['1', '2', '3']);
      expect(api.llamadas, isEmpty, reason: 'ya se sabe todo');
    });

    test('un simulacro de más de 250 preguntas va en dos lotes', () async {
      final api = _ApiFalsa();
      await almacen.cargarLote(api, [for (var i = 1; i <= 260; i++) '$i']);
      expect(api.llamadas, hasLength(2));
    });

    test('lo guardado con el lote en vuelo no lo pisa la respuesta vieja', () async {
      final api = _ApiFalsa()..frenoLote = Completer<void>();
      final lote = almacen.cargarLote(api, ['1', '2']);
      almacen.apuntarGuardada('1', 'cardio', '55');
      api.frenoLote!.complete();
      await lote;
      expect(almacen.pertenenciaDe('1'), {'cardio': '55'});
      expect(almacen.pertenenciaConocida(api, '1'), isFalse, reason: 'esa se pregunta sola al abrirla');
      expect(almacen.pertenenciaConocida(api, '2'), isTrue);
    });
  });

  group('el popup', () {
    Widget app(_ApiFalsa api, {bool nuevo = true, String? excluir}) => SelectorMazosNuevo(
          activo: nuevo,
          child: MultiProvider(
            providers: [
              Provider<ApiService>.value(value: api),
              ChangeNotifierProvider(create: (_) => SavedQuestionsProvider()),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: Center(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (final q in ['1', '2', '3'])
                      SaveToDeckButton(key: Key('q$q'), questionId: q, lote: const ['1', '2', '3'], excluirMazo: excluir),
                  ]),
                ),
              ),
            ),
          ),
        );

    Future<void> abrir(WidgetTester tester, String q) async {
      await tester.tap(find.byKey(Key('q$q')));
      await tester.pumpAndSettle();
    }

    Future<void> cerrar(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await tester.pumpAndSettle();
    }

    /// Los [nombres] que se ven en el popup (lo de detrás no cuenta), de arriba abajo.
    List<String> enPantalla(WidgetTester tester, List<String> nombres) {
      Finder en(String n) => find.descendant(of: find.byType(Dialog), matching: find.text(n));
      final vistos = nombres.where((n) => en(n).evaluate().isNotEmpty).toList();
      vistos.sort((a, b) => tester.getTopLeft(en(a)).dy.compareTo(tester.getTopLeft(en(b)).dy));
      return vistos;
    }

    const nombres = ['Viejo', 'Neumo', 'Mis fallos', 'Cardio', 'Nuevo', 'Recién', 'Endocrino'];

    testWidgets('en el orden de último uso, fijo mientras está abierto y nuevo al reabrir', (tester) async {
      final api = _ApiFalsa();
      await tester.pumpWidget(app(api));
      await abrir(tester, '1');
      expect(enPantalla(tester, nombres), ['Cardio', 'Nuevo', 'Neumo', 'Viejo']);
      expect(api.llamadas, ['mazos', 'lote 1,2,3']);

      await tester.tap(find.text('Viejo'));
      await tester.pumpAndSettle();
      expect(find.text('Guardada en "Viejo"'), findsOneWidget);
      expect(enPantalla(tester, nombres), ['Cardio', 'Nuevo', 'Neumo', 'Viejo'], reason: 'no salta con el popup abierto');

      await cerrar(tester);
      api.llamadas.clear();
      await abrir(tester, '2');
      expect(enPantalla(tester, nombres), ['Viejo', 'Cardio', 'Nuevo', 'Neumo']);
      expect(api.llamadas, isEmpty, reason: 'la lista y la pertenencia de la 2 ya estaban');
      await cerrar(tester);

      // A los 10 minutos se vuelve a pedir.
      reloj = _hoy.add(const Duration(minutes: 11));
      await abrir(tester, '1');
      expect(api.llamadas, ['mazos', 'lote 1,2,3']);
      expect(find.text('QUITAR'), findsOneWidget, reason: 'la 1 está en «Viejo»');
      await cerrar(tester);
    });

    testWidgets('el lote del simulacro marca ya las demás preguntas sin abrirlas', (tester) async {
      final api = _ApiFalsa()..guardadas['2'] = {'neumo': '9'};
      await tester.pumpWidget(app(api));
      Finder marcada(String q) =>
          find.descendant(of: find.byKey(Key('q$q')), matching: find.byIcon(Icons.bookmark_added_rounded));
      expect(marcada('2'), findsNothing);

      await abrir(tester, '1');
      await cerrar(tester);
      expect(marcada('2'), findsOneWidget);
      expect(marcada('3'), findsNothing);
    });

    testWidgets('un mazo borrado en otro sitio: «ya no existe» y sale de la lista', (tester) async {
      final api = _ApiFalsa()..borrados = {'neumo'};
      await tester.pumpWidget(app(api));
      await abrir(tester, '1');
      await tester.tap(find.text('Neumo'));
      await tester.pumpAndSettle();
      expect(find.text('"Neumo" ya no existe'), findsOneWidget);
      expect(find.text('Neumo'), findsNothing);
      expect(almacen.listaAlDia(api), isFalse, reason: 'la próxima apertura la vuelve a pedir');
      await tester.pump(const Duration(seconds: 3));
      await cerrar(tester);
    });

    testWidgets('crear un mazo lo pone arriba y guarda la pregunta dentro, sin pedir la lista', (tester) async {
      final api = _ApiFalsa();
      await tester.pumpWidget(app(api));
      await abrir(tester, '1');
      api.llamadas.clear();
      await tester.tap(find.text('NUEVO MAZO'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Endocrino');
      await tester.tap(find.byIcon(Icons.keyboard_return_rounded));
      await tester.pumpAndSettle();
      expect(api.llamadas, ['crear Endocrino', 'guardar m5']);
      expect(enPantalla(tester, nombres).first, 'Endocrino');
      expect(find.text('Guardada en "Endocrino"'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await cerrar(tester);

      api.llamadas.clear();
      await abrir(tester, '2');
      expect(enPantalla(tester, nombres).first, 'Endocrino');
      expect(api.llamadas, isEmpty);
      await cerrar(tester);
    });

    testWidgets('sin los endpoints nuevos en el servidor, el popup sale como siempre', (tester) async {
      final api = _ApiFalsa()..sinEndpointsNuevos = true;
      await tester.pumpWidget(app(api));
      await abrir(tester, '1');
      expect(api.llamadas, contains('mazos con 1'));
      expect(enPantalla(tester, nombres), ['Viejo', 'Neumo', 'Cardio', 'Nuevo']);
      expect(find.text('No se pudieron cargar tus mazos.'), findsNothing);
      await cerrar(tester);
    });

    testWidgets('apagado (fuera de Seda) es lo de siempre: orden de la galería y todo en cada apertura', (tester) async {
      final api = _ApiFalsa();
      await tester.pumpWidget(app(api, nuevo: false));
      await abrir(tester, '1');
      expect(enPantalla(tester, nombres), ['Viejo', 'Neumo', 'Cardio', 'Nuevo']);
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await cerrar(tester);
      await abrir(tester, '1');
      expect(enPantalla(tester, nombres), ['Viejo', 'Neumo', 'Cardio', 'Nuevo']);
      expect(api.llamadas, ['mazos con 1', 'guardar nuevo', 'mazos con 1']);
      await cerrar(tester);
    });

    testWidgets('un mazo excluido (el que se estudia) no se ofrece ni cuenta como guardada', (tester) async {
      final api = _ApiFalsa()..guardadas['1'] = {'cardio': '9'};
      await tester.pumpWidget(app(api, excluir: 'cardio'));
      await abrir(tester, '1');
      expect(enPantalla(tester, nombres), ['Nuevo', 'Neumo', 'Viejo']);
      expect(find.text('QUITAR'), findsNothing);
      await cerrar(tester);
      expect(
        find.descendant(of: find.byKey(const Key('q1')), matching: find.byIcon(Icons.bookmark_added_rounded)),
        findsNothing,
      );
      expect(find.byTooltip('Guardar en otro mazo'), findsWidgets);
    });

    group('al estudiar un mazo', () {
      Widget estudio(_ApiFalsa api, {required bool nuevo}) => SelectorMazosNuevo(
            activo: nuevo,
            child: MultiProvider(
              providers: [
                Provider<ApiService>.value(value: api),
                Provider<ReportesApi>.value(value: ReportesApi(token: () async => '', baseUrl: 'https://api.test')),
                ChangeNotifierProvider(create: (_) => SavedQuestionsProvider()),
              ],
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: DeckStudyScreen(
                  deck: _mazo('cardio', 'Cardio', creado: _hoy),
                  options: const DeckStudyOptions(limit: 10),
                ),
              ),
            ),
          );

      testWidgets('en Seda se guarda en OTROS mazos sin salir del estudio', (tester) async {
        final api = _ApiFalsa()..guardadas['4265'] = {'cardio': '11'};
        await tester.pumpWidget(estudio(api, nuevo: true));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Guardar en otro mazo'), findsOneWidget);
        await tester.tap(find.byTooltip('Guardar en otro mazo'));
        await tester.pumpAndSettle();
        expect(enPantalla(tester, nombres), ['Nuevo', 'Neumo', 'Viejo'], reason: 'el que se estudia no sale');
        await tester.tap(find.text('Neumo'));
        await tester.pumpAndSettle();
        expect(find.text('Guardada en "Neumo"'), findsOneWidget);
        expect(api.guardadas['4265'], containsPair('neumo', isNotNull));
        await tester.pump(const Duration(seconds: 3));
        await tester.tap(find.byIcon(Icons.close_rounded).first);
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.bookmark_added_rounded), findsOneWidget, reason: 'ya está en otro mazo');
        expect(tester.takeException(), isNull);
      });

      testWidgets('fuera de Seda el estudio no cambia: sin el botón', (tester) async {
        await tester.pumpWidget(estudio(_ApiFalsa(), nuevo: false));
        await tester.pumpAndSettle();
        expect(find.byType(SaveToDeckButton), findsNothing);
        expect(find.byIcon(Icons.report_outlined), findsOneWidget);
      });
    });

    group('el buscador', () {
      const muchosNombres = [
        'Pediatría', 'Neumología', 'Infecciosas', 'Cardiología', 'Digestivo', 'Nefrología', 'Endocrino',
        'Hematología', 'Reumatología', 'Repaso del finde', 'Oftalmo',
      ];
      Finder campo() => find.byKey(const ValueKey('buscar-mazo'));
      String escrito(WidgetTester tester) => tester.widget<TextField>(campo()).controller!.text;

      /// Diez mazos; «Cardiología» es el último usado.
      _ApiFalsa conMuchos() => _ApiFalsa()
        ..mazos = [
          for (final (i, (nombre, horas)) in const [
            ('Pediatría', 400), ('Neumología', 168), ('Infecciosas', 300), ('Cardiología', 2), ('Digestivo', 500),
            ('Nefrología', 72), ('Endocrino', 600), ('Hematología', 240), ('Reumatología', 700), ('Repaso del finde', 20),
          ].indexed)
            _mazo('d$i', nombre,
                creado: _hoy.subtract(const Duration(days: 365)), guardado: _hoy.subtract(Duration(hours: horas))),
        ];

      testWidgets('con menos de 8 mazos no sale: se queda «Nuevo mazo»', (tester) async {
        await tester.pumpWidget(app(_ApiFalsa()));
        await abrir(tester, '1');
        expect(campo(), findsNothing);
        expect(find.text('NUEVO MAZO'), findsOneWidget);
        await cerrar(tester);
      });

      testWidgets('con 8 o más sustituye a «Nuevo mazo», sin sacar el teclado', (tester) async {
        await tester.pumpWidget(app(conMuchos()));
        await abrir(tester, '1');
        expect(campo(), findsOneWidget);
        expect(find.text('NUEVO MAZO'), findsNothing);
        expect(tester.testTextInput.hasAnyClients, isFalse, reason: 'el teclado taparía la lista');
        await cerrar(tester);
      });

      testWidgets('apagado (fuera de Seda) no sale aunque haya muchos', (tester) async {
        await tester.pumpWidget(app(conMuchos(), nuevo: false));
        await abrir(tester, '1');
        expect(campo(), findsNothing);
        await cerrar(tester);
      });

      testWidgets('filtra sin tildes ni mayúsculas, en el orden de último uso, y lo escrito se queda al guardar',
          (tester) async {
        final api = conMuchos();
        await tester.pumpWidget(app(api));
        await abrir(tester, '1');
        final antes = tester.getTopLeft(campo());
        await tester.enterText(campo(), 'LOGIA');
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(campo()), antes, reason: 'el campo no se mueve al filtrar');
        expect(enPantalla(tester, muchosNombres), ['Cardiología', 'Nefrología', 'Neumología', 'Hematología', 'Reumatología']);
        // Ninguno se llama «LOGIA»: crearlo se ofrece, pero al final, debajo de lo que coincide.
        expect(tester.getTopLeft(find.text('Crear «LOGIA»')).dy, greaterThan(tester.getTopLeft(find.text('Reumatología')).dy));

        await tester.tap(find.text('Neumología'));
        await tester.pumpAndSettle();
        expect(find.text('Guardada en "Neumología"'), findsOneWidget);
        expect(escrito(tester), 'LOGIA', reason: 'para guardar en otro sin volver a escribir');
        expect(enPantalla(tester, muchosNombres).first, 'Cardiología', reason: 'tampoco se reordena buscando');

        await tester.tap(find.byIcon(Icons.cancel_rounded));
        await tester.pumpAndSettle();
        expect(escrito(tester), isEmpty);
        expect(find.text('Repaso del finde'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        await cerrar(tester);
      });

      testWidgets('si no existe, «Crear» lo crea arriba con la pregunta dentro', (tester) async {
        final api = conMuchos();
        await tester.pumpWidget(app(api));
        await abrir(tester, '1');
        api.llamadas.clear();
        await tester.enterText(campo(), 'Oftalmo');
        await tester.pumpAndSettle();
        expect(find.text('Crear «Oftalmo»'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('crear-mazo')));
        await tester.pumpAndSettle();
        expect(api.llamadas, ['crear Oftalmo', 'guardar m10']);
        expect(escrito(tester), isEmpty);
        expect(enPantalla(tester, muchosNombres).first, 'Oftalmo');
        expect(find.text('Guardada en "Oftalmo"'), findsOneWidget);
        expect(tester.testTextInput.hasAnyClients, isFalse, reason: 'el teclado se va al crear');
        await tester.pump(const Duration(seconds: 3));
        await cerrar(tester);
      });

      testWidgets('no ofrece crear uno que ya existe (sin tildes) ni con menos de 3 letras', (tester) async {
        await tester.pumpWidget(app(conMuchos()));
        await abrir(tester, '1');
        await tester.enterText(campo(), 'cardiologia');
        await tester.pumpAndSettle();
        expect(find.text('Cardiología'), findsOneWidget);
        expect(find.textContaining('Crear «'), findsNothing);

        await tester.enterText(campo(), 'zz');
        await tester.pumpAndSettle();
        expect(find.text('Ningún mazo con «zz».'), findsOneWidget);
        expect(find.textContaining('Crear «'), findsNothing);
        await cerrar(tester);
      });

      testWidgets('Intro crea solo cuando no hay ningún mazo que coincida', (tester) async {
        final api = conMuchos();
        await tester.pumpWidget(app(api));
        await abrir(tester, '1');
        api.llamadas.clear();
        await tester.enterText(campo(), 'neumo');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(api.llamadas, isEmpty, reason: 'nunca guarda en un mazo sin tocarlo');

        await tester.enterText(campo(), 'Oftalmo');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(api.llamadas, ['crear Oftalmo', 'guardar m10']);
        await tester.pump(const Duration(seconds: 3));
        await cerrar(tester);
      });

      testWidgets('lo escrito no pasa de 60 letras', (tester) async {
        await tester.pumpWidget(app(conMuchos()));
        await abrir(tester, '1');
        await tester.enterText(campo(), 'x' * 80);
        await tester.pumpAndSettle();
        expect(escrito(tester), hasLength(maxNombreMazo));
        await cerrar(tester);
      });

      testWidgets('con el teclado abierto a 360×640 no se desborda y se ven al menos 3 mazos', (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(app(conMuchos()));
        await abrir(tester, '1');
        await tester.tap(campo());
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final visibles = muchosNombres.where((n) {
          final f = find.text(n);
          return f.evaluate().isNotEmpty && tester.getRect(f).bottom <= 640 - 300;
        });
        expect(visibles.length, greaterThanOrEqualTo(3), reason: 'se ven: ${visibles.join(', ')}');
        expect(tester.getRect(campo()).bottom, lessThanOrEqualTo(640 - 300));
        await cerrar(tester);
      });
    });
  });
  group('captura', () {
    final carpeta = Platform.environment['CAPTURAS_SELECTOR'];
    setUpAll(cargarFuentes);

    // Una cuenta de verdad: en la galería, por orden de creación; «Infecciosas» es donde se guardó
    // hace un rato (y donde ya está la pregunta), y «Repaso del finde» se creó ayer.
    List<Deck> cuenta() => [
          _mazo('ped', 'Pediatría', creado: _hoy.subtract(const Duration(days: 200)), guardado: _hoy.subtract(const Duration(days: 30)), color: 'sage'),
          _mazo('neu', 'Neumología', creado: _hoy.subtract(const Duration(days: 150)), guardado: _hoy.subtract(const Duration(days: 7)), color: 'slate'),
          _mazo('car', 'Cardiología', creado: _hoy.subtract(const Duration(days: 120)), guardado: _hoy.subtract(const Duration(days: 3)), color: 'ember'),
          _mazo('inf', 'Infecciosas MIR', creado: _hoy.subtract(const Duration(days: 90)), guardado: _hoy.subtract(const Duration(hours: 2)), color: 'violet'),
          _mazo('rep', 'Repaso del finde', creado: _hoy.subtract(const Duration(days: 1)), color: 'apricot'),
        ];

    for (final nuevo in [false, true]) {
      testWidgets('captura ${nuevo ? 'seda' : 'antes'}', skip: carpeta == null, (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final api = _ApiFalsa()
          ..mazos = cuenta()
          ..guardadas['7'] = {'inf': '9'};
        await tester.pumpWidget(SelectorMazosNuevo(
          activo: nuevo,
          child: MultiProvider(
            providers: [
              Provider<ApiService>.value(value: api),
              ChangeNotifierProvider(create: (_) => SavedQuestionsProvider()),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              home: const Scaffold(
                backgroundColor: AppColors.background,
                body: Center(child: SaveToDeckButton(key: Key('q7'), questionId: '7')),
              ),
            ),
          ),
        ));
        await tester.tap(find.byKey(const Key('q7')));
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(Uri.file('$carpeta/selector_${nuevo ? 'seda' : 'antes'}.png')),
        );
      });
    }

    // El buscador, con diez mazos: recién abierto, buscando «logia» y escribiendo uno que no existe.
    const colores = ['sage', 'slate', 'ember', 'violet', 'apricot', 'inferno'];
    for (final (estado, texto) in const [('abierto', ''), ('filtro', 'logia'), ('crear', 'Oftalmología pediátrica')]) {
      testWidgets('captura buscador $estado', skip: carpeta == null, (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final api = _ApiFalsa()
          ..mazos = [
            for (final (i, (nombre, horas)) in const [
              ('Pediatría', 400), ('Neumología', 168), ('Infecciosas MIR', 2), ('Cardiología', 30), ('Digestivo', 500),
              ('Nefrología', 72), ('Endocrino', 600), ('Hematología', 240), ('Reumatología', 700), ('Repaso del finde', 20),
            ].indexed)
              _mazo('d$i', nombre,
                  creado: _hoy.subtract(const Duration(days: 365)),
                  guardado: _hoy.subtract(Duration(hours: horas)),
                  color: colores[i % colores.length]),
          ]
          ..guardadas['7'] = {'d2': '9'};
        await tester.pumpWidget(SelectorMazosNuevo(
          activo: true,
          child: MultiProvider(
            providers: [
              Provider<ApiService>.value(value: api),
              ChangeNotifierProvider(create: (_) => SavedQuestionsProvider()),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              home: const Scaffold(
                backgroundColor: AppColors.background,
                body: Center(child: SaveToDeckButton(key: Key('q7'), questionId: '7')),
              ),
            ),
          ),
        ));
        await tester.tap(find.byKey(const Key('q7')));
        await tester.pumpAndSettle();
        if (texto.isNotEmpty) {
          await tester.enterText(find.byKey(const ValueKey('buscar-mazo')), texto);
          await tester.pumpAndSettle();
          // Sin el cursor parpadeando en la foto.
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
        }
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(Uri.file('$carpeta/buscador_$estado.png')),
        );
      });
    }
  });
}
