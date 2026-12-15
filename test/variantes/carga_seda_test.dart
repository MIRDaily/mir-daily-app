// La pantalla de carga de la D: hace lo mismo que la de siempre (precarga real, «Continuar» solo
// cuando está todo, la app entra al acabar la salida) y solo la usa la D.
//
//   flutter test test/variantes/carga_seda_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/models/models.dart';
import 'package:mirdaily_app/core/providers/auth_provider.dart';
import 'package:mirdaily_app/core/providers/daily_provider.dart';
import 'package:mirdaily_app/core/providers/settings_provider.dart';
import 'package:mirdaily_app/core/services/api_service.dart';
import 'package:mirdaily_app/core/services/app_warmup.dart';
import 'package:mirdaily_app/core/services/auth_service.dart';
import 'package:mirdaily_app/features/splash/intro_music.dart';
import 'package:mirdaily_app/features/splash/loading_screen.dart';
import 'package:mirdaily_app/main_variantes.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/carga_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/saludo_carga_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/tema_seda.dart' show relojSeda;

// Sin sesión, las tareas de la precarga fallan solas (sin red); con los plazos en corto se llega a
// «Continuar» en pocos fotogramas. Es lo mismo que hace test/loading_screen_test.dart.
AppWarmup _warmup({AuthProvider? sesion}) {
  final auth = AuthService();
  final api = ApiService(auth);
  return AppWarmup(
    auth: sesion ?? AuthProvider(authService: auth, apiService: api),
    daily: DailyProvider(api),
    minimumDuration: const Duration(milliseconds: 10),
    timeout: const Duration(milliseconds: 50),
  );
}

/// Un perfil sin red: lo que devolvería el servidor.
class _ApiConPerfil extends ApiService {
  _ApiConPerfil(super.auth, this.perfil);
  final UserProfile perfil;

  @override
  Future<UserProfile> getProfile() async => perfil;
}

/// Una sesión cuyo perfil ya ha llegado, como pasa en el móvil al acabar la precarga.
Future<AuthProvider> _conPerfil(UserProfile perfil) async {
  final auth = AuthService();
  final sesion = AuthProvider(authService: auth, apiService: _ApiConPerfil(auth, perfil));
  await sesion.refreshProfile();
  return sesion;
}

/// La frase de abajo, entera (también la que lleva el nombre en otro color).
String _fraseVisible(WidgetTester tester) {
  final textos = tester
      .widgetList<Text>(find.descendant(of: find.byType(FittedBox), matching: find.byType(Text)))
      .map((t) => t.data ?? t.textSpan!.toPlainText())
      .toList();
  expect(textos, hasLength(1));
  return textos.single;
}

