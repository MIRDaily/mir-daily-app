// «Crear con IA» desde un documento: las pantallas de punta a punta con un servidor simulado.
//  - Mapa: generar en streaming → se guarda el árbol validado en mind_maps → a su carpeta → «Abrir el mapa».
//  - Flashcards: generar → se guardan DIRECTAMENTE en un grupo nuevo (sin vista previa) → a su carpeta →
//    «Revisar las dudosas» y quitar una.
// Las animaciones van en bucle: nada de pumpAndSettle.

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
import 'package:mirdaily_app/features/flashcards/crear_flashcards_ia_screen.dart';
import 'package:mirdaily_app/features/mapas/crear_mapa_ia_screen.dart';
import 'package:mirdaily_app/shared/ia/crear/crear_base.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api extends ApiService {
  _Api() : super(AuthService());
  final grupos = <String>[];
  final guardadas = <Map<String, dynamic>>[];
  final borradas = <int>[];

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
  }) async {
    guardadas.addAll(cards);
    return (
      creadas: cards.length,
      repetidas: 0,
      tarjetas: [for (var i = 0; i < cards.length; i++) (itemId: '${100 + i}', flashcardId: 'f$i', front: cards[i]['front'] as String)],
    );
  }

  @override
  Future<void> deleteFlashcard({required String deckId, required int itemId}) async => borradas.add(itemId);
}

String _ndjson(List<Map<String, dynamic>> eventos) => eventos.map(jsonEncode).join('\n');

const _arbol = {
  'asignaturas': [
    {
      'id': 1224,
      'nombre': 'Mosaico',
      'nombreCorto': 'Mosaico',
      'temas': [
        {'id': 1370, 'nombre': 'Hipertermia maligna'},
      ],
    },
  ],
};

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
      token: () async => 'TOKEN',
      baseUrl: 'https://api.test',
      client: MockClient((req) async => switch (req.url.path) {
            '/api/ia/tarifa' => http.Response(jsonEncode({
                'version': 3,
                'claves': {
                  'mapa:esquema': {'fijo': 2, 'por_mil': 0.1},
                  'mapa:detalle': {'fijo': 3, 'por_mil': 0.2},
                  'flashcards:documento': {'fijo': 2, 'por_mil': 0.1, 'factores': {'normal': 1}},
                  'indice': {'fijo': 0, 'por_mil': 0},
                },
              }), 200),
            _ => http.Response(jsonEncode({'plan': 'mensual', 'estado': 'activo', 'puede_usar': true, 'total': 500, 'bolsas': []}), 200),
          }),
    ));

