// El Versus renovado de la D (la pestaña, la sala de espera, la partida y el podio) y el interruptor
// del Perfil que lo cambia por el de siempre.
//
// La sala por dentro se prueba con un controlador de mentira (`_Controlador`): el de verdad abre un
// canal de Realtime y late contra el servidor. Así se pinta cada fase tal y como la mandaría el
// servidor, sin red.
//
// Las capturas no corren en la batería normal: solo con la variable CAPTURAS_VERSUS, que dice dónde
// dejarlas.
//
//   CAPTURAS_VERSUS=<carpeta> flutter test test/variantes/versus_seda_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/models/models.dart' show SimSubject;
import 'package:mirdaily_app/core/services/api_service.dart';
import 'package:mirdaily_app/core/theme/app_theme.dart';
import 'package:mirdaily_app/features/versus/models/versus_models.dart';
import 'package:mirdaily_app/features/versus/providers/versus_room_controller.dart';
import 'package:mirdaily_app/features/versus/services/versus_api.dart';
import 'package:mirdaily_app/features/versus/widgets/versus_salida.dart';
import 'package:mirdaily_app/variantes/comun/acciones_versus.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/portadas_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/versus/efectos_versus_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/versus/estilo_versus_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/versus/partida_versus_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/versus/piezas_versus_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/versus/podio_versus_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/versus/portada_versus_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/versus/salida_versus_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/versus/sala_versus_seda.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

final String? _carpeta = Platform.environment['CAPTURAS_VERSUS'];

Future<void> _foto(WidgetTester tester, String nombre) async {
  if (_carpeta == null) return;
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile(Uri.file('$_carpeta/$nombre.png')));
  // La captura corre en tiempo real: lo que respondió mientras (la vibración de la celebración) deja
  // sus esperas en el reloj de mentira, y hay que dejarlas correr.
  await bombear(tester, 4);
}

// -----------------------------------------------------------------------------------------------
// Dobles
// -----------------------------------------------------------------------------------------------

/// Una API sin red que sí sabe las asignaturas (para el panel del anfitrión).
class _ApiConAsignaturas extends ApiSinRed {
  _ApiConAsignaturas() : super(AuthSinRed(), RedFalsa());

  @override
  Future<List<SimSubject>> getSimulacroSubjects() async => const [
        SimSubject(id: 1, name: 'Neumología'),
        SimSubject(id: 2, name: 'Nefrología'),
        SimSubject(id: 3, name: 'Hematología'),
      ];
}

/// El controlador de una sala, sin canal ni latido: lo que diga el test.
class _Controlador extends VersusRoomController {
  _Controlador() : super(api: VersusApi(ApiSinRed(AuthSinRed(), RedFalsa())), pin: 'K7Q2MX');

  VersusRoom? sala = _sala();
  List<VersusPlayer> jugadores = [_jugador('p1', 'Lucía')];
  String? yo = 'p1';
  bool anfitrion = true;
  VersusPhase? fase;
  VersusQuestionPhase? pregunta;
  int ahora = 1000000;
  int? hechos;
  int? vivos;
  int? elegida;
  bool respondida = false;
  VersusStrike? golpe;
  VersusLobbyDraft? borrador;
  bool cerrada = false;
  List<String> votosRevancha = [];
  int? revanchaHasta;
  String? revanchaPin;
  List<VersusNotice> avisos = [];

  final List<int> respuestas = [];
  final List<VersusLobbyDraft> borradores = [];
  Map<String, Object>? empezo;
  int salidas = 0;
  int golpesConsumidos = 0;
  int votosSeguir = 0;

  void cambiar(void Function(_Controlador c) f) {
    f(this);
    notifyListeners();
  }

  @override
  Future<void> start() async {}
  @override
  Future<void> refresh() async {}
  @override
  VersusRoom? get room => sala;
  @override
  String? get status => sala?.status;
  @override
  List<VersusPlayer> get players => jugadores;
  @override
  String? get playerId => yo;
  @override
  bool get isHost => anfitrion;
  @override
  VersusPhase? get phase => fase;
  @override
  VersusQuestionPhase? get question => pregunta;
  @override
  int? get answeredCount => hechos;
  @override
  int? get aliveCount => vivos;
  @override
  int get serverNow => ahora;
  @override
  bool get connected => true;
  @override
  bool get closed => cerrada;
  @override
  bool get finished => fase is VersusEndedPhase;
  @override
  bool get loading => false;
  @override
  String? get error => null;
  @override
  int? get selected => elegida;
  @override
  bool get answered => respondida;
  @override
  bool get sending => false;
  @override
  String? get joinError => null;
  @override
  VersusLobbyDraft? get lobbyDraft => borrador;
  @override
  List<VersusNotice> get notices => avisos;
  @override
  VersusStrike? get strike => golpe;
  @override
  void consumeStrike() {
    golpe = null;
    golpesConsumidos++;
    notifyListeners();
  }

