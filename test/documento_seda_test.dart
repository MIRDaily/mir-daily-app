// «Del documento a…» (la D): un documento, las tres herramientas elegidas y la cola de punta a punta con
// un servidor simulado. Las generaciones van de una en una (el servidor no deja dos a la vez) y cada
// resultado se guarda y se archiva en la carpeta común. Las animaciones van en bucle: nada de pumpAndSettle.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirdaily_app/core/models/ia.dart';
import 'package:mirdaily_app/core/models/models.dart' show FlashDeck;
import 'package:mirdaily_app/core/services/api_service.dart';
import 'package:mirdaily_app/core/services/auth_service.dart';
import 'package:mirdaily_app/core/services/carpetas.dart';
import 'package:mirdaily_app/core/services/creditos_ia_service.dart';
import 'package:mirdaily_app/core/services/ia_service.dart';
import 'package:mirdaily_app/core/services/mapas_api.dart';
import 'package:mirdaily_app/features/resumenes/resumenes_api.dart';
import 'package:mirdaily_app/features/resumenes/resumenes_ia.dart';
import 'package:mirdaily_app/shared/ia/crear/crear_base.dart';
import 'package:mirdaily_app/variantes/d_seda/documento/documento_seda.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api extends ApiService {
  _Api() : super(AuthService());
  final grupos = <String>[];

  @override
  Future<List<FlashDeck>> getFlashDecks() async => const [];

  @override
  Future<String> crearGrupoFlash(String name) async {
    grupos.add(name);
    return 'deck-1';
  }

  @override
  Future<({int creadas, int repetidas, List<({String itemId, String flashcardId, String front})> tarjetas})> guardarTarjetasBulk(
    String deckId,
    List<Map<String, dynamic>> cards, {
    bool aiGenerated = true,
    void Function(int hechas, int total)? onProgreso,
  }) async =>
      (creadas: cards.length, repetidas: 0, tarjetas: [for (var i = 0; i < cards.length; i++) (itemId: '${100 + i}', flashcardId: 'f$i', front: cards[i]['front'] as String)]);
}

http.Response _ndjson(List<Map<String, dynamic>> eventos) =>
    http.Response(eventos.map(jsonEncode).join('\n'), 200, headers: {'content-type': 'application/x-ndjson; charset=utf-8'});

http.Response _json(Object o, [int s = 200]) => http.Response(jsonEncode(o), s, headers: {'content-type': 'application/json; charset=utf-8'});

DocumentoLeido _documento() {
  final secciones = [for (var i = 0; i < 3; i++) Seccion(texto: 'Hipertermia maligna, página ${i + 1}. ${'Dantroleno y succinilcolina. ' * 40}', pagina: i + 1)];
  return DocumentoLeido(
    nombre: 'Tema_1.pdf',
    hash: 'abc',
    extraido: Extraido(
      titulo: 'Hipertermia maligna',
      secciones: secciones,
      paginas: 3,
      tablas: 0,
      unidad: 'página',
      caracteres: secciones.fold(0, (n, s) => n + s.texto.length),
      avisos: const [],
      truncado: false,
    ),
    titulo: 'Hipertermia maligna',
    sel: {0, 1, 2},
  );
}

