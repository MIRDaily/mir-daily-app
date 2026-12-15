// Los cinco Perfil de la D (el de siempre, Retrato, Capas, Claro y Esencial): cuál sale, cómo se cambia y se guarda,
// que cada uno lleva a lo mismo que el de siempre, y que no desbordan en ningún tamaño.
//
// Las capturas no corren en la batería normal: solo con la variable CAPTURAS_PERFIL, que dice dónde
// dejarlas.
//
//   CAPTURAS_PERFIL=<carpeta> flutter test test/variantes/perfil_seda_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/features/profile/screens/avisos_screen.dart';
import 'package:mirdaily_app/features/profile/screens/creditos_screen.dart';
import 'package:mirdaily_app/features/musica/musica_screen.dart';
import 'package:mirdaily_app/variantes/comun/escaparate_premium.dart';
import 'package:mirdaily_app/features/profile/widgets/profile_card.dart';
import 'package:mirdaily_app/features/profile/widgets/progress_section.dart';
import 'package:mirdaily_app/features/progress/widgets/anillo_nivel.dart';
import 'package:mirdaily_app/variantes/comun/ajustes.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/perfil/carne_3d_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/perfil/estilo_perfil_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/perfil/perfil_capas_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/perfil/perfil_claro_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/perfil/perfil_esencial_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/perfil/perfil_retrato_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/portadas_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/ruta_seda.dart' show profundidadSeda;
import 'package:mirdaily_app/variantes/d_seda/tema_seda.dart' show kFondoSeda;

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

final String? _carpeta = Platform.environment['CAPTURAS_PERFIL'];

Future<Montaje> _montar(WidgetTester tester, {EstiloPerfil? estilo, Size tamano = const Size(390, 844)}) => montarVariantes(
      tester,
      variante: Variante.d,
      tamano: tamano,
      prefs: {if (estilo != null) EstiloPerfilSeda.clave: estilo.guardado},
    );

Finder get _lista => listaDe(Variante.d, Seccion.perfil);