void main() {
  late List<http.Request> peticiones;

  Widget envolver(Widget pantalla, {required _Api api, required http.Client cliente, required CreditosIa creditos}) => MultiProvider(
        providers: [
          Provider<ApiService>.value(value: api),
          Provider<IaService>.value(value: IaService(token: () async => 'TOKEN', baseUrl: 'https://api.test', client: cliente)),
          Provider<CarpetasApi>.value(value: CarpetasApi(token: () async => 'TOKEN', baseUrl: 'https://api.test', client: cliente)),
          Provider<MapasApi>.value(value: MapasApi(token: () async => 'TOKEN', supabaseUrl: 'https://sb.test', anonKey: 'ANON', client: cliente)),
          ChangeNotifierProvider<CreditosIa>.value(value: creditos),
        ],
        child: MaterialApp(home: pantalla),
      );

  Future<void> avanzar(WidgetTester tester, [int veces = 8]) async {
    for (var i = 0; i < veces; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  setUp(() {
    peticiones = [];
    SharedPreferences.setMockInitialValues({});
  });

  for (final (nombre, tam) in [('móvil', const Size(360, 780)), ('tablet', const Size(1024, 768))]) {
    testWidgets('mapa en $nombre: genera, guarda el árbol, lo archiva y ofrece abrirlo', (tester) async {
      tester.view.physicalSize = tam;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final cliente = MockClient((req) async {
        peticiones.add(req);
        final p = req.url.path;
        if (p == '/api/admin/mapas-ia/estado') {
          return http.Response(jsonEncode({'disponible': true, 'opciones': {'tablas': true, 'libro': true}, 'limites': {'maxChars': 120000, 'maxPaginas': 60}}), 200);
        }
        if (p == '/api/admin/mapas-ia' && req.method == 'POST') {
          return http.Response(
            _ndjson([
              {'tipo': 'fase', 'fase': 'estructura'},
              {'tipo': 'rama', 'parte': 0, 'd': 1, 't': 'Clínica'},
              {'tipo': 'rama', 'parte': 0, 'd': 2, 't': 'Rigidez del masetero'},
              {
                'tipo': 'fin',
                'titulo': 'Hipertermia maligna',
                'doc': {
                  'version': 1,
                  'nodes': [
                    {'id': 'r', 'parentId': null, 'text': 'Hipertermia maligna'},
                    {'id': 'a', 'parentId': 'r', 'text': 'Clínica'},
                    {'id': 'b', 'parentId': 'a', 'text': 'Rigidez del masetero'},
                  ],
                },
                'stats': {'nodos': 3},
              },
            ]),
            200,
            headers: {'content-type': 'application/x-ndjson; charset=utf-8'},
          );
        }
        if (p == '/rest/v1/mind_maps' && req.method == 'POST') return http.Response(jsonEncode([{'id': 'mapa-1'}]), 201);
        if (p == '/api/carpetas/arbol') return http.Response(jsonEncode(_arbol), 200, headers: {'content-type': 'application/json; charset=utf-8'});
        if (p == '/api/carpetas' && req.method == 'PATCH') return http.Response(jsonEncode({'movidos': 1}), 200);
        return http.Response('{}', 404);
      });
      final creditos = _creditos();
      await tester.pumpWidget(envolver(CrearMapaIaScreen(inicial: _documento()), api: _Api(), cliente: cliente, creditos: creditos));
      await avanzar(tester);

      expect(find.text('Nuevo mapa mental'), findsOneWidget);
      expect(find.text('¿Cuánto detalle?'), findsOneWidget);
      expect(find.text('Esquemático'), findsOneWidget);
      expect(find.text('Añadir tablas comparativas'), findsOneWidget);
      expect(find.textContaining('Usará'), findsOneWidget);

      await tester.tap(find.text('Generar mapa'));
      await avanzar(tester, 12);

      expect(find.text('Mapa creado'), findsOneWidget);
      expect(find.text('Abrir el mapa'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final generar = peticiones.firstWhere((r) => r.url.path == '/api/admin/mapas-ia' && r.method == 'POST');
      final cuerpo = jsonDecode(generar.body) as Map<String, dynamic>;
      expect(cuerpo['modo'], 'esquema');
      expect(cuerpo['creditosAnunciados'], isA<int>());
      expect((cuerpo['secciones'] as List).length, 3);

      final insert = peticiones.firstWhere((r) => r.url.path == '/rest/v1/mind_maps');
      final fila = jsonDecode(insert.body) as Map<String, dynamic>;
      expect(fila['title'], 'Hipertermia maligna');
      expect(((fila['doc'] as Map)['nodes'] as List).length, 3);
      expect((fila['doc'] as Map)['fuente'], {'hash': 'abc', 'nombre': 'Tema_1.pdf', 'modo': 'esquema'});

      final mover = jsonDecode(peticiones.firstWhere((r) => r.url.path == '/api/carpetas' && r.method == 'PATCH').body);
      expect(mover, {'tipo': 'mapa', 'ids': ['mapa-1'], 'subjectId': 1224, 'topicId': 1370, 'origen': 'sugerencia'});
    });
  }

  testWidgets('flashcards: se guardan sin vista previa, al grupo nuevo y a su carpeta; las dudosas se revisan', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cliente = MockClient((req) async {
      peticiones.add(req);
      final p = req.url.path;
      if (p == '/api/admin/flashcards-ia/estado') {
        return http.Response(jsonEncode({'disponible': true, 'niveles': [1, 2, 3, 4], 'densidades': ['pocas', 'normal', 'muchas'], 'opciones': {'libro': true}, 'limites': {'maxChars': 120000, 'maxPaginas': 60}}), 200);
      }
      if (p == '/api/admin/flashcards-ia' && req.method == 'POST') {
        return http.Response(
          _ndjson([
            {'tipo': 'fase', 'fase': 'tarjetas'},
            {'tipo': 'rama', 'parte': 0, 'd': 1, 't': 'Hipertermia maligna'},
            {'tipo': 'rama', 'parte': 0, 'd': 2, 't': '¿Fármaco de elección?'},
            {
              'tipo': 'fin',
              'titulo': 'Hipertermia maligna',
              'tarjetas': [
                {'tema': 'Hipertermia maligna', 'nivel': 1, 'pregunta': '¿Fármaco de elección?', 'respuesta': 'Dantroleno', 'ia': {'pagina': 1}},
                {'tema': 'Hipertermia maligna', 'nivel': 2, 'pregunta': '¿Primer signo?', 'respuesta': 'Subida de EtCO2', 'ia': {'pagina': 2}},
                {'tema': 'Hipertermia maligna', 'nivel': 4, 'pregunta': '¿Herencia?', 'respuesta': 'Autosómica dominante', 'ia': {'pagina': 3, 'dudoso': 'anclaje', 'fragmento': 'RYR1…'}},
              ],
              'stats': {'tarjetas': 3, 'dudosas': 1},
            },
          ]),
          200,
          headers: {'content-type': 'application/x-ndjson; charset=utf-8'},
        );
      }
      if (p == '/api/carpetas/arbol') return http.Response(jsonEncode(_arbol), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      if (p == '/api/carpetas' && req.method == 'PATCH') return http.Response(jsonEncode({'movidos': 1}), 200);
      return http.Response('{}', 404);
    });
    final api = _Api();
    await tester.pumpWidget(envolver(CrearFlashcardsIaScreen(inicial: _documento()), api: api, cliente: cliente, creditos: _creditos()));
    await avanzar(tester);

    expect(find.text('Nuevas flashcards'), findsOneWidget);
    expect(find.text('¿Cuántas tarjetas?'), findsOneWidget);
    expect(find.text('Demencial'), findsOneWidget);

    await tester.ensureVisible(find.text('Generar flashcards'));
    await tester.tap(find.text('Generar flashcards'));
    await avanzar(tester, 12);

    expect(find.text('3 flashcards guardadas'), findsOneWidget);
    expect(api.grupos, ['Hipertermia maligna']);
    expect(api.guardadas.map((c) => c['level']), [1, 2, 4]);
    expect((api.guardadas.first['source'] as Map)['name'], 'Tema_1.pdf');
    final mover = jsonDecode(peticiones.firstWhere((r) => r.url.path == '/api/carpetas' && r.method == 'PATCH').body);
    expect(mover, {'tipo': 'flashcards', 'ids': ['deck-1'], 'subjectId': 1224, 'topicId': 1370, 'origen': 'sugerencia'});
    expect(find.textContaining('1 dudosa'), findsOneWidget);

    await tester.tap(find.text('Revisar'));
    await avanzar(tester, 4);
    expect(find.text('¿Herencia?'), findsOneWidget);
    expect(find.textContaining('RYR1'), findsOneWidget);
    await tester.tap(find.text('Quitar'));
    await avanzar(tester, 4);
    expect(api.borradas, [102]);
    expect(find.text('Todo revisado.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
