// Cada destino del inventario (docs/variantes-navegacion/README.md) es alcanzable en A, B y C, por
// el camino que dice la tabla y con toques de verdad. Dobles sin red (ver arnes.dart).
//
//   flutter test test/variantes/destinos_test.dart
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:mirdaily_app/core/providers/settings_provider.dart';
import 'package:mirdaily_app/core/services/avisos_service.dart';
import 'package:mirdaily_app/features/daily/daily_quiz_screen.dart';
import 'package:mirdaily_app/features/medguess/medguess_screen.dart';
import 'package:mirdaily_app/features/musica/musica_screen.dart';
import 'package:mirdaily_app/features/onboarding/screens/onboarding_screen.dart';
import 'package:mirdaily_app/features/premium/widgets/panel_section.dart';
import 'package:mirdaily_app/variantes/d_seda/daily/flujo_daily_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/daily/resultados_daily_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/panel_tablero_seda.dart';
import 'package:mirdaily_app/features/profile/screens/avisos_screen.dart';
import 'package:mirdaily_app/features/profile/screens/creditos_screen.dart';
import 'package:mirdaily_app/features/profile/widgets/profile_card.dart';
import 'package:mirdaily_app/features/profile/widgets/progress_section.dart';
import 'package:mirdaily_app/features/progress/widgets/anillo_nivel.dart';
import 'package:mirdaily_app/features/quiz/game/pack_game_base.dart';
import 'package:mirdaily_app/features/quiz/widgets/pack_style_selector.dart';
import 'package:mirdaily_app/features/results/results_screen.dart';
import 'package:mirdaily_app/features/resumenes/resumenes_screen.dart';
import 'package:mirdaily_app/features/simulacro/simulacro_a_medida_sheet.dart';
import 'package:mirdaily_app/features/versus/services/versus_links.dart';
import 'package:mirdaily_app/variantes/d_seda/bienvenida_seda.dart';
import 'package:mirdaily_app/variantes/comun/acciones_versus.dart';
import 'package:mirdaily_app/variantes/comun/ajustes.dart';
import 'package:mirdaily_app/variantes/comun/destinos.dart';
import 'package:mirdaily_app/variantes/comun/escaparate_premium.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

T leer<T>(WidgetTester tester) =>
    Provider.of<T>(tester.element(find.byKey(const ValueKey('quiz'), skipOffstage: false)), listen: false);

/// Un destino: cómo se llega (en la variante dada) y cómo se sabe que se ha llegado.
class Destino {
  const Destino(this.n, this.nombre, this.prueba, {this.daily = EstadoDaily.hecho});

  final int n;
  final String nombre;
  final EstadoDaily daily;
  final Future<void> Function(WidgetTester tester, Variante v, Montaje m) prueba;
}

Future<void> _herramienta(WidgetTester tester, Variante v, String id, Type pantalla) async {
  await abrirHerramientaEn(tester, v, herramientaPorId(id));
  expect(find.byType(pantalla), findsOneWidget, reason: '$id en ${v.letra}');
  await cerrarArriba(tester);
  expect(find.byType(pantalla), findsNothing);
}

Future<void> _ajusteMuestra(WidgetTester tester, Variante v, String id, Finder resultado) async {
  await tocarAjuste(tester, v, id);
  expect(resultado, findsWidgets, reason: 'ajuste $id en ${v.letra}');
}

