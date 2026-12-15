import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/diseno/orden_nuevo.dart';
import '../../core/diseno/piezas_orden.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/models/models.dart';
import '../../core/models/simulacro_examen.dart';
import '../../core/models/simulacro_tirada.dart';
import '../../core/audio/background_music.dart';
import '../../core/providers/progress_provider.dart';
import '../../core/responsive/adaptive_modal.dart';
import '../../core/responsive/breakpoints.dart';
import '../../core/responsive/content_shell.dart';
import '../../core/services/api_service.dart';
import '../../core/services/haptics_service.dart';
import '../../core/services/pantalla_encendida.dart';
import '../../core/theme/app_theme.dart';
import '../decks/widgets/save_to_deck.dart';
import '../../core/models/reportes.dart';
import '../../shared/report/report_button.dart';
import '../../core/data/mir_weights.dart';
import '../../shared/sticker/sticker.dart';
import '../../shared/animaciones/entrada_simulacro.dart';
import '../../shared/animaciones/morph_hoja.dart';
import 'widgets/correccion.dart';
import 'widgets/count_slider.dart';
import 'widgets/examen.dart';
import 'widgets/highlightable_statement.dart';
import 'widgets/layout_mode_art.dart';
import 'widgets/mapa_preguntas.dart';
import 'widgets/subject_shortcuts.dart';
import 'simulacro_historial_screen.dart';
import '../../shared/widgets/pressable.dart';
import '../../shared/widgets/zoomable_image.dart';

/// Texto de la explicación de una pregunta corregida.
///
/// Uno solo para los tres sitios que la pintan —runner clásico, runner
/// Deslizar y `SimResultsView`, que es también la del historial—, que estaban
/// copiados a mano y se habrían separado a la primera.
///
/// A 13,5 se leía mal en cuanto la explicación era larga, que es justo cuando
/// más se lee. El enunciado va a 19, así que sigue mandando él.
const TextStyle kExplanationStyle = TextStyle(
  color: AppColors.textPrimary,
  fontSize: 15.5,
  height: 1.5,
);

/// Creador de simulacros — réplica de la web (/studio/simulacro). Orquesta las
/// fases builder → running → results contra el backend (/api/simulacro/*): las
/// preguntas llegan SIN la respuesta correcta y la corrección la valida el
/// servidor en /check (inmediata por pregunta o diferida al final).
class SimulacroScreen extends StatefulWidget {
  /// Una tanda ya armada («Simulacro a tu medida»): se salta el creador y empieza directamente.
  final SimAMedida? aMedida;

  const SimulacroScreen({super.key, this.aMedida});

  @override
  State<SimulacroScreen> createState() => _SimulacroScreenState();
}

/// Lo que el «Simulacro a tu medida» le pasa al runner: las preguntas que se enseñaron en el popup
/// (las mismas, no otra tirada) y cómo jugarlas.
class SimAMedida {
  final List<SimQuestion> questions;
  final String mode; // immediate | deferred
  final String layout; // classic | carousel
  final bool showSubject;

  /// La tanda que `/smart` dejó preparada en el servidor. Con ella `/start` juega EXACTAMENTE esas preguntas.
  final String? prepared;

  const SimAMedida({
    required this.questions,
    required this.mode,
    required this.layout,
    required this.showSubject,
    this.prepared,
  });
}

class _SimulacroScreenState extends State<SimulacroScreen> with WidgetsBindingObserver {
  String _phase = 'builder'; // builder | running | results

