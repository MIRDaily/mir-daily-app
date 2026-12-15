// Arnés de los tests de las variantes: la app montada como en main_variantes.dart (los mismos
// providers que MIRDailyApp), con dobles SIN RED.
//
// Nada de esto sale a internet: `ApiSinRed` hereda de `ApiService` (como los dobles del resto de la
// suite) y le inyecta un cliente HTTP simulado que contesta 503 a todo; los demás clientes
// (resúmenes, carpetas, mapas, tutoriales, avisos, créditos) van por ese mismo cliente. Las pocas
// respuestas que una pantalla necesita para pintarse (el perfil, el progreso, el daily) se
// sobrescriben aquí con datos de prueba. Nunca se escribe en producción.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/audio/background_music.dart';
import 'package:mirdaily_app/core/models/analytics.dart';
import 'package:mirdaily_app/core/models/models.dart';
import 'package:mirdaily_app/core/models/progreso_semana.dart';
import 'package:mirdaily_app/core/models/progress.dart';
import 'package:mirdaily_app/core/models/tutoriales.dart';
import 'package:mirdaily_app/core/diseno/cabecera_compacta.dart';
import 'package:mirdaily_app/core/diseno/medguess_alternativo.dart';
import 'package:mirdaily_app/core/diseno/orden_nuevo.dart';
import 'package:mirdaily_app/core/diseno/selector_mazos_nuevo.dart';
import 'package:mirdaily_app/core/providers/auth_provider.dart';
import 'package:mirdaily_app/core/providers/daily_provider.dart';
import 'package:mirdaily_app/core/providers/progress_provider.dart';
import 'package:mirdaily_app/core/providers/quiz_provider.dart';
import 'package:mirdaily_app/core/providers/saved_questions_provider.dart';
import 'package:mirdaily_app/core/providers/settings_provider.dart';
import 'package:mirdaily_app/core/providers/user_provider.dart';
import 'package:mirdaily_app/core/services/api_service.dart';
import 'package:mirdaily_app/core/services/auth_service.dart';
import 'package:mirdaily_app/core/services/avisos_service.dart';
import 'package:mirdaily_app/core/services/carpetas.dart';
import 'package:mirdaily_app/core/services/creditos_ia_service.dart';
import 'package:mirdaily_app/core/services/ia_service.dart';
import 'package:mirdaily_app/core/services/mapas_api.dart';
import 'package:mirdaily_app/core/services/reportes_api.dart';
import 'package:mirdaily_app/core/services/tutoriales_api.dart';
import 'package:mirdaily_app/core/theme/app_theme.dart';
import 'package:mirdaily_app/features/focus/providers/focus_provider.dart';
import 'package:mirdaily_app/features/musica/almacen_musica.dart';
import 'package:mirdaily_app/features/progress/celebracion_logros.dart';
import 'package:mirdaily_app/features/resumenes/resumenes_api.dart';
import 'package:mirdaily_app/features/resumenes/resumenes_ia.dart';
import 'package:mirdaily_app/features/tutorial/tutorial_overlay.dart';
import 'package:mirdaily_app/features/tutorial/tutoriales_controller.dart';
import 'package:mirdaily_app/variantes/comun/armazon_variantes.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/estilo_cabecera_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/medguess/medguess_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/musica_seda.dart';

const String kBase = 'https://api.sin-red.test';

/// Una sesión guardada válida, sin red: restaurarla no pregunta a nadie.
class AuthSinRed extends AuthService {
  @override
  Future<AuthSession?> loadSession() async => AuthSession(
        accessToken: 'token-de-prueba',
        refreshToken: 'r',
        expiresAt: DateTime.now().add(const Duration(days: 1)),
        userId: 'u-prueba',
      );

  @override
  Future<AuthSession> refresh(AuthSession session) async => session;

  @override
  Future<void> clearSession() async {}
}

/// Todas las peticiones que llegarían a la red. Ninguna sale: contestan 503 (o lo que diga [respuesta]).
class RedFalsa {
  final List<http.BaseRequest> pedidas = [];

  /// Para las pocas rutas que una prueba quiere que contesten.
  http.Response? Function(http.Request req)? respuesta;

