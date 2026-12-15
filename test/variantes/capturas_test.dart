// Las capturas de las tres variantes a tamaño de móvil (390×844), para el README y el informe:
// inicio, salida del daily, portada de Studio, Panel, Perfil y una herramienta abierta (más un par
// de extras que enseñan el paradigma y una en tablet apaisada).
//
//   flutter test test/variantes/capturas_test.dart --update-goldens
//
// Sin --update-goldens comparan con las guardadas (docs/variantes-navegacion/capturas/), así que
// también vigilan que nada cambie sin querer. Datos: los dobles sin red de arnes.dart.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirdaily_app/core/providers/auth_provider.dart';
import 'package:mirdaily_app/core/providers/daily_provider.dart';
import 'package:mirdaily_app/core/providers/settings_provider.dart';
import 'package:mirdaily_app/core/services/api_service.dart';
import 'package:mirdaily_app/core/services/app_warmup.dart';
import 'package:mirdaily_app/core/services/auth_service.dart';
import 'package:mirdaily_app/core/theme/app_theme.dart';
import 'package:mirdaily_app/features/splash/intro_music.dart';
import 'package:mirdaily_app/features/splash/loading_screen.dart';
import 'package:mirdaily_app/variantes/d_seda/carga_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/perfil/estilo_perfil_seda.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mirdaily_app/features/electros/electros_hub_screen.dart';
import 'package:mirdaily_app/variantes/c_hoy/tema_hoy.dart';
import 'package:mirdaily_app/variantes/d_seda/tema_seda.dart' show relojSeda;
import 'package:mirdaily_app/variantes/comun/destinos.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

final String _carpeta = '${Directory.current.path}/docs/variantes-navegacion/capturas';

Future<void> _foto(WidgetTester tester, String nombre) async {
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/$nombre.png')));
}