  /// La sesión en curso es un «Simulacro a tu medida». Al acabar se vuelve a Studio (donde está su
  /// tarjeta), como en la web; si se abandona a medias, se cae en el creador normal.
  bool _aMedida = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final t = widget.aMedida;
    if (t != null && t.questions.isNotEmpty) {
      // La tanda ya viene elegida: se le pide al servidor que la guarde como tirada y se entra por la
      // misma puerta que el creador (la entrada al examen y luego la primera pregunta).
      _aMedida = true;
      _mode = t.mode;
      _layout = t.layout;
      _showSubject = t.showSubject;
      _generating = true;
      _cargaDetalle = '${t.questions.length} preguntas de tus puntos débiles';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _empezarAMedida(t);
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _comprobarActivo();
      });
    }
  }

  /// La música de fondo se calla mientras se responde, no en el creador ni en
  /// los resultados. Por eso esta pantalla no usa el mixin
  /// `SilencesBackgroundMusic` (que va por pantalla montada) y lleva la cuenta
  /// a mano al cambiar de fase.
  bool _musicaCallada = false;

  /// Lo que depende de si se está respondiendo: la música y, en un examen, el reloj y la pantalla encendida.
  void _alCambiarDeFase() {
    _ajustarMusica();
    final enExamen = _phase == 'running' && _relojExamen != null;
    if (enExamen == (_ticExamen != null)) return;
    PantallaEncendida.poner(enExamen);
    if (enExamen) {
      _quedan.value = _relojExamen!.restantes;
      _ticExamen = Timer.periodic(const Duration(seconds: 1), (_) => _ticDeExamen());
    } else {
      _ticExamen?.cancel();
      _ticExamen = null;
      _reintento?.cancel();
      _quitarAviso?.cancel();
      _avisoTiempo.value = null;
    }
  }

  void _ticDeExamen() {
    final reloj = _relojExamen;
    if (reloj == null || !mounted || _phase != 'running') return;
    final antes = _quedan.value, ahora = reloj.restantes;
    _quedan.value = ahora;
    final aviso = avisoDeTiempo(antes, ahora);
    if (aviso != null) {
      _avisoTiempo.value = aviso;
      HapticsService.medium();
      _quitarAviso?.cancel();
      _quitarAviso = Timer(const Duration(seconds: 7), () => _avisoTiempo.value = null);
    }
    if (ahora == 0 && !_sinTiempo) _acabarTiempo();
  }

  /// Cero: se cierra lo que hubiera encima (el mapa, una imagen, un aviso) y se corrige.
  void _acabarTiempo() {
    setState(() => _sinTiempo = true);
    final ruta = ModalRoute.of(context);
    if (ruta != null && !ruta.isCurrent) Navigator.of(context).popUntil((r) => r == ruta);
    _handleFinish();
  }

  /// La música que se calló, guardada para devolverla en [dispose]: ahí el árbol ya está
  /// desmontado y buscarla con `context.read` es una aserción («deactivated widget's ancestor»).
  BackgroundMusic? _musica;

  void _ajustarMusica() {
    final callar = _phase == 'running';
    if (callar == _musicaCallada) return;
    _musicaCallada = callar;
    final musica = _musica ??= context.read<BackgroundMusic?>();
    if (musica == null) return;
    callar ? musica.pushSilence() : musica.popSilence();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _apiGuardada ??= context.read<ApiService>();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // Al salir de la app (llamada, otra app, cierre) lo respondido ya está en el servidor.
    if (_phase != 'running') return;
    if (estado == AppLifecycleState.resumed) {
      _reloj.start();
      if (_relojExamen != null) {
        // El examen ha seguido corriendo: se pone al día y se le pregunta la hora al servidor.
        _ticDeExamen();
        _sucio = true;
        _guardarYa();
      }
    } else {
      // Y el reloj del simulacro no cuenta lo que la app pasa en segundo plano.
      _reloj.stop();
      _guardarYa();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _guardado?.cancel();
    _reintento?.cancel();
    if (_phase == 'running') _guardarYa();
    _morphFin?.cancel();
    if (_ticExamen != null) PantallaEncendida.poner(false);
    _ticExamen?.cancel();
    _quitarAviso?.cancel();
    _quedan.dispose();
    _avisoTiempo.dispose();
    if (_musicaCallada) {
      _musicaCallada = false;
      // Salir del simulacro a medias también tiene que devolver la música.
      _musica?.popSilence();
    }
    super.dispose();
  }
  String _mode = 'immediate'; // immediate | deferred
  String _layout = 'classic'; // classic | carousel

  /// Mostrar la asignatura en el enunciado. Apagado por defecto: saberla acota
  /// la respuesta antes de leer el caso, y un simulacro imita al examen.
  bool _showSubject = false;
  List<SimQuestion> _questions = [];
  List<int?> _answers = [];
  List<SimResult?> _results = [];

  /// Segundos que costó cada pregunta, para mandarlos con la respuesta. Sin
  /// esto el backend hace COALESCE(...,0) y toda la analítica de tiempo de la
  /// app queda a cero, indistinguible de la web.
  List<int?> _times = [];
  bool _generating = false;
  String? _generationError;

  /// Línea de detalle de la entrada al examen: cuántas preguntas y de cuántas
  /// asignaturas se están pidiendo.
  String _cargaDetalle = '';

  /// Las preguntas ya han llegado y esperan a que la entrada termine para
  /// pasar a la primera ([_empezarSimulacro]).
  bool _preguntasListas = false;

  /// El cuerpo de la pantalla: con él se pasa a sus coordenadas la hoja que
  /// deja la entrada.
  final GlobalKey _cuerpo = GlobalKey();

  /// Mientras dura el morph de la hoja a la primera pregunta: de dónde sale
  /// (en coordenadas del cuerpo) y en qué segundo se paró la hoja. Fuera del
  /// morph, null: las fases cambian con un fundido normal.
  Rect? _morphDesde;
  double _morphT = 0;
  Timer? _morphFin;

  /// Número de la última petición de preguntas. Cancelar lo sube, así que la
  /// respuesta de una petición cancelada llega con un número viejo y se tira.
  int _peticion = 0;
  bool _finishing = false;

  /// Cuántas preguntas se pidieron: si el banco no daba para tantas, se avisa al empezar.
  int _pedidas = 0;

  // ---- Modo examen (core/models/simulacro_examen.dart) ----

  /// La cuenta atrás. null en un simulacro normal.
  RelojExamen? _relojExamen;
  Timer? _ticExamen;
  final ValueNotifier<int> _quedan = ValueNotifier(0);

  /// «Queda 1 h»: se enseña unos segundos.
  final ValueNotifier<String?> _avisoTiempo = ValueNotifier(null);
  Timer? _quitarAviso;

  /// Ha llegado a cero: ya no se puede contestar, solo falta la corrección (y si no hay red, se insiste).
  bool _sinTiempo = false;
  bool _sinTiempoSinRed = false;
  Timer? _reintento;

  /// Lo que se está preparando es un examen (para el rótulo de la entrada).
  bool _preparandoExamen = false;

  /// Netas, nota y tiempo de lo que se acaba de terminar.
  ResumenSimulacro? _resumen;

  /// Un examen que se cerró solo sin estar delante y cuya corrección aún no se ha visto aquí.
  ExamenSinTiempo? _examenSinTiempo;
  static const _claveExamenVisto = 'simulacro.examen-visto';

  /// Id de la sesión de simulacro (uuid) que sortea el servidor, y su turno: sube cada vez que el simulacro
  /// se continúa en algún sitio, y el servidor rechaza al que se quedó con el anterior (`stale_turn`).
  String? _sessionId;
  int _turn = 0;

  ApiService get _api => _apiGuardada ?? context.read<ApiService>();

  /// El cliente, guardado para poder usarlo al cerrar la pantalla (en `dispose` ya no se puede buscar).
  ApiService? _apiGuardada;

  // ---- El mapa de preguntas y el borrador en el servidor ----

  /// Posiciones marcadas para revisar.
  Set<int> _flagged = {};

  /// Pregunta que se está viendo (el servidor la guarda para continuar donde lo dejaste) y por cuál
  /// arrancan los runners.
  int _position = 0;
  int _startIndex = 0;

  /// Segundos de sesiones anteriores (al continuar) y reloj de esta. Suman el tiempo total del simulacro.
  int _elapsedBase = 0;
  final Stopwatch _reloj = Stopwatch();
  int get _elapsedTotal => _elapsedBase + _reloj.elapsed.inSeconds;

  /// El borrador se manda unos segundos después del último cambio, y siempre al salir de la app.
  Timer? _guardado;
  bool _guardando = false;
  bool _sucio = false;

  /// El simulacro que se dejó a medias (aviso en el creador).
  SimActivo? _activo;
  bool _reanudando = false;

  /// El diseño (clásico o deslizar) no lo guarda el servidor: se recuerda en el dispositivo.
  static const _claveDiseno = 'simulacro.layout';

  Future<void> _handleSubmit({
    required List<int> subjectIds,
    required List<int> topicIds,
    required int count,
    required String mode,
    required String layout,
    required bool showSubject,
    List<MirAllocation>? weights,
    bool replace = false,
  }) async {
    final reloj = Stopwatch()..start();
    final asignaturas = subjectIds.length;
    final mia = ++_peticion;
    setState(() {
      _generating = true;
      _preguntasListas = false;
      _preparandoExamen = false;
      _generationError = null;
      _layout = layout;
      _showSubject = showSubject;
      _cargaDetalle = '$count ${count == 1 ? 'pregunta' : 'preguntas'}'
          '${asignaturas > 1 ? ' de $asignaturas asignaturas' : ''}';
    });
    _recordarDiseno(layout);
    try {
      // El servidor sortea (con el reparto MIR, asignatura por asignatura con su cuota) y guarda la tirada:
      // sin conexión no hay simulacro, pero con ella se puede continuar luego desde cualquier sitio.
      final tirada = await _api.empezarSimulacro(
        mode: mode,
        showSubject: showSubject,
        subjectIds: subjectIds,
        topicIds: topicIds,
        count: count,
        weights: weights,
        replace: replace,
      );
      // Cancelada mientras tanto: esta respuesta ya no le importa a nadie. Si el servidor ya la había
      // guardado queda a medias y saldrá en el aviso de «tienes un simulacro a medias».
      if (!mounted || mia != _peticion) return;
      if (tirada.questions.isEmpty) {
        await _sinDestello(reloj);
        if (!mounted || mia != _peticion) return;
        setState(() {
          _generating = false;
          _generationError =
              'No se encontraron preguntas con esa selección. Prueba con otras asignaturas o temas.';
        });
        return;
      }
      // Aún no se empieza: la entrada al examen decide cuándo
      // (`EntradaSimulacro.alTerminar` → [_empezarSimulacro]).
      setState(() {
        _aplicarTirada(tirada);
        _preguntasListas = true;
        _pedidas = weights == null || weights.isEmpty ? count : weights.fold<int>(0, (suma, a) => suma + a.count);
      });
    } on ApiException catch (e) {
      if (!mounted || mia != _peticion) return;
      if (e.code == 'active_exists') {
        // Ya hay uno a medias: se pregunta qué hacer con él.
        setState(() => _generating = false);
        final activo = e.data?['active'];
        await _ofrecerContinuarODescartar(
          activo is Map ? SimActivo.fromJson(Map<String, dynamic>.from(activo)) : null,
          alDescartar: () => _handleSubmit(
            subjectIds: subjectIds,
            topicIds: topicIds,
            count: count,
            mode: mode,
            layout: layout,
            showSubject: showSubject,
            weights: weights,
            replace: true,
          ),
        );
        return;
      }
      await _sinDestello(reloj);
      if (!mounted || mia != _peticion) return;
      setState(() {
        _generating = false;
        _generationError = 'No se pudieron cargar las preguntas: ${e.message}';
      });
    } catch (e) {
      if (!mounted || mia != _peticion) return;
      await _sinDestello(reloj);
      if (!mounted || mia != _peticion) return;
      setState(() {
        _generating = false;
        _generationError = 'No se pudieron cargar las preguntas: $e';
      });
    }
  }

  /// «Modo examen» en el creador: primero, la página que dice a qué hora se acabaría.
  Future<void> _pedirExamen() async {
    if (_generating || _reanudando) return;
    if (await confirmarExamen(context) && mounted) await _empezarExamen();
  }

  Future<void> _empezarExamen({bool replace = false}) async {
    final reloj = Stopwatch()..start();
    final mia = ++_peticion;
    setState(() {
      _generating = true;
      _preparandoExamen = true;
      _preguntasListas = false;
      _generationError = null;
      _cargaDetalle = '$kPreguntasExamen preguntas · ${formatoQueda(kSegundosExamen)}';
    });
    String? error;
    try {
      final tirada = await _api.empezarExamen(replace: replace);
      if (!mounted || mia != _peticion) {
        // Se canceló mientras llegaba: que no se quede un examen corriendo sin nadie.
        _tirarExamen(tirada.sessionId);
        return;
      }
      setState(() {
        _aplicarTirada(tirada);
        _preguntasListas = true;
      });
      return;
    } on ApiException catch (e) {
      if (!mounted || mia != _peticion) return;
      if (e.code == 'active_exists') {
        setState(() => _generating = false);
        final activo = e.data?['active'];
        await _ofrecerContinuarODescartar(
          activo is Map ? SimActivo.fromJson(Map<String, dynamic>.from(activo)) : null,
          alDescartar: () => _empezarExamen(replace: true),
        );
        return;
      }
      error = e.message;
    } catch (_) {
      error = 'comprueba la conexión';
    }
    await _sinDestello(reloj);
    if (!mounted || mia != _peticion) return;
    setState(() => _generating = false);
    _avisar('No se pudo empezar el examen: $error');
  }

  void _tirarExamen(String sessionId) {
    _apiGuardada
        ?.terminarSimulacro(
          sessionId: sessionId,
          turn: 0,
          answers: const [],
          elapsedSeconds: 0,
          flaggedQuestionIds: const [],
          abandoned: true,
        )
        .then<void>((_) {}, onError: (_) {}); // si no llega, saldrá en el aviso del creador
  }

  /// «A tu medida»: la tanda ya está preparada en el servidor; `/start` la convierte en tirada.
  Future<void> _empezarAMedida(SimAMedida t) async {
    final mia = ++_peticion;
    try {
      final tirada = await _api.empezarSimulacro(
        mode: t.mode,
        showSubject: t.showSubject,
        prepared: t.prepared,
      );
      if (!mounted || mia != _peticion) return;
      if (tirada.questions.isEmpty) return _falloAlEmpezarAMedida('no hay preguntas en la tanda');
      setState(() {
        _aplicarTirada(tirada);
        _preguntasListas = true;
      });
    } on ApiException catch (e) {
      if (!mounted || mia != _peticion) return;
      if (e.code == 'active_exists') {
        setState(() => _generating = false);
        final activo = e.data?['active'];
        await _ofrecerContinuarODescartar(
          activo is Map ? SimActivo.fromJson(Map<String, dynamic>.from(activo)) : null,
          alDescartar: () async {
            setState(() => _generating = true);
            try {
              final tirada = await _api.empezarSimulacro(
                mode: t.mode,
                showSubject: t.showSubject,
                prepared: t.prepared,
                replace: true,
              );
              if (!mounted) return;
              setState(() {
                _aplicarTirada(tirada);
                _preguntasListas = true;
              });
            } catch (e) {
              _falloAlEmpezarAMedida(e);
            }
          },
          alCancelar: () => Navigator.of(context).maybePop(),
        );
        return;
      }
      _falloAlEmpezarAMedida(e);
    } catch (e) {
      if (!mounted || mia != _peticion) return;
      _falloAlEmpezarAMedida(e);
    }
  }

  /// «A tu medida» no tiene creador al que volver: se avisa y se sale a Studio.
  void _falloAlEmpezarAMedida(Object e) {
    if (!mounted) return;
    setState(() => _generating = false);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text('No se pudo preparar tu simulacro: ${e is ApiException ? e.message : e}'),
      behavior: SnackBarBehavior.floating,
    ));
    Navigator.of(context).maybePop();
  }

  /// Pone una tirada del servidor (recién sorteada o continuada) en las listas de la pantalla.
  void _aplicarTirada(SimTirada t) {
    final base = restaurarBorrador(
      questions: t.questions,
      borrador: t.answers,
      corregidas: t.results,
    );
    _questions = t.questions;
    _answers = base.answers;
    _results = base.results;
    _times = base.times;
    _mode = t.mode;
    _showSubject = t.showSubject;
    _sessionId = t.sessionId;
    _turn = t.turn;
    _flagged = marcasDesdeIds(t.questions, t.flaggedQuestionIds);
    _startIndex = t.position.clamp(0, t.questions.isEmpty ? 0 : t.questions.length - 1);
    _position = _startIndex;
    _elapsedBase = t.elapsedSeconds;
    final quedan = t.remainingSeconds;
    _relojExamen = quedan == null ? null : RelojExamen(quedan);
    // Un examen va siempre con cada pregunta entera en una pantalla, como el cuadernillo.
    if (quedan != null) _layout = 'classic';
    _sinTiempo = false;
    _sinTiempoSinRed = false;
    _resumen = null;
    _pedidas = 0;
    _reloj
      ..reset()
      ..stop();
    _sucio = false;
  }

  Future<void> _recordarDiseno(String layout) async {
    try {
      (await SharedPreferences.getInstance()).setString(_claveDiseno, layout);
    } catch (_) {}
  }

  Future<String> _disenoRecordado() async {
    try {
      final v = (await SharedPreferences.getInstance()).getString(_claveDiseno);
      return v == 'carousel' ? 'carousel' : 'classic';
    } catch (_) {
      return 'classic';
    }
  }

  // ---- Simulacro a medias ----

  Future<void> _comprobarActivo() async {
    try {
      final (:activo, :sinTiempo) = await _api.simulacroActivo();
      final visto = sinTiempo == null ? null : (await SharedPreferences.getInstance()).getString(_claveExamenVisto);
      if (!mounted || _phase != 'builder') return;
      setState(() {
        _activo = activo != null && activo.mereceAviso ? activo : null;
        _examenSinTiempo = sinTiempo?.sessionId == visto ? null : sinTiempo;
      });
    } catch (_) {
      // Sin conexión no hay aviso: el creador sigue funcionando igual.
    }
  }

  /// La corrección de ese examen ya se ha visto (o se ha cerrado su aviso): no se vuelve a avisar.
  Future<void> _marcarExamenVisto(String sessionId) async {
    if (mounted && _examenSinTiempo != null) setState(() => _examenSinTiempo = null);
    try {
      (await SharedPreferences.getInstance()).setString(_claveExamenVisto, sessionId);
    } catch (_) {}
  }

  void _verExamenSinTiempo(ExamenSinTiempo e) {
    _marcarExamenVisto(e.sessionId);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => RepasoSimulacroScreen(
        session: SimSession(
          id: e.sessionId,
          mode: 'deferred',
          totalQuestions: e.total,
          correctCount: e.correct,
          wrongCount: e.wrong,
          blankCount: e.blank,
          timeSpentSeconds: kSegundosExamen,
          finishedAt: e.finishedAt,
          kind: 'exam',
          netas: e.netas,
          nota: e.nota,
        ),
      ),
    ));
  }

  /// Continúa el simulacro a medias: sube el turno y trae el borrador y lo ya corregido.
  Future<void> _reanudar(String sessionId) async {
    if (_reanudando) return;
    setState(() => _reanudando = true);
    try {
      final tirada = await _api.reanudarSimulacro(sessionId);
      final layout = await _disenoRecordado();
      if (!mounted) return;
      setState(() {
        _layout = layout;
        _aplicarTirada(tirada);
        _activo = null;
        _examenSinTiempo = null;
        _generationError = null;
        _phase = 'running';
        _reanudando = false;
      });
      _reloj.start();
      _alCambiarDeFase();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _reanudando = false;
        if (e.code == 'closed' || e.code == 'not_found') _activo = null;
      });
      if (e.code == 'closed' || e.code == 'not_found') {
        _avisar('Ese simulacro ya no se puede continuar.');
        _comprobarActivo(); // si era un examen que se quedó sin tiempo, sale su aviso
      } else {
        _avisar('No se pudo continuar el simulacro: ${e.message}');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _reanudando = false);
      _avisar('No se pudo continuar el simulacro. Comprueba la conexión.');
    }
  }

  /// Descarta el simulacro a medias (sin historial ni bono; lo respondido sí cuenta para tus estadísticas).
  Future<void> _descartarActivo(SimActivo activo) async {
    final seguro = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(activo.esExamen ? '¿Descartar el examen?' : '¿Descartar el simulacro?'),
        content: const Text('Lo que respondiste cuenta en tus estadísticas, pero no podrás continuarlo ni entrará '
            'en el historial.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí, descartar'),
          ),
        ],
      ),
    );
    if (seguro != true || !mounted) return;
    try {
      await _api.terminarSimulacro(
        sessionId: activo.sessionId,
        turn: 0,
        answers: const [],
        elapsedSeconds: 0,
        flaggedQuestionIds: const [],
        abandoned: true,
      );
      if (mounted) setState(() => _activo = null);
    } catch (e) {
      _avisar('No se pudo descartar: ${e is ApiException ? e.message : e}');
    }
  }

  void _avisar(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(texto),
      behavior: SnackBarBehavior.floating,
    ));
  }

  /// El servidor dice que ya hay uno a medias al empezar otro: continuarlo, descartarlo y seguir, o dejarlo.
  Future<void> _ofrecerContinuarODescartar(
    SimActivo? activo, {
    required Future<void> Function() alDescartar,
    VoidCallback? alCancelar,
  }) async {
    final eleccion = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(activo?.esExamen ?? false ? 'Tienes un examen en marcha' : 'Tienes un simulacro a medias'),
        content: Text(
          activo == null
              ? 'Solo puedes tener uno abierto. ¿Lo continúas o empiezas uno nuevo?'
              : 'Llevas ${activo.answered} de ${activo.total} contestadas. Solo puedes tener uno abierto: '
                  '¿lo continúas o empiezas uno nuevo?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'cancelar'), child: const Text('Ahora no')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'descartar'),
            child: const Text('Descartar y empezar'),
          ),
          if (activo != null)
            ElevatedButton(onPressed: () => Navigator.pop(ctx, 'continuar'), child: const Text('Continuar')),
        ],
      ),
    );
    if (!mounted) return;
    switch (eleccion) {
      case 'continuar':
        if (activo != null) {
          // «A tu medida» no tiene creador: se retira y se entra en el test.
          setState(() {
            _generating = false;
            _aMedida = false;
          });
          await _reanudar(activo.sessionId);
        }
      case 'descartar':
        await alDescartar();
      default:
        alCancelar?.call();
    }
  }

  /// La entrada sale en cuanto se pulsa «Generar»: si el servidor falla al
  /// instante, se deja ver un momento para que no parezca un parpadeo.
  Future<void> _sinDestello(Stopwatch reloj) async {
    const minimo = Duration(milliseconds: 600);
    final falta = minimo - reloj.elapsed;
    if (falta > Duration.zero) await Future<void>.delayed(falta);
  }

  /// «Cancelar» del aviso de que la entrada tarda: vuelve al creador con todo
  /// lo elegido. La petición no se puede cortar, pero su respuesta se tira.
  void _cancelarGeneracion() {
    if (!_generating) return;
    if (_aMedida) {
      _peticion++;
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _peticion++;
      _generating = false;
      _preguntasListas = false;
    });
  }

  /// Fin de la entrada al examen: a la primera pregunta. La pantalla funde
  /// (el `AnimatedSwitcher` de `build`) mientras la hoja viene a la cámara.
  void _empezarSimulacro(SalidaHoja? hoja) {
    if (!mounted || _phase != 'builder' || !_preguntasListas) return;
    Rect? desde;
    final cuerpo = _cuerpo.currentContext?.findRenderObject();
    if (hoja != null && cuerpo is RenderBox && cuerpo.hasSize) {
      desde = cuerpo.globalToLocal(hoja.rect.topLeft) & hoja.rect.size;
    }
    setState(() {
      _phase = 'running';
      _generating = false;
      _preguntasListas = false;
      _morphDesde = desde;
      _morphT = hoja?.t ?? 0;
    });
    _reloj.start();
    _alCambiarDeFase();
    if (_pedidas > _questions.length) {
      _avisar('Con esa selección solo hay ${_questions.length} de las $_pedidas preguntas que pediste.');
    }
    // Acabado el morph, las fases vuelven al fundido normal. `MorphHoja` deja
    // el mismo árbol con o sin morph, así que la pregunta no se vuelve a montar.
    _morphFin?.cancel();
    if (desde != null) {
      _morphFin = Timer(kDuracionMorphHoja + const Duration(milliseconds: 100), () {
        if (mounted) setState(() => _morphDesde = null);
      });
    }
  }

  /// Apunta la opción elegida. **No corrige**, ni siquiera en modo inmediato:
  /// eso lo hace [_handleCheck] cuando el usuario pulsa "Comprobar". Así se
  /// puede cambiar de idea antes de comprometerse, que es como se responde un
  /// test de verdad.
  void _handleSelect(int qIndex, int optIndex, [int? timeSpent]) {
    setState(() {
      _answers[qIndex] = optIndex;
      _times[qIndex] = timeSpent;
    });
    _marcarSucio();
  }

  /// Manda al servidor la respuesta de UNA pregunta y guarda su corrección.
  /// Solo se usa en modo inmediato; en diferido se manda todo al terminar.
  Future<void> _handleCheck(int qIndex, [int? timeSpent]) async {
    if (_mode != 'immediate' || _results[qIndex] != null) return;
    final q = _questions[qIndex];
    final answer = _answers[qIndex];
    // El tiempo se cuenta hasta que se comprueba, no hasta que se elige: es
    // lo que de verdad ha tardado en decidirse.
    if (timeSpent != null) _times[qIndex] = timeSpent;
    try {
      final res = await _api.checkSimulacro([
        {
          'questionId': q.id,
          'selectedIndex': (answer == null || answer < 0) ? null : answer,
          if (_times[qIndex] != null) 'timeSpent': _times[qIndex],
        }
      ], sessionId: _sessionId, turn: _turn);
      if (!mounted || res.isEmpty) return;
      setState(() => _results[qIndex] = res.first);
    } on ApiException catch (e) {
      if (e.code == 'stale_turn') _otroSitio();
      // Sin conexión no se corrige, pero la respuesta queda apuntada y el
      // envío del final la recogerá igual.
    } catch (_) {
      // Ídem.
    }
  }

  /// Dejar la pregunta en blanco (no puntúa ni penaliza, pero se registra).
  /// Se usa -1 como centinela de "en blanco" en [_answers].
  /// Deja la pregunta en blanco. Como al elegir, se apunta y ya: la corrección
  /// espera a "Comprobar".
  void _handleBlank(int qIndex, [int? timeSpent]) {
    setState(() {
      _answers[qIndex] = -1;
      _times[qIndex] = timeSpent;
    });
    _marcarSucio();
  }

  // ---- Mapa de preguntas ----

  void _toggleFlag(int qIndex) {
    setState(() {
      if (!_flagged.remove(qIndex)) _flagged.add(qIndex);
    });
    HapticFeedback.selectionClick();
    _marcarSucio();
  }

  /// La pregunta que se está viendo: se guarda para continuar justo ahí.
  void _alCambiarDePregunta(int qIndex) {
    _position = qIndex;
    _marcarSucio();
  }

  Future<int?> _abrirMapa(int actual) {
    return abrirMapaPreguntas(
      context,
      answers: _answers,
      marcas: _flagged,
      actual: actual,
      quedan: _relojExamen == null ? null : _quedan,
      aciertos: _mode == 'immediate' ? [for (final r in _results) r == null || r.isBlank ? null : r.isCorrect] : null,
    );
  }

  // ---- Borrador en el servidor ----

  List<int> get _idsMarcados => [
        for (final i in _flagged)
          if (i >= 0 && i < _questions.length) _questions[i].id
      ];

  void _marcarSucio() {
    _sucio = true;
    _guardado?.cancel();
    _guardado = Timer(const Duration(seconds: 2), _guardarYa);
  }

  /// Manda el borrador (respuestas, posición, reloj y marcas). Solo si hay algo nuevo y no hay otro envío en
  /// camino; si falla, se reintenta solo y, en cualquier caso, va todo otra vez al terminar.
  Future<void> _guardarYa() async {
    final sesion = _sessionId;
    if (!_sucio || _guardando || sesion == null || _turn == 0 || _questions.isEmpty) return;
    final api = _apiGuardada;
    if (api == null) return;
    _guardando = true;
    _sucio = false;
    var fallo = false;
    try {
      final quedan = await api.guardarBorradorSimulacro(
        sessionId: sesion,
        turn: _turn,
        answers: borradorParaEnviar(questions: _questions, answers: _answers, times: _times),
        position: _position,
        elapsedSeconds: _elapsedTotal,
        flaggedQuestionIds: _idsMarcados,
      );
      if (quedan != null) _relojExamen?.poner(quedan);
    } on ApiException catch (e) {
      if (e.code == 'stale_turn') {
        _otroSitio();
      } else if (e.code == 'closed' || e.code == 'not_found') {
        // Se cerró por otro lado (terminado en otro sitio, o un examen sin tiempo): si hay corrección, se
        // enseña; si no, [_handleFinish] avisa y vuelve al creador.
        if (mounted) _handleFinish();
      } else {
        fallo = true;
      }
    } catch (_) {
      fallo = true;
    } finally {
      _guardando = false;
    }
    if (fallo) {
      // Sin conexión: se insiste de vez en cuando, sin machacar la red.
      _sucio = true;
      _guardado?.cancel();
      if (mounted) _guardado = Timer(const Duration(seconds: 15), _guardarYa);
    } else if (_sucio && mounted) {
      _marcarSucio(); // cambió algo mientras se enviaba
    }
  }

  /// Se ha continuado el simulacro en otro dispositivo: este se queda de solo lectura y se sale.
  bool _otroSitioAvisado = false;
  void _otroSitio() {
    if (_otroSitioAvisado || !mounted) return;
    _otroSitioAvisado = true;
    _guardado?.cancel();
    _sucio = false;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Has seguido este simulacro en otro sitio'),
        content: const Text(
          'Lo continuaste desde otro dispositivo, así que aquí ya no se puede seguir. '
          'Lo que respondiste allí está guardado.',
        ),
        actions: [
          ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendido')),
        ],
      ),
    ).then((_) {
      _otroSitioAvisado = false;
      if (mounted) _volverAlCreador();
    });
  }

  // ---- Terminar ----

  /// «Terminar» desde el test: si quedan preguntas sin contestar o marcadas, se avisa antes (con el mapa a un
  /// toque), para no acabar el examen por un descuido.
  Future<void> _pedirTerminar() async {
    final r = ResumenMapa.de(_answers, _flagged);
    final examen = _relojExamen;
    // En un examen se pregunta siempre: lo que queda de tiempo ya no se recupera.
    if (r.sinResponder == 0 && r.marcadas == 0 && examen == null) return _handleFinish();
    final partes = <String>[
      if (r.sinResponder > 0) '${r.sinResponder} sin contestar',
      if (r.marcadas > 0) '${r.marcadas} ${r.marcadas == 1 ? 'marcada' : 'marcadas'} para revisar',
    ];
    final texto = [
      if (partes.isNotEmpty) 'Tienes ${partes.join(' y ')}.',
      if (r.sinResponder > 0) 'Lo que dejes sin contestar cuenta como en blanco (no penaliza).',
      if (examen != null) 'Tiempo que te queda: ${formatoQueda(examen.restantes)}.',
    ].join(' ');
    final seguir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(examen == null ? '¿Terminar el simulacro?' : '¿Terminar el examen?'),
        content: Text(texto),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir revisando')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Terminar')),
        ],
      ),
    );
    if (seguir == true && mounted) await _handleFinish();
  }

  Future<void> _handleFinish() async {
    final sesion = _sessionId;
    if (sesion == null || _finishing) return;
    _guardado?.cancel();
    _reintento?.cancel();
    final examen = _relojExamen;
    // Antes de mandarlo: lo que tarde en corregirse no es tiempo de examen.
    final usados = examen == null ? null : kSegundosExamen - examen.restantes;
    // El provider se coge YA: después del `await` el contexto puede no valer. Vive por encima de las
    // pantallas, así que sirve aunque esta se cierre.
    final progreso = context.read<ProgressProvider>();
    setState(() => _finishing = true);
    final SimCierre cierre;
    try {
      // Una sola llamada: manda las últimas respuestas, cierra el simulacro (historial, XP, bono y
      // desafíos) y trae la corrección entera. Si falla, no se pierde nada: sigue guardado y se reintenta.
      cierre = await _api.terminarSimulacro(
        sessionId: sesion,
        turn: _turn,
        answers: borradorParaEnviar(questions: _questions, answers: _answers, times: _times),
        elapsedSeconds: _elapsedTotal,
        flaggedQuestionIds: _idsMarcados,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _finishing = false);
      if (e.code == 'stale_turn') return _otroSitio();
      if (e.code == 'closed' || e.code == 'not_found') {
        _avisar(_sinTiempo
            ? 'Se acabó el tiempo sin ninguna pregunta contestada: este examen no se guarda.'
            : 'Este simulacro ya estaba cerrado.');
        return _volverAlCreador();
      }
      if (_sinTiempo) return _reintentarCorreccion();
      _avisar('No se pudo terminar: ${e.message}. Tus respuestas siguen aquí; inténtalo de nuevo.');
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() => _finishing = false);
      if (_sinTiempo) return _reintentarCorreccion();
      _avisar('No se pudo terminar: comprueba la conexión. Tus respuestas siguen aquí; inténtalo de nuevo.');
      return;
    }
    // El servidor ya ha sumado el XP y cerrado los desafíos dentro de esa llamada: basta con releer el
    // progreso. Y aquí se acaba la actividad, así que aquí se abre el permiso de celebrar: si el usuario
    // ha subido de nivel a mitad del test, la tarjeta ha esperado hasta ahora.
    unawaited(progreso.refresh(trasActividad: true).whenComplete(progreso.permitirCelebracion));
    if (!mounted) return;
    final porId = {for (final r in cierre.results) r.questionId: r};
    _reloj.stop();
    setState(() {
      _results = [for (var i = 0; i < _questions.length; i++) porId[_questions[i].id] ?? _results[i]];
      // Lo que se corrigió es lo que tenía el servidor: si se terminó en otro dispositivo, manda eso y no lo
      // que se hubiera tocado aquí después.
      for (var i = 0; i < _questions.length; i++) {
        final r = _results[i];
        if (r != null) _answers[i] = r.isBlank ? -1 : (r.selectedIndex ?? _answers[i]);
      }
      _finishing = false;
      final sinTiempo = examen != null && (cierre.timeUp || _sinTiempo);
      _resumen = cierre.netas == null && examen == null
          ? null
          : ResumenSimulacro(
              examen: examen != null,
              sinTiempo: sinTiempo,
              netas: cierre.netas,
              nota: cierre.nota,
              puntuables: cierre.total,
              segundos: sinTiempo ? kSegundosExamen : usados,
            );
      _relojExamen = null;
      _phase = 'results';
    });
    if (cierre.timeUp) _marcarExamenVisto(sesion);
    _sessionId = null;
    _turn = 0;
    _alCambiarDeFase();
  }

  /// Sin tiempo y sin red: se insiste solo hasta que llegue la corrección (o se salga).
  void _reintentarCorreccion() {
    setState(() => _sinTiempoSinRed = true);
    _reintento?.cancel();
    _reintento = Timer(const Duration(seconds: 5), () {
      if (mounted && _phase == 'running') _handleFinish();
    });
  }

  /// «Crear otro» desde los resultados: el «a tu medida» no tiene creador aquí, se vuelve a Studio.
  void _restartFromResults() {
    if (_aMedida) {
      Navigator.of(context).pop();
    } else {
      _handleRestart();
    }
  }

  void _handleRestart() {
    _guardado?.cancel();
    _reloj
      ..reset()
      ..stop();
    setState(() {
      _aMedida = false;
      _questions = [];
      _answers = [];
      _results = [];
      _times = [];
      _flagged = {};
      _sessionId = null;
      _turn = 0;
      _sucio = false;
      _relojExamen = null;
      _sinTiempo = false;
      _sinTiempoSinRed = false;
      _resumen = null;
      _generationError = null;
      _finishing = false;
      _phase = 'builder';
    });
    _alCambiarDeFase();
    _comprobarActivo();
  }

  /// Vuelve al creador sin tocar el servidor (lo que hubiera guardado, guardado queda).
  void _volverAlCreador() => _handleRestart();

  /// Insignia del modo de corrección (va en el AppBar durante el test).
  Widget _modeBadge() {
    if (_relojExamen != null) return RelojDeExamen(quedan: _quedan);
    final immediate = _mode == 'immediate';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: kInk, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(immediate ? Icons.bolt_rounded : Icons.flag_rounded,
              size: 16, color: AppColors.primary),
          const SizedBox(width: 5),
          Text(
            immediate ? 'Inmediata' : 'Al final',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  /// Runner según el modo de visualización elegido (clásico o carrusel).
  Widget _runner() {
    if (_layout == 'carousel') {
      return _SimRunnerCarousel(
        questions: _questions,
        mode: _mode,
        showSubject: _showSubject,
        answers: _answers,
        results: _results,
        finishing: _finishing,
        onSelect: _handleSelect,
        onBlank: _handleBlank,
        onCheck: _handleCheck,
        onFinish: _pedirTerminar,
        onExit: _exitRunning,
        initialIndex: _startIndex,
        times: _times,
        flagged: _flagged,
        onToggleFlag: _toggleFlag,
        onPosition: _alCambiarDePregunta,
        onOpenMap: _abrirMapa,
      );
    }
    return _SimRunnerClassic(
      questions: _questions,
      mode: _mode,
      examen: _relojExamen != null,
      showSubject: _showSubject,
      answers: _answers,
      results: _results,
      finishing: _finishing,
      onSelect: _handleSelect,
      onBlank: _handleBlank,
      onCheck: _handleCheck,
      onFinish: _pedirTerminar,
      onExit: _exitRunning,
      initialIndex: _startIndex,
      times: _times,
      flagged: _flagged,
      onToggleFlag: _toggleFlag,
      onPosition: _alCambiarDePregunta,
      onOpenMap: _abrirMapa,
    );
  }

  /// El test y, en un examen, lo que va por encima: los avisos de tiempo y la tapa de cuando se acaba.
  Widget _enMarcha() => Stack(
        fit: StackFit.expand,
        children: [
          _runner(),
          AvisoDeTiempo(aviso: _avisoTiempo),
          if (_sinTiempo) TiempoAgotado(sinRed: _sinTiempoSinRed, onSalir: _volverAlCreador),
        ],
      );

  /// Aviso de salida durante el test. Salir ya no pierde nada: se puede dejar a medias (queda guardado 7 días
  /// y se continúa desde cualquier dispositivo) o descartar. Devuelve true si se ha salido.
  Future<bool> _confirmExit() async {
    // Sin tiempo ya no hay nada que decidir: o se está corrigiendo o, sin red, lo corrige el servidor solo.
    if (_sinTiempo) return _sinTiempoSinRed;
    final examen = _relojExamen;
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => examen != null ? _dialogoSalirDelExamen(ctx, examen.restantes) : AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('¿Salir del simulacro?'),
        content: const Text(
          'Puedes dejarlo a medias y continuarlo luego, desde aquí o desde otro dispositivo '
          '(se guarda 7 días). O descartarlo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'seguir'),
            child: const Text('Seguir en el test'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, 'descartar'),
            child: const Text('Descartar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, 'guardar'),
            child: const Text('Guardar y salir'),
          ),
        ],
      ),
    );
    if (r == 'guardar') {
      _guardado?.cancel();
      _sucio = true;
      // Si había un envío en camino, se espera a que acabe para mandar el último estado.
      for (var i = 0; i < 30 && _guardando; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await _guardarYa();
      _guardado?.cancel();
      return !_sucio || await _salirSinGuardar();
    }
    if (r == 'descartar') {
      final sesion = _sessionId;
      if (sesion != null) {
        try {
          await _api.terminarSimulacro(
            sessionId: sesion,
            turn: _turn,
            answers: borradorParaEnviar(questions: _questions, answers: _answers, times: _times),
            elapsedSeconds: _elapsedTotal,
            flaggedQuestionIds: _idsMarcados,
            abandoned: true,
          );
        } catch (_) {
          // Si no llega, queda a medias y se podrá descartar desde el aviso del creador.
        }
      }
      return true;
    }
    return false;
  }

  /// En un examen, salir no para el reloj. Descartarlo no se ofrece aquí (está en el aviso del creador): un toque
  /// de más no puede tirar cuatro horas.
  Widget _dialogoSalirDelExamen(BuildContext ctx, int quedan) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('El reloj no se para'),
        content: Text(
          'El examen acaba ${aLas(quedan)} ${horaDeFin(quedan)}, dentro de ${formatoQueda(quedan)}, estés o no en él. Puedes '
          'volver hasta entonces; después se corrige con lo que hayas contestado.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'guardar'), child: const Text('Salir')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, 'seguir'), child: const Text('Seguir en el examen')),
        ],
      );

  /// «Guardar y salir» sin conexión: no se puede prometer que esté guardado, así que se dice y se elige.
  Future<bool> _salirSinGuardar() async {
    if (!mounted) return true;
    final salir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('No se ha podido guardar'),
        content: const Text(
          'Parece que no hay conexión. Si sales ahora, pierdes lo que has respondido desde el último guardado.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salir igualmente'),
          ),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir en el test')),
        ],
      ),
    );
    if (salir != true) _marcarSucio();
    return salir == true;
  }

  Future<void> _exitRunning() async {
    if (await _confirmExit() && mounted) _volverAlCreador();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase != 'running',
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmExit() && mounted) _volverAlCreador();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        // Con la cabecera compacta (core/diseno/cabecera_compacta.dart), en el creador el título va
        // en la barra, junto a la flecha y el historial. En el test y los resultados, la de siempre.
        appBar: cabeceraEnBarra(context) && _phase == 'builder' && !_aMedida
            ? barraOrden(
                titulo: 'Diseña tu simulacro',
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                acciones: [
                  IconButton(
                    tooltip: 'Historial',
                    icon: const Icon(Icons.history_rounded),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SimulacroHistorialScreen()),
                    ),
                  ),
                ],
                margen: 6,
              )
            : AppBar(
          backgroundColor: AppColors.background,
          surfaceTintColor: Colors.transparent,
          // Orden nuevo: en el creador el título ya está en su cabecera; no se repite arriba.
          title: OrdenNuevo.de(context) && _phase == 'builder' && !_aMedida
              ? null
              : Text(_relojExamen != null || (_resumen?.examen ?? false)
                  ? 'Examen'
                  : _aMedida
                      ? 'Simulacro a tu medida'
                      : 'Simulacro'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () async {
              if (_phase == 'builder') {
                Navigator.of(context).pop();
              } else if (_phase == 'running') {
                if (await _confirmExit() && mounted) _volverAlCreador();
              } else {
                _restartFromResults();
              }
            },
          ),
          actions: [
            if (_phase == 'running')
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Center(child: _modeBadge()),
              )
            else if (_phase == 'builder')
              IconButton(
                tooltip: 'Historial',
                icon: const Icon(Icons.history_rounded),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const SimulacroHistorialScreen()),
                ),
              ),
          ],
        ),
        // Fundido entre fases: la carga se disuelve en la primera pregunta en
        // vez de cortarse de golpe.
        // La primera pregunta entra con el morph de la hoja (`MorphHoja`): la
        // hoja de la entrada crece hasta ser la pantalla. Lo demás, fundido.
        body: SizedBox.expand(
          key: _cuerpo,
          child: AnimatedSwitcher(
          duration: _morphDesde != null ? kDuracionMorphHoja : const Duration(milliseconds: 260),
          layoutBuilder: (actual, anteriores) =>
              Stack(fit: StackFit.expand, children: [...anteriores, if (actual != null) actual]),
          transitionBuilder: (child, animation) => child.key == const ValueKey('running')
              ? MorphHoja(
                  animation: animation,
                  desde: _morphDesde,
                  t: _morphT,
                  fondo: AppColors.background,
                  child: child,
                )
              : FadeTransition(opacity: animation, child: child),
          child: KeyedSubtree(
            key: ValueKey(_phase),
            child: switch (_phase) {
          'running' => _enMarcha(),
        'results' => SimResultsView(
            questions: _questions,
            answers: _answers,
            results: _results,
            resumen: _resumen,
            marcas: _flagged,
            onRestart: _restartFromResults,
            restartLabel: _aMedida ? 'Volver a Studio' : 'Crear otro simulacro',
            restartIcon: _aMedida ? Icons.arrow_back_rounded : Icons.replay_rounded,
            onClose: () => Navigator.of(context).pop(),
          ),
        // El creador sigue montado debajo de la entrada: si falla, vuelve con
        // todo lo elegido.
        _ => Stack(
            fit: StackFit.expand,
            children: [
              Column(
                children: [
                  if (_activo != null)
                    _AvisoSimulacroActivo(
                      key: ValueKey(_activo!.sessionId),
                      activo: _activo!,
                      ocupado: _reanudando,
                      onContinuar: () => _reanudar(_activo!.sessionId),
                      onDescartar: () => _descartarActivo(_activo!),
                      onSinTiempo: _comprobarActivo,
                    )
                  else if (_examenSinTiempo != null)
                    AvisoExamenSinTiempo(
                      examen: _examenSinTiempo!,
                      onVer: () => _verExamenSinTiempo(_examenSinTiempo!),
                      onCerrar: () => _marcarExamenVisto(_examenSinTiempo!.sessionId),
                    ),
                  if (!_aMedida)
                    Expanded(
                      child: _SimBuilder(
                        generating: _generating,
                        generationError: _generationError,
                        onSubmit: _handleSubmit,
                        onExamen: _pedirExamen,
                      ),
                    ),
                ],
              ),
              if (_generating)
                EntradaSimulacro(
                  listo: _preguntasListas,
                  alTerminar: _empezarSimulacro,
                  alCancelar: _cancelarGeneracion,
                  titulo: _preparandoExamen ? 'Preparando tu examen' : 'Preparando tu simulacro',
                  detalle: _cargaDetalle,
                  fondo: AppColors.background,
                ),
            ],
          ),
        },
          ),
        ),
        ),
      ),
    );
  }
}