  /// Lo que tarda en contestar, como una red de verdad. Cero salvo en las capturas de carga.
  Duration retraso = Duration.zero;

  late final http.Client cliente = MockClient((req) async {
    pedidas.add(req);
    if (retraso > Duration.zero) await Future<void>.delayed(retraso);
    final r = respuesta?.call(req);
    return r ?? http.Response(jsonEncode({'success': false, 'error': 'sin red (test)'}), 503);
  });
}

enum EstadoDaily { listo, hecho, error }

DailyQuestion _pregunta(int i, String asignatura) => DailyQuestion(
      id: 'q$i',
      subject: asignatura,
      statement: 'Pregunta de prueba $i',
      options: const ['Uno', 'Dos', 'Tres', 'Cuatro'],
      correctAnswer: 1,
    );

ProgressSnapshot progresoDePrueba() => ProgressSnapshot.fromJson({
      'progress': {
        'level': 12,
        'maxLevel': 100,
        'xpTotal': 3665,
        'xpIntoLevel': 90,
        'xpForNext': 475,
        'currentStreak': 9,
        'longestStreak': 14,
        'streakFreezes': 2,
        'streakMultiplier': 1.15,
        'lastActiveDay': '2026-11-22',
        'xpToday': 120,
        'xpTodayTotal': 300,
        'dailyCap': 300,
      },
      'daily': const [],
      'weekly': const [],
    });

class ApiSinRed extends ApiService {
  ApiSinRed(super.auth, RedFalsa red, {this.daily = EstadoDaily.hecho, this.tutorialesVistos = true})
      : super(client: red.cliente);

  EstadoDaily daily;
  bool tutorialesVistos;

  @override
  Future<List<DailyQuestion>> getDailyQuestions() async {
    switch (daily) {
      case EstadoDaily.hecho:
        throw const ApiException(409, 'Ya hiciste el daily de hoy', alreadyCompleted: true);
      case EstadoDaily.error:
        throw const ApiException(503, 'Sin conexión con el servidor.');
      case EstadoDaily.listo:
        return [
          for (final (i, a) in const ['Cardiología', 'Digestivo', 'Neurología', 'Infecciosas', 'Ginecología'].indexed)
            _pregunta(i, a),
        ];
    }
  }

  @override
  Future<UserProfile> getProfile() async => UserProfile(
        id: 'u-prueba',
        username: 'residente',
        displayName: 'Residente de prueba',
        avatarId: 3,
        onboardingCompleted: true,
        medicalYear: 6,
        mirSpecialty: 'Cardiología',
        university: 'Universidad de prueba',
        tutorialsSeen: tutorialesVistos ? tutorialesApp.keys.toList() : const [],
      );

  @override
  Future<ProgressSnapshot> getProgress() async => progresoDePrueba();

  @override
  Future<ProgresoMensual> getMonthlyProgress() async =>
      const ProgresoMensual(mes: 142, mesAnterior: 120, anio: 1830, tendencia: 18.3);

  /// Cuántas veces se ha pedido la serie del Panel (para comprobar que no se pide antes de verlo).
  int pedidasPanel = 0;

  /// Con resultados de prueba (para el daily renovado de la D): el envío, los resultados de hoy, el
  /// ranking, la distribución y el resumen. Sin esto, como siempre: van a la red falsa y fallan.
  bool resultadosDePrueba = false;

  /// Lo que se ha enviado con [submitAnswers] (con [resultadosDePrueba]).
  final List<List<UserAnswer>> enviados = [];

  @override
  Future<SubmitResult> submitAnswers(List<UserAnswer> answers) async {
    if (!resultadosDePrueba) return super.submitAnswers(answers);
    enviados.add(List.of(answers));
    return SubmitResult.fromJson({
      'correctCount': 4,
      'totalQuestions': 5,
      'score': 1040,
      'totalTime': 161,
      'percentage': 80,
      'breakdown': {'knowledgeScore': 800, 'timeBonus': 240, 'total': 1040},
    });
  }

