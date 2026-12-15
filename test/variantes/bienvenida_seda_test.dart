// La bienvenida (onboarding) de la D: el recorrido entero contra una red falsa, lo que se envía al
// backend (lo mismo que el onboarding de siempre), que el carné no cambie de tamaño, y que solo la D
// la use.
//
// Con la variable CAPTURAS_BIENVENIDA=<carpeta> y --update-goldens, además deja una captura de cada
// paso en esa carpeta.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/providers/auth_provider.dart';
import 'package:mirdaily_app/core/services/api_service.dart';
import 'package:mirdaily_app/core/theme/app_theme.dart';
import 'package:mirdaily_app/features/onboarding/screens/onboarding_screen.dart';
import 'package:mirdaily_app/features/splash/loading_screen.dart' show LoadingScreenImages;
import 'package:mirdaily_app/main_variantes.dart' show onboardingVariantes;
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/bienvenida_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/piezas_bienvenida.dart';
import 'package:mirdaily_app/variantes/d_seda/tema_seda.dart' show BotonSeda;

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

final String? _carpeta = Platform.environment['CAPTURAS_BIENVENIDA'];

http.Response _ok(Object o) =>
    http.Response.bytes(utf8.encode(jsonEncode(o)), 200, headers: {'content-type': 'application/json; charset=utf-8'});

/// Lo que contesta el backend a la bienvenida. «cogido» está ocupado; el resto, libre.
http.Response? _perfil(http.Request req) {
  final ruta = req.url.path;
  if (ruta.endsWith('/api/profile/check-username')) {
    final u = (jsonDecode(req.body) as Map)['username'];
    return _ok({'available': u != 'cogido'});
  }
  if (ruta.endsWith('/api/profile/universities')) {
    return _ok({
      'universities': [
        {'id': 1, 'name': 'Universidad Complutense de Madrid', 'country': 'ES'},
        {'id': 2, 'name': 'Universidad de Barcelona', 'country': 'ES'},
        {'id': 3, 'name': 'Universidad de Málaga', 'country': 'ES'},
      ],
    });
  }
  if (ruta.endsWith('/api/profile/mir-specialties')) {
    return _ok({
      'specialties': [
        {'id': 10, 'name': 'Cardiología'},
        {'id': 11, 'name': 'Medicina Interna'},
        {'id': 12, 'name': 'Pediatría y sus áreas específicas'},
      ],
    });
  }
  if (ruta.endsWith('/api/profile/onboarding') || ruta.endsWith('/api/profile/avatar')) return _ok({'success': true});
  return null;
}

class _Montaje {
  _Montaje(this.red, this.auth);
  final RedFalsa red;
  final AuthProvider auth;
  bool terminado = false;
  bool aplazado = false;
}

Future<_Montaje> _montar(WidgetTester tester, {bool edicion = false}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  for (final canal in const ['com.llfbandit.app_links/messages', 'com.llfbandit.app_links/events']) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(canal), (call) async => null);
  }
  final red = RedFalsa()..respuesta = _perfil;
  final authSinRed = AuthSinRed();
  final api = ApiSinRed(authSinRed, red);
  final auth = AuthProvider(authService: authSinRed, apiService: api);
  await auth.bootstrap();
  final m = _Montaje(red, auth);
  await tester.pumpWidget(MultiProvider(
    providers: [
      Provider<ApiService>.value(value: api),
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: BienvenidaSeda(edicion: edicion, onFinished: () => m.terminado = true, onSkip: () => m.aplazado = true),
    ),
  ));
  // El logo sale del disco: en una prueba hay que dejarle leerlo de verdad para que se pinte.
  await tester.runAsync(() => precacheImage(const AssetImage(LoadingScreenImages.logo), tester.element(find.byType(BienvenidaSeda))));
  await _pasar(tester, 2400); // La entrada de la bienvenida.
  return m;
}

Future<void> _pasar(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _foto(WidgetTester tester, String nombre) async {
  if (_carpeta == null) return;
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/$nombre.png')));
}

Future<void> _tocar(WidgetTester tester, Finder f, {int ms = 900}) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f, warnIfMissed: false);
  await _pasar(tester, ms);
}

Finder _boton(String texto) => find.widgetWithText(BotonSeda, texto);

bool _activo(WidgetTester tester, String texto) => tester.widget<BotonSeda>(_boton(texto)).onTap != null;