Future<void> _foto(WidgetTester tester, String nombre) =>
    expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/$nombre.png')));

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    EstiloPerfilSeda.olvidar();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  group('cuál sale', () {
    testWidgets('sin elegir nada, el Esencial', (tester) async {
      await _montar(tester);
      await irA(tester, Variante.d, Seccion.perfil);
      expect(find.byType(PerfilEsencialSeda), findsOneWidget);
      for (final otro in [PortadaPerfilSeda, PerfilRetratoSeda, PerfilCapasSeda, PerfilClaroSeda]) {
        expect(find.byType(otro, skipOffstage: false), findsNothing);
      }
    });

    for (final (e, tipo) in const [
      (EstiloPerfil.deSiempre, PortadaPerfilSeda),
      (EstiloPerfil.retrato, PerfilRetratoSeda),
      (EstiloPerfil.capas, PerfilCapasSeda),
      (EstiloPerfil.claro, PerfilClaroSeda),
      (EstiloPerfil.esencial, PerfilEsencialSeda),
    ]) {
      testWidgets('con «${e.nombre}» guardado, ese', (tester) async {
        await _montar(tester, estilo: e);
        await irA(tester, Variante.d, Seccion.perfil);
        expect(find.byType(tipo), findsOneWidget);
      });
    }
  });

  group('cambiar de estilo', () {
    testWidgets('desde el Retrato: Diseño → Estilo del perfil → Capas, y se guarda', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.retrato);
      await tocarAjuste(tester, Variante.d, 'estilo_perfil');
      expect(find.text('Estilo del perfil'), findsWidgets);
      await tocar(tester, clave('perfil.estilo.capas'), veces: 12);
      expect(find.byType(PerfilCapasSeda), findsOneWidget);
      expect(find.byType(PerfilRetratoSeda, skipOffstage: false), findsNothing);
      expect((await SharedPreferences.getInstance()).getString(EstiloPerfilSeda.clave), 'capas');
    });

    testWidgets('desde el de siempre, con la pulsación larga en Perfil', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.deSiempre);
      await irA(tester, Variante.d, Seccion.perfil);
      await tester.longPress(clave('d.tab.perfil'));
      await bombear(tester, 8);
      await tocar(tester, clave('d.rapida.estilo_perfil'), veces: 12);
      await tocar(tester, clave('perfil.estilo.retrato'), veces: 12);
      expect(find.byType(PerfilRetratoSeda), findsOneWidget);
      expect((await SharedPreferences.getInstance()).getString(EstiloPerfilSeda.clave), 'retrato');
    });

    testWidgets('elegir el que ya está no cierra ni cambia nada', (tester) async {
      await _montar(tester);
      await tocarAjuste(tester, Variante.d, 'estilo_perfil');
      await tocar(tester, clave('perfil.estilo.esencial'), veces: 8);
      expect(find.text('Cómo se ve esta pantalla. Lo puedes cambiar cuando quieras.'), findsOneWidget);
      expect((await SharedPreferences.getInstance()).getString(EstiloPerfilSeda.clave), isNull);
    });
  });

  group('Retrato', () {
    testWidgets('los botones llevan a lo de siempre', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.retrato);
      await irA(tester, Variante.d, Seccion.perfil);
      expect(find.textContaining('Nivel 12'), findsWidgets, reason: 'el rango bajo el nombre');
      await tocar(tester, clave('d.carne'), veces: 8);
      expect(find.byType(ProfileCard), findsOneWidget);
      await cerrarArriba(tester);
      await tocar(tester, clave('d.progreso'), veces: 8);
      expect(find.byType(ProgressSection), findsOneWidget);
      await cerrarArriba(tester);
      await tocar(tester, clave('ajuste.inbox'), veces: 12);
      expect(find.byType(AvisosScreen), findsOneWidget);
      await cerrarArriba(tester);
      await tester.pump(const Duration(seconds: 1));
      await tocar(tester, clave('ajuste.creditos'), veces: 12);
      expect(find.byType(CreditosScreen), findsOneWidget);
      await cerrarArriba(tester);
      await tester.pump(const Duration(seconds: 1));
      await tocar(tester, clave('ajuste.notificaciones'), veces: 8);
      expect(find.byType(HojaNotificaciones), findsOneWidget);
    });

    testWidgets('lo que tiene botón no se repite en las listas', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.retrato);
      await irA(tester, Variante.d, Seccion.perfil);
      for (final id in ['datos', 'inbox', 'creditos', 'notificaciones', 'ayuda']) {
        expect(find.byKey(ValueKey('ajuste.$id'), skipOffstage: false), findsOneWidget, reason: id);
      }
    });
  });

  group('Capas', () {
    testWidgets('las pestañas cambian el contenido', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.capas);
      await irA(tester, Variante.d, Seccion.perfil);
      expect(find.byKey(const ValueKey('d.progreso')), findsOneWidget);
      expect(find.byKey(const ValueKey('d.carne'), skipOffstage: false), findsOneWidget, reason: 'el carné, en «Tú»');
      expect(find.byType(ProfileCard, skipOffstage: false), findsNothing, reason: 'y no montado hasta tocarlo');
      expect(find.byKey(const ValueKey('ajuste.datos'), skipOffstage: false), findsNothing);
      await tocar(tester, clave('capas.pestana.1'), veces: 10);
      expect(find.byKey(const ValueKey('d.progreso'), skipOffstage: false), findsNothing);
      for (final id in ['avatar', 'datos', 'inbox', 'creditos', 'notificaciones', 'estilo_perfil', 'musica']) {
        expect(find.byKey(ValueKey('ajuste.$id'), skipOffstage: false), findsOneWidget, reason: id);
      }
      await tocar(tester, clave('capas.pestana.0'), veces: 10);
      expect(find.byKey(const ValueKey('d.progreso')), findsOneWidget);
    });

    testWidgets('el buscador encuentra sin tildes y dice cuando no hay nada', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.capas);
      await irA(tester, Variante.d, Seccion.perfil);
      await tocar(tester, clave('capas.pestana.1'), veces: 10);
      await tester.enterText(clave('capas.buscar'), 'musica');
      await bombear(tester, 6);
      expect(find.byKey(const ValueKey('ajuste.musica')), findsOneWidget);
      expect(find.byKey(const ValueKey('ajuste.musica_carga')), findsOneWidget);
      expect(find.byKey(const ValueKey('ajuste.privacidad'), skipOffstage: false), findsNothing);
      await tester.enterText(clave('capas.buscar'), 'borrar cuenta');
      await bombear(tester, 6);
      expect(find.byKey(const ValueKey('ajuste.privacidad')), findsOneWidget);
      await tester.enterText(clave('capas.buscar'), 'zzz');
      await bombear(tester, 6);
      expect(find.text('Nada con «zzz»'), findsOneWidget);
    });

    testWidgets('al bajar, la cabecera se pliega en barra (el avatar va a la izquierda)', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.capas);
      await irA(tester, Variante.d, Seccion.perfil);
      final antes = tester.getRect(clave('d.avatar'));
      await tester.drag(_lista, const Offset(0, -400));
      await bombear(tester, 10);
      final despues = tester.getRect(clave('d.avatar'));
      expect(despues.width, lessThan(antes.width * 0.5));
      expect(despues.center.dx, lessThan(antes.center.dx - 100));
      expect(find.byKey(const ValueKey('capas.pestana.1')), findsOneWidget, reason: 'las pestañas siguen a la vista');
    });

    testWidgets('lleva a lo de siempre: progreso, datos y cerrar sesión', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.capas);
      await irA(tester, Variante.d, Seccion.perfil);
      await tocar(tester, clave('d.progreso'), veces: 8);
      expect(find.byType(ProgressSection), findsOneWidget);
      await cerrarArriba(tester);
      await tocar(tester, clave('d.editar'), veces: 8);
      expect(find.text('Tus datos'), findsWidgets);
      await cerrarArriba(tester);
      await tocar(tester, clave('capas.pestana.1'), veces: 10);
      await bajarHasta(tester, clave('ajuste.cerrar_sesion'), lista: _lista);
      await tocar(tester, clave('ajuste.cerrar_sesion'), veces: 8);
      expect(find.text('Volverás a la pantalla de inicio de sesión.'), findsOneWidget);
    });
  });

  group('Claro', () {
    testWidgets('los botones y el nivel llevan a lo de siempre', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.claro);
      await irA(tester, Variante.d, Seccion.perfil);
      expect(find.textContaining('Nivel 12'), findsWidgets, reason: 'el rango bajo el nombre');
      await tocar(tester, clave('d.editar'), veces: 8);
      expect(find.text('Tus datos'), findsWidgets);
      await cerrarArriba(tester);
      await tocar(tester, clave('d.carne'), veces: 8);
      expect(find.byType(ProfileCard), findsOneWidget);
      await cerrarArriba(tester);
      await tocar(tester, clave('d.progreso'), veces: 8);
      expect(find.byType(ProgressSection), findsOneWidget);
    });

    testWidgets('todos los ajustes están en sus listas, una vez', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.claro);
      await irA(tester, Variante.d, Seccion.perfil);
      for (final id in [
        'avatar', 'datos', 'rehacer', 'creditos', 'inbox', 'privacidad', 'ayuda', 'navegacion', 'estilo_perfil',
        'estilo_studio', 'estilo_panel', 'estilo_daily', 'estilo_versus', 'notificaciones', 'tutoriales', 'sobre', 'novedades',
        'musica', 'musica_carga', 'premium', 'cerrar_sesion',
      ]) {
        expect(find.byKey(ValueKey('ajuste.$id'), skipOffstage: false), findsOneWidget, reason: id);
      }
    });

    testWidgets('el fondo es el papel de las demás pantallas (sin corte al deslizar)', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.claro);
      await irA(tester, Variante.d, Seccion.perfil);
      final fondo = tester
          .widgetList<ColoredBox>(find.descendant(of: find.byType(PerfilClaroSeda), matching: find.byType(ColoredBox)))
          .first
          .color;
      expect(fondo, kFondoSeda);
    });

    testWidgets('cada interruptor lleva el color de su fila', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.claro);
      await irA(tester, Variante.d, Seccion.perfil);
      Color? pista(String id) => tester
          .widget<Switch>(find.descendant(of: find.byKey(ValueKey('ajuste.$id'), skipOffstage: false), matching: find.byType(Switch, skipOffstage: false)))
          .activeTrackColor;
      expect(pista('estilo_studio'), isNot(pista('estilo_panel')));
      expect(pista('estilo_panel'), isNot(pista('estilo_daily')));
      expect(pista('estilo_daily'), isNot(pista('estilo_versus')));
    });
  });

  group('Esencial', () {
    testWidgets('quién eres, una vez: ni cifras ni actividad (están en el Panel)', (tester) async {
      await _montar(tester);
      await irA(tester, Variante.d, Seccion.perfil);
      final aqui = find.byType(PerfilEsencialSeda);
      Finder texto(Pattern p) => find.descendant(of: aqui, matching: find.textContaining(p));
      expect(texto('Residente de prueba'), findsOneWidget);
      expect(texto('@residente'), findsOneWidget);
      expect(texto('Nivel 12'), findsOneWidget, reason: 'el nivel, una sola vez');
      for (final fuera in ['Racha', 'Récord', 'Dailys', 'XP', 'Actividad', 'últimos 30']) {
        expect(find.descendant(of: aqui, matching: find.textContaining(fuera, skipOffstage: false), skipOffstage: false), findsNothing,
            reason: fuera);
      }
      expect(find.descendant(of: aqui, matching: find.text('Activado', skipOffstage: false), skipOffstage: false), findsNothing,
          reason: 'el interruptor ya dice si está activo');
    });

    testWidgets('cada acción, en un solo sitio', (tester) async {
      await _montar(tester);
      await irA(tester, Variante.d, Seccion.perfil);
      for (final id in [
        'ajuste.avatar', 'ajuste.datos', 'd.carne', 'ajuste.inbox', 'ajuste.creditos', 'ajuste.premium', 'ajuste.notificaciones',
        'ajuste.tutoriales', 'ajuste.sobre', 'ajuste.musica', 'ajuste.musica_carga', 'ajuste.navegacion', 'ajuste.estilo_perfil',
        'ajuste.estilo_studio', 'ajuste.estilo_panel', 'ajuste.estilo_daily', 'ajuste.estilo_versus', 'ajuste.ayuda', 'ajuste.privacidad',
        'ajuste.rehacer', 'ajuste.novedades', 'ajuste.cerrar_sesion', 'd.progreso',
      ]) {
        expect(find.byKey(ValueKey(id), skipOffstage: false), findsOneWidget, reason: id);
      }
      expect(find.text('Cambiar avatar', skipOffstage: false), findsNothing, reason: 'el avatar se cambia tocando la foto');
      expect(find.text('Tu carné', skipOffstage: false), findsNothing);
    });

    testWidgets('la foto cambia el avatar; el nivel abre el progreso; el carné, su hoja', (tester) async {
      await _montar(tester);
      await irA(tester, Variante.d, Seccion.perfil);
      await tocar(tester, clave('ajuste.avatar'), veces: 8);
      expect(find.text('Elige tu avatar'), findsOneWidget);
      await cerrarArriba(tester);
      await tocar(tester, clave('d.progreso'), veces: 8);
      expect(find.byType(ProgressSection), findsOneWidget);
      await cerrarArriba(tester);
      await tocarAjuste(tester, Variante.d, 'datos');
      expect(find.text('Tus datos'), findsWidgets);
      await cerrarArriba(tester);
      await bajarHasta(tester, clave('d.carne'), lista: _lista);
      await Scrollable.ensureVisible(tester.element(clave('d.carne')), alignment: 0.4);
      await bombear(tester, 6);
      await tocar(tester, clave('d.carne'), veces: 8);
      expect(find.byType(ProfileCard), findsOneWidget);
    });
  });

  group('Esencial: el carné flotante y la transición sencilla', () {
    Future<void> abrirCarne(WidgetTester tester) async {
      await irA(tester, Variante.d, Seccion.perfil);
      await bajarHasta(tester, clave('d.carne'), lista: _lista);
      await Scrollable.ensureVisible(tester.element(clave('d.carne')), alignment: 0.4);
      await bombear(tester, 6);
      await tocar(tester, clave('d.carne'), veces: 8);
    }

    testWidgets('el carné no existe hasta tocarlo y se va al cerrarlo', (tester) async {
      await _montar(tester);
      await irA(tester, Variante.d, Seccion.perfil);
      expect(find.byType(Carne3D, skipOffstage: false), findsNothing);
      expect(find.byType(ProfileCard, skipOffstage: false), findsNothing);
      await abrirCarne(tester);
      expect(find.byType(Carne3D), findsOneWidget);
      expect(find.byType(ProfileCard), findsOneWidget);
      await tocar(tester, clave('carne3d.cerrar'), veces: 8);
      expect(find.byType(Carne3D, skipOffstage: false), findsNothing);
      // Y tocando el velo, también.
      await abrirCarne(tester);
      await tester.tapAt(const Offset(30, 120));
      await bombear(tester, 8);
      expect(find.byType(Carne3D, skipOffstage: false), findsNothing);
    });

    testWidgets('se inclina con el dedo, vuelve sola y se da la vuelta', (tester) async {
      await _montar(tester);
      await abrirCarne(tester);
      final tarjeta = find.byKey(const ValueKey('carne3d.tarjeta'));
      final g = await tester.startGesture(tester.getCenter(tarjeta));
      for (var i = 0; i < 6; i++) {
        await g.moveBy(const Offset(14, 8));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.takeException(), isNull);
      await g.up();
      await bombear(tester, 10);
      expect(find.text('Carné de estudio'), findsNothing, reason: 'sin girar, se ve la cara');
      await tocar(tester, clave('carne3d.vuelta'), veces: 14);
      expect(find.text('Carné de estudio'), findsOneWidget, reason: 'del revés, el dorso');
      // Y un deslizamiento rápido de lado la vuelve a girar.
      await tester.fling(tarjeta, const Offset(-220, 0), 1600);
      await bombear(tester, 14);
      expect(find.text('Carné de estudio'), findsNothing);
      // Los toques de la cara siguen funcionando: el engranaje elige los campos.
      await tocar(tester, find.descendant(of: find.byType(ProfileCard), matching: find.byIcon(Icons.tune_rounded)), veces: 8);
      expect(find.byType(BottomSheet), findsWidgets);
    });

    testWidgets('Inbox, Créditos, Música y PRO entran sin la transición de Studio', (tester) async {
      await _montar(tester);
      for (final (id, pantalla) in [
        ('inbox', AvisosScreen),
        ('creditos', CreditosScreen),
        ('premium', EscaparatePremium),
        ('musica', MusicaScreen),
      ]) {
        await irA(tester, Variante.d, Seccion.perfil);
        await bajarHasta(tester, clave('ajuste.$id'), lista: _lista);
        await Scrollable.ensureVisible(tester.element(clave('ajuste.$id')), alignment: 0.4);
        await bombear(tester, 6);
        await tester.tap(clave('ajuste.$id'));
        var maximo = 0.0;
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          if (profundidadSeda.value > maximo) maximo = profundidadSeda.value;
        }
        expect(find.byType(pantalla), findsOneWidget, reason: id);
        expect(maximo, 0, reason: '$id: la portada no retrocede (eso es de Studio)');
        await cerrarArriba(tester);
        await tester.pump(const Duration(seconds: 1));
      }
    });
  });

  group('el carné flotante, en los cinco Perfil', () {
    for (final e in EstiloPerfil.values) {
      testWidgets(e.nombre, (tester) async {
        await _montar(tester, estilo: e);
        await irA(tester, Variante.d, Seccion.perfil);
        expect(find.byType(Carne3D, skipOffstage: false), findsNothing);
        expect(find.byType(ProfileCard, skipOffstage: false), findsNothing, reason: 'no se monta hasta tocarlo');
        await bajarHasta(tester, clave('d.carne'), lista: _lista);
        await Scrollable.ensureVisible(tester.element(clave('d.carne')), alignment: 0.4);
        await bombear(tester, 6);
        await tocar(tester, clave('d.carne'), veces: 8);
        expect(find.byType(Carne3D), findsOneWidget);
        expect(find.byType(ProfileCard), findsOneWidget);
        await tocar(tester, clave('carne3d.cerrar'), veces: 8);
        expect(find.byType(Carne3D, skipOffstage: false), findsNothing);
      });
    }
  });

  testWidgets('la isla lleva la foto del perfil, con el aro del nivel', (tester) async {
    await _montar(tester);
    final perfil = find.byKey(const ValueKey('d.tab.perfil'));
    expect(find.descendant(of: perfil, matching: find.byType(Image)), findsOneWidget);
    expect(find.descendant(of: perfil, matching: find.byType(AnilloNivel)), findsOneWidget);
    expect(find.descendant(of: perfil, matching: find.byIcon(Icons.person_outline_rounded)), findsNothing);
  });

  group('sin desbordes', () {
    for (final e in [EstiloPerfil.retrato, EstiloPerfil.capas, EstiloPerfil.claro, EstiloPerfil.esencial]) {
      for (final tam in const [Size(360, 640), Size(390, 844), Size(1280, 800), Size(800, 1280)]) {
        testWidgets('${e.nombre} a ${tam.width.toInt()}×${tam.height.toInt()}', (tester) async {
          await _montar(tester, estilo: e, tamano: tam);
          await irA(tester, Variante.d, Seccion.perfil);
          await tester.fling(_lista, const Offset(0, -3000), 3000);
          await bombear(tester, 12);
          if (e == EstiloPerfil.capas) {
            await tocar(tester, clave('capas.pestana.1'), veces: 10);
            await tester.fling(_lista, const Offset(0, -3000), 3000);
            await bombear(tester, 12);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('capturas', skip: _carpeta == null, () {
    for (final ancho in const [390.0, 360.0]) {
      final n = ancho.round();
      testWidgets('Retrato a $n', (tester) async {
        await _montar(tester, estilo: EstiloPerfil.retrato, tamano: Size(ancho, 844));
        await irA(tester, Variante.d, Seccion.perfil);
        await bombear(tester, 20);
        await _foto(tester, 'retrato_${n}_1');
        await tester.drag(_lista, const Offset(0, -620));
        await bombear(tester, 12);
        await _foto(tester, 'retrato_${n}_2');
        await tester.drag(_lista, const Offset(0, -700));
        await bombear(tester, 12);
        await _foto(tester, 'retrato_${n}_3');
        await tester.fling(_lista, const Offset(0, -4000), 4000);
        await bombear(tester, 16);
        await _foto(tester, 'retrato_${n}_4');
      });

      testWidgets('Esencial a $n', (tester) async {
        await _montar(tester, tamano: Size(ancho, 844));
        await irA(tester, Variante.d, Seccion.perfil);
        await bombear(tester, 20);
        await _foto(tester, 'esencial_${n}_1');
        await tester.drag(_lista, const Offset(0, -600));
        await bombear(tester, 12);
        await _foto(tester, 'esencial_${n}_2');
        await tester.fling(_lista, const Offset(0, -4000), 4000);
        await bombear(tester, 16);
        await _foto(tester, 'esencial_${n}_3');
      });

      testWidgets('Claro a $n', (tester) async {
        await _montar(tester, estilo: EstiloPerfil.claro, tamano: Size(ancho, 844));
        await irA(tester, Variante.d, Seccion.perfil);
        await bombear(tester, 20);
        await _foto(tester, 'claro_${n}_1');
        await tester.drag(_lista, const Offset(0, -640));
        await bombear(tester, 12);
        await _foto(tester, 'claro_${n}_2');
        await tester.drag(_lista, const Offset(0, -700));
        await bombear(tester, 12);
        await _foto(tester, 'claro_${n}_3');
        await tester.fling(_lista, const Offset(0, -4000), 4000);
        await bombear(tester, 16);
        await _foto(tester, 'claro_${n}_4');
      });

      testWidgets('Capas a $n', (tester) async {
        await _montar(tester, estilo: EstiloPerfil.capas, tamano: Size(ancho, 844));
        await irA(tester, Variante.d, Seccion.perfil);
        await bombear(tester, 20);
        await _foto(tester, 'capas_${n}_1');
        await tester.drag(_lista, const Offset(0, -240));
        await bombear(tester, 12);
        await _foto(tester, 'capas_${n}_2');
        await tester.drag(_lista, const Offset(0, -500));
        await bombear(tester, 12);
        await _foto(tester, 'capas_${n}_3');
        await tester.fling(_lista, const Offset(0, 4000), 4000);
        await bombear(tester, 16);
        await tocar(tester, clave('capas.pestana.1'), veces: 12);
        await _foto(tester, 'capas_${n}_4');
        await tester.drag(_lista, const Offset(0, -600));
        await bombear(tester, 12);
        await _foto(tester, 'capas_${n}_5');
      });
    }

    testWidgets('el plegado de Capas, paso a paso', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.capas);
      await irA(tester, Variante.d, Seccion.perfil);
      await bombear(tester, 20);
      for (var i = 1; i <= 3; i++) {
        await tester.drag(_lista, const Offset(0, -60));
        await tester.pump(const Duration(milliseconds: 400));
        await _foto(tester, 'capas_plegado_$i');
      }
    });

    testWidgets('el selector de estilo y el cambio', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.retrato);
      await tocarAjuste(tester, Variante.d, 'estilo_perfil');
      await bombear(tester, 6);
      await _foto(tester, 'selector_1');
      await tester.tap(clave('perfil.estilo.capas'));
      await tester.pump(const Duration(milliseconds: 200));
      await _foto(tester, 'selector_2');
      await bombear(tester, 4);
      await tester.pump(const Duration(milliseconds: 240));
      await _foto(tester, 'selector_3_entrando');
      await bombear(tester, 12);
      await _foto(tester, 'selector_4_capas');
    });

    testWidgets('el carné flotante del Esencial', (tester) async {
      await _montar(tester);
      await irA(tester, Variante.d, Seccion.perfil);
      await bajarHasta(tester, clave('d.carne'), lista: _lista);
      await Scrollable.ensureVisible(tester.element(clave('d.carne')), alignment: 0.4);
      await bombear(tester, 6);
      await tester.tap(clave('d.carne'));
      await tester.pump(const Duration(milliseconds: 180));
      await _foto(tester, 'carne3d_1_entrando');
      await bombear(tester, 10);
      await _foto(tester, 'carne3d_2_quieta');
      final g = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('carne3d.tarjeta'))));
      for (var i = 0; i < 8; i++) {
        await g.moveBy(const Offset(-12, 7));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await _foto(tester, 'carne3d_3_inclinada');
      await g.up();
      await bombear(tester, 10);
      await tester.tap(find.byKey(const ValueKey('carne3d.vuelta')));
      await tester.pump(const Duration(milliseconds: 260));
      await _foto(tester, 'carne3d_4_girando');
      await bombear(tester, 14);
      await _foto(tester, 'carne3d_5_dorso');
    });

    testWidgets('el carné y el progreso desde el Retrato', (tester) async {
      await _montar(tester, estilo: EstiloPerfil.retrato);
      await irA(tester, Variante.d, Seccion.perfil);
      await tocar(tester, clave('d.carne'), veces: 10);
      await _foto(tester, 'retrato_carne');
    });
  });
}
