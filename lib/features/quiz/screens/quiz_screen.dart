import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flame/game.dart';
import 'package:provider/provider.dart';
import '../../../core/diseno/daily_alternativo.dart';
import '../../../core/responsive/breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/providers/daily_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/models/tutoriales.dart';
import '../../tutorial/tutorial_ancla.dart';
import '../../daily/daily_quiz_screen.dart';
import '../../medguess/medguess_screen.dart';
import '../../results/results_screen.dart';
import '../game/pack_burst_game.dart';
import '../game/pack_game_base.dart';
import '../game/pack_opening_game.dart';
import '../game/pack_twist_game.dart';
import '../widgets/subject_legend.dart';

/// Pestaña "Sobre": mantiene la animación Flame de apertura del sobre de
/// v10.6, pero alimentada por el daily REAL del backend (DailyProvider).
/// Al rasgar el sobre se entra al quiz de las 5 preguntas del día y, al
/// terminar, a la pantalla de resultados con puntuación y ranking.
class QuizScreen extends StatefulWidget {
  final Function(bool isOpening)? onPackStateChanged;
  final bool isVisible;

  /// Entrada especial (marcada y lenta) del sobre solo tras el onboarding.
  final bool justOnboarded;

  const QuizScreen({
    super.key,
    this.onPackStateChanged,
    this.isVisible = true,
    this.justOnboarded = false,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  PackGameBase? _game;

  /// El estilo con el que se montó [_game], para saber si hay que rehacerlo.
  PackOpeningStyle? _gameStyle;

  /// Si [_game] se montó para una variante que pinta su propio premio (ver [DailyAlternativo]).
  bool _gameAlternativo = false;

  /// La zona del juego, para saber dónde queda la boca del sobre en pantalla.
  final GlobalKey _zonaJuego = GlobalKey();

  // Animación de entrada del daily (fundido + escala) al abrir la app.
  late AnimationController _dailyEntry;

  bool _fetchTriggered = false;
  bool _quizPushed = false;
  bool? _lastPackState;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _dailyEntry = AnimationController(
      vsync: this,
      // Muy marcada y lenta solo tras el onboarding.
      duration: Duration(milliseconds: widget.justOnboarded ? 1800 : 650),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(
          Duration(milliseconds: widget.justOnboarded ? 420 : 150), () {
        if (mounted) _dailyEntry.forward();
      });
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeFetch());
  }

  void _maybeFetch() {
    if (_fetchTriggered) return;
    final daily = context.read<DailyProvider>();
    if (daily.status == DailyStatus.idle || daily.status == DailyStatus.error) {
      _fetchTriggered = true;
      daily.fetchDaily();
    }
  }

  /// Notifica a MainNavigation si la zona del sobre debe bloquear el swipe.
  /// Se hace fuera del build para no provocar setState durante el build.
  void _setPackState(bool opening) {
    if (_lastPackState == opening) return;
    _lastPackState = opening;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onPackStateChanged?.call(opening);
    });
  }

  /// Monta el juego del sobre, o lo cambia por el del otro estilo.
  ///
  /// El juego se rehace al cambiar de estilo, pero SOLO si el sobre está
  /// intacto. A media apertura no: las cartas ya vienen en camino y cambiar de
  /// animación por debajo sería un salto sin sentido —y le quitaría el avance
  /// a quien está a punto de abrirlo—.
  void _ensureGame(DailyProvider daily, PackOpeningStyle style, {bool alternativo = false}) {
    if (daily.questions.isEmpty) return;

    final actual = _game;
    if (actual != null) {
      if (_gameStyle == style && _gameAlternativo == alternativo) return;
      if (actual.openProgress > 0 || actual.opened) return;
      actual.setVisible(false); // para su bucle antes de soltarlo
    }

    final specialties =
        daily.questions.map((q) => q.subject ?? 'General').toList();

    _gameStyle = style;
    _gameAlternativo = alternativo;
    _game = switch (style) {
      PackOpeningStyle.tear => PackOpeningGame(
          specialties: specialties,
          onComplete: _onPackOpeningComplete,
        ),
      PackOpeningStyle.burst => PackBurstGame(
          specialties: specialties,
          onComplete: _onPackOpeningComplete,
        ),
      PackOpeningStyle.twist => PackTwistGame(
          specialties: specialties,
          onComplete: _onPackOpeningComplete,
        ),
    };
    _game!
      ..soloApertura = alternativo
      ..setVisible(widget.isVisible);
  }

  Future<void> _onPackOpeningComplete(List<String> specialties) async {
    if (!mounted || _quizPushed) return;
    _quizPushed = true;
    HapticFeedback.mediumImpact();
    _setPackState(false);

    final alternativo = DailyAlternativo.leer(context);
    if (alternativo != null && _gameAlternativo) {
      // La variante sigue desde la boca del sobre (en pantalla) con lo suyo.
      await Navigator.of(context).push(alternativo.flujo(context, specialties, _bocaEnPantalla()));
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const DailyQuizScreen()),
      );
    }

    // De vuelta del quiz: el estado pasa a "completed" y se muestra
    // "¡Daily completado!" directamente. Ya se han visto el sobre, el quiz y
    // el carrusel de resultados; no hace falta una espera más.
    if (mounted) {
      setState(() {
        _game = null;
        _gameStyle = null;
        _quizPushed = false;
      });
    }
  }

  /// Dónde queda la boca del sobre en la pantalla, o null si no se puede medir.
  Rect? _bocaEnPantalla() {
    final juego = _game;
    final caja = _zonaJuego.currentContext?.findRenderObject();
    if (juego == null || caja is! RenderBox || !caja.hasSize) return null;
    try {
      final b = juego.bocaDelSobre;
      return caja.localToGlobal(b.topLeft) & b.size;
    } catch (_) {
      // El juego aún no se ha maquetado (no tiene tamaño): se sale del centro.
      return null;
    }
  }

  @override
  void didUpdateWidget(QuizScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible != widget.isVisible) {
      _game?.setVisible(widget.isVisible);
    }
  }

  @override
  void dispose() {
    _dailyEntry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // requerido por AutomaticKeepAliveClientMixin
    final actual = _buildCurrent(context);
    // El tutorial del daily (daily.v2) solo con el sobre intacto a la vista: sin él, el paso que lo
    // señala no tendría a qué apuntar, y a medio abrir sería interrumpir. Si hoy ya está hecho,
    // espera a otro día.
    final sobreALaVista = widget.isVisible &&
        context.read<DailyProvider>().status == DailyStatus.ready &&
        _game != null &&
        _game!.openProgress == 0 &&
        !_game!.opened;
    return TutorialListo(
      id: tutorialDaily.id,
      listo: sobreALaVista,
      // Tras el onboarding la entrada del sobre es mucho más lenta (420 + 1800 ms).
      asentar: Duration(milliseconds: widget.justOnboarded ? 2600 : 1400),
      child: FadeTransition(
      opacity: CurvedAnimation(parent: _dailyEntry, curve: Curves.easeOut),
      child: ScaleTransition(
        scale: Tween<double>(
                begin: widget.justOnboarded ? 0.55 : 0.97, end: 1.0)
            .animate(CurvedAnimation(
                parent: _dailyEntry,
                curve: widget.justOnboarded
                    ? Curves.easeOutBack
                    : Curves.easeOutCubic)),
        child: actual,
      ),
      ),
    );
  }

  Widget _buildCurrent(BuildContext context) {
    final daily = context.watch<DailyProvider>();

    switch (daily.status) {
      case DailyStatus.idle:
      case DailyStatus.checking:
        _setPackState(false);
        return _buildLoading('Cargando tu sobre de hoy...');

      case DailyStatus.error:
        _setPackState(false);
        return _buildError(daily);

      case DailyStatus.completed:
        _setPackState(false);
        // Directo a "¡Daily completado!": no hay nada que cargar, y el sobre,
        // el quiz y el carrusel de resultados ya se han visto.
        final alternativo = DailyAlternativo.de(context);
        if (alternativo != null) return alternativo.completado(context);
        return _buildCompleted();

      case DailyStatus.ready:
      case DailyStatus.playing:
      case DailyStatus.submitting:
        // Se observa el estilo: al cambiarlo desde el selector, este build se
        // repite y _ensureGame cambia el juego por el del otro estilo.
        _ensureGame(
          daily,
          context.watch<SettingsProvider>().packOpeningStyle,
          alternativo: DailyAlternativo.de(context) != null,
        );
        if (_game == null) {
          return _buildLoading('Preparando las preguntas...');
        }
        _setPackState(true);
        return _buildPackOpeningScreen();
    }
  }

  // ==========================
  // ESTADOS NO-JUEGO
  // ==========================

  Widget _buildLoading(String message) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 18),
            Text(
              message,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(DailyProvider daily) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off_rounded,
                  size: 64, color: AppColors.textLight),
              const SizedBox(height: 18),
              Text(
                daily.error ?? 'No se pudo cargar el sobre de hoy.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  _fetchTriggered = false;
                  context.read<DailyProvider>().fetchDaily();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 32, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompleted() {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.envelopeTop, AppColors.envelopeBottom],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.4),
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: const Icon(Icons.check_rounded,
                    color: Colors.white, size: 48),
              ),
              const SizedBox(height: 24),
              const Text(
                '¡Daily completado!',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Ya abriste tu sobre de hoy.\nVuelve mañana a por uno nuevo ✨',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 28),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ResultsScreen()),
                  );
                },
                icon: const Icon(Icons.fact_check_rounded),
                label: const Text('Ver resultados'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 30, vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Con el sobre ya abierto, el otro reto del día.
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MedGuessScreen()),
                  );
                },
                icon: const Icon(Icons.spellcheck_rounded),
                label: const Text('Jugar al MedGuess de hoy'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.border, width: 1.5),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 26, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================
  // SOBRE (ANIMACIÓN FLAME)
  // ==========================

  Widget _buildPackOpeningScreen() {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        // La animación del sobre está calibrada para una pantalla de móvil
        // (vertical, estrecha). En tablet se centra en una columna de ese
        // ancho y el resto queda de fondo, en vez de estirar el sobre y las
        // cartas por todo el ancho.
        child: TutorialAncla(
          nombre: anclaDailySobre,
          child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: context.isWide ? 460 : double.infinity,
          ),
          // Nada encima del sobre: ni barra de progreso ni selector.
          //
          // El avance ya lo cuenta el propio sobre —lo abierto que está el
          // desgarro, lo hinchado, lo retorcido— y la vibración lo acompaña.
          // El estilo de apertura se elige en Perfil > Jugabilidad, no aquí:
          // es un ajuste que se toca una vez, y tenerlo permanentemente encima
          // del sobre le robaba protagonismo a lo único que hay que mirar.
          //
          // El fondo lo pone el propio juego (PackGameBase.backgroundColor),
          // que es lo único que se pinta mientras carga.
          //
          // La llave por estilo es lo que fuerza a Flame a soltar el juego
          // viejo y montar el nuevo al cambiar de animación. Sin ella,
          // GameWidget reutiliza su State y se queda con el primero.
          //
          // La leyenda de siglas se apila encima (no es un overlay de Flame
          // para no tener que registrar builders en los tests del juego).
          child: Stack(
            key: _zonaJuego,
            children: [
              GameWidget(key: ValueKey(_gameStyle), game: _game!),
              ValueListenableBuilder<bool>(
                valueListenable: _game!.legendVisible,
                builder: (_, show, __) => show
                    ? SubjectLegend(specialties: _game!.specialties)
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

}
