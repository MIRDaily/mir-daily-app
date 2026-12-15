import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/audio/background_music.dart';
import '../../core/models/flashcards.dart';
import '../../core/models/models.dart';
import '../../core/providers/progress_provider.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/sticker/sticker.dart';
import '../../shared/sticker/textures.dart';
import 'widgets/flashcard_dialogs.dart';
import 'widgets/flashcards_ui.dart';

/// Cómo se sale del estudio: «Otros ajustes» vuelve al grupo con los ajustes abiertos.
enum FlashStudyExit { volver, otrosAjustes, repasoLibre }

/// Estudio de un grupo de flashcards, con las cuatro notas de Anki.
///
/// La sesión se abre con sus ajustes (`start-session`, ver flashcards.dart), la cola es propia
/// (`/flashcard-decks/:id/next`) y cada repaso va con su GRADO a `/flashcard-decks/:id/log`, que
/// planifica con FSRS. Los cuatro intervalos de los botones los manda el servidor con cada tarjeta.
/// Puerto del modo estudio de src/app/flashcards/[deckId]/page.tsx.
class FlashcardStudyScreen extends StatefulWidget {
  final FlashDeck deck;

  /// Tope de tarjetas servidas (con las repeticiones de las falladas).
  final int limit;

  /// Ajustes de la sesión tal y como los espera el servidor (paraEmpezar).
  final Map<String, dynamic> opciones;

  const FlashcardStudyScreen({
    super.key,
    required this.deck,
    required this.limit,
    this.opciones = const {},
  });

  @override
  State<FlashcardStudyScreen> createState() => _FlashcardStudyScreenState();
}

/// Lo que hace falta para deshacer: la tarjeta, su grado y por qué lado se fue (vuelve por ahí).
typedef _Deshacer = ({Flashcard card, int grade, bool derecha});

/// Lo que tarda en irse la tarjeta contestada, y en volver al deshacer.
const _kSalida = Duration(milliseconds: 360);
const _kVuelta = Duration(milliseconds: 440);

