// Datos realistas para las pantallas de dentro de Studio, servidos por la red falsa de arnes.dart.
// Los usan las capturas del orden nuevo (y sus pruebas) para ver la carga como en el móvil: con
// contenido de verdad y llegando tarde.
import 'dart:convert';

import 'package:http/http.dart' as http;

http.Response _ok(Object cuerpo) => http.Response.bytes(utf8.encode(jsonEncode(cuerpo)), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

String _hace(int dias) => DateTime(2026, 11, 25).subtract(Duration(days: dias)).toIso8601String();

final List<Map<String, Object?>> mazosDePrueba = [
  {
    'id': 'sys-fallos',
    'name': 'Mis fallos',
    'system_generated': true,
    'auto_type': 'failed_global',
    'accuracy': 0.0,
    'total_reviews': 0,
    'visual_state': 'failed',
    'total_items': 37,
    'created_at': _hace(90),
  },
  for (final (i, m) in const [
    ('Cardiología · arritmias', 'Lo que siempre confundo en los ECG.', 0.82, 64, 'clean', 48),
    ('Nefro: trastornos del sodio', null, 0.64, 31, 'clean', 22),
    ('Infecciosas — antibióticos de elección y sus excepciones', 'Tabla de primera línea por foco.', 0.41, 27, 'destroyed', 71),
    ('Pediatría', null, 0.0, 3, 'perfect', 9),
    ('Repaso MIR 2025', 'Las que fallé en el simulacro de octubre.', 0.93, 120, 'perfect', 130),
  ].indexed)
    {
      'id': 'd$i',
      'name': m.$1,
      'description': m.$2,
      'system_generated': false,
      'accuracy': m.$3,
      'total_reviews': m.$4,
      'visual_state': m.$5,
      'total_items': m.$6,
      'created_at': _hace(60 - i * 9),
    },
];

const List<(int, String, String, String)> _asignaturas = [
  (1, 'Cardiología', 'Cardio', 'CA'),
  (2, 'Nefrología', 'Nefro', 'NE'),
  (3, 'Enfermedades infecciosas', 'Infecciosas', 'IN'),
  (4, 'Pediatría', 'Pediatría', 'PE'),
  (5, 'Neumología y cirugía torácica', 'Neumo', 'NM'),
  (6, 'Digestivo y cirugía general', 'Digestivo', 'DG'),
];

/// Responde a las rutas de Studio; null para lo que no conoce (la red falsa contesta 503).
http.Response? datosStudio(http.Request req) {
  final ruta = req.url.path;
  if (ruta.endsWith('/api/studio/decks')) return _ok({'decks': mazosDePrueba});
  if (ruta.endsWith('/api/simulacro/subjects')) {
    return _ok({'subjects': [for (final a in _asignaturas) {'id': a.$1, 'name': a.$2}]});
  }
  if (ruta.endsWith('/api/simulacro/topics')) {
    final ids = (req.url.queryParameters['subjects'] ?? '').split(',').map(int.tryParse).whereType<int>();
    return _ok({
      'topics': [
        for (final id in ids)
          for (var t = 1; t <= 4; t++) {'id': id * 100 + t, 'name': 'Tema $t de ${_asignaturas.firstWhere((a) => a.$1 == id).$3}', 'subject_id': id},
      ],
    });
  }
  if (ruta.endsWith('/rest/v1/mind_maps')) {
    return _ok([
      for (final (i, m) in const [
        ('Insuficiencia cardiaca', 'Cardiología', true),
        ('Trastornos del sodio y del potasio', 'Nefrología', false),
        ('Antibióticos por foco', 'Enfermedades infecciosas', false),
        ('Bronquiolitis', 'Pediatría', false),
      ].indexed)
        {'id': 'm$i', 'title': m.$1, 'subject': m.$2, 'updated_at': _hace(i * 3), 'pinned': m.$3},
    ]);
  }
  if (ruta.endsWith('/api/carpetas/arbol')) {
    return _ok({
      'asignaturas': [
        for (final a in _asignaturas)
          {
            'id': a.$1,
            'nombre': a.$2,
            'nombreCorto': a.$3,
            'sigla': a.$4,
            'temas': [for (var t = 1; t <= 4; t++) {'id': a.$1 * 100 + t, 'nombre': 'Tema $t'}],
          },
      ],
    });
  }
  if (ruta.endsWith('/api/carpetas/recuento')) {
    return _ok({
      'total': 14,
      'sinClasificar': {'mapas': 1, 'flashcards': 0, 'resumenes': 1},
      'asignaturas': [
        {'id': 1, 'mapas': 2, 'flashcards': 3, 'resumenes': 1},
        {'id': 2, 'mapas': 1, 'flashcards': 2, 'resumenes': 0},
        {'id': 3, 'mapas': 1, 'flashcards': 0, 'resumenes': 2},
      ],
    });
  }
  if (ruta.endsWith('/api/resumenes')) {
    return _ok({
      'grupos': [
        for (final (i, g) in const [
          ('Cardiología', 'Arritmias, IC y valvulopatías.', '#E8A598', 24, 6),
          ('Nefrología', null, '#7FA7C9', 12, 0),
          ('Infecciosas', 'Tratamiento empírico por foco.', '#8DB580', 31, 11),
        ].indexed)
          {
            'id': 'g$i',
            'name': g.$1,
            'description': g.$2,
            'color': g.$3,
            'icon': 'book',
            'created_at': _hace(30 - i),
            'total': g.$4,
            'pendientes': g.$5,
            'resumen': {'new': g.$5 ~/ 2, 'failed': 1, 'learning': 3},
          },
      ],
    });
  }
  if (ruta.endsWith('/api/studio/flashcards/forecast')) {
    return _ok({
      'overdue': 14,
      'days': [for (var d = 0; d < 30; d++) {'date': '2026-12-${(d + 1).toString().padLeft(2, '0')}', 'count': (d * 7) % 23}],
    });
  }
  if (ruta.endsWith('/api/studio/flashcards/stats')) {
    return _ok({
      'maturity': {'new': 120, 'learning': 34, 'young': 210, 'mature': 388},
      'retention': {'reviews': 1240, 'passed': 1066, 'matureReviews': 610, 'rate': 0.86, 'matureRate': 0.91},
    });
  }
  return null;
}