/// El tema de la app, con una sola diferencia: los botones del tema llevan su estilo de letra SIN
/// familia, y en el móvil eso es la del sistema (Roboto); en un test sería la de pruebas (cajas).
ThemeData _temaComoEnElMovil() {
  final t = AppTheme.lightTheme;
  ButtonStyle? conRoboto(ButtonStyle? s) {
    final estilo = s?.textStyle?.resolve(const {});
    if (s == null || estilo == null) return s;
    return s.copyWith(textStyle: WidgetStatePropertyAll(estilo.copyWith(fontFamily: 'Roboto')));
  }

  final titulo = t.appBarTheme.titleTextStyle;
  return t.copyWith(
    appBarTheme: t.appBarTheme.copyWith(
      titleTextStyle: titulo?.copyWith(fontFamily: titulo.fontFamily ?? 'Roboto'),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(style: conRoboto(t.elevatedButtonTheme.style)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: conRoboto(t.outlinedButtonTheme.style)),
    textButtonTheme: TextButtonThemeData(style: conRoboto(t.textButtonTheme.style)),
  );
}

Future<void> _irAlInicio(WidgetTester tester, Variante v) async {
  await irA(tester, v, Seccion.daily);
  await bombear(tester, 6);
}

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    relojHoy = () => DateTime(2026, 11, 22, 10);
    relojSeda = () => DateTime(2026, 11, 22, 10);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });
  tearDown(() {
    relojHoy = DateTime.now;
    relojSeda = DateTime.now;
  });

  for (final v in Variante.values) {
    testWidgets('capturas de la ${v.letra}', (tester) async {
      // La D_5 sigue siendo el Perfil de siempre; el Retrato y Capas tienen sus capturas en perfil_seda_test.
      await montarVariantes(tester, variante: v, tema: _temaComoEnElMovil(), prefs: {EstiloPerfilSeda.clave: 'siempre'});
      await bombear(tester, 10);
      await _foto(tester, '${v.letra}_1_inicio');

      // Salida del daily: la cartera, el anillo o la portada de hoy.
      switch (v) {
        case Variante.a:
          await tocar(tester, clave('a.asa'), veces: 14);
          await _foto(tester, 'A_2_salida_cartera');
          await tocar(tester, clave('a.cartera.cerrar'), veces: 12);
        case Variante.b:
          await tocar(tester, clave('b.orbe'), veces: 8);
          await _foto(tester, 'B_2_salida_anillo');
          await tocar(tester, clave('b.sat.studio'), veces: 8);
          await _foto(tester, 'B_2b_arco_herramientas');
          await tocar(tester, clave('b.velo'), veces: 8);
        case Variante.c:
          await tocar(tester, clave('c.hoy'), veces: 10);
          await _foto(tester, 'C_2_salida_hoy');
          await tocar(tester, clave('c.buscar'), veces: 6);
          await tester.enterText(clave('c.paleta.campo'), 'ecg');
          await bombear(tester, 4);
          await _foto(tester, 'C_2b_paleta');
          await tocar(tester, clave('c.paleta.cerrar'), veces: 6);
          await tocar(tester, clave('c.daily'), veces: 10);
        case Variante.d:
          // La lente a medio arrastre (con su rótulo), y los atajos de Studio.
          final isla = tester.getRect(clave('d.isla'));
          final g = await tester.startGesture(Offset(isla.center.dx, isla.center.dy));
          await g.moveBy(const Offset(-20, 0));
          await tester.pump();
          for (var i = 0; i < 6; i++) {
            await g.moveBy(const Offset(-16, 0));
            await tester.pump(const Duration(milliseconds: 16));
          }
          await bombear(tester, 3, 40);
          await _foto(tester, 'D_2_salida_arrastre');
          await g.moveBy(const Offset(40, 0));
          await g.up();
          await bombear(tester, 12);
          await _irAlInicio(tester, v);
          await tester.longPress(clave('d.tab.studio'));
          await bombear(tester, 8);
          await _foto(tester, 'D_2b_atajos');
          // Fuera del menú (el centro del velo cae encima del menú y elegiría un atajo).
          await tester.tapAt(const Offset(30, 120));
          await bombear(tester, 8);
      }
      await _irAlInicio(tester, v);

      await irA(tester, v, Seccion.studio);
      await bombear(tester, 12);
      await _foto(tester, '${v.letra}_3_studio');

      await irA(tester, v, Seccion.panel);
      await bombear(tester, 12);
      await _foto(tester, '${v.letra}_4_panel');

      await irA(tester, v, Seccion.perfil);
      await bombear(tester, 12);
      await _foto(tester, '${v.letra}_5_perfil');

      await abrirHerramientaEn(tester, v, herramientaPorId('electros'));
      await bombear(tester, 8);
      expect(find.byType(ElectrosHubScreen), findsOneWidget);
      await _foto(tester, '${v.letra}_6_herramienta');
      await cerrarArriba(tester);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('captura en tablet apaisada de la ${v.letra}', (tester) async {
      await montarVariantes(tester, variante: v, tamano: const Size(1280, 800), tema: _temaComoEnElMovil());
      await irA(tester, v, Seccion.studio);
      await bombear(tester, 12);
      await _foto(tester, '${v.letra}_7_tablet_studio');
      await tester.pump(const Duration(seconds: 3));
    });
  }

  testWidgets('captura de la pantalla de carga de la D', (tester) async {
    // El reproductor de la música de entrada abre un canal de audio que en un test no existe: solo
    // ese error de plugin ausente se deja pasar; cualquier otro sigue tumbando la prueba.
    final original = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exception is MissingPluginException) return;
      original?.call(d);
    };
    addTearDown(() => FlutterError.onError = original);
    SharedPreferences.setMockInitialValues({'settings.intro_music': false});
    final ajustes = SettingsProvider();
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    // Los plugins que en un test no existen: los enlaces (AuthProvider) y el audio (la música de entrada).
    for (final canal in const [
      'com.llfbandit.app_links/messages',
      'com.llfbandit.app_links/events',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers.global/events',
    ]) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(canal), (call) async => null);
    }
    // Sin sesión, la precarga falla sola (sin red); el suelo de tiempo marca el avance.
    final auth = AuthService();
    final api = ApiService(auth);
    final warmup = AppWarmup(
      auth: AuthProvider(authService: auth, apiService: api),
      daily: DailyProvider(api),
      minimumDuration: const Duration(milliseconds: 1600),
      timeout: const Duration(milliseconds: 50),
    );
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(value: ajustes),
        Provider<IntroMusic>(create: (ctx) => IntroMusic(ctx.read<SettingsProvider>()), dispose: (_, m) => m.dispose()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _temaComoEnElMovil(),
        home: CargaSeda(warmup: warmup, onContinue: () {}),
      ),
    ));
    // En el móvil el logo llega ya precargado (LoadingScreenImages.precache, antes de runApp): aquí también.
    await tester.runAsync(
      () => precacheImage(const AssetImage(LoadingScreenImages.logo), tester.element(find.byType(CargaSeda))),
    );
    await tester.pump();
    // Las partículas y la frase salen al azar en cada arranque, así que estas dos fotos se generan
    // con --update-goldens pero no se comparan: lo que se comprueba es que se pinta sin errores.
    Future<void> fotoAlAzar(String nombre) async {
      if (autoUpdateGoldenFiles) await _foto(tester, nombre);
    }

    await bombear(tester, 6);
    expect(find.text('Todo listo'), findsNothing);
    await fotoAlAzar('D_0_carga');
    await bombear(tester, 16);
    expect(find.text('Todo listo'), findsOneWidget);
    await fotoAlAzar('D_0b_carga_lista');
    await tester.pump(const Duration(seconds: 2));
  });
}