final List<Destino> destinos = [
  Destino(1, 'Sobre del daily (QuizScreen) al abrir y al volver', (tester, v, m) async {
    expect(find.byKey(const ValueKey('quiz')), findsOneWidget);
    expect(sobre(tester).isVisible, isTrue);
    await irA(tester, v, Seccion.studio);
    expect(sobre(tester).isVisible, isFalse, reason: 'fuera de la vista, el sobre no puede estar «visible»');
    await irA(tester, v, Seccion.daily);
    expect(find.byKey(const ValueKey('quiz')), findsOneWidget);
    expect(sobre(tester).isVisible, isTrue);
  }),
  Destino(2, 'Quiz del daily (DailyQuizScreen)', daily: EstadoDaily.listo, (tester, v, m) async {
    final juego = (tester.widget(find.byWidgetPredicate((w) => w is GameWidget)) as GameWidget).game as PackGameBase;
    // Lo que pasa al terminar de abrir el sobre (el gesto lo hace Flame; el resto es la app).
    juego.onComplete(juego.specialties);
    await bombear(tester, 10);
    // La D, por defecto, con el daily renovado: tras el sobre, sus cartas (y luego su quiz).
    expect(find.byType(v == Variante.d ? FlujoDailySeda : DailyQuizScreen), findsOneWidget);
  }),
  Destino(3, 'Resultados (ResultsScreen)', (tester, v, m) async {
    await tester.tap(find.text('Ver resultados'));
    await tester.pump();
    // Aviso de depuración que ya da la app de siempre (ResultsScreen pide el progreso en su
    // initState y el provider avisa en plena construcción). Es código del daily, que no se toca;
    // está anotado en el README. Se recoge para que no tumbe la prueba.
    final aviso = tester.takeException();
    if (aviso != null) expect('$aviso', contains('called during build'));
    await bombear(tester, 10);
    expect(find.byType(v == Variante.d ? ResultadosDailySeda : ResultsScreen), findsOneWidget);
  }),
  Destino(4, '«¡Daily completado!» → MedGuess', (tester, v, m) async {
    await tocar(tester, find.text(v == Variante.d ? 'MedGuess de hoy' : 'Jugar al MedGuess de hoy'), veces: 10);
    expect(find.byType(MedGuessScreen), findsOneWidget);
  }),
  Destino(5, 'Simulacro a tu medida', (tester, v, m) async {
    await irA(tester, v, Seccion.studio);
    final tarjeta = switch (v) {
      Variante.a => find.text('Simulacro a tu medida'),
      Variante.b => clave('b.amedida'),
      Variante.c => find.text('GENERAR SESIÓN'),
      Variante.d => clave('d.amedida'),
    };
    await tocar(tester, tarjeta, veces: 10);
    expect(find.byType(SimulacroAMedidaSheet), findsOneWidget);
  }),
  Destino(6, 'Progreso mensual', (tester, v, m) async {
    await irA(tester, v, Seccion.studio);
    await bombear(tester, 6);
    // La cifra sola o al principio de su frase (el Studio con pegatina de la D dice «+142 este mes»).
    expect(find.textContaining(RegExp(r'^\+142\b')), findsOneWidget, reason: 'la cifra del mes (dato del doble)');
  }),
  Destino(7, 'Aviso de resúmenes', (tester, v, m) async {
    await irA(tester, v, Seccion.studio);
    await bombear(tester, 6);
    // La D lo dice más corto.
    final aviso = find.text(v == Variante.d ? '4 párrafos por repasar' : 'Tienes 4 párrafos para repasar');
    expect(aviso, findsOneWidget);
    await tocar(tester, aviso, veces: 12);
    expect(find.byType(ResumenesScreen), findsOneWidget);
  }),
  Destino(8, 'Mazos', (t, v, m) => _herramienta(t, v, 'mazos', herramientaPorId('mazos').pantalla().runtimeType)),
  Destino(9, 'Flashcards', (t, v, m) => _herramienta(t, v, 'flashcards', herramientaPorId('flashcards').pantalla().runtimeType)),
  Destino(10, 'Simulacros', (t, v, m) => _herramienta(t, v, 'simulacros', herramientaPorId('simulacros').pantalla().runtimeType)),
  Destino(11, 'Electros', (t, v, m) => _herramienta(t, v, 'electros', herramientaPorId('electros').pantalla().runtimeType)),
  Destino(12, 'Mapas mentales', (t, v, m) => _herramienta(t, v, 'mapas', herramientaPorId('mapas').pantalla().runtimeType)),
  Destino(13, 'Resúmenes', (t, v, m) => _herramienta(t, v, 'resumenes', herramientaPorId('resumenes').pantalla().runtimeType)),
  Destino(14, 'Biblioteca y guías', (t, v, m) => _herramienta(t, v, 'biblioteca', herramientaPorId('biblioteca').pantalla().runtimeType)),
  Destino(15, 'Minijuegos', (t, v, m) => _herramienta(t, v, 'minijuegos', herramientaPorId('minijuegos').pantalla().runtimeType)),
  Destino(16, 'GramSwipe', (t, v, m) => _herramienta(t, v, 'gramswipe', herramientaPorId('gramswipe').pantalla().runtimeType)),
  Destino(17, 'MedGuess', (t, v, m) => _herramienta(t, v, 'medguess', MedGuessScreen)),
  Destino(18, 'Versus: crear sala, unirse con código, escanear', (tester, v, m) async {
    await irA(tester, v, Seccion.versus);
    expect(portada(v, Seccion.versus), findsOneWidget);
    // Unirse con un código corto: el error sale sin tocar la red.
    await tester.enterText(clave('versus.codigo'), 'ABC');
    await tocar(tester, clave('versus.entrar'), veces: 4);
    expect(find.textContaining('El código son 6 caracteres'), findsOneWidget);
    // Crear: la petición sale (al doble, que contesta 503) y el error se enseña en la portada.
    final antes = m.red.pedidas.length;
    await tocar(tester, clave('versus.crear'), veces: 6);
    expect(m.red.pedidas.skip(antes).any((r) => r.method == 'POST' && r.url.path.endsWith('/rooms')), isTrue);
    expect(leer<AccionesVersus>(tester).error, isNotNull);
    expect(clave('versus.escanear'), findsOneWidget);
  }),
  Destino(19, 'Enlace de sala entrante (QR / WhatsApp)', (tester, v, m) async {
    addTearDown(VersusLinks.instance.consume);
    VersusLinks.instance.pendingPin.value = 'QWE123';
    await bombear(tester, 12);
    expect(portada(v, Seccion.versus), findsOneWidget, reason: 'el enlace lleva a Versus');
    expect(m.red.pedidas.any((r) => r.method == 'POST' && r.url.path.endsWith('/rooms/QWE123/join')), isTrue);
    expect(VersusLinks.instance.pendingPin.value, isNull, reason: 'el enlace se consume');
  }),
  Destino(20, 'Panel (PanelSection), sin pedir nada antes de verse', (tester, v, m) async {
    bool pidioPanel() => m.api.pedidasPanel > 0;
    expect(pidioPanel(), isFalse, reason: 'el Panel no pide nada hasta verse por primera vez');
    await irA(tester, v, Seccion.panel);
    await bombear(tester, 4);
    // La D, por defecto, en tablero: las mismas métricas, con los mismos endpoints.
    expect(find.byType(v == Variante.d ? PortadaPanelTablero : PanelSection), findsOneWidget);
    expect(pidioPanel(), isTrue);
  }),
  Destino(21, 'Escaparate Premium', (tester, v, m) async {
    await tocarAjuste(tester, v, 'premium');
    await bombear(tester, 4);
    expect(find.byType(EscaparatePremium), findsOneWidget);
  }),
  Destino(22, 'Carné, racha, récord y dailys', (tester, v, m) async {
    if (v == Variante.d) {
      // En la D (Perfil «Esencial», el de por defecto) las cifras están solo en el Panel, sin
      // repetirse en el Perfil; el carné, en Perfil → Carné.
      await irA(tester, v, Seccion.panel);
      expect(find.textContaining(RegExp('[Rr]acha')), findsWidgets);
      expect(find.textContaining(RegExp('[Rr]écord')), findsWidgets);
      expect(find.textContaining(RegExp('[Dd]ailys')), findsWidgets);
      await irA(tester, v, Seccion.perfil);
      await tocar(tester, clave('d.carne'), veces: 8);
      expect(find.byType(ProfileCard), findsOneWidget);
      return;
    }
    await irA(tester, v, Seccion.perfil);
    expect(find.textContaining(RegExp('[Rr]acha')), findsWidgets);
    // En la D el carné sale en su hoja, desde «Tu carné».
    if (v == Variante.d) await tocar(tester, clave('d.carne'), veces: 8);
    expect(find.byType(ProfileCard), findsOneWidget);
    expect(find.textContaining(RegExp('[Rr]acha')), findsWidgets);
    expect(find.textContaining(RegExp('[Rr]écord')), findsWidgets);
    expect(find.textContaining(RegExp('[Dd]ailys')), findsWidgets);
  }),
  Destino(23, 'Anillo de nivel y nivel', (tester, v, m) async {
    expect(find.byType(AnilloNivel), findsWidgets, reason: 'el aro va en el elemento principal');
    await irA(tester, v, Seccion.perfil);
    if (v == Variante.d) {
      // En la D: el aro rodea el avatar, el nivel va bajo el nombre y «Tu progreso» abre la tarjeta.
      expect(find.textContaining('Nivel 12'), findsWidgets);
      await tocar(tester, clave('d.progreso'), veces: 8);
      expect(find.byType(ProgressSection), findsOneWidget);
      return;
    }
    await bajarHasta(tester, find.byType(ProgressSection), lista: listaDe(v, Seccion.perfil));
    expect(find.text('12'), findsWidgets, reason: 'el nivel del doble');
  }),
  Destino(24, 'Editar avatar', (t, v, m) => _ajusteMuestra(t, v, 'avatar', find.text('Elige tu avatar'))),
  Destino(25, 'Editar tus datos', (t, v, m) => _ajusteMuestra(t, v, 'datos', find.text('Tus datos'))),
  Destino(26, 'Campos del carné', (tester, v, m) async {
    await irA(tester, v, Seccion.perfil);
    if (v == Variante.d) await tocar(tester, clave('d.carne'), veces: 8);
    await tocar(tester, find.descendant(of: find.byType(ProfileCard), matching: find.byIcon(Icons.tune_rounded)), veces: 8);
    expect(find.byType(BottomSheet), findsWidgets);
  }),
  Destino(27, 'Rehacer el perfil', (tester, v, m) async {
    // El alta precarga los avatares por red; en un test toda petición HTTP da 400 (no sale nada a
    // internet). Solo ese error de imagen se deja pasar; cualquier otro sigue tumbando la prueba.
    final original = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exception is NetworkImageLoadException) return;
      original?.call(d);
    };
    try {
      await tocarAjuste(tester, v, 'rehacer');
      // La D rehace el perfil con su propia bienvenida; las demás, con el alta de siempre.
      expect(find.byType(v == Variante.d ? BienvenidaSeda : OnboardingScreen), findsOneWidget);
      expect(find.byType(v == Variante.d ? OnboardingScreen : BienvenidaSeda), findsNothing);
      await bombear(tester, 20);
    } finally {
      FlutterError.onError = original;
    }
  }),
  Destino(28, 'Créditos de IA', (t, v, m) => _ajusteMuestra(t, v, 'creditos', find.byType(CreditosScreen))),
  Destino(29, 'Inbox y su globo', (tester, v, m) async {
    leer<Avisos>(tester).poner(3);
    await bombear(tester, 2);
    expect(find.text('3'), findsWidgets, reason: 'el globo se ve en el elemento principal');
    await tocarAjuste(tester, v, 'inbox');
    expect(find.byType(AvisosScreen), findsOneWidget);
  }),
  Destino(30, 'Ayuda (FAQ)', (t, v, m) => _ajusteMuestra(t, v, 'ayuda', find.textContaining('Las preguntas frecuentes llegan pronto'))),
  Destino(31, 'Notificaciones', (t, v, m) => _ajusteMuestra(t, v, 'notificaciones', find.byType(HojaNotificaciones))),
  Destino(32, 'Privacidad y eliminar cuenta', (t, v, m) => _ajusteMuestra(t, v, 'privacidad', find.text('Qué datos guardamos, para qué y cómo borrarlos.'))),
  Destino(33, 'Navegación (variante)', (t, v, m) => _ajusteMuestra(t, v, 'navegacion', clave('variantes.hoja.B'))),
  Destino(34, 'Tutoriales', (t, v, m) => _ajusteMuestra(t, v, 'tutoriales', find.textContaining('La mascota te enseña cada pantalla la primera vez'))),
  Destino(35, 'Novedades (sello del build)', (t, v, m) => _ajusteMuestra(t, v, 'novedades', find.textContaining('app de pruebas de navegación'))),
  Destino(36, 'Apertura del sobre', (t, v, m) => _ajusteMuestra(t, v, 'sobre', find.byType(PackStyleSelector))),
  Destino(37, 'Música de fondo y volumen', (tester, v, m) async {
    final antes = leer<SettingsProvider>(tester).backgroundMusic;
    await tocarAjuste(tester, v, 'musica');
    if (v == Variante.d) {
      // Solo en la D: la fila abre el tocadiscos (el volumen va dentro) y no apaga nada.
      expect(find.byType(MusicaScreen), findsOneWidget);
      expect(leer<SettingsProvider>(tester).backgroundMusic, antes);
      return;
    }
    expect(leer<SettingsProvider>(tester).backgroundMusic, !antes);
    if (!antes) expect(find.byType(VolumenMusica), findsOneWidget);
  }),
  Destino(38, 'Música de la pantalla de carga', (tester, v, m) async {
    final antes = leer<SettingsProvider>(tester).introMusic;
    await tocarAjuste(tester, v, 'musica_carga');
    expect(leer<SettingsProvider>(tester).introMusic, !antes);
  }),
  Destino(39, 'Simular metas cumplidas', (t, v, m) => _ajusteMuestra(t, v, 'simular', find.textContaining('No suma XP ni toca el servidor'))),
  Destino(40, 'Cerrar sesión (sin confirmar)', (t, v, m) => _ajusteMuestra(t, v, 'cerrar_sesion', find.text('Volverás a la pantalla de inicio de sesión.'))),
];

void main() {
  // Con las fuentes de verdad: con la de pruebas (cada letra, un cuadrado) las filas desbordan
  // donde en el móvil no lo hacen.
  setUpAll(cargarFuentes);

  setUp(() {
    // Las notificaciones locales no existen en un test.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  testWidgets('D: las herramientas también se abren desde su tarjeta de Studio', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    for (final h in todasLasHerramientas) {
      await abrirHerramientaPorTarjetaD(tester, h);
      expect(find.byType(h.pantalla().runtimeType), findsOneWidget, reason: h.id);
      await cerrarArriba(tester);
    }
    await tester.pump(const Duration(seconds: 3));
  });

  for (final v in Variante.values) {
    group('Variante ${v.letra} · ${v.nombre}', () {
      for (final d in destinos) {
        testWidgets('${d.n}. ${d.nombre}', (tester) async {
          final m = await montarVariantes(tester, variante: v, daily: d.daily);
          await d.prueba(tester, v, m);
          // Nada se queda colgando entre pruebas.
          await tester.pump(const Duration(seconds: 3));
        });
      }
    });
  }
}