/// «Tienes un simulacro a medias»: lo que dejaste sin terminar (en este u otro dispositivo), con Continuar y
/// Descartar. Sale arriba del creador.
class _AvisoSimulacroActivo extends StatefulWidget {
  final SimActivo activo;
  final bool ocupado;
  final VoidCallback onContinuar;
  final VoidCallback onDescartar;

  /// Era un examen y se ha acabado el tiempo con el aviso delante: hay que volver a preguntar.
  final VoidCallback onSinTiempo;

  const _AvisoSimulacroActivo({
    super.key,
    required this.activo,
    required this.ocupado,
    required this.onContinuar,
    required this.onDescartar,
    required this.onSinTiempo,
  });

  @override
  State<_AvisoSimulacroActivo> createState() => _AvisoSimulacroActivoState();
}

class _AvisoSimulacroActivoState extends State<_AvisoSimulacroActivo> {
  late final RelojExamen? _reloj =
      widget.activo.remainingSeconds == null ? null : RelojExamen(widget.activo.remainingSeconds!);
  Timer? _tic;

  @override
  void initState() {
    super.initState();
    final reloj = _reloj;
    if (reloj == null) return;
    _tic = Timer.periodic(const Duration(seconds: 5), (t) {
      setState(() {});
      // El servidor admite medio minuto lo que viene de camino: se pregunta después.
      if (RelojExamen.ahora().difference(reloj.fin).inSeconds < 35) return;
      t.cancel();
      widget.onSinTiempo();
    });
  }