  @override
  Future<DailyResults> getResultsToday() async {
    if (!resultadosDePrueba) return super.getResultsToday();
    return DailyResults.fromJson({
      'meToday': {
        'score': 1040,
        'correctCount': 4,
        'totalQuestions': 5,
        'totalTime': 161,
        'breakdown': {'knowledgeScore': 800, 'timeBonus': 240, 'total': 1040},
      },
      'reviewQuestions': [
        for (final (i, a) in const ['Cardiología', 'Digestivo', 'Neurología', 'Infecciosas', 'Ginecología'].indexed)
          {
            'questionId': 'q$i',
            'statement': 'Pregunta de prueba $i de $a: ¿cuál es la respuesta correcta?',
            'options': const ['Uno', 'Dos', 'Tres', 'Cuatro'],
            'correctAnswer': 1,
            'selectedAnswer': i == 2 ? 3 : 1,
            'isCorrect': i != 2,
            'explanation': 'Explicación de prueba de la pregunta $i.',
          },
      ],
      'mean': 812.4,
      'stdDev': 160,
      'zScore': 1.42,
    });
  }

  @override
  Future<List<RankingEntry>> getRanking() async {
    if (!resultadosDePrueba) return super.getRanking();
    const nombres = ['Lucía', 'Marcos', 'Irene', 'Residente', 'Pablo', 'Sara', 'Hugo', 'Nerea', 'Álvaro', 'Clara', 'Diego', 'Elena'];
    return [
      for (final (i, n) in nombres.indexed)
        RankingEntry.fromJson({
          'position': i + 1,
          'displayName': n,
          'avatarId': 1 + i % 8,
          'score': 1210 - i * 38,
          'correctCount': 5 - i ~/ 4,
          'totalTime': 120 + i * 9,
          'isBot': false,
          'userId': i == 3 ? 'u-prueba' : 'u-$i',
        }),
    ];
  }

  @override
  Future<ScoreDistribution> getScoreDistribution() async {
    if (!resultadosDePrueba) return super.getScoreDistribution();
    return ScoreDistribution.fromJson({
      'scores': [for (var i = 0; i < 230; i++) (820 + 260 * ((i * 37 % 100) / 100 - 0.5) * ((i * 13 % 7) / 4)).round()],
      'mean': 812.4,
      'median': 830,
      'percentile': 78,
      'totalUsers': 230,
      'sameScoreCount': 2,
      'userScore': 1040,
    });
  }

  @override
  Future<StatsSummary> getStatsSummary() async {
    if (!resultadosDePrueba) return super.getStatsSummary();
    return StatsSummary.fromJson({
      'avgPercentage': 74,
      'totalQuestions': 105,
      'trend': 3,
      'trendType': 'full',
      'state': 'ok',
      'basis': {'dailys30': 21},
    });
  }

  /// Otra serie para el Panel (las capturas del tablero la ponen con puntuaciones de verdad, de 0 a
  /// 1.300). Sin ella, la de siempre.
  TimeSeriesResponse? serie;

  // El Panel, con datos de prueba (para que las capturas no salgan con tarjetas de error).
  @override
  Future<TimeSeriesResponse> getTimeSeries() async {
    if (serie != null) {
      pedidasPanel++;
      return serie!;
    }
    return TimeSeriesResponse.fromJson({
        if (++pedidasPanel > 0) 'status': 'ok',
        'totalPoints': 30,
        'avgScore30': 68.4,
        'avgTime30': 41,
        'points': [
          for (var i = 0; i < 30; i++)
            {
              'date': DateTime(2026, 10, 24).add(Duration(days: i)).toIso8601String().substring(0, 10),
              'score': 55 + (i * 7) % 30,
              'avgTime': 35 + (i * 5) % 18,
            },
        ],
      });
  }

  @override
  Future<ActivityHeatmap> getActivityHeatmap() async => ActivityHeatmap.fromJson({
        'days': [
          for (var i = 0; i < 60; i++)
            {'date': DateTime(2026, 9, 24).add(Duration(days: i)).toIso8601String().substring(0, 10), 'level': (i * 3) % 5},
        ],
        'stats': {'currentStreak': 9, 'longestStreak': 14, 'totalActiveDays': 52, 'totalDailyDays': 47},
      });

