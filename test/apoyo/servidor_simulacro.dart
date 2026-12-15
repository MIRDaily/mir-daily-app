// Servidor de mentira para las pruebas del simulacro y del modo examen, y lo justo para manejar la pantalla. Cumple
// las reglas del de verdad (sql/2026-12-simulacro-tiradas.sql y 2026-12-simulacro-opositores.sql del backend): el
// turno sube al continuar y el viejo se rechaza, solo hay uno abierto, terminar corrige todo y un examen se cierra
// solo 30 s después de su hora.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirdaily_app/core/models/simulacro_examen.dart';
import 'package:mirdaily_app/core/providers/progress_provider.dart';
import 'package:mirdaily_app/core/providers/saved_questions_provider.dart';
import 'package:mirdaily_app/core/services/api_service.dart';
import 'package:mirdaily_app/core/services/auth_service.dart';
import 'package:mirdaily_app/core/theme/app_theme.dart';
import 'package:mirdaily_app/features/simulacro/simulacro_screen.dart';
import 'package:provider/provider.dart';

const kSesion = '11111111-1111-4111-8111-111111111111';

class ServidorSimulacro {
  /// Empieza con un simulacro a medias, salvo que se cambie [estado]. Con [quedan], es un examen.
  ServidorSimulacro({this.n = 5, this.modo = 'deferred', int? quedan, this.estado = 'active'})
      : fin = quedan == null ? null : RelojExamen.ahora().add(Duration(seconds: quedan));

  int n;
  final String modo;
  DateTime? fin;
  String estado; // active | finished | abandoned | nada
  int turno = 1;
  int posicion = 0;
  int segundos = 60;
  Map<int, Map<String, dynamic>> respuestas = {};
  List<int> marcadas = [];
  final corregidas = <int, Map<String, dynamic>>{};

  /// Las anuladas: no puntúan.
  Set<int> anuladas = {};
  bool porTiempo = false;

  /// Lo que devuelve el historial.
  List<Map<String, dynamic>> historial = [];

  bool sinRed = false;

  /// Cuánto tarda `/finish` (para cerrar la pantalla a medias).
  Duration retrasoFinish = Duration.zero;

  /// Cuánto tarda `/start` (para cancelar a medias).
  Duration retraso = Duration.zero;
  final peticiones = <(String, Map<String, dynamic>)>[];
  final urls = <String>[];
  List<Map<String, dynamic>> de(String ruta) => [for (final (r, c) in peticiones) if (r == ruta) c];

  late final api = ApiService(AuthService(), client: MockClient(_contesta))
    ..session = AuthSession(
      accessToken: 't',
      refreshToken: 'r',
      expiresAt: DateTime.now().add(const Duration(days: 30)),
      userId: 'u1',
    );

  http.Response _json(Object o, [int s = 200]) =>
      http.Response(jsonEncode(o), s, headers: {'content-type': 'application/json; charset=utf-8'});
  http.Response _error(int s, String code, [Map<String, dynamic> mas = const {}]) =>
      _json({'error': code, 'code': code, ...mas}, s);

  // La correcta es siempre la A.
  Map<String, dynamic> corrige(int id, int? sel) => corregidas[id] ??= {
        'questionId': id,
        'selectedIndex': sel,
        'correctIndex': 0,
        'explanation': 'Porque sí',
        'isCorrect': sel == 0,
        'result': sel == null ? 'blank' : (sel == 0 ? 'correct' : 'wrong'),
        'anulada': anuladas.contains(id),
      };

  int? get quedan => fin == null ? null : fin!.difference(RelojExamen.ahora()).inSeconds.clamp(0, 1 << 30);

  Map<String, dynamic> get _resumen => {
        'sessionId': kSesion,
        'mode': modo,
        'turn': turno,
        'total': n,
        'answered': respuestas.length,
        'elapsedSeconds': segundos,
        'updatedAt': RelojExamen.ahora().toUtc().toIso8601String(),
        if (fin != null) 'remainingSeconds': quedan,
      };

  static const _asignaturas = [
    'Cardiología y Cirugía Cardiovascular', 'Digestivo', 'Infecciosas', 'Neurología', 'Pediatría', 'Nefrología',
    'Ginecología y Obstetricia', 'Psiquiatría', 'Estadística', //
  ];
  String asignatura(int id) => _asignaturas[id % _asignaturas.length];