  @override
  void dispose() {
    _tic?.cancel();
    super.dispose();
  }

  static String _haceCuanto(DateTime? t) {
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 2) return 'hace un momento';
    if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
    if (d.inHours < 24) return 'hace ${d.inHours} h';
    return 'hace ${d.inDays} ${d.inDays == 1 ? 'día' : 'días'}';
  }

  @override
  Widget build(BuildContext context) {
    final activo = widget.activo;
    final quedan = _reloj?.restantes;
    final cuando = _haceCuanto(activo.updatedAt);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primary, width: 2),
        ),
        // Los botones, debajo: en la misma fila que el texto no caben en un móvil.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.play_circle_rounded, color: AppColors.primary, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activo.esExamen ? 'Tienes un examen en marcha' : 'Tienes un simulacro a medias',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        quedan == null
                            ? '${activo.answered} de ${activo.total} contestadas'
                                '${cuando.isEmpty ? '' : ' · $cuando'}'
                            : '${activo.answered} de ${activo.total} contestadas\n'
                                'Acaba ${aLas(quedan)} ${horaDeFin(quedan)}, dentro de ${formatoQueda(quedan)}',
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: widget.ocupado ? null : widget.onDescartar,
                    style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
                    child: const Text('Descartar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: widget.ocupado ? null : widget.onContinuar,
                    child: widget.ocupado
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Continuar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================
// FASE 1 — BUILDER
// ==========================

class _SimBuilder extends StatefulWidget {
  final bool generating;
  final String? generationError;
  final void Function({
    required List<int> subjectIds,
    required List<int> topicIds,
    required int count,
    required String mode,
    required String layout,
    required bool showSubject,
    List<MirAllocation>? weights,
  }) onSubmit;

  /// «Modo examen»: no depende de nada de lo que se elige aquí.
  final VoidCallback onExamen;

  const _SimBuilder({
    required this.generating,
    required this.generationError,
    required this.onSubmit,
    required this.onExamen,
  });

  @override
  State<_SimBuilder> createState() => _SimBuilderState();
}

class _SimBuilderState extends State<_SimBuilder> {
  List<SimSubject> _subjects = [];
  bool _loadingSubjects = true;
  String? _subjectsError;

  List<SimTopic> _topics = [];
  bool _loadingTopics = false;

  final List<int> _selectedSubjectIds = [];
  final Set<int> _selectedTopicIds = {};
  int _count = 10;
  String _mode = 'immediate';

  /// Reparto ponderado por peso en el MIR (botón "MIR").
  bool _weighted = false;

  /// Qué atajo produjo la selección actual, o null si se ha tocado a mano.
  /// Es lo que mantiene los tres botones marcados, no solo el de MIR.
  SubjectShortcut? _shortcut;

  /// Atajos de tamaño; 210 son las preguntas de un MIR real.
  // 150 rellena el salto de 100 a 210, que era el más grande con diferencia.
  static const List<int> _countPresets = [10, 25, 50, 100, 150, 210];
  static const int _maxCount = 210;

  /// Las asignatura elegidas, en la forma que espera [allocateByWeight].
  List<({int id, String name})> get _chosenSubjects => [
        for (final s in _subjects)
          if (_selectedSubjectIds.contains(s.id)) (id: s.id, name: s.name),
      ];

  /// Reparto que se va a pedir en modo MIR, para enseñarlo antes de generar.
  ///
  /// Si se quita una asignatura, [_weighted] NO se desactiva: los pesos se
  /// renormalizan sobre las que quedan, así que el reparto sigue siendo
  /// proporcional al MIR entre las elegidas. Enseñarlo aquí evita que ese
  /// recálculo sea invisible.
  List<MirAllocation> get _mirBreakdown {
    if (!_weighted) return const [];
    return allocateByWeight(_count, _chosenSubjects)
        .where((a) => a.count > 0)
        .toList()
      ..sort((a, b) => b.count.compareTo(a.count));
  }

  void _selectAllSubjects() {
    setState(() {
      _selectedSubjectIds
        ..clear()
        ..addAll(_subjects.map((s) => s.id));
      _weighted = false;
      _shortcut = SubjectShortcut.todas;
    });
    _reloadTopics();
  }

  void _clearSubjects() {
    setState(() {
      _selectedSubjectIds.clear();
      _selectedTopicIds.clear();
      _weighted = false;
      _shortcut = null;
    });
    _reloadTopics();
  }

  /// Un puñado de asignaturas al azar, para salir del bloqueo de elegir.
  void _pickRandomSubjects() {
    if (_subjects.isEmpty) return;
    final shuffled = [..._subjects]..shuffle();
    // Entre 2 y 7, pero nunca más de las que hay.
    final howMany = (2 + Random().nextInt(6)).clamp(1, _subjects.length);
    setState(() {
      _selectedSubjectIds
        ..clear()
        ..addAll(shuffled.take(howMany).map((s) => s.id));
      _selectedTopicIds.clear();
      _weighted = false;
      _shortcut = SubjectShortcut.aleatorias;
    });
    _reloadTopics();
  }

  /// Simulacro tipo MIR: todas las asignaturas, pero repartiendo las preguntas
  /// según su peso en el examen real en vez de a partes iguales. Los temas se
  /// limpian porque aquí manda el reparto por asignatura.
  void _useMirDistribution() {
    setState(() {
      _selectedSubjectIds
        ..clear()
        ..addAll(_subjects.map((s) => s.id));
      _selectedTopicIds.clear();
      _weighted = true;
      _shortcut = SubjectShortcut.mir;
      // Un MIR son 210 preguntas: el atajo las pone solo.
      _count = _maxCount;
    });
    _reloadTopics();
  }

  ApiService get _api => context.read<ApiService>();

  @override
  void initState() {
    super.initState();
    if (OrdenNuevo.leer(context)) {
      final r = RecuerdoOrden.leer<List<SimSubject>>(context, 'simulacro.asignaturas');
      if (r != null) {
        _subjects = r;
        _loadingSubjects = false;
        _deRecuerdo = true;
      }
    }
    _loadSubjects();
  }

  /// Orden nuevo: los pasos salieron de lo recordado de esta sesión (sin fundido de entrada).
  bool _deRecuerdo = false;

  Future<void> _loadSubjects() async {
    try {
      final data = await _api.getSimulacroSubjects();
      if (!mounted) return;
      if (OrdenNuevo.leer(context)) RecuerdoOrden.guardar(context, 'simulacro.asignaturas', data);
      setState(() {
        _subjects = data;
        _subjectsError = null;
        _loadingSubjects = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _subjectsError = e is ApiException
            ? e.message
            : 'No se pudieron cargar las asignaturas.';
        _loadingSubjects = false;
      });
    }
  }

  Future<void> _reloadTopics() async {
    if (_selectedSubjectIds.isEmpty) {
      setState(() {
        _topics = [];
        _selectedTopicIds.clear();
      });
      return;
    }
    setState(() => _loadingTopics = true);
    try {
      final data = await _api.getSimulacroTopics(_selectedSubjectIds);
      if (!mounted) return;
      final valid = data.map((t) => t.id).toSet();
      setState(() {
        _topics = data;
        _selectedTopicIds.removeWhere((id) => !valid.contains(id));
        _loadingTopics = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _topics = [];
        _loadingTopics = false;
      });
    }
  }

  /// Nombre de una asignatura por su id, o null si ya no está en el catálogo.
  String? _subjectName(int id) {
    for (final s in _subjects) {
      if (s.id == id) return s.name;
    }
    return null;
  }

  void _toggleSubject(int id) {
    setState(() {
      if (_selectedSubjectIds.contains(id)) {
        _selectedSubjectIds.remove(id);
      } else {
        _selectedSubjectIds.add(id);
      }
      // La selección ya no es la que dejó el atajo, así que deja de estar
      // marcado. Y el reparto MIR, que va con "todas", deja de tener sentido.
      _shortcut = null;
      _weighted = false;
    });
    _reloadTopics();
  }

  Future<void> _openTopicPicker() async {
    final result = await showAdaptiveModal<Set<int>>(
      context: context,
      dialogMaxWidth: 520,
      // La hoja gestiona su propio alto y su propio scroll en los dos casos:
      // envolverla en el `SingleChildScrollView` del diálogo le daría altura
      // infinita.
      dialogScrollable: false,
      builder: (ctx) => _TopicPickerSheet(
        subjects: _subjects,
        selectedSubjectIds: _selectedSubjectIds,
        topics: _topics,
        initialSelected: _selectedTopicIds,
      ),
    );
    if (result != null) {
      setState(() {
        _selectedTopicIds
          ..clear()
          ..addAll(result);
      });
    }
  }

  /// Al generar: primero el popup gráfico para elegir el modo de visualización
  /// (clásico o deslizar) y, con la elección, se lanza el simulacro.
  Future<void> _onGenerate() async {
    final choice = await showDialog<(String, bool)>(
      context: context,
      builder: (_) => const SimLayoutPickerDialog(),
    );
    if (choice == null || !mounted) return;
    widget.onSubmit(
      subjectIds: List<int>.from(_selectedSubjectIds),
      topicIds: _selectedTopicIds.toList(),
      count: _count,
      weights: _weighted ? _mirBreakdown : null,
      mode: _mode,
      layout: choice.$1,
      showSubject: choice.$2,
    );
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit = _selectedSubjectIds.isNotEmpty &&
        _count >= 1 &&
        !widget.generating;
    final selectedTopics =
        _topics.where((t) => _selectedTopicIds.contains(t.id)).toList();

    return BodyConstraint(
      wide: true,
      child: ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
      children: _conOrden(context, [
        const StickerHero(
          badge: 'Exámenes',
          badgeIcon: Icons.quiz_rounded,
          title: 'Diseña tu simulacro',
          subtitle:
              'Elige asignaturas y temas, cuántas preguntas quieres y cómo corregirlo.',
          accent: Color(0xFF6E8E6B),
        ),
        const SizedBox(height: 24),

        TarjetaExamen(onTap: widget.onExamen),
        const SizedBox(height: 14),

        // Paso 1 — Asignaturas
        _section(
          n: '1',
          title: 'Asignaturas',
          child: _loadingSubjects
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primary)),
                )
              : _subjectsError != null
                  ? Text(_subjectsError!,
                      style: const TextStyle(color: AppColors.error))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Atajos: elegir una a una entre veinte asignaturas
                        // es justo donde la gente se atasca.
                        SubjectShortcutBar(
                          active: _shortcut,
                          canClear: _selectedSubjectIds.isNotEmpty,
                          onPick: (s) => switch (s) {
                            SubjectShortcut.todas => _selectAllSubjects(),
                            SubjectShortcut.aleatorias => _pickRandomSubjects(),
                            SubjectShortcut.mir => _useMirDistribution(),
                            SubjectShortcut.quitar => _clearSubjects(),
                          },
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _subjects.map((s) {
                            final active = _selectedSubjectIds.contains(s.id);
                            return _chip(
                              label: s.name,
                              active: active,
                              onTap: () => _toggleSubject(s.id),
                            );
                          }).toList(),
                        ),
                        if (_weighted) ...[
                          const SizedBox(height: 16),
                          _MirBreakdown(allocations: _mirBreakdown),
                        ],
                      ],
                    ),
        ),
        const SizedBox(height: 14),

        // Paso 2 — Temas
        _section(
          n: '2',
          title: 'Temas',
          subtitle:
              'Opcional. Si no eliges ninguno, se incluyen todos los temas de las asignaturas seleccionadas.',
          child: _selectedSubjectIds.isEmpty
              ? const Text(
                  'Selecciona una asignatura para ver sus temas.',
                  style: TextStyle(color: AppColors.textLight, fontSize: 13.5),
                )
              : _loadingTopics
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Center(
                          child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                  color: AppColors.primary,
                                  strokeWidth: 2.4))),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Un renglón por asignatura, no una pastilla por tema:
                        // con doce temas de Urología la lista se iba de las
                        // manos y los nombres largos se salían de la pastilla.
                        // Lo que hace falta saber aquí es CUÁNTO has acotado
                        // cada asignatura, no cómo se llama cada tema.
                        for (final sid in _selectedSubjectIds)
                          _TopicSummaryRow(
                            subject: _subjectName(sid),
                            chosen: _topics
                                .where((t) =>
                                    t.subjectId == sid &&
                                    _selectedTopicIds.contains(t.id))
                                .length,
                            total: _topics
                                .where((t) => t.subjectId == sid)
                                .length,
                          ),
                        const SizedBox(height: 12),
                        GhostButton(
                          label: selectedTopics.isEmpty
                              ? 'Elegir temas concretos'
                              : 'Editar temas',
                          icon: Icons.tune_rounded,
                          expand: true,
                          onPressed: _openTopicPicker,
                        ),
                      ],
                    ),
        ),
        const SizedBox(height: 14),

        // Paso 3 — Nº de preguntas
        _section(
          n: '3',
          title: 'Nº de preguntas',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Acotado: en tablet, sin límite el `Expanded` deja los botones
              // a un palmo cada uno con el "10" perdido en medio.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: Row(
                  children: [
                    _stepperBtn(
                        Icons.remove_rounded,
                        () => setState(
                            () => _count = (_count - 1).clamp(1, _maxCount))),
                    Expanded(
                      child: Center(
                        child: Text(
                          '$_count',
                          style: const TextStyle(
                            color: kInk,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                    _stepperBtn(
                        Icons.add_rounded,
                        () => setState(
                            () => _count = (_count + 1).clamp(1, _maxCount))),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              // Deslizador con muelle, como en la web: con 210 posiciones,
              // llegar a golpe de botón sería absurdo.
              CountSlider(
                value: _count,
                max: _maxCount,
                onChanged: (v) => setState(() => _count = v),
              ),
              const SizedBox(height: 6),
              // Los atajos van en su propia fila: con el 210 ya no caben al
              // lado del contador sin apretarlos.
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final p in _countPresets) _presetBtn(p)],
              ),
              const SizedBox(height: 10),
              Text(
                _count == _maxCount
                    ? 'Un MIR real son $_maxCount preguntas.'
                    : 'Si hay menos preguntas disponibles que las pedidas, '
                        'se usarán las que haya.',
                style: const TextStyle(color: AppColors.textLight, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Paso 4 — Modo
        _section(
          n: '4',
          title: 'Modo de corrección',
          child: Column(
            children: [
              _modeCard(
                value: 'immediate',
                icon: Icons.bolt_rounded,
                title: 'Corrección inmediata',
                desc: 'Ves si aciertas y la explicación justo al responder.',
              ),
              const SizedBox(height: 10),
              _modeCard(
                value: 'deferred',
                icon: Icons.flag_rounded,
                title: 'Corrección al final',
                desc: 'Sin pistas durante el test; repasas todo al terminar.',
              ),
            ],
          ),
        ),

        if (widget.generationError != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8F6),
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
            ),
            child: Text(
              widget.generationError!,
              style: const TextStyle(
                  color: AppColors.error, fontWeight: FontWeight.w600),
            ),
          ),
        ],

        const SizedBox(height: 22),
        Pressable(
          onTap: canSubmit ? _onGenerate : null,
          child: Container(
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: canSubmit ? AppColors.primary : AppColors.border,
              borderRadius: BorderRadius.circular(16),
            ),
            child: widget.generating
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2.6),
                  )
                : Text(
                    'Generar simulacro',
                    style: TextStyle(
                      color: canSubmit ? Colors.white : AppColors.textLight,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
          ),
        ),
      ]),
      ),
    );
  }

  /// Orden nuevo (core/diseno/orden_nuevo.dart): cabecera corta y los cuatro pasos juntos cuando
  /// llegan las asignaturas. Antes el paso 1 salía pequeño, con un indicador de carga, y al
  /// llegar crecía y empujaba los otros tres hacia abajo. [hijos] es la lista de siempre: su
  /// cabecera y su separación (los dos primeros) se cambian por la nueva.
  List<Widget> _conOrden(BuildContext context, List<Widget> hijos) {
    if (!OrdenNuevo.de(context)) return hijos;
    final pasos = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos.skip(2).toList());
    return [
      CabeceraOrden(
        titulo: 'Diseña tu simulacro',
        frase: 'Elige asignaturas, temas, cuántas preguntas y cómo corregir.',
        enBarra: cabeceraEnBarra(context),
      ),
      if (_loadingSubjects)
        const EsperaOrden(alto: 420)
      else if (_deRecuerdo)
        pasos
      else
        AparicionOrden(child: pasos),
    ];
  }

  Widget _section({
    required String n,
    required String title,
    String? subtitle,
    required Widget child,
  }) {
    return StickerCard(
      depth: 4,
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StepBadge(
                n: int.tryParse(n) ?? 1,
                active: true,
                color: const Color(0xFF6E8E6B),
              ),
              const SizedBox(width: 10),
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: kInk,
                      fontSize: 16)),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(subtitle,
                style: TextStyle(
                    color: kMuted.withOpacity(0.85),
                    fontSize: 12,
                    height: 1.4)),
          ],
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _chip(
      {required String label,
      required bool active,
      required VoidCallback onTap}) {
    return Pressable(
      onTap: onTap,
      pressedScale: 0.96,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: active ? kInk : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? kInk : kHairline, width: 2),
          boxShadow: active ? inkShadow(2) : const [],
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : kMuted,
            fontWeight: FontWeight.w900,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _stepperBtn(IconData icon, VoidCallback onTap) {
    return Pressable(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kInk, width: 2),
          boxShadow: inkShadow(2),
        ),
        child: Icon(icon, color: kInk, size: 20),
      ),
    );
  }

  Widget _presetBtn(int p) {
    final active = _count == p;
    return Pressable(
      onTap: () => setState(() => _count = p),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? kInk : kHairline, width: 2),
          boxShadow: active ? inkShadow(2) : const [],
        ),
        child: Text(
          '$p',
          style: TextStyle(
            color: active ? Colors.white : kMuted,
            fontWeight: FontWeight.w900,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _modeCard({
    required String value,
    required IconData icon,
    required String title,
    required String desc,
  }) {
    final active = _mode == value;
    return Pressable(
      onTap: () => setState(() => _mode = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFFFF0EC) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? kInk : kHairline, width: 2),
          boxShadow: active ? inkShadow(3) : const [],
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? AppColors.primary : AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: kInk, width: 1.6),
              ),
              child: Icon(icon,
                  color: active ? Colors.white : AppColors.textSecondary,
                  size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(desc,
                      style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          height: 1.35)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Selector de temas (modal). Agrupa por asignatura con seleccionar todo.
/// Cuántas preguntas le van a tocar a cada asignatura en el reparto MIR.
///
/// Se enseña ANTES de generar porque el reparto se renormaliza al quitar
/// asignaturas: sin verlo, ese recálculo sería invisible y el usuario no
/// sabría por qué le salen 18 de Digestivo y 4 de Oftalmología.
class _MirBreakdown extends StatelessWidget {
  final List<MirAllocation> allocations;

  const _MirBreakdown({required this.allocations});

  @override
  Widget build(BuildContext context) {
    if (allocations.isEmpty) return const SizedBox.shrink();
    final total = allocations.fold<int>(0, (a, b) => a + b.count);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tinted(const Color(0xFF6E8E6B), 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kHairline, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.balance_rounded,
                  size: 15, color: Color(0xFF4E6B4B)),
              const SizedBox(width: 6),
              Text(
                'REPARTO MIR · $total PREGUNTAS',
                style: const TextStyle(
                  color: Color(0xFF4E6B4B),
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final a in allocations)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: kHairline, width: 1.6),
                  ),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: a.name,
                          style: const TextStyle(
                            color: kMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const TextSpan(text: '  '),
                        TextSpan(
                          text: '${a.count}',
                          style: const TextStyle(
                            color: kInk,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Un renglón del paso de temas: qué asignatura y cuánto se ha acotado.
///
/// Sustituye a la lista de pastillas de tema. Con doce temas de Urología
/// aquello eran diez líneas y los nombres largos se salían de la pastilla;
/// además, lo que hace falta saber en este paso es cuánto has recortado cada
/// asignatura, no cómo se llama cada tema — para eso está el selector.
class _TopicSummaryRow extends StatelessWidget {
  final String? subject;
  final int chosen;
  final int total;

  const _TopicSummaryRow({
    required this.subject,
    required this.chosen,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    // Sin temas marcados entra la asignatura entera: es la regla del backend.
    final todos = chosen == 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              subject ?? 'Asignatura',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: kInk,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: todos ? Colors.white : tinted(AppColors.primary, 0.16),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: kHairline, width: 2),
            ),
            child: Text(
              todos ? 'Todos' : '$chosen de $total',
              style: TextStyle(
                color: todos ? kMuted : AppColors.primaryDark,
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopicPickerSheet extends StatefulWidget {
  final List<SimSubject> subjects;
  final List<int> selectedSubjectIds;
  final List<SimTopic> topics;
  final Set<int> initialSelected;

  const _TopicPickerSheet({
    required this.subjects,
    required this.selectedSubjectIds,
    required this.topics,
    required this.initialSelected,
  });

  @override
  State<_TopicPickerSheet> createState() => _TopicPickerSheetState();
}

class _TopicPickerSheetState extends State<_TopicPickerSheet> {
  late final Set<int> _sel = {...widget.initialSelected};

  @override
  Widget build(BuildContext context) {
    // En tablet esto sale como `Dialog`, no como hoja: una hoja arrastrable
    // ahí recibe altura infinita y no llega a pintarse (el selector salía en
    // blanco). El diálogo ya acota la altura, así que basta una columna que
    // crece con el contenido. Mismo criterio que el picker del onboarding.
    if (context.isWide) return _body(null, showGrab: false);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (context, scroll) => _body(scroll, showGrab: true),
    );
  }

  Widget _body(ScrollController? scroll, {required bool showGrab}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 10),
        if (showGrab)
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text('Elegir temas',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              ),
              TextButton(
                onPressed: () => setState(_sel.clear),
                child: const Text('Quitar todos'),
              ),
            ],
          ),
        ),
        Flexible(
          child: ListView(
            controller: scroll,
            shrinkWrap: scroll == null,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            children: [
              for (final subjectId in widget.selectedSubjectIds)
                _group(subjectId),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () => Navigator.pop(context, _sel),
                child: Text('Aplicar (${_sel.length})'),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _group(int subjectId) {
    final subject = widget.subjects
        .where((s) => s.id == subjectId)
        .map((s) => s.name)
        .firstOrNull;
    final items =
        widget.topics.where((t) => t.subjectId == subjectId).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    final allSelected = items.every((t) => _sel.contains(t.id));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  subject ?? 'Asignatura',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      fontSize: 14.5),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  if (allSelected) {
                    _sel.removeAll(items.map((t) => t.id));
                  } else {
                    _sel.addAll(items.map((t) => t.id));
                  }
                }),
                child: Text(allSelected ? 'Ninguno' : 'Todos'),
              ),
            ],
          ),
        ),
        ...items.map((t) {
          final on = _sel.contains(t.id);
          return CheckboxListTile(
            value: on,
            onChanged: (_) => setState(() {
              if (on) {
                _sel.remove(t.id);
              } else {
                _sel.add(t.id);
              }
            }),
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: AppColors.primary,
            title: Text(t.name,
                style: const TextStyle(
                    color: AppColors.textPrimary, fontSize: 14)),
          );
        }),
      ],
    );
  }
}