  @override
  Future<MasFallada?> getMostFailedWeek() async => MasFallada.fromJson({
        'questionId': 4321,
        'wrongPercentage': 71.5,
        'totalResponses': 214,
        'statement': 'Pregunta de prueba: ¿cuál es el tratamiento de primera elección?',
        'options': ['Opción uno', 'Opción dos', 'Opción tres', 'Opción cuatro'],
        'correctAnswer': 2,
        'yourLastAnswer': 3,
        'youWereCorrect': false,
      });

  /// Los periodos con los que se ha pedido el esfuerzo (para el selector del tablero de la D).
  final List<AnalyticsWindow> ventanasEsfuerzo = [];

  @override
  Future<TopicHeatmapResponse> getTopicHeatmap(int subjectId, AnalyticsWindow window, AnalyticsMode mode) async =>
      TopicHeatmapResponse.fromJson({
        'subjectId': subjectId,
        'topics': [
          for (final (i, t) in const ['Valvulopatías', 'Arritmias', 'Insuficiencia cardiaca'].indexed)
            {'topicId': 100 + i, 'name': t, 'correct': 8 + i * 3, 'wrong': 6 - i, 'blank': 1, 'total': 15 + i * 2, 'accuracy': 57.0 + i * 12},
        ],
      });

  @override
  Future<EffortResponse> getEffort(AnalyticsWindow window) async {
    ventanasEsfuerzo.add(window);
    return EffortResponse.fromJson({
      'totals': {'questions': 640, 'correct': 430, 'wrong': 170, 'blank': 40, 'timeSpentSeconds': 28800},
      'byMode': [
        {'mode': 'daily', 'questions': 235, 'correct': 160, 'wrong': 60, 'blank': 15},
        {'mode': 'simulacro', 'questions': 300, 'correct': 200, 'wrong': 80, 'blank': 20},
        {'mode': 'deck', 'questions': 105, 'correct': 70, 'wrong': 30, 'blank': 5},
      ],
    });
  }

  @override
  Future<SubjectHeatmapResponse> getSubjectHeatmap(AnalyticsWindow window, AnalyticsMode mode) async =>
      SubjectHeatmapResponse.fromJson({
        'subjects': [
          for (final (i, a) in const ['Cardiología', 'Digestivo', 'Neurología', 'Infecciosas', 'Pediatría', 'Neumología'].indexed)
            {'subjectId': i + 1, 'name': a, 'correct': 20 + i * 4, 'wrong': 14 - i, 'blank': 2, 'total': 36 + i * 3, 'accuracy': 55.0 + i * 6},
        ],
      });

  @override
  Future<WeakPointsResponse> getWeakPoints() async {
    final temas = {
      'topics': [
        {'topicId': 1, 'name': 'Valvulopatías', 'subjectId': 1, 'subjectName': 'Cardiología', 'correct': 4, 'wrong': 7, 'blank': 1, 'total': 12, 'accuracy': 36.0, 'failRate': 66.0},
        {'topicId': 2, 'name': 'Epilepsia', 'subjectId': 3, 'subjectName': 'Neurología', 'correct': 5, 'wrong': 6, 'blank': 0, 'total': 11, 'accuracy': 45.0, 'failRate': 55.0},
      ],
    };
    return WeakPointsResponse.fromJson({'week': temas, 'month': temas, 'global': temas});
  }

  @override
  Future<List<FlashDeck>> getFlashDecks() async => [
        FlashDeck.fromJson(const {'id': 'f1', 'name': 'Fármacos', 'totalCards': 40, 'dueCards': 12}),
        FlashDeck.fromJson(const {'id': 'f2', 'name': 'Criterios', 'totalCards': 18, 'dueCards': 3}),
      ];
}

/// Lo que devuelve [montarVariantes]: los dobles, para inspeccionarlos.
class Montaje {
  Montaje(this.auth, this.api, this.red, this.authProvider, this.variante, this.tutoriales);

  final AuthSinRed auth;
  final ApiSinRed api;
  final RedFalsa red;
  final AuthProvider authProvider;
  final VarianteActual variante;
  final Tutoriales tutoriales;
}