Widget _app(Widget home, {Variante variante = Variante.d}) => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => VarianteActual(variante)),
        Provider<IntroMusic>(create: (ctx) => IntroMusic(ctx.read<SettingsProvider>()), dispose: (_, m) => m.dispose()),
      ],
      child: MaterialApp(home: home),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    relojSeda = () => DateTime(2026, 12, 7, 10);
  });
  tearDown(() => relojSeda = DateTime.now);

  void movil(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('«Continuar» llega con la precarga y la app entra al acabar la salida', (tester) async {
    movil(tester);
    var entra = 0;
    await tester.pumpWidget(_app(CargaSeda(warmup: _warmup(), onContinue: () => entra++)));
    await tester.pump();
    expect(find.text('Continuar'), findsNothing, reason: 'mientras carga, solo la barra');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Continuar'), findsOneWidget, reason: 'la barra se ha transformado en el botón');

    await tester.tap(find.byKey(const ValueKey('carga.continuar')));
    await tester.pump();
    expect(entra, 0, reason: 'la app no entra antes de la salida');
    await tester.pump(const Duration(milliseconds: 500));
    expect(entra, 0);
    await tester.pump(const Duration(milliseconds: 500));
    expect(entra, 1, reason: 'al acabar la salida, la app entra (una vez)');
    await tester.tap(find.byKey(const ValueKey('carga.continuar')), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    expect(entra, 1);
  });

  group('al acabar, el saludo por el nombre', () {
    testWidgets('en vez de «Todo listo», una frase de ánimo con el nombre', (tester) async {
      movil(tester);
      final sesion = await _conPerfil(const UserProfile(id: 'u1', displayName: 'ana', username: 'ana_mir'));
      await tester.pumpWidget(_app(CargaSeda(warmup: _warmup(sesion: sesion), onContinue: () {})));
      await tester.pump();
      expect(_fraseVisible(tester), isNot(contains('Ana')), reason: 'mientras carga, las frases de siempre');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 800));

      final frase = _fraseVisible(tester);
      expect(find.text('Todo listo'), findsNothing);
      // Una de las posibles para lo que se sabe aquí: el perfil, la hora y un sobre que no llegó.
      final posibles = saludosPosiblesSeda(ContextoSaludoSeda(ahora: relojSeda(), perfil: sesion.profile));
      expect(
        [...posibles.unicas, for (final m in posibles.montones) ...m.frases].map((p) => p.replaceFirst('{name}', 'Ana')),
        contains(frase),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(_fraseVisible(tester), frase, reason: 'se elige una vez y no cambia mientras espera');
    });

    testWidgets('sin nombre, «Todo listo» como antes', (tester) async {
      movil(tester);
      await tester.pumpWidget(_app(CargaSeda(warmup: _warmup(), onContinue: () {})));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 800));
      expect(_fraseVisible(tester), 'Todo listo');
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('un nombre largo en un móvil estrecho cabe en una línea, sin cortarse', (tester) async {
      tester.view.physicalSize = const Size(960, 2000); // 320 dp de ancho
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final sesion = await _conPerfil(const UserProfile(id: 'u1', displayName: 'Maximiliano Rey'));
      await tester.pumpWidget(_app(CargaSeda(warmup: _warmup(sesion: sesion), onContinue: () {})));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 800));
      expect(_fraseVisible(tester), contains('Maximiliano Rey'));
      expect(tester.takeException(), isNull);
      final caja = tester.getRect(find.descendant(of: find.byType(FittedBox), matching: find.byType(Text)));
      expect(caja.width, lessThanOrEqualTo(320 - 2 * 28 + 0.5));
      await tester.pump(const Duration(seconds: 1));
    });

    test('cada frase lleva el nombre una vez', () {
      for (final p in kSaludosCargaSeda) {
        expect('{name}'.allMatches(p), hasLength(1), reason: p);
      }
    });

    testWidgets('el nombre: el visible, luego el username, luego el correo; con mayúscula', (tester) async {
      Future<String?> de(UserProfile perfil) async => nombreSaludoSeda(await _conPerfil(perfil));
      expect(await de(const UserProfile(id: 'u', displayName: 'lucía  pérez', username: 'lp')), 'Lucía pérez');
      expect(await de(const UserProfile(id: 'u', displayName: '  ', username: 'residente')), 'Residente');
      expect(await de(const UserProfile(id: 'u', email: 'marta.r@correo.es')), 'Marta.r');
      expect(await de(const UserProfile(id: 'u')), isNull);

      // Sin perfil (falló al cargar): el correo de la sesión.
      final auth = AuthService();
      final api = ApiService(auth)
        ..session = AuthSession(
          accessToken: 'a',
          refreshToken: 'r',
          expiresAt: DateTime(2100),
          userId: 'u',
          email: 'pablo@correo.es',
        );
      expect(nombreSaludoSeda(AuthProvider(authService: auth, apiService: api)), 'Pablo');
    });
  });

  for (final v in Variante.values) {
    testWidgets('la variante ${v.letra} usa ${v == Variante.d ? 'la carga de la D' : 'la de siempre'}', (tester) async {
      movil(tester);
      await tester.pumpWidget(_app(
        Builder(builder: (context) => pantallaCargaVariantes(context, warmup: _warmup(), onContinue: () {})),
        variante: v,
      ));
      await tester.pump();
      expect(find.byType(CargaSeda), v == Variante.d ? findsOneWidget : findsNothing);
      expect(find.byType(LoadingScreen), v == Variante.d ? findsNothing : findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