/// Entrada de la pregunta nueva al cambiar de una a otra.
///
/// Antes era un corte seco y costaba saber si habías avanzado o si la pantalla
/// se había quedado colgada. Se desplaza desde el lado hacia el que vas, así
/// que también dice la dirección.
mixin _QuestionSwap<T extends StatefulWidget> on State<T>
    implements TickerProvider {
  late final AnimationController _swap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );

  /// +1 al avanzar, -1 al retroceder.
  int _swapDir = 1;

  void _playSwap(int dir) {
    _swapDir = dir;
    _swap.forward(from: 0);
  }

  void _disposeSwap() => _swap.dispose();

  /// Envuelve el cuerpo de la pregunta. El contenido va como `child` para que
  /// no se reconstruya en cada fotograma de la transición.
  Widget _swapped(Widget child) {
    return AnimatedBuilder(
      animation: _swap,
      child: child,
      builder: (context, inner) {
        final t = Curves.easeOutCubic.transform(_swap.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(_swapDir * 28 * (1 - t), 0),
            child: inner,
          ),
        );
      },
    );
  }
}

// ==========================
// FASE 2 — RUNNER (carrusel: enunciado → imagen → opciones → corrección)
// ==========================

Map<int, int> _tiemposPrevios(List<int?> times) =>
    {for (var i = 0; i < times.length; i++) if (times[i] != null) i: times[i]!};

/// Los dos botones del mapa en la cabecera del test: marcar la pregunta para revisarla luego y abrir el
/// mapa. Salen en todas las preguntas y en los dos modos de corrección.
class _AccionesMapa extends StatelessWidget {
  final bool marcada;
  final VoidCallback onFlag;
  final VoidCallback onMap;

