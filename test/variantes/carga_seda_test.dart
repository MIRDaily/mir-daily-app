// La pantalla de carga de la D: hace lo mismo que la de siempre (precarga real, «Continuar» solo
// cuando está todo, la app entra al acabar la salida) y solo la usa la D.
//
//   flutter test test/variantes/carga_seda_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

// Sin sesión, las tareas de la precarga fallan solas (sin red); con los plazos en corto se llega a
// «Continuar» en pocos fotogramas. Es lo mismo que hace test/loading_screen_test.dart.
AppWarmup _warmup() {
  final auth = AuthService();
  final api = ApiService(auth);
  return AppWarmup(
    auth: AuthProvider(authService: auth, apiService: api),
    daily: DailyProvider(api),
    minimumDuration: const Duration(milliseconds: 10),
    timeout: const Duration(milliseconds: 50),
  );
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
  setUp(() => SharedPreferences.setMockInitialValues({}));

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
