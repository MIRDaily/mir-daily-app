// Los contratos de la navegación de siempre (main_navigation.dart) se cumplen en las tres variantes:
// arrancan en el daily, `pestanaPedida` lleva donde debe, el atrás no cierra la app con un tutorial
// o una celebración encima, cambiar de variante no toca la sesión, el sobre no pierde el arrastre,
// lo que no se ve no anima, un gesto no reconstruye las pantallas y nada desborda en tablet.
//
//   flutter test test/variantes/contratos_test.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/models/tutoriales.dart';
import 'package:mirdaily_app/core/providers/auth_provider.dart';
import 'package:mirdaily_app/core/providers/progress_provider.dart';
import 'package:mirdaily_app/features/auth/login_screen.dart';
import 'package:mirdaily_app/features/navigation/pestana_pedida.dart';
import 'package:mirdaily_app/features/quiz/screens/quiz_screen.dart';
import 'package:mirdaily_app/variantes/a_cartera/armazon_cartera.dart';
import 'package:mirdaily_app/variantes/b_orbita/armazon_orbita.dart';
import 'package:mirdaily_app/variantes/c_hoy/armazon_hoy.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/features/electros/electros_hub_screen.dart';
import 'package:mirdaily_app/variantes/d_seda/armazon_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/ruta_seda.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

T leer<T>(WidgetTester tester) =>
    Provider.of<T>(tester.element(find.byKey(const ValueKey('quiz'), skipOffstage: false)), listen: false);

Type tipoArmazon(Variante v) => switch (v) {
      Variante.a => ArmazonCartera,
      Variante.b => ArmazonOrbita,
      Variante.c => ArmazonHoy,
      Variante.d => ArmazonSeda,
    };

/// El atrás de Android: true si la app se habría cerrado (nadie reclamó la pulsación).
Future<bool> atrasCierraLaApp(WidgetTester tester) async {
  var cerrada = false;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemNavigator.pop') cerrada = true;
    return null;
  });
  await tester.binding.handlePopRoute();
  await bombear(tester, 8);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
  return cerrada;
}