  const _AccionesMapa({required this.marcada, required this.onFlag, required this.onMap});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: marcada ? 'Quitar la marca' : 'Marcar para revisar',
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          padding: EdgeInsets.zero,
          iconSize: 22,
          onPressed: onFlag,
          icon: Icon(
            marcada ? Icons.flag_rounded : Icons.outlined_flag_rounded,
            color: marcada ? kInk : AppColors.textSecondary,
          ),
        ),
        IconButton(
          tooltip: 'Mapa de preguntas',
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          padding: EdgeInsets.zero,
          iconSize: 22,
          onPressed: onMap,
          icon: const Icon(Icons.grid_view_rounded, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _SimRunnerCarousel extends StatefulWidget {
  final List<SimQuestion> questions;
  final String mode;
  final bool showSubject;
  final List<int?> answers;
  final List<SimResult?> results;
  final bool finishing;
  final void Function(int qIndex, int optIndex, [int? timeSpent]) onSelect;
  final void Function(int qIndex, [int? timeSpent]) onBlank;

  /// Manda la respuesta y trae la corrección. Solo en modo inmediato.
  final Future<void> Function(int qIndex, [int? timeSpent]) onCheck;
  final VoidCallback onFinish;
  final VoidCallback onExit;

  /// Dónde empezar (al continuar un simulacro a medias) y el mapa de preguntas: las marcadas para revisar,
  /// el aviso de que se ha cambiado de pregunta y la hoja del mapa, que devuelve a dónde saltar.
  final int initialIndex;

  /// Segundos que ya llevaba cada pregunta (al continuar).
  final List<int?> times;
  final Set<int> flagged;
  final void Function(int qIndex) onToggleFlag;
  final void Function(int qIndex) onPosition;
  final Future<int?> Function(int actual) onOpenMap;

  const _SimRunnerCarousel({
    required this.questions,
    required this.mode,
    required this.showSubject,
    required this.answers,
    required this.results,
    required this.finishing,
    required this.onSelect,
    required this.onBlank,
    required this.onCheck,
    required this.onFinish,
    required this.onExit,
    required this.initialIndex,
    required this.times,
    required this.flagged,
    required this.onToggleFlag,
    required this.onPosition,
    required this.onOpenMap,
  });

  @override
  State<_SimRunnerCarousel> createState() => _SimRunnerCarouselState();
}

class _SimRunnerCarouselState extends State<_SimRunnerCarousel>
    // Plural, no `Single`: aquí conviven el parpadeo de la pista y la
    // transición entre preguntas, y `Single` solo admite un ticker.
    with TickerProviderStateMixin, _QuestionSwap {
  static const _letters = ['A', 'B', 'C', 'D', 'E', 'F'];

  late int _index = widget.initialIndex.clamp(0, widget.questions.length - 1);
  int _page = 0;
  late final PageController _carousel;

  /// Cierto mientras se espera la corrección del servidor.
  bool _checking = false;

  /// Momento en que se mostró la pregunta actual. Se reinicia al cambiar de
  /// pregunta, igual que el `shownAtRef` del runner de la web.
  DateTime _shownAt = DateTime.now();

  /// Segundos transcurridos desde que apareció la pregunta.
  int get _elapsed =>
      (_previo[_index] ?? 0) +
      (DateTime.now().difference(_shownAt).inMilliseconds / 1000).round().clamp(0, 86400);

  /// Segundos de visitas anteriores a cada pregunta. Con el mapa se vuelve mucho a las dudosas, y sin esto
  /// cada vuelta borraba el tiempo de la anterior.
  final Map<int, int> _previo = {};

  // Subrayado del enunciado: índices de palabras marcadas. EFÍMERO: se borra
  // al cambiar de pregunta (no se guarda).
  final Set<int> _highlighted = {};

  // Preguntas a cuya corrección ya hicimos auto-slide (para no repetir).
  final Set<int> _autoSlid = {};

  // Pista de subrayado: parpadeo suave; solo 5 s en la primera pregunta.
  late final AnimationController _hintBlink;
  Timer? _hintTimer;
  bool _showHlHint = true;

  @override
  void initState() {
    super.initState();
    _previo.addAll(_tiemposPrevios(widget.times));
    _carousel = PageController();
    _hintBlink = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _hintTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _showHlHint = false);
    });
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _hintBlink.dispose();
    _carousel.dispose();
    _disposeSwap();
    super.dispose();
  }

  void _goToQuestion(int newIndex) {
    if (newIndex < 0 || newIndex >= widget.questions.length) return;
    _previo[_index] = _elapsed;
    _playSwap(newIndex > _index ? 1 : -1);
    setState(() {
      _index = newIndex;
      _page = 0;
      _checking = false;
      _shownAt = DateTime.now();
      _highlighted.clear(); // el subrayado no se conserva entre preguntas
    });
    widget.onPosition(newIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_carousel.hasClients) _carousel.jumpToPage(0);
    });
  }

  /// Abre el mapa de preguntas y salta a la que se elija.
  Future<void> _abrirMapa() async {
    final destino = await widget.onOpenMap(_index);
    if (destino != null && mounted && destino != _index) _goToQuestion(destino);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.questions.length;
    final q = widget.questions[_index];
    final selected = widget.answers[_index];
    final result = widget.results[_index];
    final correctIndex = result?.correctIndex ?? -1;
    final isLast = _index == total - 1;
    final immediate = widget.mode == 'immediate';
    final revealed = immediate && selected != null && result != null;
    final hasImage = q.hasImage && q.imageUrl != null;

    // Páginas del carrusel
    final pages = <Widget>[
      _statementPage(q),
      if (hasImage) _imagePage(q),
      _optionsPage(q, selected, revealed, correctIndex),
      if (revealed) _correctionPage(q, result, correctIndex),
    ];

    // Auto-slide a la corrección cuando se revela (modo inmediato).
    if (revealed && !_autoSlid.contains(_index)) {
      _autoSlid.add(_index);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_carousel.hasClients) {
          _carousel.animateToPage(
            pages.length - 1,
            duration: const Duration(milliseconds: 480),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }

    return BodyConstraint(
      maxWidth: 860,
      child: Column(
        children: [
          _progress(total),
          Expanded(
            child: _swapped(
              PageView(
                controller: _carousel,
                onPageChanged: (p) => setState(() => _page = p),
                children: pages,
              ),
            ),
          ),
          _dots(pages.length),
          _bottomBar(selected, isLast),
        ],
      ),
    );
  }

  // ---- PROGRESO (compacto: barra + "n de N" en una fila) ----
  Widget _progress(int total) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: (_index + 1) / total,
                minHeight: 6,
                backgroundColor: AppColors.border,
                valueColor: const AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text('${_index + 1} de $total',
              style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5)),
          // En la fila de progreso, no dentro de una página concreta: así está
          // a mano en el enunciado, en las opciones y en la corrección.
          const SizedBox(width: 4),
          _AccionesMapa(
            marcada: widget.flagged.contains(_index),
            onFlag: () => widget.onToggleFlag(_index),
            onMap: _abrirMapa,
          ),
          ReportButton(
            questionId: widget.questions[_index].id,
            contexto: _contextoReporte(OrigenReporte.simulacro, widget.answers, widget.results, _index),
            optionCount: widget.questions[_index].options.length,
          ),
          SaveToDeckButton(
            questionId: '${widget.questions[_index].id}',
            // Con el selector nuevo (solo la D), la primera apertura pregunta
            // por todas las del simulacro de una vez.
            lote: [for (final q in widget.questions) '${q.id}'],
            size: 20,
          ),
        ],
      ),
    );
  }

  // ---- PUNTOS DEL CARRUSEL ----
  Widget _dots(int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _page == i ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: _page == i ? AppColors.primary : AppColors.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
        ],
      ),
    );
  }

  // ---- CONTENEDOR DE PÁGINA ----
  Widget _pageShell({
    required String label,
    required IconData icon,
    Widget? trailing,
    required Widget child,
    bool scroll = true,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: kInk, width: 2),
          boxShadow: inkShadow(5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(label,
                    style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: 1.2)),
                const Spacer(),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 14),
            Expanded(
              child: scroll
                  ? SingleChildScrollView(child: child)
                  : child,
            ),
          ],
        ),
      ),
    );
  }

  // ---- PÁGINA 1: ENUNCIADO (con subrayado) ----
  Widget _statementPage(SimQuestion q) {
    return _pageShell(
      label: 'ENUNCIADO',
      icon: Icons.article_rounded,
      // Siempre presente (invisible mientras no haya nada marcado): si entra y
      // sale del árbol, la cabecera cambia de alto y el enunciado da un salto.
      trailing: ClearHighlightButton(
        visible: _highlighted.isNotEmpty,
        onTap: () => setState(_highlighted.clear),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showSubject && q.subject != null) ...[
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(q.subject!.toUpperCase(),
                  style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w800,
                      fontSize: 10.5,
                      letterSpacing: 0.6)),
            ),
            const SizedBox(height: 16),
          ],
          HighlightableStatement(
            statement: q.statement,
            highlighted: _highlighted,
            onToggle: (i) => setState(() {
              if (!_highlighted.remove(i)) _highlighted.add(i);
            }),
            onPaint: (nuevo) => setState(() {
              _highlighted
                ..clear()
                ..addAll(nuevo);
            }),
          ),
          // Pistas solo en la PRIMERA pregunta del simulacro.
          if (_index == 0) ...[
            const SizedBox(height: 22),
            // Subrayado: parpadeo suave durante 5 s.
            if (_showHlHint) ...[
              AnimatedBuilder(
                animation: _hintBlink,
                builder: (context, child) => Opacity(
                  opacity: 0.35 + 0.65 * _hintBlink.value,
                  child: child,
                ),
                child: const Row(
                  children: [
                    Icon(Icons.touch_app_outlined,
                        size: 15, color: AppColors.textLight),
                    SizedBox(width: 6),
                    Text('Toca las palabras para subrayar',
                        style: TextStyle(
                            color: AppColors.textLight, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            // Pista de deslizar: mano animada con estela.
            const _SwipeHandHint(),
          ],
        ],
      ),
    );
  }

  // ---- PÁGINA 2: IMAGEN ----
  Widget _imagePage(SimQuestion q) {
    return _pageShell(
      label: 'IMAGEN',
      icon: Icons.image_rounded,
      scroll: false,
      child: ZoomableImage(
        url: q.imageUrl!,
        fit: BoxFit.contain,
        expand: true,
        borderRadius: BorderRadius.circular(14),
      ),
    );
  }

  // ---- PÁGINA 3: OPCIONES ----
  Widget _optionsPage(
      SimQuestion q, int? selected, bool revealed, int correctIndex) {
    // Se bloquea al corregir, no al elegir: hasta que se pulsa "Comprobar"
    // se puede cambiar de opción.
    final locked =
        widget.mode == 'immediate' && widget.results[_index] != null;
    return _pageShell(
      label: 'OPCIONES',
      icon: Icons.checklist_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...List.generate(q.options.length, (i) {
            final isSelected = selected == i;
            final isCorrect = i == correctIndex;

            Color border = AppColors.border;
            Color bg = Colors.white;
            Color circleBorder = const Color(0xFFD8D2CE);
            Color circleBg = Colors.transparent;
            Widget? circleChild;

            if (revealed) {
              if (isCorrect) {
                border = AppColors.success;
                bg = AppColors.success.withValues(alpha: 0.10);
                circleBorder = AppColors.success;
                circleBg = AppColors.success;
                circleChild = const Icon(Icons.check_rounded,
                    color: Colors.white, size: 16);
              } else if (isSelected) {
                border = AppColors.error;
                bg = const Color(0xFFFFF1EC);
                circleBorder = AppColors.error;
                circleBg = AppColors.error;
                circleChild =
                    const Icon(Icons.close_rounded, color: Colors.white, size: 16);
              }
            } else if (isSelected) {
              border = AppColors.primary;
              circleBorder = AppColors.primary;
              circleBg = AppColors.primary;
              circleChild = const Icon(Icons.check_rounded,
                  color: Colors.white, size: 16);
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Pressable(
                onTap: locked ? null : () => widget.onSelect(_index, i, _elapsed),
                pressedScale: 0.98,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border, width: 2),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: circleBg,
                          shape: BoxShape.circle,
                          border: Border.all(color: circleBorder, width: 2),
                        ),
                        child: circleChild ??
                            Text(
                              _letters[i],
                              style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12),
                            ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            q.options[i],
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          _blankButton(selected),
        ],
      ),
    );
  }

  /// Botón "Dejar en blanco" (no puntúa ni penaliza; se registra igual).
  Widget _blankButton(int? selected) {
    final isBlank = selected == -1;
    // Se bloquea al corregir, no al elegir: hasta que se pulsa "Comprobar"
    // se puede cambiar de opción.
    final locked =
        widget.mode == 'immediate' && widget.results[_index] != null;
    if (locked && !isBlank) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 2),
      child: Pressable(
        onTap: locked ? null : () => widget.onBlank(_index, _elapsed),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: isBlank
                ? AppColors.textSecondary.withValues(alpha: 0.12)
                : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isBlank ? AppColors.textSecondary : AppColors.border,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(isBlank ? Icons.check_circle_rounded : Icons.block_rounded,
                  size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 8),
              Text(
                isBlank ? 'En blanco · no puntúa ni penaliza' : 'Dejar en blanco',
                style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- PÁGINA 4: CORRECCIÓN (aparece a la derecha tras responder) ----
  Widget _correctionPage(SimQuestion q, SimResult result, int correctIndex) {
    final correct = result.isCorrect;
    final blank = result.isBlank;
    final exp = result.explanation?.trim() ?? '';
    final letter = (correctIndex >= 0 && correctIndex < _letters.length)
        ? _letters[correctIndex]
        : '?';
    final headColor = blank
        ? AppColors.textSecondary
        : (correct ? AppColors.success : AppColors.error);
    final headIcon = blank
        ? Icons.block_rounded
        : (correct ? Icons.check_rounded : Icons.close_rounded);
    final headText = blank
        ? 'En blanco'
        : (correct ? '¡Correcto!' : 'Incorrecto');
    return _pageShell(
      label: 'CORRECCIÓN',
      icon: Icons.lightbulb_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: headColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(headIcon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  headText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: blank
                        ? AppColors.textSecondary
                        : (correct ? AppColors.successDark : AppColors.error),
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
              ),
              // El botón de guardar vive en la fila de progreso, que se ve
              // desde cualquier página: aquí sería un segundo botón para lo
              // mismo.
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: AppColors.success.withValues(alpha: 0.35)),
            ),
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                    color: AppColors.textPrimary, fontSize: 14, height: 1.4),
                children: [
                  const TextSpan(
                      text: 'Respuesta correcta: ',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(
                    text: '$letter) ',
                    style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: AppColors.successDark),
                  ),
                  TextSpan(
                    text: (correctIndex >= 0 &&
                            correctIndex < q.options.length)
                        ? q.options[correctIndex]
                        : '',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('EXPLICACIÓN',
              style: TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w800,
                  fontSize: 10.5,
                  letterSpacing: 1)),
          const SizedBox(height: 6),
          Text(
            exp.isNotEmpty
                ? exp
                : 'No hay explicación disponible para esta pregunta.',
            style: kExplanationStyle,
          ),
        ],
      ),
    );
  }

  // ---- BARRA INFERIOR: navegación entre preguntas ----
  /// Manda la respuesta y espera la corrección, con el spinner mientras.
  Future<void> _comprobar() async {
    if (_checking) return;
    setState(() => _checking = true);
    await widget.onCheck(_index, _elapsed);
    if (mounted) setState(() => _checking = false);
  }

  Widget _bottomBar(int? selected, bool isLast) {
    // En inmediato hay un paso más: primero se comprueba y luego se avanza.
    final debeComprobar = widget.mode == 'immediate' &&
        selected != null &&
        widget.results[_index] == null;
    // Mientras se espera al servidor el botón no admite otro toque: sin esto
    // se puede pedir la corrección dos veces.
    // Sin contestar también se avanza («Saltar»): el mapa la deja apuntada como pendiente y «Finalizar» avisa.
    final canNext = !widget.finishing && !_checking;
    final sinContestar = selected == null;
    final colorTexto = !canNext ? AppColors.textLight : (sinContestar ? AppColors.textSecondary : Colors.white);
    final ocupado = _checking || (isLast && widget.finishing);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Row(
          children: [
            OutlinedButton.icon(
              onPressed: _index == 0 ? null : () => _goToQuestion(_index - 1),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Anterior'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                side: const BorderSide(color: AppColors.border),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
            const Spacer(),
            Pressable(
              onTap: canNext
                  ? () {
                      if (debeComprobar) {
                        _comprobar();
                      } else if (isLast) {
                        widget.onFinish();
                      } else {
                        _goToQuestion(_index + 1);
                      }
                    }
                  : null,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 26, vertical: 15),
                decoration: BoxDecoration(
                  color: ocupado || (canNext && !sinContestar) ? AppColors.primary : AppColors.border,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _checking
                          ? 'Comprobando'
                          : debeComprobar
                              ? 'Comprobar'
                              : isLast
                                  ? (widget.finishing
                                      ? 'Corrigiendo'
                                      : 'Finalizar')
                                  : sinContestar
                                      ? 'Saltar'
                                      : 'Siguiente',
                      style: TextStyle(
                        color: colorTexto,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (ocupado)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    else
                      Icon(
                        debeComprobar
                            ? Icons.check_rounded
                            : isLast
                                ? Icons.done_all_rounded
                                : Icons.arrow_forward_rounded,
                        color: colorTexto,
                        size: 19,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================
// RUNNER CLÁSICO (scroll: enunciado + imagen + opciones en una pantalla)
// ==========================

class _SimRunnerClassic extends StatefulWidget {
  final List<SimQuestion> questions;
  final String mode;

  /// En un examen solo quedan la bandera y el mapa: reportar y guardar en un mazo se hacen luego, en el repaso.
  final bool examen;
  final bool showSubject;
  final List<int?> answers;
  final List<SimResult?> results;
  final bool finishing;
  final void Function(int qIndex, int optIndex, [int? timeSpent]) onSelect;
  final void Function(int qIndex, [int? timeSpent]) onBlank;

  /// Manda la respuesta y trae la corrección. Solo en modo inmediato.
  final Future<void> Function(int qIndex, [int? timeSpent]) onCheck;
  final VoidCallback onFinish;
  final VoidCallback onExit;

  /// Dónde empezar (al continuar un simulacro a medias) y el mapa de preguntas: las marcadas para revisar,
  /// el aviso de que se ha cambiado de pregunta y la hoja del mapa, que devuelve a dónde saltar.
  final int initialIndex;

  /// Segundos que ya llevaba cada pregunta (al continuar).
  final List<int?> times;
  final Set<int> flagged;
  final void Function(int qIndex) onToggleFlag;
  final void Function(int qIndex) onPosition;
  final Future<int?> Function(int actual) onOpenMap;

  const _SimRunnerClassic({
    required this.questions,
    required this.mode,
    required this.examen,
    required this.showSubject,
    required this.answers,
    required this.results,
    required this.finishing,
    required this.onSelect,
    required this.onBlank,
    required this.onCheck,
    required this.onFinish,
    required this.onExit,
    required this.initialIndex,
    required this.times,
    required this.flagged,
    required this.onToggleFlag,
    required this.onPosition,
    required this.onOpenMap,
  });

  @override
  State<_SimRunnerClassic> createState() => _SimRunnerClassicState();
}

class _SimRunnerClassicState extends State<_SimRunnerClassic>
    with SingleTickerProviderStateMixin, _QuestionSwap {
  static const _letters = ['A', 'B', 'C', 'D', 'E', 'F'];
  late int _index = widget.initialIndex.clamp(0, widget.questions.length - 1);

  /// Cierto mientras se espera la corrección del servidor.
  bool _checking = false;

  /// Palabras subrayadas del enunciado. No se conserva entre preguntas.
  final Set<int> _highlighted = {};

  /// Momento en que se mostró la pregunta actual (ver el runner de carrusel).
  DateTime _shownAt = DateTime.now();

  int get _elapsed =>
      (_previo[_index] ?? 0) +
      (DateTime.now().difference(_shownAt).inMilliseconds / 1000).round().clamp(0, 86400);

  /// Segundos de visitas anteriores a cada pregunta. Con el mapa se vuelve mucho a las dudosas, y sin esto
  /// cada vuelta borraba el tiempo de la anterior.
  final Map<int, int> _previo = {};

  /// Cambia de pregunta y reinicia el cronómetro.
  void _goToQuestion(int newIndex) {
    if (newIndex < 0 || newIndex >= widget.questions.length) return;
    _previo[_index] = _elapsed;
    _playSwap(newIndex > _index ? 1 : -1);
    setState(() {
      _index = newIndex;
      _checking = false;
      _highlighted.clear(); // el subrayado no se conserva entre preguntas
      _shownAt = DateTime.now();
    });
    widget.onPosition(newIndex);
  }

  /// Abre el mapa de preguntas y salta a la que se elija.
  Future<void> _abrirMapa() async {
    final destino = await widget.onOpenMap(_index);
    if (destino != null && mounted && destino != _index) _goToQuestion(destino);
  }

  @override
  void initState() {
    super.initState();
    _previo.addAll(_tiemposPrevios(widget.times));
  }

  @override
  void dispose() {
    _disposeSwap();
    super.dispose();
  }

  /// Manda la respuesta y espera la corrección, con el spinner mientras.
  Future<void> _comprobar() async {
    if (_checking) return;
    setState(() => _checking = true);
    await widget.onCheck(_index, _elapsed);
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.questions.length;
    final q = widget.questions[_index];
    final selected = widget.answers[_index];
    final result = widget.results[_index];
    final correctIndex = result?.correctIndex ?? -1;
    final isLast = _index == total - 1;
    // En inmediato hay un paso más: primero se comprueba y luego se avanza.
    final debeComprobar =
        widget.mode == 'immediate' && selected != null && result == null;
    final ocupado = _checking || (isLast && widget.finishing);
    final immediate = widget.mode == 'immediate';
    // Se bloquea al corregir, no al elegir.
    final locked = immediate && result != null;
    final revealed = locked;
    final explanation = result?.explanation?.trim() ?? '';

    return BodyConstraint(
      maxWidth: 860,
      child: Column(
      children: [
        // Progreso (compacto: barra + "n de N" en una fila)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: (_index + 1) / total,
                    minHeight: 6,
                    backgroundColor: AppColors.border,
                    valueColor:
                        const AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text('${_index + 1} de $total',
                  style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5)),
              // Sin condiciones: el botón sale en TODAS las preguntas, así
              // que no delata ninguna, y el momento de querer guardarla suele
              // ser mientras se lee, no después de corregir.
              const SizedBox(width: 4),
              _AccionesMapa(
                marcada: widget.flagged.contains(_index),
                onFlag: () => widget.onToggleFlag(_index),
                onMap: _abrirMapa,
              ),
              if (!widget.examen) ...[
                ReportButton(
                  questionId: q.id,
                  contexto: _contextoReporte(OrigenReporte.simulacro, widget.answers, widget.results, _index),
                  optionCount: q.options.length,
                ),
                SaveToDeckButton(
                  questionId: '${q.id}',
                  lote: [for (final p in widget.questions) '${p.id}'],
                  size: 20,
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.showSubject && q.subject != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: kHairline, width: 2),
                    ),
                    child: Text(
                      q.subject!.toUpperCase(),
                      style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w800,
                          fontSize: 10.5,
                          letterSpacing: 0.6),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    const Spacer(),
                    // Aquí el salto era el peor: sin el botón esta fila medía
                    // cero y todo el enunciado bajaba de golpe al subrayar.
                    ClearHighlightButton(
                      visible: _highlighted.isNotEmpty,
                      onTap: () => setState(_highlighted.clear),
                    ),
                  ],
                ),
                HighlightableStatement(
                  statement: q.statement,
                  highlighted: _highlighted,
                  onToggle: (i) => setState(() {
                    if (!_highlighted.remove(i)) _highlighted.add(i);
                  }),
                  onPaint: (nuevo) => setState(() {
                    _highlighted
                      ..clear()
                      ..addAll(nuevo);
                  }),
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  lineHeight: 1.3,
                ),
                if (q.hasImage && q.imageUrl != null) ...[
                  const SizedBox(height: 14),
                  ZoomableImage(url: q.imageUrl!),
                ],
                const SizedBox(height: 18),
                ...List.generate(q.options.length, (i) {
                  final isSelected = selected == i;
                  final isCorrect = i == correctIndex;

                  Color border = AppColors.border;
                  Color bg = Colors.white;
                  Color circleBorder = const Color(0xFFD8D2CE);
                  Color circleBg = Colors.transparent;
                  Widget? circleChild;

                  if (revealed) {
                    if (isCorrect) {
                      border = AppColors.success;
                      bg = AppColors.success.withValues(alpha: 0.10);
                      circleBorder = AppColors.success;
                      circleBg = AppColors.success;
                      circleChild = const Icon(Icons.check_rounded,
                          color: Colors.white, size: 16);
                    } else if (isSelected) {
                      border = AppColors.error;
                      bg = const Color(0xFFFFF1EC);
                      circleBorder = AppColors.error;
                      circleBg = AppColors.error;
                      circleChild = const Icon(Icons.close_rounded,
                          color: Colors.white, size: 16);
                    }
                  } else if (isSelected) {
                    border = AppColors.primary;
                    circleBorder = AppColors.primary;
                    circleBg = AppColors.primary;
                    circleChild = const Icon(Icons.check_rounded,
                        color: Colors.white, size: 16);
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Pressable(
                      onTap: locked
                          ? null
                          : () => widget.onSelect(_index, i, _elapsed),
                      pressedScale: 0.98,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: border, width: 2),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: circleBg,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: circleBorder, width: 2),
                              ),
                              child: circleChild ??
                                  Text(
                                    _letters[i],
                                    style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12),
                                  ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  '${_letters[i]})  ${q.options[i]}',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 15,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                _blankButton(selected),
                if (revealed) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kHairline, width: 2),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('EXPLICACIÓN',
                            style: TextStyle(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w800,
                                fontSize: 10.5,
                                letterSpacing: 1)),
                        const SizedBox(height: 6),
                        Text(
                          explanation.isNotEmpty
                              ? explanation
                              : 'No hay explicación disponible para esta pregunta.',
                          style: kExplanationStyle,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        // Controles
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              // spaceBetween y no un Spacer: así «Anterior» se queda con todo el hueco libre.
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Flexible: a 360 px con texto grande no cabían «Anterior» y «Comprobar».
                Flexible(
                  // Sin `.icon`: su fila interna no deja encoger el texto.
                  child: OutlinedButton(
                    onPressed: _index == 0 ? null : () => _goToQuestion(_index - 1),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                    ),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.arrow_back_rounded, size: 18),
                      SizedBox(width: 8),
                      Flexible(child: Text('Anterior', maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ]),
                  ),
                ),
                const SizedBox(width: 12),
                Pressable(
                  onTap: (widget.finishing || _checking)
                      ? null
                      : () {
                          if (debeComprobar) {
                            _comprobar();
                          } else if (isLast) {
                            widget.onFinish();
                          } else {
                            _goToQuestion(_index + 1);
                          }
                        },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 26, vertical: 15),
                    decoration: BoxDecoration(
                      color: (selected == null && !ocupado)
                          ? AppColors.border
                          : AppColors.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _checking
                              ? 'Comprobando'
                              : debeComprobar
                                  ? 'Comprobar'
                                  : isLast
                                      ? (widget.finishing
                                          ? 'Corrigiendo'
                                          : 'Finalizar')
                                      // Con el mapa se puede dejar una para luego: queda como pendiente y
                                      // «Finalizar» avisa.
                                      : selected == null
                                          ? 'Saltar'
                                          : 'Siguiente',
                          style: TextStyle(
                            color: widget.finishing
                                ? AppColors.textLight
                                : selected == null
                                    ? AppColors.textSecondary
                                    : Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (ocupado)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          )
                        else
                          Icon(
                            debeComprobar
                                ? Icons.check_rounded
                                : isLast
                                    ? Icons.done_all_rounded
                                    : Icons.arrow_forward_rounded,
                            color: widget.finishing
                                ? AppColors.textLight
                                : selected == null
                                    ? AppColors.textSecondary
                                    : Colors.white,
                            size: 19,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      ),
    );
  }

  /// Botón "Dejar en blanco" (no puntúa ni penaliza; se registra igual).
  Widget _blankButton(int? selected) {
    final isBlank = selected == -1;
    // Se bloquea al corregir, no al elegir: hasta que se pulsa "Comprobar"
    // se puede cambiar de opción.
    final locked =
        widget.mode == 'immediate' && widget.results[_index] != null;
    if (locked && !isBlank) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Pressable(
        onTap: locked ? null : () => widget.onBlank(_index, _elapsed),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: isBlank
                ? AppColors.textSecondary.withValues(alpha: 0.12)
                : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isBlank ? AppColors.textSecondary : AppColors.border,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(isBlank ? Icons.check_circle_rounded : Icons.block_rounded,
                  size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 8),
              Text(
                isBlank ? 'En blanco · no puntúa ni penaliza' : 'Dejar en blanco',
                style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================
// FASE 3 — RESULTS
// ==========================

/// Rejilla de corrección de un simulacro. La comparten la fase de resultados
/// y el repaso del historial, igual que en la web (`SimulacroResultsGrid`):
/// los datos tienen la misma forma en los dos sitios, así que la pantalla
/// también.
class SimResultsView extends StatefulWidget {
  final List<SimQuestion> questions;
  final List<int?> answers;
  final List<SimResult?> results;

  /// Netas, nota y, en un examen, el tiempo. null si el servidor no las ha dado.
  final ResumenSimulacro? resumen;

  /// Las marcadas para revisar, si se saben (el historial no las trae).
  final Set<int> marcas;
  final VoidCallback onRestart;
  final VoidCallback? onClose;

  /// Rótulo de la acción principal. En el historial no se "crea otro
  /// simulacro", se vuelve a la lista.
  final String restartLabel;
  final IconData restartIcon;

  /// Antetítulo. Un simulacro recién hecho se "completa"; uno del historial
  /// se repasa.
  final String eyebrow;

  const SimResultsView({
    super.key,
    required this.questions,
    required this.answers,
    required this.results,
    required this.onRestart,
    this.onClose,
    this.restartLabel = 'Crear otro simulacro',
    this.restartIcon = Icons.replay_rounded,
    this.eyebrow = 'SIMULACRO COMPLETADO',
    this.resumen,
    this.marcas = const {},
  });

  @override
  State<SimResultsView> createState() => _SimResultsViewState();
}

class _SimResultsViewState extends State<SimResultsView> {
  FiltroRepaso _filtro = FiltroRepaso.todas;

  Color _cellColor(EstadoCorregida s) => switch (s) {
        EstadoCorregida.acierto => AppColors.success,
        EstadoCorregida.fallo => AppColors.error,
        EstadoCorregida.blanco => const Color(0xFFEDE8E5),
        EstadoCorregida.anulada => const Color(0xFFD5DADF),
      };

  @override
  Widget build(BuildContext context) {
    final SimResultsView(:questions, :answers, :results, :resumen, :marcas, :onClose) = widget;
    final examen = resumen?.examen ?? false;
    final estados = [for (var i = 0; i < questions.length; i++) estadoCorregida(answers[i], results[i])];
    final visibles = posicionesDelRepaso(_filtro, answers, results, marcas);
    var correct = 0, incorrect = 0, empty = 0, anuladas = 0;
    for (var i = 0; i < questions.length; i++) {
      switch (estados[i]) {
        case EstadoCorregida.acierto:
          correct++;
        case EstadoCorregida.fallo:
          incorrect++;
        case EstadoCorregida.blanco:
          empty++;
        case EstadoCorregida.anulada:
          anuladas++;
      }
    }
    final total = questions.length - anuladas;
    final pct = total > 0 ? (correct / total * 100).round() : 0;

    return BodyConstraint(
      maxWidth: 820,
      child: ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
      children: [
        Center(
          child: Column(
            children: [
              Text(
                  !examen
                      ? widget.eyebrow
                      : resumen!.sinTiempo
                          ? 'SE ACABÓ EL TIEMPO'
                          : 'EXAMEN TERMINADO',
                  style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                      letterSpacing: 1.4)),
              if (!examen) ...[
                const SizedBox(height: 10),
                Text('$correct / $total aciertos',
                    style: const TextStyle(
                        color: kInk,
                        fontSize: 30,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text('Has acertado el $pct% del simulacro.',
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 14)),
              ],
            ],
          ),
        ),
        SizedBox(height: examen ? 14 : 22),
        if (resumen != null && resumen.netas != null) ...[
          TarjetaNetas(resumen: resumen),
          const SizedBox(height: 18),
        ],
        Row(
          children: [
            _statBox('Aciertos', correct, AppColors.successDark),
            const SizedBox(width: 10),
            _statBox('Fallos', incorrect, AppColors.error),
            const SizedBox(width: 10),
            _statBox('En blanco', empty, AppColors.textSecondary),
          ],
        ),
        if (anuladas > 0) ...[
          const SizedBox(height: 12),
          Text(
            anuladas == 1 ? 'Hay 1 anulada, que no puntúa.' : 'Hay $anuladas anuladas, que no puntúan.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
          ),
        ],
        const SizedBox(height: 18),
        if (examen) ...[
          TablaAsignaturas(filas: porAsignatura(questions, answers, results)),
          const SizedBox(height: 18),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: kHairline, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Repaso de preguntas',
                  style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 16)),
              const SizedBox(height: 2),
              const Text(
                  'Toca una pregunta para ver la respuesta correcta y su explicación.',
                  style:
                      TextStyle(color: AppColors.textLight, fontSize: 12.5)),
              const SizedBox(height: 14),
              FiltrosRepaso(
                activo: _filtro,
                cuentas: {
                  FiltroRepaso.todas: questions.length,
                  FiltroRepaso.falladas: incorrect,
                  FiltroRepaso.enBlanco: empty,
                  FiltroRepaso.marcadas: marcas.length,
                },
                onCambio: (f) => setState(() => _filtro = f),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final i in visibles)
                    Pressable(
                      onTap: () => _openDetail(context, visibles, visibles.indexOf(i)),
                      pressedScale: 0.92,
                      child: Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _cellColor(estados[i]),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: estados[i] == EstadoCorregida.acierto || estados[i] == EstadoCorregida.fallo
                                ? Colors.white
                                : AppColors.textSecondary,
                            decoration: estados[i] == EstadoCorregida.anulada ? TextDecoration.lineThrough : null,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  _legend('Acierto', AppColors.success),
                  _legend('Fallo', AppColors.error),
                  _legend('En blanco', const Color(0xFFEDE8E5)),
                  if (anuladas > 0) _legend('Anulada', const Color(0xFFD5DADF)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        StickerButton(
          label: widget.restartLabel,
          icon: widget.restartIcon,
          expand: true,
          onPressed: widget.onRestart,
        ),
        if (onClose != null) ...[
          const SizedBox(height: 10),
          GhostButton(label: 'Volver', expand: true, onPressed: onClose),
        ],
      ],
      ),
    );
  }

  /// Abre la pregunta [visibles]`[cual]`. Con un filtro puesto, anterior y siguiente van solo por esas.
  void _openDetail(BuildContext context, List<int> visibles, int cual) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => _SimDetailDialog(
        questions: widget.questions,
        answers: widget.answers,
        results: widget.results,
        posiciones: visibles,
        inicial: cual,
      ),
    );
  }

  Widget _statBox(String label, int n, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kInk, width: 2),
          boxShadow: inkShadow(3),
        ),
        child: Column(
          children: [
            Text('$n',
                style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w900,
                    fontSize: 22)),
            const SizedBox(height: 2),
            Text(label.toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: kMuted.withOpacity(0.75),
                    fontWeight: FontWeight.w700,
                    fontSize: 9.5,
                    letterSpacing: 0.5)),
          ],
        ),
      ),
    );
  }

  Widget _legend(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text(label,
            style:
                const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
      ],
    );
  }
}

/// Contexto del reporte de la pregunta [i]: respondida = ya corregida (como `revealed` en la web).
ContextoReporte _contextoReporte(
    OrigenReporte origen, List<int?> answers, List<SimResult?> results, int i) {
  final result = i < results.length ? results[i] : null;
  final answered = result != null;
  return ContextoReporte(
    origin: origen,
    answered: answered,
    userAnswer: answered && i < answers.length ? respuestaUnoBased(answers[i]) : null,
    isCorrect: result?.isCorrect,
  );
}

class _SimDetailDialog extends StatefulWidget {
  final List<SimQuestion> questions;
  final List<int?> answers;
  final List<SimResult?> results;

  /// Las que se recorren con anterior y siguiente, y por cuál de ellas se empieza.
  final List<int> posiciones;
  final int inicial;

  const _SimDetailDialog({
    required this.questions,
    required this.answers,
    required this.results,
    required this.posiciones,
    required this.inicial,
  });

  @override
  State<_SimDetailDialog> createState() => _SimDetailDialogState();
}

class _SimDetailDialogState extends State<_SimDetailDialog> {
  late int _cual = widget.inicial;
  int get _index => widget.posiciones[_cual];
  bool _showImage = false;

  @override
  Widget build(BuildContext context) {
    final q = widget.questions[_index];
    final answer = widget.answers[_index];
    final result = widget.results[_index];
    final correctIndex = result?.correctIndex ?? -1;
    final status = estadoCorregida(answer, result);

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 36),
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.82),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Cabecera
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
              child: Row(
                children: [
                  _statusChip(status),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pregunta ${_index + 1} de ${widget.questions.length}',
                      style: const TextStyle(
                          color: AppColors.textLight,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                          letterSpacing: 0.6),
                    ),
                  ),
                  ReportButton(
                    questionId: q.id,
                    contexto: _contextoReporte(
                        OrigenReporte.simulacroReview, widget.answers, widget.results, _index),
                    optionCount: q.options.length,
                  ),
                  SaveToDeckButton(
                    questionId: '${q.id}',
                    lote: [for (final p in widget.questions) '${p.id}'],
                    size: 20,
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded,
                        color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            Container(height: 3, color: _statusColor(status)),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (q.subject != null)
                      Text(q.subject!.toUpperCase(),
                          style: const TextStyle(
                              color: AppColors.textLight,
                              fontWeight: FontWeight.w800,
                              fontSize: 10.5,
                              letterSpacing: 0.8)),
                    const SizedBox(height: 8),
                    Text(q.statement,
                        style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                            height: 1.4)),
                    if (q.hasImage && q.imageUrl != null) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () =>
                            setState(() => _showImage = !_showImage),
                        icon: Icon(
                            _showImage
                                ? Icons.visibility_off_rounded
                                : Icons.image_rounded,
                            size: 18),
                        label: Text(_showImage ? 'Ocultar' : 'Ver imagen'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryDark,
                          side: BorderSide(
                              color:
                                  AppColors.primary.withValues(alpha: 0.4)),
                        ),
                      ),
                      if (_showImage) ...[
                        const SizedBox(height: 8),
                        ZoomableImage(
                            url: q.imageUrl!,
                            fit: BoxFit.contain,
                            borderRadius: BorderRadius.circular(12)),
                      ],
                    ],
                    const SizedBox(height: 14),
                    ...List.generate(q.options.length, (i) {
                      final isCorrect = i == correctIndex;
                      final isSelected = answer == i;
                      Color border = AppColors.border;
                      Color bg = Colors.white;
                      Color badgeBg = AppColors.surfaceVariant;
                      Color badgeFg = AppColors.textSecondary;
                      if (isCorrect) {
                        border = AppColors.success.withValues(alpha: 0.5);
                        bg = AppColors.success.withValues(alpha: 0.10);
                        badgeBg = AppColors.success;
                        badgeFg = Colors.white;
                      } else if (isSelected && status != EstadoCorregida.anulada) {
                        border = AppColors.error.withValues(alpha: 0.5);
                        bg = const Color(0xFFFFF1EC);
                        badgeBg = AppColors.error;
                        badgeFg = Colors.white;
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: border),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 26,
                                height: 26,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  String.fromCharCode(65 + i),
                                  style: TextStyle(
                                      color: badgeFg,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(q.options[i],
                                      style: const TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 13.5,
                                          height: 1.35)),
                                ),
                              ),
                              if (isCorrect)
                                _tag('CORRECTA', AppColors.successDark)
                              else if (isSelected)
                                _tag('TU RESPUESTA',
                                    status == EstadoCorregida.anulada ? AppColors.textSecondary : AppColors.error),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kHairline, width: 2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('EXPLICACIÓN',
                              style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10.5,
                                  letterSpacing: 1)),
                          const SizedBox(height: 6),
                          Text(
                            (result?.explanation?.trim().isNotEmpty ?? false)
                                ? result!.explanation!.trim()
                                : 'No hay explicación disponible para esta pregunta.',
                            style: kExplanationStyle,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Navegación
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                // Flexible: con el texto del sistema grande los dos botones no caben a 360 px.
                children: [
                  Flexible(
                    child: TextButton.icon(
                      onPressed: _cual == 0
                          ? null
                          : () => setState(() {
                                _cual--;
                                _showImage = false;
                              }),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('Anterior', overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  Flexible(
                    child: TextButton(
                      onPressed: _cual == widget.posiciones.length - 1
                          ? null
                          : () => setState(() {
                                _cual++;
                                _showImage = false;
                              }),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: Text('Siguiente', overflow: TextOverflow.ellipsis)),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(EstadoCorregida s) => switch (s) {
        EstadoCorregida.acierto => AppColors.success,
        EstadoCorregida.fallo => AppColors.error,
        EstadoCorregida.blanco || EstadoCorregida.anulada => const Color(0xFFC9C2BC),
      };

  Widget _statusChip(EstadoCorregida s) {
    final (label, color, icon) = switch (s) {
      EstadoCorregida.acierto => (
          'Acierto',
          AppColors.successDark,
          Icons.check_circle_rounded
        ),
      EstadoCorregida.fallo => ('Fallo', AppColors.error, Icons.cancel_rounded),
      EstadoCorregida.blanco => (
          'En blanco',
          AppColors.textSecondary,
          Icons.radio_button_unchecked_rounded
        ),
      EstadoCorregida.anulada => ('Anulada', AppColors.textSecondary, Icons.block_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 15),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5)),
        ],
      ),
    );
  }

  Widget _tag(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, top: 2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(text,
            style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 8.5,
                letterSpacing: 0.5)),
      ),
    );
  }
}