void main() {
  setUpAll(cargarFuentes);

  testWidgets('el recorrido entero envía lo mismo que el onboarding de siempre', (tester) async {
    final m = await _montar(tester);

    // Bienvenida.
    expect(find.byWidgetPredicate((w) => w is FraseEntrante && w.texto == 'Por médicos,'), findsOneWidget);
    await _foto(tester, '1_bienvenida');
    await _tocar(tester, _boton('Empezar'));

    // Nombre y usuario: vienen del perfil (el nombre, limpio y a 16) y el usuario se comprueba.
    expect(find.text('¿Cómo te llamamos?'), findsOneWidget);
    final campos = find.byType(TextField);
    await tester.enterText(campos.at(0), 'Ana García');
    await _pasar(tester, 200);
    expect(find.text('De 2 a 16 letras o números, sin tildes.'), findsOneWidget, reason: 'las tildes no valen (como en la web)');
    await tester.enterText(campos.at(0), 'Ana Garcia');
    await tester.enterText(campos.at(1), 'A!');
    await _pasar(tester, 200);
    expect(find.text('De 3 a 20: minúsculas, números, punto o guion bajo.'), findsOneWidget);
    expect(_activo(tester, 'Continuar'), isFalse);
    await tester.enterText(campos.at(1), 'cogido');
    await _pasar(tester, 900);
    expect(find.text('Ese ya lo tiene alguien.'), findsOneWidget);
    expect(_activo(tester, 'Continuar'), isFalse);
    await tester.enterText(campos.at(1), 'Ana.Garcia');
    await _pasar(tester, 900);
    expect(find.text('Es tuyo.'), findsOneWidget);
    expect(find.text('@ana.garcia'), findsOneWidget, reason: 'el carné lo enseña ya, en minúsculas');
    expect(find.text('Ana Garcia'), findsWidgets);
    tester.testTextInput.hide();
    await _pasar(tester, 300);
    await _foto(tester, '2_nombre');
    final carne = tester.getSize(find.byType(CarneVivo));
    await _tocar(tester, _boton('Continuar'));

    // Avatar: deslizar cambia el del carné.
    expect(find.text('Elige tu avatar'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(-240, 0));
    await _pasar(tester, 900);
    await _foto(tester, '3_avatar');
    await _tocar(tester, _boton('Continuar'));

    // Objetivo: hasta elegir, no se sigue.
    expect(find.text('¿Qué te trae por aquí?'), findsOneWidget);
    expect(_activo(tester, 'Continuar'), isFalse);
    await _tocar(tester, find.text('Preparar el MIR'));
    expect(_activo(tester, 'Continuar'), isTrue);
    expect(find.descendant(of: find.byType(CarneVivo), matching: find.text('Preparar el MIR')), findsOneWidget);
    await _foto(tester, '4_objetivo');
    await _tocar(tester, _boton('Continuar'));

    // Momento: lo que ya tenía el perfil viene puesto (6º, Cardiología y una universidad que no está
    // en el catálogo, así que sale escrita a mano). Se cambian las tres.
    expect(find.text('Tu momento'), findsOneWidget);
    expect(find.text('Cardiología'), findsOneWidget, reason: 'la especialidad del perfil, casada por nombre');
    expect(find.text('Universidad de prueba'), findsOneWidget, reason: 'la universidad del perfil, escrita a mano');
    expect(find.descendant(of: find.byType(CarneVivo), matching: find.text('6º de Medicina')), findsOneWidget);
    await _tocar(tester, find.text('Ya soy médico'));
    expect(find.descendant(of: find.byType(CarneVivo), matching: find.text('Médico')), findsOneWidget);
    await _tocar(tester, find.text('Especialidad que te atrae'));
    await tester.enterText(find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)), 'interna');
    await _pasar(tester, 300);
    await _foto(tester, '5_hoja');
    await _tocar(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Medicina Interna')));
    expect(find.text('Medicina Interna'), findsOneWidget);
    await _tocar(tester, find.text('Elegir de la lista'));
    await _tocar(tester, find.text('Universidad'));
    await tester.enterText(find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)), 'malaga');
    await _pasar(tester, 300);
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('Universidad de Málaga')), findsOneWidget,
        reason: 'el buscador ignora las tildes');
    await _tocar(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Universidad de Málaga')));
    tester.testTextInput.hide();
    await _pasar(tester, 300);
    await _foto(tester, '6_momento');
    expect(tester.getSize(find.byType(CarneVivo)), carne, reason: 'el carné no cambia de tamaño al rellenarse');

    await _tocar(tester, _boton('Crear mi perfil'), ms: 300);
    final envio = m.red.pedidas.whereType<http.Request>().where((r) => r.url.path.endsWith('/api/profile/onboarding')).single;
    expect(jsonDecode(envio.body), {
      'displayName': 'Ana Garcia',
      'username': 'ana.garcia',
      'medicalYear': 0,
      'mirSpecialtyId': 11,
      'mainGoal': 'prepare_mir',
      'universityId': 3,
      'customUniversity': null,
      'profilePublic': false,
    });
    expect(m.red.pedidas.where((r) => r.url.path.endsWith('/api/profile/avatar')), hasLength(1), reason: 'se cambió el avatar');

    // Celebración.
    await _pasar(tester, 500);
    await _foto(tester, '7_celebracion_estallido');
    await _pasar(tester, 1500);
    expect(find.text('¡Listo, Ana!'), findsOneWidget);
    await _foto(tester, '8_celebracion');
    await _tocar(tester, _boton('Entrar'));
    expect(m.terminado, isTrue);
    expect(m.auth.onboardingJustCompleted, isTrue, reason: 'marcado aunque la recarga del perfil tarde');
  });

  testWidgets('«Más tarde» aplaza, y atrás vuelve un paso', (tester) async {
    final m = await _montar(tester);
    await _tocar(tester, _boton('Empezar'));
    expect(find.text('¿Cómo te llamamos?'), findsOneWidget);
    await _tocar(tester, find.byType(BotonRedondoSeda));
    expect(find.byWidgetPredicate((w) => w is FraseEntrante && w.texto == 'Por médicos,'), findsOneWidget, reason: 'de vuelta en la bienvenida');
    await _tocar(tester, find.text('Más tarde'));
    expect(m.aplazado, isTrue);
  });

  testWidgets('si el envío falla, se dice y se puede reintentar', (tester) async {
    final m = await _montar(tester);
    m.red.respuesta = (req) => req.url.path.endsWith('/api/profile/onboarding') ? null : _perfil(req);
    await _tocar(tester, _boton('Empezar'));
    await tester.enterText(find.byType(TextField).at(1), 'nuevo.usuario');
    await _pasar(tester, 900);
    tester.testTextInput.hide();
    await _tocar(tester, _boton('Continuar'));
    await _tocar(tester, _boton('Continuar'));
    await _tocar(tester, find.text('Explorar'));
    await _tocar(tester, _boton('Continuar'));
    await _tocar(tester, _boton('Crear mi perfil'));
    expect(find.text('Tu momento'), findsOneWidget, reason: 'sigue en el último paso');
    expect(find.byWidgetPredicate((w) => w is Text && (w.data ?? '').isNotEmpty && w.style?.color != null && w.data!.contains('test')),
        findsOneWidget, reason: 'con el mensaje del servidor');
    expect(_activo(tester, 'Crear mi perfil'), isTrue, reason: 'se puede reintentar');
  });

  testWidgets('en edición: datos de la cuenta, «Cerrar» y «Guardar»', (tester) async {
    final m = await _montar(tester, edicion: true);
    expect(find.text('Cerrar'), findsOneWidget);
    await _tocar(tester, _boton('Empezar'));
    expect(find.text('@residente'), findsOneWidget, reason: 'el usuario de la cuenta, ya puesto');
    await _pasar(tester, 900);
    await _tocar(tester, _boton('Continuar'));
    await _tocar(tester, _boton('Continuar'));
    await _tocar(tester, find.text('Explorar'));
    await _tocar(tester, _boton('Continuar'));
    expect(_boton('Guardar'), findsOneWidget);
    await _tocar(tester, find.text('Cerrar'));
    expect(m.aplazado, isTrue);
  });

  group('solo en la D', () {
    for (final (v, tipo) in const [(Variante.d, BienvenidaSeda), (Variante.a, OnboardingScreen), (Variante.b, OnboardingScreen), (Variante.c, OnboardingScreen)]) {
      testWidgets('${v.nombre}: $tipo', (tester) async {
        late Widget elegido;
        await tester.pumpWidget(ChangeNotifierProvider<VarianteActual>.value(
          value: VarianteActual(v, true),
          child: Builder(builder: (context) {
            elegido = onboardingVariantes(context, onFinished: () {}, onSkip: () {});
            return const SizedBox();
          }),
        ));
        expect(elegido.runtimeType, tipo);
      });
    }

    // En A, B y C «Rehacer el perfil entero» sigue por el código de siempre (abre OnboardingScreen),
    // sin cambios; no se monta aquí porque su precarga de avatares falla sin red en las pruebas.
    testWidgets('«Rehacer el perfil entero» abre la bienvenida en la D', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await tocarAjuste(tester, Variante.d, 'rehacer');
      await bombear(tester, 6);
      expect(find.byType(BienvenidaSeda), findsOneWidget);
      expect(find.byType(OnboardingScreen), findsNothing);
    });
  });
}