/// Monta el armazón de las variantes como lo monta la app tras el login (sesión ya restaurada).
Future<Montaje> montarVariantes(
  WidgetTester tester, {
  Variante variante = Variante.a,
  bool fija = false,
  Size tamano = const Size(390, 844),
  EstadoDaily daily = EstadoDaily.hecho,
  bool tutorialesVistos = true,
  bool primerArranque = false,
  Map<String, Object> prefs = const {},
  ThemeData? tema,
  bool? ordenNuevo,
  bool? cabeceraCompacta,
}) async {
  // Corta el diálogo de recordatorios antes de que llame al plugin de notificaciones (salvo cuando
  // se prueba justo ese primer arranque).
  // La pista de los sobres de la D (la página se asoma sola la primera vez), ya vista: movería la
  // pantalla a mitad de cualquier test. Los de los sobres la prueban a propósito.
  SharedPreferences.setMockInitialValues({
    if (!primerArranque) 'daily_reminder_prompted': true,
    'seda.sobres.pista': true,
    if (cabeceraCompacta != null) EstiloCabeceraSeda.clave: cabeceraCompacta,
    ...prefs,
  });
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = tamano;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  // Los canales del plugin app_links (lo escucha AuthProvider) no existen en un test.
  for (final canal in const ['com.llfbandit.app_links/messages', 'com.llfbandit.app_links/events']) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(canal), (call) async => null);
  }

  final red = RedFalsa();
  // Lo poco que contesta la red falsa: el POST de «tutorial visto» y la previsión de los resúmenes
  // (para que salga su aviso). Todo lo demás, 503.
  red.respuesta = (req) {
    if (req.url.path.contains('tutorial')) {
      return http.Response(jsonEncode({'success': true, 'tutorials_seen': []}), 200);
    }
    if (req.url.path.endsWith('/api/resumenes/prevision')) {
      return http.Response(
        jsonEncode({
          'prevision': {'pendientes': 4, 'repasoAhora': 3, 'nuevos': 1, 'prevision': {'atrasados': 0}},
        }),
        200,
      );
    }
    return null;
  };
  final auth = AuthSinRed();
  final api = ApiSinRed(auth, red, daily: daily, tutorialesVistos: tutorialesVistos);
  final authProvider = AuthProvider(authService: auth, apiService: api);
  await authProvider.bootstrap();
  final ia = IaService(token: api.validToken, baseUrl: kBase, client: api.clienteConSesion);
  final resumenes = ResumenesApi(token: api.validToken, baseUrl: kBase, client: api.clienteConSesion);
  final actual = VarianteActual(variante, fija);
  late Tutoriales tutoriales;
  // Como en main_variantes.dart: el tocadiscos y su estantería, con el disco de la D. Sin reproductor
  // (no hay plugin nativo) y con una carpeta temporal en vez del disco del móvil.
  final musicaSeda = MusicaSeda(actual, carga: const [], fondo: const ['audio/seda/fondo/Warm Drift.mp3']);
  final carpetaMusica = Directory.systemTemp.createTempSync('musica_variantes');
  // Como en main_variantes.dart: la cabecera de las herramientas de la D, leída antes de pintar.
  final cabecera = EstiloCabeceraSeda();
  await cabecera.cargar();

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<VarianteActual>.value(value: actual),
        ChangeNotifierProvider<EstiloCabeceraSeda>.value(value: cabecera),
        Provider<ApiService>.value(value: api),
        Provider<IaService>.value(value: ia),
        Provider<ResumenesApi>.value(value: resumenes),
        Provider<ResumenesIa>.value(value: ResumenesIa(ia)),
        Provider<CarpetasApi>(create: (_) => CarpetasApi(token: api.validToken, baseUrl: kBase, client: api.clienteConSesion)),
        Provider<MapasApi>(
          create: (_) => MapasApi(token: api.validToken, supabaseUrl: kBase, anonKey: 'anon', client: api.clienteConSesion),
        ),
        Provider<ReportesApi>(create: (_) => ReportesApi(token: api.validToken, baseUrl: kBase, client: api.clienteConSesion)),
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ChangeNotifierProvider(create: (_) => DailyProvider(api)),
        ChangeNotifierProxyProvider<AuthProvider, CreditosIa>(
          create: (_) => CreditosIa(CreditosApi(token: api.validToken, baseUrl: kBase, client: api.clienteConSesion)),
          update: (_, a, c) => c!..setUsuario(a.status == AuthStatus.authenticated ? a.userId : null),
        ),
        ChangeNotifierProxyProvider<AuthProvider, Avisos>(
          create: (_) => Avisos(AvisosApi(token: api.validToken, baseUrl: kBase, client: api.clienteConSesion)),
          update: (_, a, av) => av!..setUsuario(a.status == AuthStatus.authenticated ? a.userId : null),
        ),
        ChangeNotifierProxyProvider<AuthProvider, ProgressProvider>(
          create: (_) => ProgressProvider(api),
          update: (_, a, p) => p!..setUsuario(a.status == AuthStatus.authenticated ? a.userId : null),
        ),
        ChangeNotifierProxyProvider2<AuthProvider, ProgressProvider, Tutoriales>(
          create: (_) => tutoriales = Tutoriales(TutorialesApi(token: api.validToken, baseUrl: kBase, client: api.clienteConSesion)),
          update: (_, a, p, t) => t!
            ..sincronizar(
              usuario: a.status == AuthStatus.authenticated ? a.userId : null,
              perfil: a.profile,
              celebrando: p.celebracionLista,
            ),
        ),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => AlmacenMusica(directorio: () async => carpetaMusica)),
        ChangeNotifierProvider(
          create: (ctx) => BackgroundMusic(
            ctx.read<SettingsProvider>(),
            audio: false,
            almacen: ctx.read<AlmacenMusica>(),
            catalogo: musicaSeda.catalogo,
          ),
        ),
        ChangeNotifierProvider(create: (_) => SavedQuestionsProvider()),
        ChangeNotifierProvider(create: (_) => QuizProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => FocusProvider()),
      ],
      // Como en main_variantes.dart: el orden nuevo de Studio, su cabecera compacta y el MedGuess
      // para el móvil, solo con la D.
      child: ListenableBuilder(
        listenable: Listenable.merge([actual, cabecera]),
        builder: (context, app) => OrdenNuevo(
          activo: ordenNuevo ?? actual.valor == Variante.d,
          child: CabeceraCompacta(
            activo: actual.valor == Variante.d && cabecera.compacta,
            child: MedGuessAlternativo(
              pantalla: actual.valor == Variante.d ? medGuessSeda : null,
              child: SelectorMazosNuevo(activo: actual.valor == Variante.d, child: app!),
            ),
          ),
        ),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: tema ?? AppTheme.lightTheme,
          home: const ArmazonVariantes(),
          builder: (context, child) => Stack(
            textDirection: TextDirection.ltr,
            children: [
              child ?? const SizedBox(),
              const Positioned.fill(child: CelebracionLogros()),
              const Positioned.fill(child: TutorialOverlay()),
            ],
          ),
        ),
      ),
    ),
  );
  await bombear(tester, 12);
  return Montaje(auth, api, red, authProvider, actual, tutoriales);
}

/// Fotogramas cortos en vez de `pumpAndSettle`: varias pantallas animan sin fin.
Future<void> bombear(WidgetTester tester, [int veces = 10, int ms = 100]) async {
  for (var i = 0; i < veces; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

/// Toca y deja que la animación llegue.
Future<void> tocar(WidgetTester tester, Finder f, {int veces = 10}) async {
  expect(f, findsWidgets, reason: 'no está: $f');
  await tester.tap(f.first, warnIfMissed: false);
  await bombear(tester, veces);
}

/// Baja hasta que [f] se ve y espera a que la lista se pare: un toque sobre una lista que aún se
/// desliza solo la frena.
Future<void> bajarHasta(WidgetTester tester, Finder f, {Finder? lista, double paso = 300}) async {
  await tester.scrollUntilVisible(f, paso, scrollable: lista ?? find.byType(Scrollable).first);
  await bombear(tester, 8);
}