class _FlashcardStudyScreenState extends State<FlashcardStudyScreen>
    with SilencesBackgroundMusic, SingleTickerProviderStateMixin {
  String? _sessionId;
  bool _sessionEnded = false;
  Flashcard? _card;

  /// Cada tarjeta que se enseña es un turno, y con cada turno la tarjeta se monta de cero: así la
  /// siguiente llega SIEMPRE por el anverso. Antes se reutilizaba la de la anterior, que se
  /// des-giraba con la animación con el texto nuevo ya puesto, y durante el giro se leía la
  /// respuesta de la siguiente. No vale el id: una fallada puede volver justo detrás de sí misma.
  int _turno = 0;

  /// Contestada, a la espera de la siguiente: en su sitio, una tarjeta en blanco de frente.
  bool _esperando = false;

  /// La tarjeta que vuela: la contestada, que se va, o la que vuelve (al deshacer o si falla la red).
  _Volante? _volante;

  late final AnimationController _vuelo = AnimationController(vsync: this, duration: _kSalida, reverseDuration: _kVuelta);

  /// Se va deprisa desde el primer fotograma (responde al toque) y al volver se posa despacio.
  late final CurvedAnimation _vueloCurva =
      CurvedAnimation(parent: _vuelo, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);

  /// La tarjeta en blanco que espera a la siguiente: el anverso sin texto, igual que el de verdad.
  late final Widget _enBlanco = _caraFlashcard(text: '', label: 'ANVERSO', accent: kAccent);
  Map<int, GradePreview> _preview = const {};
  bool _loading = true;
  bool _busy = false;
  bool _undoing = false;
  bool _revealed = false;
  bool _showSource = false;
  String? _error;

  /// Cómo terminó la sesión, para explicarlo bien al usuario.
  FlashNextKind? _finished;

  int _studied = 0;
  final Map<int, int> _byGrade = {};

  /// Pila para deshacer: la tarjeta Y el grado, que se descuenta del reparto del resumen. Es de la
  /// sesión: el servidor solo deshace repasos de la sesión en curso.
  final List<_Deshacer> _undoStack = [];

  /// Cuándo se mostró la tarjeta: cronómetro de la respuesta y origen de los intervalos.
  DateTime _shownAt = DateTime.now();

  /// Botones al responder: 3 = semáforo (por defecto), 4 = Anki. Preferencia del usuario en el servidor;
  /// si no se puede leer, el semáforo.
  int _botones = 3;

  /// Foto de la escalera al empezar, para decir al final qué se ha desbloqueado.
  Escalera? _ladderAntes;
  String _unlockedMsg = '';

  /// Se guarda la primera vez (en initState): `dispose` cierra la sesión con él, y ahí el contexto
  /// ya no sirve para buscarlo (en debug, «deactivated widget's ancestor» al salir a medias).
  late final ApiService _api = context.read<ApiService>();

  @override
  void initState() {
    super.initState();
    _cargarBotones();
    _start();
  }

  Future<void> _cargarBotones() async {
    try {
      final n = await _api.getFlashcardBotones();
      if (mounted) setState(() => _botones = n);
    } catch (_) {
      // Sin la preferencia, el semáforo.
    }
  }

  @override
  void dispose() {
    // Cerrar la sesión es "best-effort": si falla, el backend la caduca sola.
    _endSession();
    _vueloCurva.dispose();
    _vuelo.dispose();
    super.dispose();
  }

  void _endSession() {
    final id = _sessionId;
    if (id == null || _sessionEnded) return;
    _sessionEnded = true;
    _api.endDeckSession(id).catchError((_) {});
  }

  Future<void> _start() async {
    setState(() {
      _loading = true;
      _error = null;
      _finished = null;
      _studied = 0;
      _byGrade.clear();
      _undoStack.clear();
      _unlockedMsg = '';
      _sessionEnded = false;
    });
    try {
      // Foto de antes (la de ahora mismo). Si falla, no se dice qué se ha desbloqueado y ya.
      _ladderAntes = widget.opciones['ladder'] == true
          ? await _api.getFlashcardLadder(widget.deck.id).then<Escalera?>((e) => e).catchError((_) => null)
          : null;
      final id = await _api.startFlashcardSession(widget.deck.id, widget.limit, opciones: widget.opciones);
      if (!mounted) return;
      _sessionId = id;
      await _next();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'No se pudo empezar la sesión de estudio.';
        _loading = false;
      });
    }
  }

  /// Pide la siguiente a `/next`. Con [conRueda], la rueda de carga mientras llega (al empezar o al
  /// borrar); sin ella (tras contestar en el modo de antes), la tarjeta en blanco que ya está.
  Future<void> _next({bool conRueda = true}) async {
    final id = _sessionId;
    if (id == null) return;
    setState(() {
      if (conRueda) _loading = true;
      _revealed = false;
    });
    try {
      final res = await _api.getNextFlashcard(widget.deck.id, id);
      if (!mounted) return;
      _mostrar(res);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'No se pudo cargar la siguiente tarjeta.';
        _loading = false;
        _busy = false;
        if (_esperando) {
          // La contestada ya se fue: sin siguiente, el aviso del fallo.
          _esperando = false;
          _card = null;
        }
      });
    }
  }

  /// Enseña lo que viene después: la tarjeta siguiente o el final de la sesión. Lo usan `/next` (al
  /// empezar y en el modo de antes) y `/answer`, que ya trae la siguiente.
  void _mostrar(FlashNext res) {
    setState(() {
      _loading = false;
      _busy = false;
      _esperando = false;
      _revealed = false;
      if (res.kind == FlashNextKind.card) {
        _card = res.card;
        _turno++;
        _preview = res.preview;
        _shownAt = DateTime.now();
        _showSource = false;
      } else {
        _card = null;
        _finished = res.kind;
      }
    });
    if (_finished != null) _alTerminar();
  }

  void _alTerminar() {
    _endSession();
    // Se acabó el repaso: el servidor ya ha sumado lo que tocaba, así que se relee el progreso y se
    // abre el permiso de celebrar. Nunca antes: a mitad de una tarjeta el usuario está estudiando.
    final progreso = context.read<ProgressProvider>();
    progreso.refresh(trasActividad: true).whenComplete(progreso.permitirCelebracion);
    final antes = _ladderAntes;
    _ladderAntes = null;
    if (antes == null) return;
    _api.getFlashcardLadder(widget.deck.id).then((despues) {
      if (mounted) setState(() => _unlockedMsg = textoDesbloqueo(desbloqueados(antes, despues)));
    }).catchError((_) {});
  }

  /// La mejor nota de los botones en uso («Me la sabía» en el semáforo, «Fácil» en Anki) se va por
  /// la derecha; las demás, por la izquierda.
  bool _vaPorLaDerecha(int grade) => grade >= botonesDe(_botones).last.grade;

  Future<void> _answer(int grade) async {
    final id = _sessionId;
    final card = _card;
    if (id == null || card == null || _busy || _undoing || _esperando || !_revealed) return;

    final derecha = _vaPorLaDerecha(grade);
    HapticFeedback.lightImpact();
    final segundos = DateTime.now().difference(_shownAt).inSeconds;
    // La contestada sale volando YA, sin esperar al servidor, y en su sitio queda una tarjeta en
    // blanco, de frente, que recibe el texto de la siguiente en cuanto llega.
    setState(() {
      _busy = true;
      _esperando = true;
      _revealed = false;
      _showSource = false;
      _volante = _Volante(card, derecha: derecha);
    });
    _vuelo.forward(from: 0).whenCompleteOrCancel(_alSalir);
    void apuntar() => setState(() {
          _studied++;
          _byGrade[grade] = (_byGrade[grade] ?? 0) + 1;
          _undoStack.add((card: card, grade: grade, derecha: derecha));
        });
    try {
      if (ApiService.usarAnswer) {
        // Una petición: registra y trae la siguiente (etapa C2).
        final res = await _api.answerFlashcard(
          deckId: widget.deck.id,
          deckItemId: card.itemId,
          grade: grade,
          sessionId: id,
          timeSpent: segundos,
        );
        if (!mounted) return;
        apuntar();
        _mostrar(res);
      } else {
        await _api.logFlashcard(
          deckId: widget.deck.id,
          deckItemId: card.itemId,
          grade: grade,
          sessionId: id,
          timeSpent: segundos,
        );
        if (!mounted) return;
        apuntar();
        await _next(conRueda: false);
      }
    } catch (e) {
      if (!mounted) return;
      _toast(e is ApiException ? e.message : 'No se pudo registrar la respuesta.');
      // No se ha apuntado: la tarjeta vuelve a su sitio, girada, para contestarla otra vez.
      final volante = _volante;
      setState(() => _volante = identical(volante?.card, card) ? volante!.vuelve() : _Volante(card, derecha: derecha, sale: false));
      if (!await _volverAlSitio() || !mounted) return;
      setState(() {
        _volante = null;
        _esperando = false;
        _revealed = true;
        _busy = false;
        _turno++;
      });
    }
  }

  /// La contestada ya ha salido de la pantalla: fuera del árbol. Si en vez de llegar al final la han
  /// hecho volver (deshacer o fallo de red), se queda: la quita quien la hace volver.
  void _alSalir() {
    if (!mounted || _vuelo.status != AnimationStatus.completed || _volante?.sale != true) return;
    setState(() => _volante = null);
  }

  /// Hace volver a la que vuela hasta su sitio: desde donde esté si aún se estaba yendo, o desde
  /// fuera de la pantalla. `false` si se cortó (la pantalla se cerró).
  Future<bool> _volverAlSitio() async {
    try {
      await _vuelo.reverse(from: _vuelo.isAnimating ? null : 1).orCancel;
      return true;
    } on TickerCanceled {
      return false;
    }
  }

  /// Deshace el último repaso. Funciona también con la sesión terminada: es justo cuando uno se da
  /// cuenta de que la última respuesta no era la que quería.
  Future<void> _undo() async {
    final id = _sessionId;
    if (id == null || _busy || _undoing || _undoStack.isEmpty) return;
    setState(() => _undoing = true);
    try {
      final restored = await _api.undoFlashcardReview(widget.deck.id, id);
      if (!mounted) return;
      if (restored == null) {
        _toast('Ese repaso ya no se puede deshacer.');
        return;
      }
      final ultimo = _undoStack.removeLast();
      // La tarjeta vuelve volando por donde se fue, ya girada: quien deshace quiere cambiar la
      // respuesta, no volver a leerse el anverso. Si aún se estaba yendo, se da la vuelta ahí mismo.
      final volante = _volante;
      setState(() {
        _studied = math.max(0, _studied - 1);
        _byGrade[ultimo.grade] = math.max(0, (_byGrade[ultimo.grade] ?? 0) - 1);
        _finished = null;
        _sessionEnded = false;
        _volante = identical(volante?.card, ultimo.card)
            ? volante!.vuelve()
            : _Volante(ultimo.card, derecha: ultimo.derecha, sale: false);
      });
      if (!await _volverAlSitio() || !mounted) return;
      setState(() {
        _volante = null;
        _card = ultimo.card;
        _turno++;
        // Los intervalos, los del estado restaurado.
        _preview = restored.preview;
        _revealed = true;
        _esperando = false;
        _showSource = false;
        _shownAt = DateTime.now();
      });
    } catch (e) {
      _toast(e is ApiException ? e.message : 'No se pudo deshacer el repaso.');
    } finally {
      if (mounted) setState(() => _undoing = false);
    }
  }

  /// Corregir la tarjeta sin salir de la sesión: la IA se equivoca y es aquí donde se ve.
  Future<void> _editCurrent() async {
    final card = _card;
    if (card == null || _busy) return;
    final draft = await showFlashcardDialog(context, initialFront: card.front, initialBack: card.back, initialLevel: card.level);
    if (draft == null || !mounted) return;
    try {
      await _api.updateFlashcard(
        flashcardId: card.flashcardId,
        front: draft.front,
        back: draft.back,
        setLevel: draft.level != card.level,
        level: draft.level,
      );
      if (!mounted || _card?.itemId != card.itemId) return;
      setState(() => _card = card.copyWith(front: draft.front, back: draft.back, level: () => draft.level));
    } catch (e) {
      _toast(e is ApiException ? e.message : 'No se pudo guardar la tarjeta.');
    }
  }

  Future<void> _deleteCurrent() async {
    final card = _card;
    if (card == null || _busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Borrar esta tarjeta?'),
        content: const Text('Se puede recuperar durante 24 horas desde el grupo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _api.deleteFlashcard(deckId: widget.deck.id, itemId: card.itemId);
      // La cola ya no la vuelve a servir.
      await _next();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(e is ApiException ? e.message : 'No se pudo borrar la tarjeta.');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating, backgroundColor: kInk),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = colorDeGrupo(widget.deck).bg;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.deck.name, overflow: TextOverflow.ellipsis),
          Text(
            widget.opciones['practica'] == true
                ? 'Repaso libre · no cambia cuándo vuelven'
                : widget.opciones['onlyStatus'] == 'hoy'
                    ? 'Lo de hoy'
                    : 'Repaso',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: kMuted, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1),
          ),
        ]),
        actions: [
          IconButton(
            tooltip: 'Deshacer el último repaso',
            icon: const Icon(Icons.undo_rounded),
            onPressed: _undoStack.isEmpty || _undoing || _busy ? null : _undo,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(child: DocChip(label: '$_studied repasadas', tone: DocTone.accent)),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: widget.limit > 0 ? (_studied / widget.limit).clamp(0, 1).toDouble() : 0,
                minHeight: 5,
                backgroundColor: const Color(0xFFEFEAE7),
                color: color,
              ),
            ),
          ),
        ),
      ),
      // El cambio entre estudio, resumen, carga y error se funde: así el resumen no salta encima de
      // la última tarjeta mientras se va. Las claves son por MODO: pasar de tarjeta no lo dispara.
      body: SafeArea(
        top: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 240),
          layoutBuilder: (actual, anteriores) =>
              Stack(fit: StackFit.expand, children: [...anteriores, if (actual != null) actual]),
          child: _cuerpo(),
        ),
      ),
    );
  }

  Widget _cuerpo() {
    if (_error != null && _card == null && _finished == null && !_esperando) {
      return _Message(
        key: const ValueKey('error'),
        icon: Icons.cloud_off_rounded,
        title: 'Algo ha fallado',
        body: _error!,
        actionLabel: 'Volver',
        onAction: () => Navigator.of(context).pop(FlashStudyExit.volver),
      );
    }
    // El resumen espera a que la última haya salido de la pantalla.
    if (_finished != null && _volante == null) return KeyedSubtree(key: const ValueKey('fin'), child: _finishedView());
    if (_volante != null || (!_loading && (_card != null || _esperando))) {
      return KeyedSubtree(key: const ValueKey('estudio'), child: _studyView());
    }
    return const Center(key: ValueKey('rueda'), child: CircularProgressIndicator(color: AppColors.primary));
  }

  Widget _studyView() {
    final ancho = MediaQuery.sizeOf(context).width >= 560;
    // La tarjeta de turno: null mientras se espera a la siguiente o si ya no hay más.
    final card = _esperando ? null : _card;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 0),
          child: Row(children: [
            if (card?.level != null) NivelBadge(card!.level!),
            if (card != null && card.tema.isNotEmpty) ...[
              const SizedBox(width: 6),
              Flexible(child: DocChip(label: card.tema, icon: Icons.sell_rounded)),
            ],
            const Spacer(),
            IconButton(
              tooltip: 'Editar esta tarjeta',
              onPressed: card == null || _busy ? null : _editCurrent,
              icon: const Icon(Icons.edit_rounded, size: 20),
              color: kMuted,
            ),
            IconButton(
              tooltip: 'Borrar esta tarjeta',
              onPressed: card == null || _busy ? null : _deleteCurrent,
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
              color: kMuted,
            ),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: _MesaDeTarjetas(
              vuelo: _vueloCurva,
              volante: _volante,
              debajo: _esperando
                  ? _enBlanco
                  : card == null
                      ? const SizedBox.shrink()
                      : _FlipCard(
                          // Turno nuevo, tarjeta nueva: llega por el anverso, sin girar.
                          key: ValueKey(_turno),
                          revealed: _revealed,
                          front: card.front,
                          back: card.back,
                          onTap: () => setState(() => _revealed = !_revealed),
                        ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: kInk, width: 2)),
          ),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!_revealed || card == null)
                StickerButton(
                  label: 'Mostrar respuesta',
                  icon: Icons.flip_rounded,
                  expand: true,
                  // Mientras llega la siguiente (un cuarto de segundo) no hace nada, pero no se
                  // apaga: apagado y encendido en un instante, parpadearía.
                  onPressed: () {
                    if (card != null) setState(() => _revealed = true);
                  },
                )
              else
                _GradeGrid(
                  botones: botonesDe(_botones),
                  preview: _preview,
                  from: _shownAt,
                  columnas: _botones == 4 ? (ancho ? 4 : 2) : 3,
                  disabled: _busy,
                  onGrade: _answer,
                ),
              if (_revealed && card?.source != null) ...[
                const SizedBox(height: 10),
                _Fuente(
                  source: card!.source!,
                  abierta: _showSource,
                  onAlternar: () => setState(() => _showSource = !_showSource),
                ),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  Widget _finishedView() {
    final title = switch (_finished!) {
      FlashNextKind.limit => 'Límite de la sesión alcanzado',
      FlashNextKind.expired => 'La sesión expiró',
      _ => widget.opciones['onlyStatus'] == 'hoy' ? '¡Lo de hoy, hecho!' : '¡Sesión completada!',
    };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: StickerCard(
            depth: 6,
            padding: const EdgeInsets.all(22),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                  border: Border.all(color: kInk, width: 2),
                  boxShadow: inkShadow(4),
                ),
                child: Icon(_finished == FlashNextKind.done ? Icons.task_alt_rounded : Icons.timer_rounded, color: Colors.white, size: 36),
              ),
              const SizedBox(height: 16),
              Text(title, textAlign: TextAlign.center, style: const TextStyle(color: kInk, fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(style: const TextStyle(color: kMuted, fontSize: 14), children: [
                  const TextSpan(text: 'Has repasado '),
                  TextSpan(text: '$_studied', style: const TextStyle(color: kInk, fontWeight: FontWeight.w900)),
                  const TextSpan(text: ' tarjetas.'),
                ]),
              ),
              if (_unlockedMsg.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFBF0DA),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kInk, width: 2),
                    boxShadow: inkShadow(3),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.lock_open_rounded, color: Color(0xFFB07A1E)),
                    const SizedBox(width: 8),
                    Flexible(child: Text(_unlockedMsg, style: const TextStyle(color: kInk, fontSize: 13.5, fontWeight: FontWeight.w800))),
                  ]),
                ),
              ],
              if (_studied > 0) ...[
                const SizedBox(height: 16),
                Row(children: [
                  for (final b in botonesDelResumen(_botones, _byGrade))
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: b.bg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: b.fg, width: 2),
                        ),
                        child: Column(children: [
                          Text('${_byGrade[b.grade] ?? 0}', style: TextStyle(color: b.fg, fontSize: 19, fontWeight: FontWeight.w900)),
                          Text(
                            b.label.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: kMuted, fontSize: 9, fontWeight: FontWeight.w800),
                          ),
                        ]),
                      ),
                    ),
                ]),
              ],
              const SizedBox(height: 20),
              StickerButton(label: 'Repasar de nuevo', icon: Icons.replay_rounded, expand: true, onPressed: _start),
              const SizedBox(height: 8),
              if (_finished == FlashNextKind.done && widget.opciones['onlyStatus'] == 'hoy') ...[
                GhostButton(
                  label: 'Repaso libre',
                  icon: Icons.self_improvement_rounded,
                  expand: true,
                  onPressed: () => Navigator.of(context).pop(FlashStudyExit.repasoLibre),
                ),
                const SizedBox(height: 8),
              ],
              GhostButton(
                label: 'Otros ajustes',
                icon: Icons.tune_rounded,
                expand: true,
                onPressed: () => Navigator.of(context).pop(FlashStudyExit.otrosAjustes),
              ),
              if (_undoStack.isNotEmpty) ...[
                const SizedBox(height: 8),
                GhostButton(label: 'Deshacer la última', icon: Icons.undo_rounded, expand: true, onPressed: _undoing ? null : _undo),
              ],
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(FlashStudyExit.volver),
                child: const Text('Volver al grupo'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Los botones de respuesta (semáforo o Anki), cada uno con el intervalo que le tocaría a la tarjeta.
class _GradeGrid extends StatelessWidget {
  final List<BotonNota> botones;
  final Map<int, GradePreview> preview;
  final DateTime from;
  final int columnas;
  final bool disabled;
  final ValueChanged<int> onGrade;

  const _GradeGrid({required this.botones, required this.preview, required this.from, required this.columnas, required this.disabled, required this.onGrade});

  @override
  Widget build(BuildContext context) {
    Widget boton(BotonNota b) => Padding(
          padding: const EdgeInsets.all(4),
          child: Semantics(
            button: true,
            label: '${b.label}: vuelve en ${formatInterval(preview[b.grade], from)}',
            excludeSemantics: true,
            child: Opacity(
              opacity: disabled ? 0.5 : 1,
              child: GestureDetector(
                onTap: disabled ? null : () => onGrade(b.grade),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: b.bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kInk, width: 2),
                    boxShadow: [BoxShadow(color: b.fg, offset: const Offset(3, 3))],
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    // Icono encima del texto: «No me la sabía» cabe en un tercio de un móvil de 360 px.
                    Icon(b.icon, size: 18, color: b.fg),
                    const SizedBox(height: 2),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        b.label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(color: b.fg, fontSize: 13.5, height: 1.15, fontWeight: FontWeight.w900),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatInterval(preview[b.grade], from),
                      style: const TextStyle(color: kInk, fontSize: 12, fontWeight: FontWeight.w900, fontFeatures: [FontFeature.tabularFigures()]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );

    final filas = <Widget>[];
    for (var i = 0; i < botones.length; i += columnas) {
      filas.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final b in botones.skip(i).take(columnas)) Expanded(child: boton(b)),
        ]),
      ));
    }
    return Column(mainAxisSize: MainAxisSize.min, children: filas);
  }
}