Future<void> esperarTutorial(WidgetTester tester, Montaje m, String id) async {
  for (var i = 0; i < 60 && m.tutoriales.enCurso != id; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(m.tutoriales.enCurso, id, reason: 'el tutorial $id debería haber arrancado');
}

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  test('el sabor de Android fija la variante (una app por variante)', () async {
    expect(varianteDeSabor('cartera'), Variante.a);
    expect(varianteDeSabor('orbita'), Variante.b);
    expect(varianteDeSabor('hoy'), Variante.c);
    expect(varianteDeSabor('todas'), isNull);
    expect(varianteDeSabor(null), isNull);
    SharedPreferences.setMockInitialValues({});
    final fija = VarianteActual(Variante.b, true);
    await fija.cambiar(Variante.c);
    expect(fija.valor, Variante.b, reason: 'una app de una sola variante no cambia');
  });

  for (final v in Variante.values) {
    testWidgets('app de una sola variante (${v.letra}): sin pastilla y Navegación lo explica', (tester) async {
      await montarVariantes(tester, variante: v, fija: true);
      expect(find.byType(tipoArmazon(v)), findsOneWidget);
      expect(clave('variantes.pastilla'), findsNothing);
      await tocarAjuste(tester, v, 'navegacion');
      expect(clave('variantes.fija'), findsOneWidget);
      expect(clave('variantes.hoja.A'), findsNothing, reason: 'no ofrece cambiar');
      expect(find.byType(tipoArmazon(v)), findsOneWidget);
    });
  }

  test('la primera vez abre en la A; después, en la última usada', () async {
    SharedPreferences.setMockInitialValues({});
    expect((await VarianteActual.cargar()).valor, Variante.a);
    await (await VarianteActual.cargar()).cambiar(Variante.c);
    expect((await VarianteActual.cargar()).valor, Variante.c);
  });

  for (final v in Variante.values) {
    group('Variante ${v.letra} · ${v.nombre}', () {
      testWidgets('arranca en el daily, con el elemento principal y la pastilla', (tester) async {
        final m = await montarVariantes(tester, variante: v);
        expect(find.byType(tipoArmazon(v)), findsOneWidget);
        expect(find.byType(QuizScreen), findsOneWidget);
        expect(sobre(tester).isVisible, isTrue);
        // La ancla del «en la barra está todo lo demás» existe, una sola vez y dentro de la pantalla.
        final anclas = m.tutoriales.anclas(anclaNavPestanas).toList();
        expect(anclas, hasLength(1));
        final box = anclas.single.currentContext!.findRenderObject()! as RenderBox;
        final r = box.localToGlobal(Offset.zero) & box.size;
        expect(r.bottom, lessThanOrEqualTo(844.5));
        expect(r.top, greaterThan(500), reason: 'el elemento principal va abajo, lejos del sobre');
        expect(clave('variantes.pastilla'), findsOneWidget);
      });

      testWidgets('pestanaPedida lleva a cada sección', (tester) async {
        await montarVariantes(tester, variante: v);
        for (final p in [PestanaApp.studio, PestanaApp.versus, PestanaApp.premium, PestanaApp.perfil, PestanaApp.quiz]) {
          pestanaPedida.value = p;
          await bombear(tester, 10);
          expect(pestanaPedida.value, isNull, reason: 'se consume');
          final s = seccionDePestana(p);
          if (s == Seccion.daily) {
            expect(sobre(tester).isVisible, isTrue, reason: '$p → daily');
          } else {
            expect(portada(v, s), findsOneWidget, reason: '$p → $s');
            expect(sobre(tester).isVisible, isFalse);
          }
        }
      });

      testWidgets('las anclas de Studio están en su portada, una vez cada una', (tester) async {
        final m = await montarVariantes(tester, variante: v);
        await irA(tester, v, Seccion.studio);
        for (final a in [anclaStudioSimulacro, anclaStudioMazos, anclaStudioFlashcards, anclaStudioSimulacros]) {
          expect(m.tutoriales.anclas(a), hasLength(1), reason: a);
        }
      });

      testWidgets('atrás con un tutorial abierto no cierra la app (y lo salta)', (tester) async {
        final m = await montarVariantes(tester, variante: v, daily: EstadoDaily.listo, tutorialesVistos: false);
        // El del daily arranca solo con el sobre a la vista: es la RAÍZ, donde el atrás cerraría la app.
        await esperarTutorial(tester, m, tutorialDaily.id);
        expect(await atrasCierraLaApp(tester), isFalse);
        expect(m.tutoriales.enCurso, isNull, reason: 'el atrás salta el tutorial');
        expect(sobre(tester).isVisible, isTrue, reason: 'y la app sigue en el daily');
        // Sin nada encima, el atrás en la raíz sí deja salir (lo esperable).
        expect(await atrasCierraLaApp(tester), isTrue);
      });

      testWidgets('atrás con una celebración encima no cierra la app', (tester) async {
        await montarVariantes(tester, variante: v);
        final progreso = leer<ProgressProvider>(tester);
        progreso.permitirCelebracion();
        progreso.simularLogro(SimulacionLogro.nivel);
        await bombear(tester, 4);
        expect(progreso.celebracionLista, isTrue);
        expect(await atrasCierraLaApp(tester), isFalse);
        await tester.pump(const Duration(seconds: 6));
      });

      testWidgets('el atrás sube un nivel dentro de la variante', (tester) async {
        await montarVariantes(tester, variante: v);
        await irA(tester, v, Seccion.studio);
        expect(await atrasCierraLaApp(tester), isFalse);
        // A: tarjeta → cartera → daily. B: sección → daily. C: capítulo → Hoy → daily.
        for (var i = 0; i < 3 && !sobre(tester).isVisible; i++) {
          expect(await atrasCierraLaApp(tester), isFalse);
        }
        await bombear(tester, 6);
        expect(sobre(tester).isVisible, isTrue);
      });

      testWidgets('cambiar de variante conserva la sesión y vuelve al daily', (tester) async {
        final m = await montarVariantes(tester, variante: v);
        final auth = m.authProvider;
        final token = m.api.session?.accessToken;
        expect(auth.status, AuthStatus.authenticated);
        await irA(tester, v, Seccion.studio);

        final otra = Variante.values[(v.index + 1) % 3];
        await tocar(tester, clave('variantes.pastilla'), veces: 3);
        await tocar(tester, clave('variantes.pastilla.${otra.letra}'), veces: 12);

        expect(find.byType(tipoArmazon(otra)), findsOneWidget);
        expect(find.byType(tipoArmazon(v)), findsNothing);
        expect(identical(leer<AuthProvider>(tester), auth), isTrue, reason: 'el mismo AuthProvider');
        expect(auth.status, AuthStatus.authenticated);
        expect(m.api.session?.accessToken, token);
        expect(find.byType(LoginScreen), findsNothing);
        expect(sobre(tester).isVisible, isTrue, reason: 'la variante nueva se monta en el daily');
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(VarianteActual.clave), otra.name);
      });

      testWidgets('la pulsación larga en el elemento principal ofrece cambiar de variante', (tester) async {
        await montarVariantes(tester, variante: v);
        final principal = switch (v) {
          Variante.a => clave('a.canto'),
          Variante.b => clave('b.orbe'),
          Variante.c => clave('c.buscar'),
          Variante.d => null,
        };
        // En la D, la pulsación larga de la isla son los atajos de cada icono; la variante se cambia
        // con la pastilla o en Perfil → Navegación.
        if (principal == null) {
          await tocarAjuste(tester, v, 'navegacion');
          expect(clave('variantes.hoja.A'), findsOneWidget);
          await tocar(tester, clave('variantes.hoja.${Variante.values[(v.index + 2) % Variante.values.length].letra}'), veces: 12);
          expect(find.byType(tipoArmazon(Variante.values[(v.index + 2) % Variante.values.length])), findsOneWidget);
          return;
        }
        await tester.longPress(principal);
        await bombear(tester, 8);
        expect(clave('variantes.hoja.A'), findsOneWidget);
        await tocar(tester, clave('variantes.hoja.${Variante.values[(v.index + 2) % 3].letra}'), veces: 12);
        expect(find.byType(tipoArmazon(Variante.values[(v.index + 2) % 3])), findsOneWidget);
      });

      testWidgets('ningún gesto de la navegación le quita el arrastre al sobre', (tester) async {
        await montarVariantes(tester, variante: v, daily: EstadoDaily.listo);
        // Arrastres que empiezan en el centro del sobre, en las cuatro direcciones.
        const centro = Offset(195, 392);
        for (final d in const [Offset(0, -260), Offset(0, 220), Offset(-160, 0), Offset(160, 0)]) {
          final g = await tester.startGesture(centro);
          await g.moveBy(d * 0.1);
          await tester.pump();
          await g.moveBy(d * 0.9);
          await tester.pump();
          await g.up();
          await bombear(tester, 6);
          expect(sobre(tester).isVisible, isTrue, reason: 'arrastre $d desde el sobre');
          expect(find.byType(QuizScreen), findsOneWidget);
        }
      });

      testWidgets('lo que no se ve no anima', (tester) async {
        await montarVariantes(tester, variante: v);
        await irA(tester, v, Seccion.studio);
        final dailyCtx = tester.element(find.byKey(const ValueKey('quiz'), skipOffstage: false));
        expect(TickerMode.valuesOf(dailyCtx).enabled, isFalse, reason: 'el daily, fuera de la vista');
        await irA(tester, v, Seccion.daily);
        final studioCtx = tester.element(find.byType(tipoPortada(v, Seccion.studio), skipOffstage: false));
        expect(TickerMode.valuesOf(studioCtx).enabled, isFalse, reason: 'Studio, fuera de la vista');
        expect(TickerMode.valuesOf(tester.element(find.byKey(const ValueKey('quiz')))).enabled, isTrue);
      });

      testWidgets('un gesto no reconstruye las pantallas en cada fotograma', (tester) async {
        await montarVariantes(tester, variante: v);
        await irA(tester, v, Seccion.studio);
        await irA(tester, v, Seccion.daily);
        final studio = tester.widget(find.byType(tipoPortada(v, Seccion.studio), skipOffstage: false));
        // Un gesto lento del elemento principal, fotograma a fotograma.
        final principal = switch (v) {
          Variante.a => clave('a.canto'),
          Variante.b => clave('b.orbe'),
          Variante.c => clave('c.barra'),
          Variante.d => clave('d.isla'),
        };
        final g = await tester.startGesture(tester.getCenter(principal));
        await g.moveBy(const Offset(0, -20));
        await tester.pump();
        final daily = tester.widget(find.byKey(const ValueKey('quiz'), skipOffstage: false));
        for (var i = 0; i < 6; i++) {
          await g.moveBy(const Offset(0, -12));
          await tester.pump(const Duration(milliseconds: 16));
          expect(identical(tester.widget(find.byKey(const ValueKey('quiz'), skipOffstage: false)), daily), isTrue,
              reason: 'el sobre no se reconstruye en cada fotograma del gesto');
          expect(identical(tester.widget(find.byType(tipoPortada(v, Seccion.studio), skipOffstage: false)), studio), isTrue);
        }
        await g.up();
        await bombear(tester, 10);
      });

      testWidgets('el contador de avisos se refresca al volver a la app', (tester) async {
        final m = await montarVariantes(tester, variante: v);
        final antes = m.red.pedidas.where((r) => r.url.path.endsWith('/unread-count')).length;
        // Salir de la app y volver, con los estados en el orden en que los manda Android.
        for (final e in const [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(e);
        }
        await bombear(tester, 4);
        expect(m.red.pedidas.where((r) => r.url.path.endsWith('/unread-count')).length, greaterThan(antes));
      });

      for (final tam in const [Size(360, 640), Size(1280, 800), Size(800, 1280)]) {
        testWidgets('sin desbordes a ${tam.width.toInt()}×${tam.height.toInt()}', (tester) async {
          await montarVariantes(tester, variante: v, tamano: tam);
          for (final s in [Seccion.studio, Seccion.versus, Seccion.panel, Seccion.perfil, Seccion.daily]) {
            await irA(tester, v, s);
            if (s != Seccion.daily) expect(portada(v, s), findsOneWidget, reason: '$s a $tam');
          }
          expect(sobre(tester).isVisible, isTrue);
        });
      }
    });
  }

  testWidgets('D: arrastrar el dedo por la isla y soltar lleva a la sección de debajo', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    final desde = tester.getCenter(clave('d.tab.daily'));
    final hasta = tester.getCenter(clave('d.tab.perfil'));
    final g = await tester.startGesture(desde);
    // Paso a paso, como un dedo: la lente lo sigue y cada sección que cruza es un toque háptico.
    for (var i = 1; i <= 8; i++) {
      await g.moveTo(Offset.lerp(desde, hasta, i / 8)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Perfil'), findsWidgets, reason: 'el rótulo flotante dice adónde vas');
    await g.up();
    await bombear(tester, 12);
    expect(portada(Variante.d, Seccion.perfil), findsOneWidget);
    expect(sobre(tester).isVisible, isFalse);
  });

  testWidgets('D: la isla se recoge al bajar leyendo y vuelve al subir', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await irA(tester, Variante.d, Seccion.studio);
    double ancho() => tester.getSize(find.descendant(of: clave('d.isla'), matching: find.byType(Container)).first).width;
    final abierta = ancho();
    await tester.drag(listaDe(Variante.d, Seccion.studio), const Offset(0, -500));
    await bombear(tester, 10);
    expect(ancho(), lessThan(abierta * 0.5), reason: 'recogida en una píldora');
    await tester.drag(listaDe(Variante.d, Seccion.studio), const Offset(0, 200));
    await bombear(tester, 10);
    expect(ancho(), closeTo(abierta, 1), reason: 'vuelve al subir');
  });

  testWidgets('D: abrir una herramienta aparta y desenfoca Studio, y al cerrar todo vuelve', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await irA(tester, Variante.d, Seccion.studio);
    await bajarHasta(tester, clave('d.her.electros'), lista: listaDe(Variante.d, Seccion.studio));
    await tester.tap(clave('d.her.electros'));
    // Con el Studio de pegatina, antes se ve la pulsación de la tarjeta (se hunde y vuelve); la
    // herramienta se monta al acabar. Desde ese fotograma, lo de siempre.
    for (var i = 0; i < 40 && find.byType(ElectrosHubScreen, skipOffstage: false).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(ElectrosHubScreen, skipOffstage: false), findsOneWidget, reason: 'la herramienta se monta');
    // El primer fotograma monta la herramienta y no cuenta como tiempo de animación: en el
    // siguiente la tarjeta aún está casi en su sitio (nada de aparecer a media apertura).
    await tester.pump(const Duration(milliseconds: 120));
    expect(profundidadSeda.value, lessThan(0.05), reason: 'sin salto tras el fotograma caro');
    await tester.pump(const Duration(milliseconds: 120));
    expect(profundidadSeda.value, greaterThan(0.2), reason: 'Studio retrocede mientras se abre');
    expect(find.byType(BackdropFilter), findsWidgets, reason: 'lo de detrás se desenfoca');
    await bombear(tester, 10);
    expect(profundidadSeda.value, closeTo(1, 0.01));
    expect(find.byType(ElectrosHubScreen), findsOneWidget);
    await cerrarArriba(tester);
    await bombear(tester, 6);
    expect(find.byType(ElectrosHubScreen), findsNothing);
    expect(profundidadSeda.value, 0, reason: 'Studio vuelve a su sitio');
    expect(portada(Variante.d, Seccion.studio), findsOneWidget);
  });

  testWidgets('la pregunta de los recordatorios sale el primer arranque, una sola vez', (tester) async {
    await montarVariantes(tester, primerArranque: true);
    await bombear(tester, 20);
    expect(find.text('¿Activar recordatorios?'), findsOneWidget);
    await tocar(tester, find.text('Ahora no'), veces: 6);
    expect(find.text('¿Activar recordatorios?'), findsNothing);
    // Cambiar de variante no vuelve a preguntar.
    await tocar(tester, clave('variantes.pastilla'), veces: 3);
    await tocar(tester, clave('variantes.pastilla.B'), veces: 20);
    expect(find.text('¿Activar recordatorios?'), findsNothing);
  });
}
