/* ════════════════════════════════════════════════════════════════════════
   La entrada al examen: lo que se ve entre «Generar simulacro» y la primera
   pregunta.

   No es una carga que se esconde si va rápida: el creador responde en medio
   segundo y así no se veía nada. Es un momento corto con final propio, la
   hoja del simulacro (ver hoja_simulacro.dart):

     · Sale siempre, en cuanto se pulsa «Generar», mientras se piden las
       preguntas.
     · Termina cuando las preguntas han llegado Y el lápiz ha marcado la
       primera burbuja ([kEntradaMinima]). Si las preguntas tardan más, la
       hoja sigue en bucle hasta que lleguen.
     · Al terminar, el lápiz se va volando y la hoja se endereza y se alza.
       Entonces se avisa con [EntradaSimulacro.alTerminar], que dice dónde
       ha quedado la hoja, y la pantalla la convierte en la primera pregunta
       (`MorphHoja`, morph_hoja.dart).
     · Un toque se la salta en cuanto hay preguntas.
     · Si a los [kAvisoEntradaLenta] aún no han llegado, lo dice y ofrece
       «Cancelar» ([EntradaSimulacro.alCancelar]). El sitio de ese aviso está
       reservado desde el principio: al aparecer no se mueve nada.
     · Con «reducir movimiento» no hay entrada: un fotograma quieto mientras
       carga y se pasa a la primera pregunta en cuanto llegan.

   Cuando el servidor va rápido, la pregunta ya se lee a ~1,3 s del toque.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../sticker/sticker.dart';
import 'hoja_simulacro.dart';

/// Lo mínimo que dura la entrada antes de empezar a salir: lo que tarda el
/// lápiz en marcar la primera burbuja.
const Duration kEntradaMinima = Duration(milliseconds: 750);

/// Lo que dura la salida (el lápiz se va y la hoja se endereza y se alza).
const Duration kDuracionSalidaEntrada = Duration(milliseconds: 320);

/// Si a estas alturas no han llegado las preguntas, la entrada avisa de que
/// tarda más de lo normal y deja cancelar. La petición se corta sola a los 25 s.
const Duration kAvisoEntradaLenta = Duration(seconds: 8);

/// Dónde ha quedado la hoja al acabar la entrada, para seguir desde ahí.
class SalidaHoja {
  /// La hoja alzada, en coordenadas de la pantalla.
  final Rect rect;

  /// Segundo del bucle en que se paró: dice qué burbujas estaban marcadas.
  final double t;

  const SalidaHoja(this.rect, this.t);
}

class EntradaSimulacro extends StatefulWidget {
  /// Las preguntas ya han llegado: en cuanto se pueda, sale.
  final bool listo;

  /// Hay que pasar a la primera pregunta. Se llama una sola vez, con dónde
  /// ha quedado la hoja (null con «reducir movimiento»: sin morph).
  final ValueChanged<SalidaHoja?> alTerminar;

  /// El usuario se cansa de esperar (botón «Cancelar» del aviso de que
  /// tarda). Sin él, el aviso sale sin botón.
  final VoidCallback? alCancelar;

  final String titulo;
  final String? detalle;

  /// Color con el que tapa lo de debajo. Por defecto, el del Scaffold.
  final Color? fondo;

  const EntradaSimulacro({
    super.key,
    required this.listo,
    required this.alTerminar,
    this.alCancelar,
    required this.titulo,
    this.detalle,
    this.fondo,
  });

  @override
  State<EntradaSimulacro> createState() => _EntradaSimulacroState();
}

class _EntradaSimulacroState extends State<EntradaSimulacro> with TickerProviderStateMixin {
  static final double _vuelta = kDuracionHojaSimulacro.inMicroseconds / 1e6;

  /// Segundos desde que empezó la entrada (con el reloj de Flutter, que los
  /// tests controlan).
  final ValueNotifier<double> _segundos = ValueNotifier(0);
  late final Ticker _reloj = createTicker(_alPasar);
  late final AnimationController _salida = AnimationController(vsync: this, duration: kDuracionSalidaEntrada)
    ..addStatusListener((estado) {
      if (estado == AnimationStatus.completed) _avisar();
    });

  /// La caja del dibujo, para saber dónde queda la hoja en la pantalla.
  final GlobalKey _caja = GlobalKey();

  /// Segundo del bucle en que se paró la hoja al empezar la salida.
  double? _parada;
  bool _saltar = false;
  bool _avisado = false;
  bool _quieto = false;

  /// Han pasado [kAvisoEntradaLenta] sin preguntas. Con un `Timer` y no con el
  /// reloj de la hoja, que con «reducir movimiento» está parado.
  bool _lenta = false;
  Timer? _avisoLenta;

  @override
  void initState() {
    super.initState();
    _avisoLenta = Timer(kAvisoEntradaLenta, () {
      if (mounted && !widget.listo) setState(() => _lenta = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _quieto = MediaQuery.disableAnimationsOf(context);
    if (_quieto) {
      if (_reloj.isActive) _reloj.stop();
      if (widget.listo) _avisarDespues();
    } else if (!_reloj.isActive && _parada == null) {
      _reloj.start();
    }
  }

  @override
  void didUpdateWidget(covariant EntradaSimulacro old) {
    super.didUpdateWidget(old);
    // Con movimiento, lo mira el siguiente fotograma del reloj.
    if (widget.listo && !old.listo && _quieto) _avisarDespues();
  }

  @override
  void dispose() {
    _avisoLenta?.cancel();
    _reloj.dispose();
    _salida.dispose();
    _segundos.dispose();
    super.dispose();
  }

  void _alPasar(Duration transcurrido) {
    _segundos.value = transcurrido.inMicroseconds / 1e6;
    _quizaSalir();
  }

  /// Empieza la salida si ya se puede: hay preguntas, ha pasado lo mínimo (o
  /// se ha tocado para saltar) y la hoja de arriba no se está entregando.
  void _quizaSalir() {
    if (_parada != null || !widget.listo || _quieto) return;
    final segundos = _segundos.value;
    if (!_saltar && segundos < kEntradaMinima.inMicroseconds / 1e6) return;
    final t = segundos % _vuelta;
    if (t >= kHojaSalidaHasta) return;
    _parada = t;
    _reloj.stop();
    _salida.forward();
  }

  void _avisar() {
    if (_avisado) return;
    _avisado = true;
    widget.alTerminar(_quieto ? null : _dondeQuedaLaHoja());
  }

  SalidaHoja? _dondeQuedaLaHoja() {
    final caja = _caja.currentContext?.findRenderObject();
    if (caja is! RenderBox || !caja.hasSize || !caja.attached) return null;
    final rect = MatrixUtils.transformRect(caja.getTransformTo(null), rectHojaAlzada(caja.size));
    return SalidaHoja(rect, _parada ?? 0);
  }

  /// Avisar desde un `build` o un `didUpdateWidget` no se puede: el padre
  /// cambia de estado. Se deja para después del fotograma.
  void _avisarDespues() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _avisar();
    });
  }

  /// «Está tardando más de lo normal» y «Cancelar». Ocupa su sitio siempre,
  /// invisible hasta que hace falta.
  Widget _avisoDeQueTarda() {
    final ver = _lenta && !widget.listo;
    return IgnorePointer(
      ignoring: !ver,
      child: AnimatedOpacity(
        opacity: ver ? 1 : 0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Está tardando más de lo normal',
              textAlign: TextAlign.center,
              style: TextStyle(color: kMuted, fontSize: 13),
            ),
            const SizedBox(height: 10),
            Visibility(
              visible: widget.alCancelar != null,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: GhostButton(label: 'Cancelar', compact: true, onPressed: widget.alCancelar),
            ),
          ],
        ),
      ),
    );
  }

  double get _tHoja => _quieto ? kFotogramaQuietoHojaSimulacro : (_parada ?? _segundos.value % _vuelta);

  @override
  Widget build(BuildContext context) {
    final fondo = widget.fondo ?? Theme.of(context).scaffoldBackgroundColor;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _saltar = true;
        _quizaSalir();
      },
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        builder: (context, aparece, child) => Opacity(opacity: aparece, child: child),
        child: ColoredBox(
          color: fondo,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      image: true,
                      label: 'Un lápiz rellena una hoja de respuestas del MIR',
                      child: AspectRatio(
                        key: _caja,
                        aspectRatio: 240 / 170,
                        child: RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: Listenable.merge([_segundos, _salida]),
                            builder: (context, _) =>
                                CustomPaint(painter: PintorHojaSimulacro(_tHoja, salida: _salida.value)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    AnimatedBuilder(
                      animation: _salida,
                      builder: (context, child) => Opacity(
                        opacity: 1 - Curves.easeOut.transform((_salida.value * 2.2).clamp(0.0, 1.0)),
                        child: child,
                      ),
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.titulo,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: kInk,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                            if (widget.detalle != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                widget.detalle!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: kMuted, fontSize: 14, height: 1.35),
                              ),
                            ],
                            const SizedBox(height: 16),
                            _avisoDeQueTarda(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