/// «Ver de dónde sale» al estudiar una tarjeta de la IA: el archivo y la página y el trozo del texto.
/// (Abrir la rama del mapa llega con los mapas en la app.)
class _Fuente extends StatelessWidget {
  final FlashSource source;
  final bool abierta;
  final VoidCallback onAlternar;

  const _Fuente({required this.source, required this.abierta, required this.onAlternar});

  @override
  Widget build(BuildContext context) {
    final lugar = source.lugar;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD4C8BE), width: 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onAlternar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              const Icon(Icons.menu_book_rounded, size: 19, color: Color(0xFFC99A8D)),
              const SizedBox(width: 8),
              const Expanded(child: Text('Ver de dónde sale', style: TextStyle(color: kInk, fontSize: 13.5, fontWeight: FontWeight.w800))),
              Icon(abierta ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: kMuted),
            ]),
          ),
        ),
        if (abierta)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (lugar.isNotEmpty) Text(lugar, style: const TextStyle(color: kMuted, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              if (source.snippet != null)
                Container(
                  padding: const EdgeInsets.only(left: 10),
                  decoration: const BoxDecoration(border: Border(left: BorderSide(color: Color(0xFFE8A598), width: 4))),
                  child: Text(source.snippet!, style: const TextStyle(color: kInk, fontSize: 13.5, height: 1.45)),
                )
              else
                const Text('No se guardó el trozo del texto de esta tarjeta.', style: TextStyle(color: kMuted, fontSize: 12)),
            ]),
          ),
      ]),
    );
  }
}