  List<Map<String, dynamic>> get _preguntas => [
        for (var i = 1; i <= n; i++)
          {'id': i, 'statement': 'Enunciado $i', 'subject': asignatura(i), 'options': ['A$i', 'B$i', 'C$i', 'D$i']}
      ];

  Map<String, dynamic> get _tirada => {..._resumen, 'showSubject': false, 'questions': _preguntas};

  void _apunta(Map<String, dynamic> b) {
    for (final a in (b['answers'] as List? ?? []).cast<Map<String, dynamic>>()) {
      respuestas[a['questionId'] as int] = a;
    }
    if (b['flaggedQuestionIds'] is List) marcadas = (b['flaggedQuestionIds'] as List).cast<int>();
    if (b['position'] is int) posicion = b['position'] as int;
  }

  void _termina() {
    for (var i = 1; i <= n; i++) {
      corrige(i, respuestas[i]?['selectedIndex'] as int?);
    }
    estado = 'finished';
  }

  /// Lo que hace el de verdad cuando alguien toca un examen pasado de hora.
  void _cierraSiToca() {
    if (estado != 'active' || fin == null) return;
    if (RelojExamen.ahora().isBefore(fin!.add(const Duration(seconds: 30)))) return;
    if (respuestas.values.any((r) => r['selectedIndex'] != null)) {
      porTiempo = true;
      _termina();
    } else {
      estado = 'abandoned';
    }
  }

  Map<String, dynamic> get cuentas {
    final puntuan = [for (final c in corregidas.values) if (c['anulada'] != true) c];
    int de(String r) => puntuan.where((c) => c['result'] == r).length;
    final netas = de('correct') - de('wrong') / 3;
    return {
      'saved': n >= 50,
      'total': puntuan.length,
      'correct': de('correct'),
      'wrong': de('wrong'),
      'blank': de('blank'),
      'answered': puntuan.length - de('blank'),
      if (fin != null) ...{
        'netas': double.parse(netas.toStringAsFixed(2)),
        'nota': double.parse((netas.clamp(0, 999) / puntuan.length * 10).toStringAsFixed(2)),
        'kind': 'exam',
        if (porTiempo) 'timeUp': true,
      },
    };
  }

  Future<http.Response> _contesta(http.Request req) async {
    if (!req.url.path.startsWith('/api/simulacro/')) return _json({});
    if (sinRed) throw http.ClientException('sin red');
    final ruta = req.url.path.split('/')[3];
    final b = req.body.isEmpty ? <String, dynamic>{} : jsonDecode(req.body) as Map<String, dynamic>;
    peticiones.add((ruta, b));
    urls.add('${req.url}');
    _cierraSiToca();
    switch (ruta) {
      case 'subjects':
        return _json({'subjects': []});
      case 'calendar':
        return _json({'days': []});
      case 'start':
        if (retraso > Duration.zero) await Future<void>.delayed(retraso);
        if (estado == 'active' && respuestas.isNotEmpty && b['replace'] != true) {
          return _error(409, 'active_exists', {'active': _resumen});
        }
        estado = 'active';
        respuestas = {};
        marcadas = [];
        corregidas.clear();
        fin = b['exam'] == true ? RelojExamen.ahora().add(const Duration(seconds: kSegundosExamen)) : null;
        return _json(_tirada);
      case 'active':
        return _json({
          'active': estado == 'active' ? _resumen : null,
          'timedOut': porTiempo ? {'sessionId': kSesion, 'finishedAt': fin!.toUtc().toIso8601String(), ...cuentas} : null,
        });
      case 'resume':
        if (estado != 'active') return _error(409, 'closed');
        turno++;
        return _json({
          ..._tirada,
          'answers': [
            for (final a in respuestas.values)
              {
                'questionId': a['questionId'],
                'selectedIndex': a['selectedIndex'],
                'blank': a['blank'] == true,
                'timeSpent': a['timeSpent'] ?? 0,
              }
          ],
          'position': posicion,
          'flaggedQuestionIds': marcadas,
          'results': corregidas.values.toList(),
        });
      case 'answers':
        if (estado != 'active') return _error(409, 'closed');
        if (b['turn'] != turno) return _error(409, 'stale_turn');
        _apunta(b);
        return _json({'saved': true, if (fin != null) 'remainingSeconds': quedan});
      case 'check':
        if (fin != null) return _error(409, 'exam_no_check');
        if (b['turn'] != turno) return _error(409, 'stale_turn');
        return _json({
          'results': [
            for (final a in (b['answers'] as List).cast<Map<String, dynamic>>())
              corrige(a['questionId'] as int, a['selectedIndex'] as int?)
          ]
        });
      case 'finish':
        if (retrasoFinish > Duration.zero) await Future<void>.delayed(retrasoFinish);
        if (b['abandoned'] == true) {
          if (estado == 'active') estado = 'abandoned';
          return _json({'saved': false, 'abandoned': true});
        }
        if (estado == 'abandoned') return _error(409, 'closed');
        if (estado == 'active') {
          if (b['turn'] != turno) return _error(409, 'stale_turn');
          _apunta(b);
          _termina();
        }
        return _json({...cuentas, 'results': corregidas.values.toList()});
      case 'history':
        if (req.url.pathSegments.length == 3) {
          final solo = req.url.queryParameters['scope'] == 'exam';
          return _json({'sessions': [for (final h in historial) if (!solo || h['kind'] == 'exam') h]});
        }
        return _json({
          'questions': _preguntas,
          'answers': [
            for (var i = 1; i <= n; i++)
              {'selectedIndex': corregidas[i]!['selectedIndex'], 'blank': corregidas[i]!['selectedIndex'] == null}
          ],
          'results': [for (var i = 1; i <= n; i++) corregidas[i]],
        });
    }
    return _json({'error': 'ruta $ruta'}, 404);
  }
}