// ==========================
// POPUP: elegir modo de visualización (clásico vs deslizar), gráfico
// ==========================

class SimLayoutPickerDialog extends StatefulWidget {
  const SimLayoutPickerDialog({super.key});

  @override
  State<SimLayoutPickerDialog> createState() => SimLayoutPickerDialogState();
}

class SimLayoutPickerDialogState extends State<SimLayoutPickerDialog> {
  // Ver la nota de `_SimulacroScreenState._showSubject`: viene apagado.
  bool _showSubject = false;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: AppColors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Antes de empezar',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: kInk, fontWeight: FontWeight.w900, fontSize: 19),
            ),
            const SizedBox(height: 16),
            // ¿Mostrar la asignatura?
            Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: kHairline, width: 2),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_offer_rounded,
                      size: 20, color: AppColors.primary),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('Mostrar la asignatura',
                        style: TextStyle(
                            color: kInk,
                            fontWeight: FontWeight.w900,
                            fontSize: 14)),
                  ),
                  const SizedBox(width: 8),
                  InkSwitch(
                    value: _showSubject,
                    onChanged: (v) => setState(() => _showSubject = v),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Align(
              alignment: Alignment.centerLeft,
              child: SectionLabel('Cómo quieres verlo'),
            ),
            _option(
              context,
              value: 'classic',
              title: 'Clásico',
              desc: 'Todo en una pantalla. Bajas para ver las opciones.',
              graphic: _classicGraphic(),
            ),
            const SizedBox(height: 12),
            _option(
              context,
              value: 'carousel',
              title: 'Deslizar',
              badge: 'NUEVO',
              desc: 'Una tarjeta cada vez. Pasas de lado.',
              graphic: _carouselGraphic(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _option(
    BuildContext context, {
    required String value,
    required String title,
    required String desc,
    required Widget graphic,
    String? badge,
  }) {
    return Pressable(
      onTap: () => Navigator.pop(context, (value, _showSubject)),
      pressedScale: 0.98,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: kHairline, width: 2),
        ),
        child: Row(
          children: [
            SizedBox(width: 72, height: 94, child: Center(child: graphic)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Flexible: a 360 px con texto grande «Deslizar» + «NUEVO» no cabía.
                  Row(
                    children: [
                      Flexible(
                        child: Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 16)),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(badge,
                              style: const TextStyle(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 8.5,
                                  letterSpacing: 0.6)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(desc,
                      style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          height: 1.35)),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.textLight),
          ],
        ),
      ),
    );
  }

  Widget _classicGraphic() => const ClassicLayoutArt();

  Widget _carouselGraphic() => const SwipeLayoutArt();
}

