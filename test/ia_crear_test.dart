// «Crear con IA» desde un documento (mapas y flashcards): la lógica pura (lib/core/models/ia_crear.dart).

import 'package:flutter_test/flutter_test.dart';
import 'package:mirdaily_app/core/models/ia.dart';
import 'package:mirdaily_app/core/models/ia_crear.dart';
import 'package:mirdaily_app/core/services/carpetas.dart';

Extraido _doc({List<Marcador>? marcadores, int paginas = 6, String unidad = 'página'}) => Extraido(
      titulo: 'Anestesia',
      secciones: [for (var i = 0; i < paginas; i++) Seccion(texto: 'Texto de la página ${i + 1} ${'x' * 990}', pagina: i + 1)],
      paginas: paginas,
      tablas: 0,
      unidad: unidad,
      caracteres: paginas * 1000,
      avisos: const [],
      truncado: false,
      marcadores: marcadores,
    );

void main() {
  group('índice local', () {
    test('con marcadores: rangos hasta el siguiente de su nivel y «Inicio» delante', () {
      final idx = indiceLocal(_doc(marcadores: const [
        Marcador(titulo: 'Tema 1', pagina: 2, nivel: 1),
        Marcador(titulo: '1.1 Fármacos', pagina: 3, nivel: 2),
        Marcador(titulo: 'Tema 2', pagina: 5, nivel: 1),
      ]));
      expect(idx.map((e) => e.titulo), ['Inicio', 'Tema 1', '1.1 Fármacos', 'Tema 2']);
      expect([for (final e in idx) (e.desde, e.hasta)], [(0, 0), (1, 3), (2, 3), (4, 5)]);
      expect(idx[2].nivel, 2);
    });

    test('sin marcadores ni títulos: una entrada por página', () {
      final idx = indiceLocal(_doc(paginas: 3));
      expect(idx.length, 3);
      expect(idx.first.titulo, startsWith('Página 1 · '));
      expect(rangoLabel(idx[1], 'página'), 'pág. 2');
    });

    test('marcar un tema marca su rango; a medias sale «parte»', () {
      const e = EntradaIndice(key: 'k', titulo: 'T', nivel: 1, desde: 1, hasta: 3);
      expect(estadoEntrada(e, {}), EstadoEntrada.nada);
      expect(estadoEntrada(e, {2}), EstadoEntrada.parte);
      final todo = alternarEntrada(e, {2});
      expect(todo, {1, 2, 3});
      expect(alternarEntrada(e, todo), isEmpty);
    });
  });

  test('resumen de la selección: caracteres y páginas distintas', () {
    final x = _doc(paginas: 4);
    final s = resumenSeleccion(x.secciones, {0, 2});
    expect(s.elegidas.length, 2);
    expect(s.paginas, 2);
    expect(s.caracteres, x.secciones[0].texto.length + x.secciones[2].texto.length);
  });

  group('tema a tema', () {
    final x = _doc(paginas: 6);
    const temas = [
      TemaIndice(titulo: 'Anestesia general', desde: 0, hasta: 2, chars: 0, apartados: [ApartadoIndice(titulo: 'Inducción', desde: 1)]),
      TemaIndice(titulo: 'Regional', desde: 3, hasta: 5, chars: 0, apartados: []),
    ];

    test('solo viaja lo marcado dentro de cada tema, con los rangos rehechos', () {
      final env = temasParaEnviar(x.secciones, {1, 2, 4}, temas);
      expect(env.secciones.length, 3);
      expect([for (final t in env.temas) (t.titulo, t.desde, t.hasta)], [('Anestesia general', 0, 1), ('Regional', 2, 2)]);
    });

    test('entradas de los temas con sus apartados', () {
      final e = entradasDeTemas(temas, x.secciones);
      expect(e.map((z) => (z.titulo, z.nivel, z.desde, z.hasta)), [('Anestesia general', 1, 0, 2), ('Inducción', 2, 1, 2), ('Regional', 1, 3, 5)]);
    });

    test('lo que se cobra: un tema sin texto no paga su fijo', () {
      final secciones = [const Seccion(texto: 'corto'), Seccion(texto: 'a' * 500), Seccion(texto: 'b' * 300)];
      final c = caracteresLibro(secciones, const [(titulo: 'vacío', desde: 0, hasta: 0), (titulo: 'lleno', desde: 1, hasta: 2)]);
      expect(c.llamadas, 1);
      expect(c.caracteres, 800);
    });

    test('un mapa grande: cada tema plegado bajo una raíz, sin chocar los ids', () {
      final doc = unirTemas('Libro', [
        (titulo: 'Tema A', doc: {'version': 1, 'nodes': [{'id': 'r', 'parentId': null, 'text': 'A'}, {'id': 'n1', 'parentId': 'r', 'text': 'hoja'}]}),
        (titulo: 'Tema B', doc: {'version': 1, 'nodes': [{'id': 'r', 'parentId': null, 'text': 'B'}, {'id': 'n1', 'parentId': 'r', 'text': 'hoja'}]}),
      ]);
      final nodes = (doc['nodes'] as List).cast<Map<String, dynamic>>();
      expect(nodes.first['id'], 'libro');
      expect(nodes.map((n) => n['id']).toSet().length, nodes.length);
      expect(nodes.where((n) => n['parentId'] == 'libro').map((n) => (n['text'], n['collapsed'])), [('Tema A', true), ('Tema B', true)]);
      expect(nodes.firstWhere((n) => n['id'] == 't2-n1')['parentId'], 't2-r');
    });
  });

  test('carpeta de cada parte: su tema dentro de la asignatura si se parece', () {
    const arbol = [
      AsignaturaCatalogo(id: 1224, nombre: 'Mosaico', nombreCorto: 'Mosaico', temas: [
        TemaCatalogo(id: 1370, nombre: 'Anestesiología y cuidados críticos'),
        TemaCatalogo(id: 1371, nombre: 'Geriatría'),
      ]),
    ];
    const asig = Carpeta(subjectId: 1224);
    expect(carpetaDeParte(arbol, asig, 'Geriatría'), const Carpeta(subjectId: 1224, topicId: 1371));
    expect(carpetaDeParte(arbol, asig, 'Algo que no está'), asig);
    // Elegida a mano a nivel de tema: todo va ahí.
    const tema = Carpeta(subjectId: 1224, topicId: 1370);
    expect(carpetaDeParte(arbol, tema, 'Geriatría'), tema);
    // Sugerida a nivel de tema: cada parte busca el suyo.
    expect(baseParaPartes(tema, sugerida: true), asig);
  });

  group('flashcards', () {
    test('saneado: descarta las que no valen y conserva lo dudoso y el fragmento', () {
      final t = sanitizeTarjetas([
        {'tema': 'Hipertermia maligna', 'nivel': 2, 'pregunta': '¿Fármaco de elección?', 'respuesta': 'Dantroleno', 'ia': {'pagina': 3, 'dudoso': 'anclaje', 'fragmento': 'El dantroleno…'}},
        {'tema': 'X', 'nivel': 5, 'pregunta': 'p', 'respuesta': 'r'},
        {'tema': '', 'nivel': 1, 'pregunta': '  ', 'respuesta': 'r'},
        {'nivel': 1, 'pregunta': 'Sin tema', 'respuesta': 'General'},
      ]);
      expect(t.length, 2);
      expect(t.first.dudosa, isTrue);
      expect(t.first.ia?.pagina, 3);
      expect(t.last.tema, 'General');
    });

    test('para guardar: anverso, reverso, tema, nivel y origen', () {
      final g = paraGuardar(sanitizeTarjetas([
        {'tema': 'Hipertermia', 'nivel': 2, 'pregunta': 'P', 'respuesta': 'R', 'ia': {'pagina': 3, 'fragmento': 'trozo'}},
        {'tema': 'Hipertermia', 'nivel': 1, 'pregunta': 'P2', 'respuesta': 'R2', 'ia': {'diapositiva': 7}},
      ]), nombre: 'Tema_1.pdf', unidad: 'pagina');
      expect(g.first, {
        'front': 'P',
        'back': 'R',
        'topic': 'Hipertermia',
        'level': 2,
        'source': {'name': 'Tema_1.pdf', 'page': 3, 'unit': 'pagina', 'snippet': 'trozo'},
      });
      expect((g.last['source'] as Map)['unit'], 'diapositiva');
    });

    test('nombre de grupo: el servidor pide 3 letras', () {
      expect(nombreDeGrupo('Ab'), 'Ab (IA)');
      expect(nombreDeGrupo('  Anestesia  '), 'Anestesia');
      expect(nombreDeGrupo('x' * 100).length, 80);
    });

    test('estimación de tarjetas crece con la densidad', () {
      final p = tarjetasAprox(40000, 'pocas', 4);
      final n = tarjetasAprox(40000, 'normal', 4);
      final m = tarjetasAprox(40000, 'muchas', 4);
      expect(p < n && n < m, isTrue);
      expect(tarjetasAprox(0, 'normal', 1), 6);
    });
  });

  test('claves de la tarifa, como el servidor', () {
    expect(claveMapa('esquema', false), 'mapa:esquema');
    expect(claveMapa('detalle', true), 'mapa:detalle+tablas');
    expect(claveFlashcards('documento'), 'flashcards:documento');
  });

  test('estado del servidor', () {
    final e = EstadoCrearIa.fromJson({
      'disponible': true,
      'opciones': {'tablas': true, 'libro': true},
      'limites': {'maxChars': 120000, 'maxPaginas': 60, 'maxCharsLibro': 900000, 'maxTemas': 40},
      'niveles': [1, 2, 3, 4],
    });
    expect((e.maxChars, e.maxPaginas, e.maxCharsLibro, e.tablas, e.libro), (120000, 60, 900000, true, true));
    expect(cabeEntero(_doc(paginas: 6), e), isTrue);
  });
}