  @override
  List<String> get rematchVotes => votosRevancha;
  @override
  int? get rematchUntil => revanchaHasta;
  @override
  String? get rematchPin => revanchaPin;
  @override
  bool get votedRematch => yo != null && votosRevancha.contains(yo);
  @override
  bool get votingRematch => false;
  @override
  bool get votingContinue => false;
  @override
  bool votedContinue(int idx) => false;
  @override
  bool get isSurvival => sala?.mode == VersusMode.survival || jugadores.any((p) => p.lives != null);
  @override
  VersusPlayer? get me => yo == null ? null : playerById(yo!);
  @override
  VersusPlayer? playerById(String id) {
    for (final p in jugadores) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  Future<void> answer(int optionIndex) async {
    respuestas.add(optionIndex);
    elegida = optionIndex;
    respondida = true;
    notifyListeners();
  }

  @override
  Future<int> startGame({
    required List<int> subjectIds,
    required List<int> topicIds,
    required int count,
    String mode = VersusMode.classic,
    int lives = 1,
  }) async {
    empezo = {'subjectIds': subjectIds, 'count': count, 'mode': mode, 'lives': lives};
    return count;
  }

  @override
  void publishDraft(VersusLobbyDraft draft) => borradores.add(draft);
  @override
  Future<void> leave() async => salidas++;
  @override
  Future<void> voteContinue() async => votosSeguir++;
  @override
  Future<void> voteRematch() async {
    votosRevancha = [...votosRevancha, yo!];
    notifyListeners();
  }
}

VersusRoom _sala({String modo = VersusMode.classic, String estado = VersusStatus.lobby, int vidas = 1}) => VersusRoom(
      id: 'r1',
      pin: 'K7Q2MX',
      mode: modo,
      status: estado,
      config: VersusConfig(lives: vidas),
      currentIndex: 2,
    );

VersusPlayer _jugador(String id, String nombre, {int puntos = 0, int? vidas, int? cae, bool fuera = false}) => VersusPlayer(
      id: id,
      nickname: nombre,
      avatarId: 3,
      score: puntos,
      isGuest: false,
      left: false,
      connected: !fuera,
      lives: vidas,
      eliminatedAtIdx: cae,
    );

const List<String> _opciones = [
  'Tromboembolismo pulmonar',
  'Neumotórax a tensión',
  'Neumonía por neumococo',
  'Derrame pleural paraneumónico',
];

VersusQuestionPhase _pregunta(int ahora, {int idx = 2, int empieza = -1000, int dura = 20000}) => VersusQuestionPhase(
      serverNow: ahora,
      idx: idx,
      total: 10,
      statement: 'Varón de 24 años, alto y delgado, con dolor torácico súbito y disnea tras un esfuerzo. '
          '¿Cuál es el diagnóstico más probable?',
      subject: 'Neumología',
      topic: null,
      hasImage: false,
      imageUrl: null,
      options: _opciones,
      startsAt: ahora + empieza,
      endsAt: ahora + empieza + dura,
    );

VersusRevealPhase _revelado(int ahora, {List<String> caen = const [], List<String> heridos = const []}) => VersusRevealPhase(
      serverNow: ahora,
      idx: 2,
      endsAt: ahora + 60000,
      correctIndex: 1,
      explanation: 'El neumotórax espontáneo primario es típico de varones jóvenes, altos y delgados. '
          'Se debe a la rotura de bullas apicales.',
      results: const [
        VersusResult(playerId: 'p1', selected: 1, isCorrect: true, msTaken: 4200, points: 850),
        VersusResult(playerId: 'p2', selected: 0, isCorrect: false, msTaken: 6100, points: 0),
        VersusResult(playerId: 'p3', selected: 1, isCorrect: true, msTaken: 9800, points: 620),
      ],
      scores: const [
        VersusScore(playerId: 'p1', score: 2450, correct: 3, answered: 3),
        VersusScore(playerId: 'p2', score: 1900, correct: 2, answered: 3),
        VersusScore(playerId: 'p3', score: 1720, correct: 2, answered: 3),
      ],
      eliminated: caen,
      wounded: heridos,
      skipFrom: ahora - 1000,
      continueVoters: const ['p3'],
      continueTotal: 3,
    );

List<VersusPlayer> _tres({bool guardia = false}) => [
      _jugador('p1', 'Lucía', puntos: 2450, vidas: guardia ? 2 : null),
      _jugador('p2', 'Marcos', puntos: 1900, vidas: guardia ? 1 : null),
      _jugador('p3', 'Inés', puntos: 1720, vidas: guardia ? 0 : null, cae: guardia ? 2 : null),
    ];

/// Monta una página con un botón que abre la sala (para poder salir de ella).
Future<List<Object?>> _montarSala(WidgetTester tester, _Controlador c, {Size tamano = const Size(390, 844), bool quieto = false}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = tamano;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final resultados = <Object?>[];
  await tester.pumpWidget(
    Provider<ApiService>.value(
      value: _ApiConAsignaturas(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        // «Reducir movimiento» del sistema.
        builder: (context, hijo) => quieto ? MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: hijo!) : hijo!,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('abrir'),
                onPressed: () async {
                  resultados.add(await Navigator.of(context).push<Object?>(
                    RutaSalaSeda<Object?>(builder: (_) => SalaVersusSeda(pin: 'K7Q2MX', controlador: c)),
                  ));
                },
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('abrir')));
  await bombear(tester, 8);
  return resultados;
}

T leer<T>(WidgetTester tester) =>
    Provider.of<T>(tester.element(find.byKey(const ValueKey('quiz'), skipOffstage: false)), listen: false);

/// Lleva [f] a media pantalla (bajando antes si la lista aún no lo ha construido).
Future<void> _verDe(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    final lista = find.descendant(of: find.byType(SalaVersusSeda), matching: find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical));
    await tester.scrollUntilVisible(f, 200, scrollable: lista.first);
  }
  await Scrollable.ensureVisible(tester.element(f), alignment: 0.35);
  await bombear(tester, 4);
}

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    EstiloVersusSeda.olvidar();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  group('el interruptor', () {
    testWidgets('sin elegir nada, el Versus de la D es el renovado (y sus salas también)', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await irA(tester, Variante.d, Seccion.versus);
      expect(find.byType(PortadaVersusRenovada), findsOneWidget);
      expect(find.byType(PortadaVersusSeda), findsNothing);
      expect(leer<AccionesVersus>(tester).rutaSala, rutaSalaVersusSeda, reason: 'crear, unirse y los enlaces abren la sala renovada');
      await _foto(tester, 'V_1_portada');
    });

    testWidgets('con el de siempre guardado, el de siempre', (tester) async {
      await montarVariantes(tester, variante: Variante.d, prefs: {EstiloVersusSeda.clave: false});
      await irA(tester, Variante.d, Seccion.versus);
      expect(find.byType(PortadaVersusSeda), findsOneWidget);
      expect(find.byType(PortadaVersusRenovada), findsNothing);
      expect(leer<AccionesVersus>(tester).rutaSala, isNull, reason: 'la sala de siempre');
    });

    testWidgets('el interruptor del Perfil lo cambia, y se guarda', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await tocarAjuste(tester, Variante.d, 'estilo_versus');
      expect((await SharedPreferences.getInstance()).getBool(EstiloVersusSeda.clave), isFalse);
      expect(leer<AccionesVersus>(tester).rutaSala, isNull);
      expect(find.byType(PortadaVersusSeda, skipOffstage: false), findsOneWidget);
      await tocarAjuste(tester, Variante.d, 'estilo_versus');
      expect(leer<AccionesVersus>(tester).rutaSala, rutaSalaVersusSeda);
      expect(find.byType(PortadaVersusRenovada, skipOffstage: false), findsOneWidget);
    });

    for (final v in [Variante.a, Variante.b, Variante.c]) {
      testWidgets('solo está en la D (no en la ${v.letra})', (tester) async {
        await montarVariantes(tester, variante: v);
        expect(leer<AccionesVersus>(tester).rutaSala, isNull);
        await irA(tester, v, Seccion.perfil);
        expect(find.byKey(const ValueKey('ajuste.estilo_versus'), skipOffstage: false), findsNothing);
      });
    }

    testWidgets('al irse la D (en la app de comparar), las salas vuelven a ser las de siempre', (tester) async {
      final m = await montarVariantes(tester, variante: Variante.d);
      expect(leer<AccionesVersus>(tester).rutaSala, rutaSalaVersusSeda);
      await m.variante.cambiar(Variante.a);
      await bombear(tester, 12);
      expect(leer<AccionesVersus>(tester).rutaSala, isNull);
    });
  });

  group('la pestaña', () {
    test('el código, dentro de lo que se pega', () {
      expect(pinEnTexto('Te reto en MIRDaily. Entra con el código QWE123\n\nhttps://mirdaily.com/versus/QWE123'), 'QWE123');
      expect(pinEnTexto('com.mirdaily.app://versus/ab12cd'), 'AB12CD');
      expect(pinEnTexto('  k7q2mx '), 'K7Q2MX');
      expect(pinEnTexto('hola'), isNull);
      expect(pinEnTexto('https://mirdaily.com/versus/QWE1234'), isNull, reason: 'siete no es un código');
      expect(pinEnTexto(null), isNull);
    });

    testWidgets('«Pegar» entra con el código del portapapeles', (tester) async {
      final m = await montarVariantes(tester, variante: Variante.d);
      await irA(tester, Variante.d, Seccion.versus);
      var copiado = 'Te reto en MIRDaily.\n\nhttps://mirdaily.com/versus/QWE123';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') return {'text': copiado};
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tocar(tester, clave('versus.pegar'), veces: 8);
      expect(m.red.pedidas.any((r) => r.method == 'POST' && r.url.path.endsWith('/rooms/QWE123/join')), isTrue);

      copiado = 'nada que ver';
      leer<AccionesVersus>(tester).limpiarError();
      await tocar(tester, clave('versus.pegar'), veces: 8);
      expect(find.text('No hay ningún código copiado.'), findsOneWidget);
    });

    testWidgets('los tres modos, explicados', (tester) async {
      await montarVariantes(tester, variante: Variante.d);
      await irA(tester, Variante.d, Seccion.versus);
      for (final t in ['Clásico', 'Número de orden', 'Guardia']) {
        expect(find.text(t, skipOffstage: false), findsOneWidget, reason: t);
      }
    });
  });

  group('la sala de espera', () {
    testWidgets('el anfitrión: dice qué falta, y empieza con lo elegido', (tester) async {
      final c = _Controlador();
      await _montarSala(tester, c);
      expect(find.text('Sala de espera'), findsOneWidget);
      expect(find.text('Falta gente para empezar'), findsOneWidget);
      await _foto(tester, 'V_2_sala_sola');

      c.cambiar((c) => c.jugadores = [..._tres().take(2)]);
      await bombear(tester, 6);
      expect(find.text('Elige un modo'), findsOneWidget);

      await _verDe(tester, clave('versus.seda.modo.classic'));
      await tocar(tester, clave('versus.seda.modo.classic'), veces: 4);
      expect(find.text('Elige alguna asignatura'), findsOneWidget);
      expect(c.borradores.last.mode, VersusMode.classic, reason: 'se anuncia al resto');

      await _verDe(tester, clave('versus.seda.asig.1'));
      await tocar(tester, clave('versus.seda.asig.1'), veces: 4);
      expect(find.text('Empezar partida'), findsOneWidget);
      expect(c.borradores.last.subjects, ['Neumología']);

      await _verDe(tester, clave('versus.seda.cuenta.15'));
      await tocar(tester, clave('versus.seda.cuenta.15'), veces: 6);
      await _foto(tester, 'V_3_sala_anfitrion');
      await tocar(tester, clave('versus.seda.empezar'), veces: 4);
      expect(c.empezo, {'subjectIds': [1], 'count': 15, 'mode': VersusMode.classic, 'lives': 1});
    });

    testWidgets('Guardia pide las vidas; «Todas» marca todas las asignaturas', (tester) async {
      final c = _Controlador()..jugadores = _tres().take(2).toList();
      await _montarSala(tester, c);
      await _verDe(tester, clave('versus.seda.modo.survival'));
      await tocar(tester, clave('versus.seda.modo.survival'), veces: 6);
      await _verDe(tester, clave('versus.seda.vidas.3'));
      await tocar(tester, clave('versus.seda.vidas.3'), veces: 6);
      expect(find.text('3 vidas'), findsOneWidget);
      await _verDe(tester, clave('versus.seda.asig.todas'));
      await tocar(tester, clave('versus.seda.asig.todas'), veces: 4);
      expect(c.borradores.last.subjects, ['Neumología', 'Nefrología', 'Hematología']);
      await tocar(tester, clave('versus.seda.empezar'), veces: 4);
      expect(c.empezo?['mode'], VersusMode.survival);
      expect(c.empezo?['lives'], 3);
    });

    testWidgets('el invitado ve, en vivo, lo que va eligiendo el anfitrión', (tester) async {
      final c = _Controlador()
        ..anfitrion = false
        ..yo = 'p2'
        ..jugadores = _tres();
      await _montarSala(tester, c);
      expect(find.text('Esperando al anfitrión'), findsOneWidget);
      expect(find.byKey(const ValueKey('versus.seda.empezar')), findsNothing);
      c.cambiar((c) => c.borrador = const VersusLobbyDraft(mode: VersusMode.survival, lives: 3, count: 15, subjects: ['Neumología', 'Nefrología']));
      await bombear(tester, 8);
      await _verDe(tester, find.text('Nefrología'));
      expect(find.text('Guardia'), findsOneWidget);
      expect(find.text('15'), findsOneWidget);
      await _foto(tester, 'V_4_sala_invitado');
    });

    testWidgets('la tarjeta se da la vuelta y enseña el QR', (tester) async {
      final c = _Controlador()..jugadores = _tres();
      await _montarSala(tester, c);
      await tocar(tester, clave('versus.seda.qr'), veces: 12);
      expect(find.text('Escanéalo'), findsOneWidget);
      await _foto(tester, 'V_5_sala_qr');
      await tocar(tester, clave('versus.seda.dorso'), veces: 12);
      expect(find.text('Escanéalo'), findsNothing);
      expect(find.text('Código de la sala'), findsOneWidget);
    });

    testWidgets('el anfitrión que sale del lobby cierra la sala (avisado)', (tester) async {
      final c = _Controlador()..jugadores = _tres();
      final resultados = await _montarSala(tester, c);
      await tocar(tester, clave('versus.seda.cerrar'), veces: 6);
      expect(find.textContaining('se cierra la sala para todos'), findsOneWidget);
      await tocar(tester, clave('versus.seda.confirmarSalir'), veces: 10);
      expect(c.salidas, 1);
      expect(find.byType(SalaVersusSeda), findsNothing);
      expect(resultados, [null]);
    });

    testWidgets('sala cerrada', (tester) async {
      final c = _Controlador()..cerrada = true;
      await _montarSala(tester, c);
      expect(find.text('La sala se ha cerrado'), findsOneWidget);
    });
  });

  group('la partida', () {
    testWidgets('presentación, cuenta atrás y pregunta: un toque responde y queda enviado', (tester) async {
      final c = _Controlador()
        ..sala = _sala(estado: VersusStatus.question)
        ..jugadores = _tres().take(2).toList();
      c.fase = c.pregunta = _pregunta(c.ahora, idx: 0, empieza: 2500);
      await _montarSala(tester, c);
      expect(find.byType(SalidaVersusSeda), findsOneWidget, reason: 'en el Clásico, antes de la primera, la salida');
      expect(find.byType(IntroVersusSeda), findsNothing);
      await bombear(tester, 6);
      await _foto(tester, 'V_6_presentacion');

      // La siguiente pregunta: cuenta atrás.
      c.cambiar((c) => c.fase = c.pregunta = _pregunta(c.ahora, empieza: 1800));
      await bombear(tester, 6);
      expect(find.text('Pregunta 3 de 10'), findsOneWidget);
      await _foto(tester, 'V_7_cuenta_atras');

      c.cambiar((c) {
        c.ahora += 2000;
        c.hechos = 1;
        c.vivos = 2;
      });
      await bombear(tester, 10);
      expect(find.text(_opciones[1]), findsOneWidget);
      await _foto(tester, 'V_8_pregunta');
      await tocar(tester, clave('versus.seda.opcion.1'), veces: 6);
      expect(c.respuestas, [1]);
      await tocar(tester, clave('versus.seda.opcion.2'), veces: 4);
      expect(c.respuestas, [1], reason: 'respondida, ya no se cambia');
      expect(find.text('Respuesta enviada. Esperando al resto.'), findsOneWidget);
    });

    testWidgets('picks, revelado, clasificación y corrección (Clásico)', (tester) async {
      final c = _Controlador()
        ..sala = _sala(estado: VersusStatus.picks)
        ..jugadores = _tres()
        ..elegida = 1
        ..respondida = true;
      c.pregunta = _pregunta(c.ahora);
      c.fase = VersusPicksPhase(
        serverNow: c.ahora,
        idx: 2,
        endsAt: c.ahora + 3000,
        picks: const [VersusPick(playerId: 'p1', selected: 1), VersusPick(playerId: 'p2', selected: 0), VersusPick(playerId: 'p3', selected: 1)],
      );
      await _montarSala(tester, c);
      await bombear(tester, 8);
      expect(find.text('Esto ha elegido cada uno. ¿Quién tiene razón?'), findsOneWidget);
      await _foto(tester, 'V_9_picks');

      c.cambiar((c) => c.fase = _revelado(c.ahora));
      await bombear(tester, 6);
      expect(find.byType(MarcadorVersusSeda), findsNothing, reason: 'primero se ve la respuesta en las opciones');
      await _foto(tester, 'V_10_revelado');
      await bombear(tester, 14);
      expect(find.byType(MarcadorVersusSeda), findsOneWidget);
      await bombear(tester, 25);
      await _foto(tester, 'V_11_clasificacion');
      await bombear(tester, 40);
      expect(find.byType(MarcadorVersusSeda), findsNothing);
      expect(find.text('¡Correcto!'), findsOneWidget);
      expect(find.text('+850'), findsOneWidget);
      await _foto(tester, 'V_12_correccion');
      await _verDe(tester, clave('versus.seda.seguir'));
      await tocar(tester, clave('versus.seda.seguir'), veces: 4);
      expect(c.votosSeguir, 1);
    });

    testWidgets('Guardia: el golpe va por encima y se quita solo; sin clasificación', (tester) async {
      final c = _Controlador()
        ..sala = _sala(modo: VersusMode.survival, estado: VersusStatus.reveal, vidas: 3)
        ..jugadores = _tres(guardia: true)
        ..elegida = 2
        ..respondida = true
        ..golpe = const VersusStrike(kind: VersusStrikeKind.hit, idx: 2, livesLeft: 2);
      c.pregunta = _pregunta(c.ahora);
      c.fase = _revelado(c.ahora, caen: const ['p3'], heridos: const ['p1']);
      await _montarSala(tester, c);
      await bombear(tester, 6);
      expect(find.byType(GolpeVersusSeda), findsOneWidget);
      expect(find.text('−1 vida'), findsOneWidget);
      await _foto(tester, 'V_13_golpe');
      await bombear(tester, 20);
      expect(c.golpesConsumidos, 1);
      expect(find.byType(GolpeVersusSeda), findsNothing);
      await bombear(tester, 20);
      expect(find.byType(MarcadorVersusSeda), findsNothing, reason: 'en Guardia no hay clasificación entre rondas');
      expect(find.textContaining('Inés cae'), findsOneWidget);
      await _foto(tester, 'V_14_correccion_guardia');
    });
  });

  group('el podio', () {
    VersusEndedPhase fin(int ahora) => VersusEndedPhase(
          serverNow: ahora,
          scores: const [
            VersusScore(playerId: 'p1', score: 7450, correct: 9, answered: 10),
            VersusScore(playerId: 'p2', score: 6100, correct: 7, answered: 10),
            VersusScore(playerId: 'p3', score: 5200, correct: 7, answered: 10),
          ],
          series: const [
            VersusScoreSeries(playerId: 'p1', points: [0, 850, 1500, 2450, 3100, 3900, 4600, 5400, 6300, 7450]),
            VersusScoreSeries(playerId: 'p2', points: [700, 1500, 1500, 1900, 2800, 3500, 4300, 4300, 5200, 6100]),
            VersusScoreSeries(playerId: 'p3', points: [600, 600, 1100, 1720, 2400, 2400, 3300, 4100, 4600, 5200]),
          ],
          rematchUntil: ahora + 20000,
        );

    testWidgets('ganas: lo dice, hay revancha y «Otra partida» monta otra sala', (tester) async {
      final c = _Controlador()
        ..sala = _sala(estado: VersusStatus.ended)
        ..jugadores = _tres();
      c.pregunta = _pregunta(c.ahora);
      c.fase = fin(c.ahora);
      c.revanchaHasta = c.ahora + 20000;
      final resultados = await _montarSala(tester, c);
      await bombear(tester, 30);
      expect(find.byType(PodioVersusSeda), findsOneWidget);
      expect(find.text('¡Has ganado!'), findsOneWidget);
      await _foto(tester, 'V_15_podio');
      await _verDe(tester, clave('versus.seda.revancha'));
      await tocar(tester, clave('versus.seda.revancha'), veces: 6);
      expect(c.votedRematch, isTrue);
      expect(find.text('Has votado. Esperando al resto'), findsOneWidget);
      await _foto(tester, 'V_16_podio_revancha');
      await _verDe(tester, clave('versus.seda.otra'));
      await tocar(tester, clave('versus.seda.otra'), veces: 10);
      expect(c.salidas, 1);
      expect(resultados, [true], reason: '`true` = monta otra sala');
    });

    testWidgets('quedas segundo; si la revancha ya está abierta, puedes entrar', (tester) async {
      final c = _Controlador()
        ..sala = _sala(estado: VersusStatus.ended)
        ..yo = 'p2'
        ..jugadores = _tres()
        ..revanchaPin = 'NEW123';
      c.fase = fin(c.ahora);
      await _montarSala(tester, c);
      await bombear(tester, 20);
      expect(find.text('Quedas 2.º'), findsOneWidget);
      await _verDe(tester, find.text('La revancha ya está abierta'));
      expect(find.text('La revancha ya está abierta'), findsOneWidget);
    });

    testWidgets('Guardia: manda quedar en pie, no los puntos', (tester) async {
      final c = _Controlador()
        ..sala = _sala(modo: VersusMode.survival, estado: VersusStatus.ended, vidas: 3)
        ..yo = 'p2'
        ..jugadores = [
          _jugador('p1', 'Lucía', puntos: 9000, vidas: 0, cae: 6),
          _jugador('p2', 'Marcos', puntos: 1000, vidas: 1),
          _jugador('p3', 'Inés', puntos: 5000, vidas: 0, cae: 3),
        ];
      c.fase = VersusEndedPhase(serverNow: c.ahora, scores: const []);
      await _montarSala(tester, c);
      await bombear(tester, 30);
      expect(find.text('¡Último en pie!'), findsOneWidget);
      expect(find.text('Cae en la 7'), findsOneWidget, reason: 'Lucía, segunda: aguantó más que Inés');
      await _foto(tester, 'V_17_podio_guardia');
    });
  });

  group('las animaciones', () {
    Finder chispas() => find.byWidgetPredicate((w) => w is CustomPaint && w.painter is PintorChispas, skipOffstage: false);

    testWidgets('de la sala de espera a la partida, un círculo que se abre', (tester) async {
      final c = _Controlador()..jugadores = _tres().take(2).toList();
      await _montarSala(tester, c);
      c.cambiar((c) {
        c.sala = _sala(estado: VersusStatus.question);
        c.fase = c.pregunta = _pregunta(c.ahora, idx: 0, empieza: 2500);
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 380));
      Iterable<ClipPath> recortes() => tester.widgetList<ClipPath>(find.byWidgetPredicate((w) => w is ClipPath && w.clipper is ClipCirculoVersus));
      expect(recortes().where((r) => r.clipBehavior != Clip.none), hasLength(1), reason: 'la partida se abre en círculo');
      await _foto(tester, 'V_18_sala_a_partida');
      await bombear(tester, 10);
      expect(recortes().every((r) => r.clipBehavior == Clip.none), isTrue, reason: 'al acabar no se recorta nada');
      expect(find.byType(SalidaVersusSeda), findsOneWidget, reason: 'Clásico: tras el círculo, la salida');
    });

    // La salida es solo del Clásico: Guardia y Número de orden siguen con el cara a cara.
    for (final modo in [VersusMode.survival, VersusMode.mirRank]) {
      testWidgets('${VersusMode.labelOf(modo)}: el cara a cara, no la salida', (tester) async {
        final c = _Controlador()
          ..sala = _sala(modo: modo, estado: VersusStatus.question, vidas: 2)
          ..jugadores = _tres(guardia: modo == VersusMode.survival).take(2).toList();
        c.fase = c.pregunta = _pregunta(c.ahora, idx: 0, empieza: 2500);
        await _montarSala(tester, c);
        expect(find.byType(IntroVersusSeda), findsOneWidget);
        expect(find.byType(SalidaVersusSeda), findsNothing);
        await bombear(tester, 30);
      });
    }

    testWidgets('la salida no cambia a medias si el modo de verdad llega tarde', (tester) async {
      final c = _Controlador()
        ..sala = _sala(estado: VersusStatus.question)
        ..jugadores = _tres().take(2).toList();
      c.fase = c.pregunta = _pregunta(c.ahora, idx: 0, empieza: 2500);
      await _montarSala(tester, c);
      expect(find.byType(SalidaVersusSeda), findsOneWidget);
      // El refresco de la sala trae otro modo a mitad de la cuenta: se sigue con lo que había.
      c.cambiar((c) => c.sala = _sala(modo: VersusMode.mirRank, estado: VersusStatus.question));
      await bombear(tester, 4);
      expect(find.byType(SalidaVersusSeda), findsOneWidget, reason: 'se decide una vez');
      expect(find.byType(IntroVersusSeda), findsNothing);
      await bombear(tester, 30);
      expect(tester.takeException(), isNull);
    });

    testWidgets('al salir de la cuenta atrás, «¡ya!»: un estallido en el centro', (tester) async {
      final c = _Controlador()
        ..sala = _sala(estado: VersusStatus.question)
        ..jugadores = _tres().take(2).toList();
      c.fase = c.pregunta = _pregunta(c.ahora, empieza: 1500);
      await _montarSala(tester, c);
      expect(chispas(), findsNothing);
      c.cambiar((c) => c.ahora += 1600);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 120));
      expect(chispas(), findsWidgets);
      await bombear(tester, 12);
      expect(chispas(), findsNothing, reason: 'el estallido se quita solo');
    });

    testWidgets('aciertas: chispas en tu opción y tus puntos vuelan a su tramo', (tester) async {
      final c = _Controlador()
        ..sala = _sala(estado: VersusStatus.picks)
        ..jugadores = _tres()
        ..elegida = 1
        ..respondida = true;
      c.pregunta = _pregunta(c.ahora);
      c.fase = VersusPicksPhase(serverNow: c.ahora, idx: 2, endsAt: c.ahora + 3000, picks: const []);
      await _montarSala(tester, c);
      c.cambiar((c) => c.fase = _revelado(c.ahora));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(chispas(), findsWidgets, reason: 'el estallido de la marca');
      await tester.pump(const Duration(milliseconds: 620));
      Finder volando() => find.byWidgetPredicate((w) => w is Text && w.data == '+850' && w.style?.color == Colors.white);
      expect(volando(), findsOneWidget, reason: 'los puntos, volando');
      await _foto(tester, 'V_19_puntos_volando');
      await bombear(tester, 12);
      expect(volando(), findsNothing, reason: 'se han posado en su tramo');
    });

    testWidgets('la clasificación: las cifras ruedan hasta su valor y sale quién ha subido', (tester) async {
      final c = _Controlador()
        ..sala = _sala(estado: VersusStatus.reveal)
        ..jugadores = _tres();
      c.pregunta = _pregunta(c.ahora);
      // Inés adelanta a Marcos en esta ronda.
      c.fase = VersusRevealPhase(
        serverNow: c.ahora,
        idx: 2,
        endsAt: c.ahora + 60000,
        correctIndex: 1,
        explanation: null,
        results: const [
          VersusResult(playerId: 'p1', selected: 0, isCorrect: false, msTaken: 3000, points: 0),
          VersusResult(playerId: 'p2', selected: 0, isCorrect: false, msTaken: 3000, points: 0),
          VersusResult(playerId: 'p3', selected: 1, isCorrect: true, msTaken: 2000, points: 900),
        ],
        scores: const [
          VersusScore(playerId: 'p1', score: 2450, correct: 2, answered: 3),
          VersusScore(playerId: 'p2', score: 1900, correct: 2, answered: 3),
          VersusScore(playerId: 'p3', score: 2100, correct: 3, answered: 3),
        ],
      );
      await _montarSala(tester, c);
      await bombear(tester, 20);
      expect(find.byType(MarcadorVersusSeda), findsOneWidget);
      await bombear(tester, 35);
      final valores = tester.widgetList<NumeroRodante>(find.byType(NumeroRodante)).map((n) => n.valor.round()).toSet();
      expect(valores, {2450, 1900, 2100}, reason: 'cada cifra acaba en su puntuación');
      expect(find.byIcon(Icons.arrow_drop_up_rounded), findsOneWidget, reason: 'Inés sube un puesto');
      expect(find.byIcon(Icons.arrow_drop_down_rounded), findsOneWidget, reason: 'Marcos baja uno');
      await _foto(tester, 'V_20_clasificacion_flechas');
    });

    testWidgets('el Clásico acaba en la ceremonia del estadio: suben al podio y los puntos cuentan', (tester) async {
      final c = _Controlador()
        ..sala = _sala(estado: VersusStatus.ended)
        ..jugadores = _tres();
      c.fase = VersusEndedPhase(serverNow: c.ahora, scores: const [
        VersusScore(playerId: 'p1', score: 7450, correct: 9, answered: 10),
        VersusScore(playerId: 'p2', score: 6100, correct: 7, answered: 10),
        VersusScore(playerId: 'p3', score: 5200, correct: 7, answered: 10),
      ]);
      await _montarSala(tester, c);
      expect(find.byType(VersusCeremonia), findsOneWidget);
      expect(find.byIcon(Icons.workspace_premium_rounded), findsNothing, reason: 'la corona es del podio de columnas');
      // El primero aterriza a los 2,1 s y su cifra termina de contar 1,1 s después.
      await bombear(tester, 36);
      final valores = tester.widgetList<NumeroRodante>(find.byType(NumeroRodante)).map((n) => n.valor.round()).toSet();
      expect(valores, containsAll([7450, 6100, 5200]));
      await _foto(tester, 'V_22_podio_ceremonia');
      expect(tester.takeException(), isNull);
    });

    testWidgets('el podio de columnas (Número de orden): la corona cae sobre el primero y sus chispas; los puntos cuentan', (tester) async {
      final c = _Controlador()
        ..sala = _sala(modo: VersusMode.mirRank, estado: VersusStatus.ended)
        ..jugadores = _tres();
      c.fase = VersusEndedPhase(serverNow: c.ahora, scores: const [
        VersusScore(playerId: 'p1', score: 7450, correct: 9, answered: 10),
        VersusScore(playerId: 'p2', score: 6100, correct: 7, answered: 10),
        VersusScore(playerId: 'p3', score: 5200, correct: 7, answered: 10),
      ]);
      await _montarSala(tester, c);
      await bombear(tester, 13);
      expect(chispas(), findsWidgets, reason: 'la corona se posa');
      await bombear(tester, 20);
      final valores = tester.widgetList<NumeroRodante>(find.byType(NumeroRodante)).map((n) => n.valor.round()).toSet();
      expect(valores, containsAll([7450, 6100, 5200]));
      await _foto(tester, 'V_21_podio_focos');
    });

    testWidgets('con «reducir movimiento»: ni chispas ni vuelos, y todo llega igual', (tester) async {
      final c = _Controlador()
        ..sala = _sala(estado: VersusStatus.picks)
        ..jugadores = _tres()
        ..elegida = 1
        ..respondida = true;
      c.pregunta = _pregunta(c.ahora);
      c.fase = VersusPicksPhase(serverNow: c.ahora, idx: 2, endsAt: c.ahora + 3000, picks: const []);
      await _montarSala(tester, c, quieto: true);
      c.cambiar((c) => c.fase = _revelado(c.ahora));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(chispas(), findsNothing);
      }
      expect(find.text(_opciones[1]), findsOneWidget);
    });
  });
}