/// La hora del examen, la de la prueba: avanza con `pump`.
void conHoraDePrueba() {
  setUp(() => RelojExamen.ahora = () => TestWidgetsFlutterBinding.instance.clock.now());
  tearDown(() => RelojExamen.ahora = DateTime.now);
}

Future<void> asentar(WidgetTester t, [int veces = 12]) async {
  for (var i = 0; i < veces; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Monta [pantalla] (por defecto, la del simulacro) con el servidor de mentira.
Future<void> abrir(
  WidgetTester t,
  ServidorSimulacro s, {
  Size tam = const Size(400, 860),
  SimAMedida? aMedida,
  Widget? pantalla,
  ProgressProvider? progreso,
}) async {
  t.view.physicalSize = tam;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MultiProvider(
    providers: [
      Provider<ApiService>.value(value: s.api),
      ChangeNotifierProvider(create: (_) => SavedQuestionsProvider()),
      ChangeNotifierProvider<ProgressProvider>(create: (_) => progreso ?? ProgressProvider(s.api)),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: pantalla ?? SimulacroScreen(aMedida: aMedida)),
  ));
  await asentar(t);
}

/// Apunta cuándo se relee el progreso y cuándo se deja celebrar, junto a lo que ya había recibido el servidor.
class ProgresoEspia extends ProgressProvider {
  ProgresoEspia(this.servidor) : super(servidor.api);

  final ServidorSimulacro servidor;
  final pasos = <String>[];

  @override
  Future<void> refresh({bool trasActividad = false}) async =>
      pasos.add('leer tras=$trasActividad finish=${servidor.de('finish').length} ${servidor.estado}');

  @override
  void permitirCelebracion() => pasos.add('celebrar');
}

Future<void> continuar(
  WidgetTester t,
  ServidorSimulacro s, {
  Size tam = const Size(400, 860),
  ProgressProvider? progreso,
}) async {
  await abrir(t, s, tam: tam, progreso: progreso);
  await t.tap(find.text('Continuar'));
  await asentar(t);
}

Future<void> toca(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await asentar(t);
}

Finder celda(int n) => find.byKey(ValueKey('celda-$n'));

/// Lo que dice una casilla del mapa a un lector de pantalla.
Finder dice(String texto) => find.bySemanticsLabel(RegExp(texto));

/// Desmonta la pantalla para que no queden temporizadores del test.
Future<void> cerrar(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 30));
}