/// Mini maqueta vertical con flecha que pulsa hacia abajo (scroll).
class _SwipeHandHint extends StatefulWidget {
  const _SwipeHandHint();

  @override
  State<_SwipeHandHint> createState() => _SwipeHandHintState();
}

class _SwipeHandHintState extends State<_SwipeHandHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1900))
      ..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      height: 40,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) =>
            CustomPaint(painter: _SwipeHandPainter(_c.value)),
      ),
    );
  }
}

class _SwipeHandPainter extends CustomPainter {
  final double t; // 0..1
  _SwipeHandPainter(this.t);

  static const _coral = AppColors.primaryDark;

  @override
  void paint(Canvas canvas, Size size) {
    // Envolvente de opacidad: aparece, se mantiene y se desvanece.
    double op;
    if (t < 0.12) {
      op = t / 0.12;
    } else if (t > 0.7) {
      op = (1 - t) / 0.3;
    } else {
      op = 1;
    }
    op = op.clamp(0.0, 1.0);
    if (op <= 0.01) return;

    final move = Curves.easeInOut.transform(t.clamp(0.0, 1.0)); // 0..1
    final y = size.height * 0.5;
    final startX = size.width * 0.74; // empieza a la derecha
    final endX = size.width * 0.26; // termina a la izquierda
    final handX = startX + (endX - startX) * move;

    // Estela: desde la mano hacia atrás (de dónde viene), se desvanece.
    final trailStart = Offset(handX + 12, y);
    final trailEnd = Offset(startX + 12, y);
    if ((trailEnd.dx - trailStart.dx) > 2) {
      final trailPaint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5
        ..shader = ui.Gradient.linear(
          trailStart,
          trailEnd,
          [_coral.withValues(alpha: 0.5 * op), _coral.withValues(alpha: 0.0)],
        );
      canvas.drawLine(trailStart, trailEnd, trailPaint);
    }

    // Mano (glifo de Material Icons).
    const icon = Icons.back_hand_rounded;
    final tp = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: 26,
          color: _coral.withValues(alpha: op),
        ),
      ),
    )..layout();
    tp.paint(canvas, Offset(handX - tp.width / 2, y - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _SwipeHandPainter oldDelegate) =>
      oldDelegate.t != t;
}
