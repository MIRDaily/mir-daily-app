// Arnés de los tests de las variantes: la app montada como en main_variantes.dart (los mismos
// providers que MIRDailyApp), con dobles SIN RED.
//
// Nada de esto sale a internet: `ApiSinRed` hereda de `ApiService` (como los dobles del resto de la
// suite) y le inyecta un cliente HTTP simulado que contesta 503 a todo; los demás clientes
// (resúmenes, carpetas, mapas, tutoriales, avisos, créditos) van por ese mismo cliente. Las pocas
// respuestas que una pantalla necesita para pintarse (el perfil, el progreso, el daily) se
// sobrescriben aquí con datos de prueba. Nunca se escribe en producción.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/models/analytics.dart';
import 'package:mirdaily_app/core/models/models.dart';
import 'package:mirdaily_app/core/models/progreso_semana.dart';
import 'package:mirdaily_app/core/models/progress.dart';
import 'package:mirdaily_app/core/models/tutoriales.dart';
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
import 'package:mirdaily_app/features/progress/celebracion_logros.dart';
import 'package:mirdaily_app/features/resumenes/resumenes_api.dart';
import 'package:mirdaily_app/features/resumenes/resumenes_ia.dart';
import 'package:mirdaily_app/features/tutorial/tutorial_overlay.dart';
import 'package:mirdaily_app/features/tutorial/tutoriales_controller.dart';
import 'package:mirdaily_app/variantes/comun/armazon_variantes.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';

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

  late final http.Client cliente = MockClient((req) async {
    pedidas.add(req);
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

  // El Panel, con datos de prueba (para que las capturas no salgan con tarjetas de error).
  @override
  Future<TimeSeriesResponse> getTimeSeries() async => TimeSeriesResponse.fromJson({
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

  @override
  Future<EffortResponse> getEffort(AnalyticsWindow window) async => EffortResponse.fromJson({
        'totals': {'questions': 640, 'correct': 430, 'wrong': 170, 'blank': 40, 'timeSpentSeconds': 28800},
        'byMode': [
          {'mode': 'daily', 'questions': 235, 'correct': 160, 'wrong': 60, 'blank': 15},
          {'mode': 'simulacro', 'questions': 300, 'correct': 200, 'wrong': 80, 'blank': 20},
          {'mode': 'deck', 'questions': 105, 'correct': 70, 'wrong': 30, 'blank': 5},
        ],
      });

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
}) async {
  // Corta el diálogo de recordatorios antes de que llame al plugin de notificaciones (salvo cuando
  // se prueba justo ese primer arranque).
  SharedPreferences.setMockInitialValues({if (!primerArranque) 'daily_reminder_prompted': true, ...prefs});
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

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<VarianteActual>.value(value: actual),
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
        ChangeNotifierProvider(create: (_) => SavedQuestionsProvider()),
        ChangeNotifierProvider(create: (_) => QuizProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => FocusProvider()),
      ],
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
