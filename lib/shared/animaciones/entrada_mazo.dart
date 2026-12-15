/* ════════════════════════════════════════════════════════════════════════
   La entrada al estudio de un mazo: lo que se ve entre «Estudiar» y la
   primera carta. Es la hermana de la entrada al examen
   (entrada_simulacro.dart), con la baraja del mazo (baraja_mazo.dart):

     · Sale siempre, en cuanto se abre la sesión, mientras se pide la primera
       carta. La baraja se mezcla en bucle.
     · Termina cuando la carta ha llegado Y la baraja se ha mezclado una vez
       entera ([kEntradaMazoMinima]), y solo con la baraja cuadrada: no se
       saca una carta a mitad de mezcla.
     · Al terminar, la carta de arriba se levanta, se da la vuelta (por
       delante es la ficha rayada de la pregunta, aún sin texto) y vuela con
       un muelle hasta el hueco de la tarjeta de la primera pregunta
       ([EntradaMazo.destino]), mientras el fondo se va. Allí se avisa con
       [EntradaMazo.alTerminar]: la pantalla enseña la tarjeta de verdad, que
       mide y se dibuja igual, y le funde el texto encima.
     · Si no hay a dónde volar (el mazo no tenía cartas que repasar), la
       carta se levanta y la entrada se funde.
     · Un toque la adelanta en cuanto hay carta.
     · Si a los [kAvisoEntradaMazoLenta] no ha llegado nada, lo dice y deja
       volver ([EntradaMazo.alCancelar]).
     · Con «reducir movimiento» no hay entrada: un fotograma quieto mientras
       carga y se pasa a la carta en cuanto llega.

   Con el servidor rápido, la carta aterriza a ~1,9 s del toque.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../sticker/sticker.dart';
import 'baraja_mazo.dart';

/// Lo mínimo que dura la entrada antes de sacar la carta: una mezcla entera.
const Duration kEntradaMazoMinima = Duration(milliseconds: 980);

/// Lo que dura la salida: levantar, dar la vuelta y volar.
const Duration kDuracionSalidaMazo = Duration(milliseconds: 900);

/// Si a estas alturas no ha llegado la carta, la entrada avisa de que tarda.
const Duration kAvisoEntradaMazoLenta = Duration(seconds: 8);

// Tramos de la salida, en segundos.
const double _alzaHasta = 0.15;
const double _giraHasta = 0.40;
const double _vuelaDur = 0.50;

// La tarjeta de la pregunta del estudio de mazos: `StickerCard(depth: 5,
// radius: 22)` con `ruledPaper(step: 30)`. La carta aterriza dibujada igual.
const double _radioFinal = 22;
const double _bordeFinal = 2;
const double _sombraFinal = 5;
const double _renglon = 30;
const double _primerRenglon = 6;
const Color _colorRenglon = Color(0x297D8A96);

double _avance(double t, double retardo, double dur) => ((t - retardo) / dur).clamp(0.0, 1.0);
double _lerp(double a, double b, double f) => a + (b - a) * f;

/// Un muelle un poco amortiguado (se pasa un ~3 % y vuelve), quieto al acabar
/// el vuelo.
final SpringSimulation _muelle = SpringSimulation(
  SpringDescription.withDampingRatio(mass: 1, stiffness: 210, ratio: 0.74),
  0,
  1,
  0,
);
double _crece(double p) => p >= 1 ? 1 : _muelle.x(p * _vuelaDur);

class EntradaMazo extends StatefulWidget {
  /// La primera carta ya ha llegado (o se sabe que no hay ninguna).
  final bool listo;

  /// Dónde está, en la pantalla, la tarjeta de la primera pregunta. Se
  /// pregunta en cada fotograma del vuelo, por si se mueve. Null: no hay.
  final Rect? Function() destino;

  /// Hay que enseñar la primera carta. Se llama una sola vez: con true si la
  /// carta ha volado hasta su sitio (toca fundir el texto) y con false si no.
  final ValueChanged<bool> alTerminar;

  /// El usuario se cansa de esperar (botón «Volver» del aviso de que tarda).
  final VoidCallback? alCancelar;

  final PaletaBaraja paleta;
  final String titulo;
  final String? detalle;

  /// Color con el que tapa lo de debajo. Por defecto, el del Scaffold.
  final Color? fondo;

  const EntradaMazo({
    super.key,
    required this.listo,
    required this.destino,
    required this.alTerminar,
    this.alCancelar,
    this.paleta = PaletaBaraja.porDefecto,
    required this.titulo,
    this.detalle,
    this.fondo,
  });

  @override
  State<EntradaMazo> createState() => _EntradaMazoState();
}

/// La carta que se saca, en coordenadas de la entrada.
class _Sacada {
  /// Dónde estaba en la baraja.
  final Offset centro;
  final Size tam;
  final double giro;

  /// Píxeles por unidad del dibujo de la baraja.
  final double k;

  /// Dónde queda tras darse la vuelta, antes de volar.
  final Rect alzada;

  /// La tarjeta de la primera pregunta. Se pone al día en cada fotograma.
  Rect? destino;

  _Sacada(this.centro, this.tam, this.giro, this.k, this.alzada);
}

class _EntradaMazoState extends State<EntradaMazo> with TickerProviderStateMixin {
  static final double _vuelta = kVueltaBaraja.inMicroseconds / 1e6;
  static final double _salidaSegundos = kDuracionSalidaMazo.inMicroseconds / 1e6;

  final ValueNotifier<double> _segundos = ValueNotifier(0);
  late final Ticker _reloj = createTicker(_alPasar);
  late final AnimationController _salida = AnimationController(vsync: this, duration: kDuracionSalidaMazo)
    ..addListener(_alSalir)
    ..addStatusListener((estado) {
      if (estado == AnimationStatus.completed) _avisar(_sacada?.destino != null);
    });

  final GlobalKey _zona = GlobalKey();
  final GlobalKey _caja = GlobalKey();

  _Sacada? _sacada;
  double? _parada;
  bool _saltar = false;
  bool _avisado = false;
  bool _quieto = false;
  bool _lenta = false;
  Timer? _avisoLenta;

  @override
  void initState() {
    super.initState();
    _avisoLenta = Timer(kAvisoEntradaMazoLenta, () {
      if (mounted && !widget.listo) setState(() => _lenta = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _quieto = MediaQuery.disableAnimationsOf(context);
    if (_quieto) {
      if (_reloj.isActive) _reloj.stop();
      if (widget.listo) _avisarDespues(false);
    } else if (!_reloj.isActive && _parada == null) {
      _reloj.start();
    }
  }

  @override
  void didUpdateWidget(covariant EntradaMazo old) {
    super.didUpdateWidget(old);
    // Con movimiento, lo mira el siguiente fotograma del reloj.
    if (widget.listo && !old.listo && _quieto) _avisarDespues(false);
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

  double get _e => _salida.value * _salidaSegundos;

  /// Saca la carta si ya se puede: hay carta, se ha mezclado una vez (o se ha
  /// tocado para adelantar) y la baraja está cuadrada.
  void _quizaSalir() {
    if (_parada != null || !widget.listo || _quieto) return;
    final segundos = _segundos.value;
    if (!_saltar && segundos < kEntradaMazoMinima.inMicroseconds / 1e6) return;
    final t = segundos % _vuelta;
    if (!barajaCuadrada(t)) return;
    _empezarSalida(t);
  }

  void _empezarSalida(double t) {
    _parada = t;
    _reloj.stop();
    final zona = _zona.currentContext?.findRenderObject();
    final caja = _caja.currentContext?.findRenderObject();
    if (zona is! RenderBox || caja is! RenderBox || !zona.hasSize || !caja.hasSize) {
      _avisarDespues(false);
      return;
    }
    final k = caja.size.width / kCajaBaraja.width;
    final origen = zona.globalToLocal(caja.localToGlobal(Offset.zero));
    final arriba = cartaDeArribaBaraja();
    final tam = Size(kAnchoCartaBaraja * k, kAltoCartaBaraja * k);
    final alzada = Rect.fromCenter(
      center: Offset(zona.size.width / 2, origen.dy + caja.size.height * 0.4),
      width: tam.width * 1.5,
      height: tam.height * 1.5,
    );
    _sacada = _Sacada(origen + arriba.centro * k, tam, arriba.giro, k, alzada)..destino = _destinoLocal();
    _salida.forward();
  }

  /// Pone al día el destino en cada fotograma del vuelo. Si al acabar de
  /// darse la vuelta sigue sin haber a dónde ir, se termina sin vuelo.
  void _alSalir() {
    final sacada = _sacada;
    if (sacada == null) return;
    final d = _destinoLocal();
    if (d != null) sacada.destino = d;
    if (sacada.destino == null && _e >= _giraHasta) {
      _salida.stop();
      _avisar(false);
    }
  }

  Rect? _destinoLocal() {
    final enPantalla = widget.destino();
    final zona = _zona.currentContext?.findRenderObject();
    if (enPantalla == null || zona is! RenderBox || !zona.hasSize || !zona.attached) return null;
    return zona.globalToLocal(enPantalla.topLeft) & enPantalla.size;
  }

  void _avisar(bool volo) {
    if (_avisado) return;
    _avisado = true;
    widget.alTerminar(volo);
  }

  /// Avisar desde un `build` o un `didUpdateWidget` no se puede: el padre
  /// cambia de estado. Se deja para después del fotograma.
  void _avisarDespues(bool volo) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _avisar(volo);
    });
  }

  double get _tBaraja => _quieto ? kFotogramaQuietoBaraja : (_parada ?? _segundos.value % _vuelta);

  /// Cuánto se ve el fondo (y lo que lleva: baraja, textos).
  double get _alfaFondo {
    final sacada = _sacada;
    if (sacada == null) return 1;
    if (sacada.destino == null) return 1 - _avance(_e, 0.12, 0.28);
    return 1 - Curves.easeOut.transform(_avance(_e, _giraHasta, 0.3));
  }

  /// «Está tardando más de lo normal» y «Volver». Ocupa su sitio siempre,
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
              child: GhostButton(label: 'Volver', compact: true, onPressed: widget.alCancelar),
            ),
          ],
        ),
      ),
    );
  }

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
        child: Stack(
          key: _zona,
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: _salida,
              builder: (context, child) => Opacity(opacity: _alfaFondo, child: child),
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
                            label: 'Se baraja el mazo',
                            child: AspectRatio(
                              key: _caja,
                              aspectRatio: kCajaBaraja.width / kCajaBaraja.height,
                              child: RepaintBoundary(
                                child: AnimatedBuilder(
                                  animation: Listenable.merge([_segundos, _salida]),
                                  builder: (context, _) => CustomPaint(
                                    painter: PintorBaraja(
                                      _tBaraja,
                                      paleta: widget.paleta,
                                      sinCartaDeArriba: _sacada != null,
                                      opacidad: 1 - _avance(_e, 0.12, 0.25),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          AnimatedBuilder(
                            animation: _salida,
                            builder: (context, child) =>
                                Opacity(opacity: 1 - _avance(_e, 0, 0.22), child: child),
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
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _salida,
                builder: (context, _) => CustomPaint(painter: _PintorSacada(_e, _sacada, widget.paleta)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// La carta que se saca: se levanta, se da la vuelta y vuela a su sitio.
class _PintorSacada extends CustomPainter {
  /// Segundos de salida.
  final double e;
  final _Sacada? sacada;
  final PaletaBaraja paleta;
  _PintorSacada(this.e, this.sacada, this.paleta);

  @override
  void paint(Canvas c, Size size) {
    final s = sacada;
    if (s == null) return;
    final b = s.destino;

    final enBaraja = Rect.fromCenter(center: s.centro, width: s.tam.width, height: s.tam.height);
    final radio0 = kRadioCartaBaraja * s.k;
    final borde0 = kBordeCartaBaraja * s.k;
    final sombra0 = kSombraCartaBaraja.dx * s.k;
    final levantada = _escalado(enBaraja.shift(Offset(0, -16 * s.k)), 1.06);

    Rect rect;
    var giro = 0.0;
    var volteo = 1.0;
    var cara = false;
    var esqueleto = 1.0;
    var alfa = 1.0;
    double radio, borde, sombra;

    if (e < _alzaHasta) {
      // Se levanta de la baraja.
      final f = Curves.easeOut.transform(e / _alzaHasta);
      rect = _escalado(enBaraja.shift(Offset(0, -16 * s.k * f)), 1 + 0.06 * f);
      giro = s.giro * (1 - f);
      radio = radio0;
      borde = borde0;
      sombra = _lerp(sombra0, sombra0 * 2.2, f);
    } else if (e < _giraHasta || b == null) {
      final f = Curves.easeInOut.transform(_avance(e, _alzaHasta, _giraHasta - _alzaHasta));
      if (b == null) {
        // Sin a dónde ir: se queda levantada y se funde.
        rect = levantada;
        alfa = 1 - f;
        radio = radio0;
        borde = borde0;
        sombra = sombra0 * 2.2;
      } else {
        // Se da la vuelta mientras sube al centro.
        rect = Rect.lerp(levantada, s.alzada, f)!;
        volteo = math.cos(math.pi * f).abs();
        cara = f >= 0.5;
        radio = _lerp(radio0, radio0 * 1.5, f);
        borde = _lerp(borde0, borde0 * 1.5, f);
        sombra = _lerp(sombra0 * 2.2, sombra0 * 2, f);
      }
    } else {
      // Vuela con un muelle hasta la tarjeta de la pregunta.
      final p = _avance(e, _giraHasta, _vuelaDur);
      final crece = _crece(p);
      final f = crece.clamp(0.0, 1.0);
      rect = Rect.lerp(s.alzada, b, crece)!;
      cara = true;
      giro = -0.05 * math.sin(math.pi * p);
      radio = _lerp(radio0 * 1.5, _radioFinal, f);
      borde = _lerp(borde0 * 1.5, _bordeFinal, f);
      sombra = _lerp(sombra0 * 2, _sombraFinal, f);
      esqueleto = 1 - _avance(p, 0.6, 0.3);
    }

    c.save();
    c.translate(rect.center.dx, rect.center.dy);
    c.rotate(giro);
    c.scale(volteo, 1);
    if (alfa < 1) c.saveLayer(null, Paint()..color = Colors.black.withValues(alpha: alfa));
    final local = Rect.fromCenter(center: Offset.zero, width: rect.width, height: rect.height);
    final forma = RRect.fromRectAndRadius(local, Radius.circular(radio));
    c.drawRRect(forma.shift(Offset(sombra, sombra)), Paint()..color = kInk);
    if (cara && b != null) {
      _pintarCara(c, forma, escala: rect.width / b.width, esqueleto: esqueleto, borde: borde);
    } else {
      pintarDorsoCarta(c, local, paleta, borde: borde, radio: radio);
    }
    if (alfa < 1) c.restore();
    c.restore();
  }

  static Rect _escalado(Rect r, double f) => Rect.fromCenter(center: r.center, width: r.width * f, height: r.height * f);

  /// La ficha rayada de la pregunta, con un esbozo de lo que va encima (la
  /// etiqueta de la asignatura y las líneas del enunciado) a la escala de la
  /// tarjeta de verdad. [escala] = 1 cuando ya mide como ella.
  static void _pintarCara(
    Canvas c,
    RRect forma, {
    required double escala,
    required double esqueleto,
    required double borde,
  }) {
    final r = forma.outerRect;
    c.drawRRect(forma, Paint()..color = Colors.white);
    c.save();
    c.clipRRect(forma.deflate(_bordeFinal * escala));
    final linea = Paint()
      ..color = _colorRenglon
      ..strokeWidth = 1;
    for (var y = r.top + (_bordeFinal + _primerRenglon) * escala; y <= r.bottom; y += _renglon * escala) {
      c.drawLine(Offset(r.left, y), Offset(r.right, y), linea);
    }
    if (esqueleto > 0) {
      final pad = 20 * escala;
      c.drawRRect(
        RRect.fromLTRBR(r.left + pad, r.top + pad, r.left + pad + 96 * escala, r.top + pad + 26 * escala,
            Radius.circular(13 * escala)),
        // La etiqueta de la asignatura, en el coral de `DocChip`.
        Paint()..color = tinted(kAccent, 0.35).withValues(alpha: esqueleto),
      );
      c.drawCircle(
        Offset(r.right - pad - 12 * escala, r.top + pad + 13 * escala),
        10 * escala,
        Paint()..color = tinted(kMuted, 0.16).withValues(alpha: esqueleto),
      );
      final barra = Paint()..color = tinted(kMuted, 0.22).withValues(alpha: esqueleto);
      final ancho = r.width - 2 * pad;
      var y = r.top + pad + (26 + 12 + 7) * escala;
      for (final largo in const [0.95, 0.99, 0.9, 0.97, 0.62]) {
        if (y + 10 * escala > r.bottom - pad) break;
        c.drawRRect(
          RRect.fromLTRBR(r.left + pad, y, r.left + pad + ancho * largo, y + 10 * escala, Radius.circular(5 * escala)),
          barra,
        );
        y += 24 * escala;
      }
    }
    c.restore();
    c.drawRRect(
      forma.deflate(borde / 2),
      Paint()
        ..color = kInk
        ..style = PaintingStyle.stroke
        ..strokeWidth = borde,
    );
  }

  @override
  bool shouldRepaint(covariant _PintorSacada old) => true;
}