CreditosIa _creditos() => CreditosIa(CreditosApi(
      token: () async => 'T',
      baseUrl: 'https://api.test',
      client: MockClient((req) async => switch (req.url.path) {
            '/api/ia/tarifa' => _json({
                'version': 3,
                'claves': {
                  'mapa:esquema': {'fijo': 2, 'por_mil': 0.1},
                  'flashcards:documento': {'fijo': 2, 'por_mil': 0.1},
                  'resumenes:resumen': {'fijo': 2, 'por_mil': 0.1},
                },
              }),
            _ => _json({'plan': 'mensual', 'estado': 'activo', 'puede_usar': true, 'total': 900, 'bolsas': []}),
          }),
    ));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('las tres, en cola: mapa, flashcards y resumen guardados y archivados', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final peticiones = <http.Request>[];
    final cliente = MockClient((req) async {
      peticiones.add(req);
      final p = req.url.path;
      if (p.endsWith('/estado')) return _json({'disponible': true, 'opciones': {'libro': true}, 'limites': {'maxChars': 120000, 'maxPaginas': 60}});
      if (p == '/api/admin/mapas-ia') {
        return _ndjson([
          {'tipo': 'fase', 'fase': 'estructura'},
          {'tipo': 'rama', 'parte': 0, 'd': 1, 't': 'Clínica'},
          {
            'tipo': 'fin',
            'titulo': 'Hipertermia maligna',
            'doc': {
              'version': 1,
              'nodes': [
                {'id': 'r', 'parentId': null, 'text': 'HM'},
                {'id': 'a', 'parentId': 'r', 'text': 'Clínica'},
                {'id': 'b', 'parentId': 'a', 'text': 'Rigidez'},
              ],
            },
            'stats': {'nodos': 3},
          },
        ]);
      }
      if (p == '/api/admin/flashcards-ia') {
        return _ndjson([
          {'tipo': 'fase', 'fase': 'tarjetas'},
          {
            'tipo': 'fin',
            'titulo': 'Hipertermia maligna',
            'tarjetas': [
              {'tema': 'HM', 'nivel': 1, 'pregunta': '¿Fármaco?', 'respuesta': 'Dantroleno'},
              {'tema': 'HM', 'nivel': 4, 'pregunta': '¿Gen?', 'respuesta': 'RYR1', 'ia': {'dudoso': 'anclaje'}},
            ],
          },
        ]);
      }
      if (p == '/api/admin/resumenes-ia') {
        return _ndjson([
          {'tipo': 'fase', 'fase': 'parrafos'},
          {
            'tipo': 'fin',
            'titulo': 'Hipertermia maligna',
            'parrafos': [
              {'tema': 'HM', 'texto': 'El dantroleno se da a 2,5 mg/kg.', 'huecos': [{'i': 3, 'f': 13, 'n': 1}]},
            ],
          },
        ]);
      }
      if (p == '/rest/v1/mind_maps') return _json([{'id': 'mapa-1'}], 201);
      if (p == '/api/resumenes' && req.method == 'POST') return _json({'grupo': {'id': 'g1', 'name': 'Hipertermia maligna'}}, 201);
      if (p == '/api/resumenes/g1/parrafos-ia') return _json({'creados': 1, 'duplicados': 0, 'parecidos': 0}, 201);
      if (p == '/api/carpetas/arbol') {
        return _json({
          'asignaturas': [
            {'id': 1224, 'nombre': 'Mosaico', 'nombreCorto': 'Mosaico', 'temas': [{'id': 1370, 'nombre': 'Hipertermia maligna'}]},
          ],
        });
      }
      if (p == '/api/carpetas' && req.method == 'PATCH') return _json({'movidos': 1});
      return _json({}, 404);
    });
    final ia = IaService(token: () async => 'T', baseUrl: 'https://api.test', client: cliente);
    final api = _Api();
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<ApiService>.value(value: api),
        Provider<IaService>.value(value: ia),
        Provider<ResumenesIa>.value(value: ResumenesIa(ia)),
        Provider<ResumenesApi>.value(value: ResumenesApi(token: () async => 'T', baseUrl: 'https://api.test', client: cliente)),
        Provider<CarpetasApi>.value(value: CarpetasApi(token: () async => 'T', baseUrl: 'https://api.test', client: cliente)),
        Provider<MapasApi>.value(value: MapasApi(token: () async => 'T', supabaseUrl: 'https://sb.test', anonKey: 'A', client: cliente)),
        ChangeNotifierProvider<CreditosIa>.value(value: _creditos()),
      ],
      child: MaterialApp(home: DocumentoSedaScreen(inicial: _documento())),
    ));
    Future<void> avanzar([int n = 8]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await avanzar();
    expect(find.text('¿Qué hacemos con él?'), findsOneWidget);
    expect(find.text('Elige qué crear'), findsOneWidget);

    // Cada una, al elegirla, abre sus ajustes.
    for (final (t, ajuste) in [('Mapa mental', 'Esquemático'), ('Flashcards', 'Demencial'), ('Resumen activo', 'Pocos párrafos')]) {
      await tester.ensureVisible(find.text(t));
      await tester.tap(find.text(t));
      await avanzar(2);
      expect(find.text(ajuste), findsOneWidget);
    }
    expect(find.text('Crear las tres'), findsOneWidget);

    await tester.tap(find.text('Crear las tres'));
    await avanzar(16);

    expect(find.text('Listo'), findsOneWidget);
    expect(find.text('Un mapa · 3 nodos'), findsOneWidget);
    expect(find.text('2 flashcards'), findsWidgets); // también en el subtítulo
    expect(find.text('1 párrafo'), findsWidgets);
    expect(find.text('Revisar 1 dudosa'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // De una en una y en este orden.
    final ia3 = peticiones.where((r) => r.url.path.startsWith('/api/admin/') && r.method == 'POST').map((r) => r.url.path).toList();
    expect(ia3, ['/api/admin/mapas-ia', '/api/admin/flashcards-ia', '/api/admin/resumenes-ia']);
    expect(jsonDecode(peticiones.firstWhere((r) => r.url.path == '/api/admin/flashcards-ia').body)['creditosAnunciados'], isA<int>());

    // Todo, a la carpeta sugerida (un tema que se llama como el documento).
    final movidos = [for (final r in peticiones.where((r) => r.url.path == '/api/carpetas' && r.method == 'PATCH')) jsonDecode(r.body) as Map];
    expect(movidos.map((m) => m['tipo']), ['mapa', 'flashcards', 'resumenes']);
    expect(movidos.every((m) => m['subjectId'] == 1224 && m['topicId'] == 1370), isTrue);
    expect(api.grupos, ['Hipertermia maligna']);
  });

  testWidgets('si una falla, las demás siguen y la fallida se puede reintentar', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var intentosMapa = 0;
    final cliente = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/estado')) return _json({'disponible': true, 'limites': {'maxChars': 120000, 'maxPaginas': 60}});
      if (p == '/api/admin/mapas-ia') {
        intentosMapa++;
        if (intentosMapa == 1) return _json({'error': 'El modelo no respondió'}, 502);
        return _ndjson([
          {'tipo': 'fin', 'titulo': 'HM', 'doc': {'version': 1, 'nodes': [{'id': 'r', 'parentId': null, 'text': 'HM'}]}, 'stats': {'nodos': 1}},
        ]);
      }
      if (p == '/api/admin/flashcards-ia') {
        return _ndjson([
          {'tipo': 'fin', 'titulo': 'HM', 'tarjetas': [{'tema': 'HM', 'nivel': 1, 'pregunta': '¿Fármaco?', 'respuesta': 'Dantroleno'}]},
        ]);
      }
      if (p == '/rest/v1/mind_maps') return _json([{'id': 'mapa-1'}], 201);
      if (p == '/api/carpetas/arbol') return _json({'asignaturas': []});
      return _json({}, 404);
    });
    final ia = IaService(token: () async => 'T', baseUrl: 'https://api.test', client: cliente);
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<ApiService>.value(value: _Api()),
        Provider<IaService>.value(value: ia),
        Provider<ResumenesIa>.value(value: ResumenesIa(ia)),
        Provider<ResumenesApi>.value(value: ResumenesApi(token: () async => 'T', baseUrl: 'https://api.test', client: cliente)),
        Provider<CarpetasApi>.value(value: CarpetasApi(token: () async => 'T', baseUrl: 'https://api.test', client: cliente)),
        Provider<MapasApi>.value(value: MapasApi(token: () async => 'T', supabaseUrl: 'https://sb.test', anonKey: 'A', client: cliente)),
        ChangeNotifierProvider<CreditosIa>.value(value: _creditos()),
      ],
      child: MaterialApp(home: DocumentoSedaScreen(inicial: _documento())),
    ));
    Future<void> avanzar([int n = 8]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await avanzar();
    for (final t in ['Mapa mental', 'Flashcards']) {
      await tester.ensureVisible(find.text(t));
      await tester.tap(find.text(t));
      await avanzar(2);
    }
    await tester.tap(find.text('Crear mapa y flashcards'));
    await avanzar(14);

    expect(find.text('Listo'), findsOneWidget);
    expect(find.text('El modelo no respondió'), findsOneWidget);
    expect(find.text('1 flashcard'), findsWidgets);

    await tester.tap(find.text('Reintentar'));
    await avanzar(14);
    expect(find.text('Un mapa · 1 nodos'), findsOneWidget);
    expect(intentosMapa, 2);
    expect(tester.takeException(), isNull);
  });
}