/// La tarjeta que se voltea. El giro es de verdad (3D con perspectiva), y a
/// mitad de camino se cambia la cara para que nunca se lea el texto del revés.
///
/// Las dos caras se construyen **una vez** y solo se mueven: antes se volvían a
/// montar en cada fotograma, y con ellas la textura de la cartulina, que son
/// varias decenas de líneas por repintado.
class _FlipCard extends StatefulWidget {
  final bool revealed;
  final String front;
  final String back;
  final VoidCallback onTap;

  const _FlipCard({
    super.key,
    required this.revealed,
    required this.front,
    required this.back,
    required this.onTap,
  });

  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.revealed ? 1 : 0,
  );

  late final CurvedAnimation _t =
      CurvedAnimation(parent: _c, curve: kEaseOut);

  /// El texto de una tarjeta recién llegada aparece fundiéndose sobre la cartulina en blanco que la
  /// esperaba. La que vuelve ya girada (deshacer) lo trae puesto.
  late final AnimationController _texto = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: widget.revealed ? 1 : 0,
  );

  // Las caras, cacheadas. Solo se rehacen si cambia el texto (al editar la
  // tarjeta: cada tarjeta nueva monta su propio _FlipCard).
  Widget? _frontFace;
  Widget? _backFace;

  @override
  void initState() {
    super.initState();
    _buildFaces();
    _texto.forward();
  }

  @override
  void didUpdateWidget(covariant _FlipCard old) {
    super.didUpdateWidget(old);
    if (old.front != widget.front || old.back != widget.back) _buildFaces();
    if (old.revealed != widget.revealed) {
      widget.revealed ? _c.forward() : _c.reverse();
    }
  }

  void _buildFaces() {
    _frontFace = _caraFlashcard(
      text: widget.front,
      label: 'ANVERSO',
      accent: kAccent,
      texto: _texto,
    );
    _backFace = _caraFlashcard(
      text: widget.back,
      label: 'REVERSO',
      accent: AppColors.success,
      texto: _texto,
    );
  }

  @override
  void dispose() {
    _t.dispose();
    _c.dispose();
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _t,
          builder: (context, _) {
            final angle = _t.value * math.pi;
            final showBack = _t.value > 0.5;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012) // perspectiva
                ..rotateY(angle),
              child: Transform(
                alignment: Alignment.center,
                // La cara de atrás se contragira, o saldría en espejo.
                transform: Matrix4.identity()..rotateY(showBack ? math.pi : 0),
                // Al ser la MISMA instancia de widget entre fotogramas, Flutter
                // se salta el rebuild del subárbol.
                child: showBack ? _backFace! : _frontFace!,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Una cara de la flashcard (cartulina con su textura, etiqueta y texto). La comparten la tarjeta
/// que se voltea, la que vuela y la que espera en blanco: así el relevo entre ellas no se nota.
/// [texto] funde el texto (la tarjeta recién llegada); sin él, el texto está siempre.
Widget _caraFlashcard({
  required String text,
  required String label,
  required Color accent,
  Animation<double>? texto,
}) {
  return StickerCard(
    depth: 6,
    radius: 24,
    padding: const EdgeInsets.all(22),
    texture: tintedPaper(accent, step: 30),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              height: 10,
              width: 10,
              decoration: BoxDecoration(
                color: accent,
                shape: BoxShape.circle,
                border: Border.all(color: kInk, width: 1.5),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.6,
                color: kMuted.withOpacity(0.8),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Expanded(
          child: FadeTransition(
            opacity: texto ?? kAlwaysCompleteAnimation,
            child: SingleChildScrollView(
              child: Text(
                text,
                style: const TextStyle(
                  color: kInk,
                  fontSize: 18,
                  height: 1.55,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
        Center(
          child: Text(
            'Toca la tarjeta para girarla',
            style: TextStyle(
              color: kMuted.withOpacity(0.7),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

/// La tarjeta que vuela: la contestada (se va) o la que vuelve (al deshacer o si falla la red).
/// Siempre por el reverso, que es como estaba al contestarla. Su cara se monta UNA vez.
class _Volante {
  final Flashcard card;
  final bool derecha;

  /// `true`, se va y se quita sola al salir; `false`, vuelve y la quita quien la hace volver.
  final bool sale;
  final Widget cara;

  _Volante(this.card, {required this.derecha, this.sale = true})
      : cara = RepaintBoundary(
          child: _caraFlashcard(text: card.back, label: 'REVERSO', accent: AppColors.success),
        );

  const _Volante._(this.card, this.derecha, this.sale, this.cara);

  /// La misma, con la misma cara ya montada, pero de vuelta.
  _Volante vuelve() => _Volante._(card, derecha, false, cara);
}

/// Lo que mide la tarjeta de debajo mientras vuela la otra: está un poco hundida, como la siguiente
/// de un mazo, y sube a su tamaño según la otra se va (al volver, al revés).
const _kHundida = 0.94;

/// Donde vive la tarjeta: la de turno (o la que espera en blanco) debajo y, encima, la que vuela.
///
/// Con `t` de 0 (en su sitio) a 1 (fuera): se desliza hacia su lado algo más que el ancho de la
/// pantalla, se inclina hacia donde va, sube un poco (así no se mete bajo los botones al girar) y
/// se desvanece al final.
class _MesaDeTarjetas extends StatelessWidget {
  final Animation<double> vuelo;
  final _Volante? volante;
  final Widget debajo;

  const _MesaDeTarjetas({required this.vuelo, required this.volante, required this.debajo});

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    return AnimatedBuilder(
      animation: vuelo,
      child: debajo,
      builder: (context, debajo) {
        final v = volante;
        final t = vuelo.value;
        final lado = v != null && v.derecha ? 1.0 : -1.0;
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            // Siempre el mismo envoltorio, vuele algo o no: si entrara y saliera, Flutter volvería
            // a montar la tarjeta de debajo.
            Transform.scale(
              key: const ValueKey('debajo'),
              scale: v == null ? 1 : _kHundida + (1 - _kHundida) * t,
              child: debajo,
            ),
            if (v != null)
              IgnorePointer(
                key: const ValueKey('volante'),
                child: Opacity(
                  opacity: t <= 0.7 ? 1 : (1 - (t - 0.7) / 0.3).clamp(0.0, 1.0),
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.translationValues(lado * ancho * 1.25 * t, -40 * t, 0)
                      ..rotateZ(lado * 0.24 * t),
                    child: v.cara,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;

  const _Message({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: StickerCard(
          depth: 5,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: kAccent,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: kInk, width: 2),
                  boxShadow: inkShadow(4),
                ),
                child: Icon(icon, color: Colors.white, size: 34),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: kInk,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                body,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: kMuted.withOpacity(0.95),
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              StickerButton(
                label: actionLabel,
                expand: true,
                onPressed: onAction,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
