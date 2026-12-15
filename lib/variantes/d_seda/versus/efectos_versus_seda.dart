import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../tema_seda.dart';
import 'piezas_versus_seda.dart';

// Los efectos de la partida del Versus renovado de la D. Todo lo de aquí es movimiento: no cambia
// ninguna regla ni lo que se ve parado. Con «reducir movimiento» del sistema, nada de partículas,
// sacudidas ni deriva: el escenario se queda quieto y los números llegan sin rodar.

bool _quieto(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

// =============================================================================
// El escenario: un fondo vivo que acompaña el ánimo de la partida
// =============================================================================

/// Cómo está la partida, para el fondo.
enum AnimoVersus { calma, presion, acierto, fallo, golpe, fiesta }

/// Tres manchas de luz que derivan despacio y un viñeteado. Cambian de color con el ánimo (con un
/// fundido, nunca de golpe): calma coral, presión que late en teja en los últimos segundos, azul al
/// acertar, teja al fallar, oro y coral en la fiesta. Se pinta en su propia capa: lo de encima no se
/// vuelve a pintar porque el fondo se mueva.
class EscenarioVersus extends StatefulWidget {
  const EscenarioVersus({super.key, required this.animo, required this.child});

  final AnimoVersus animo;
  final Widget child;

  @override
  State<EscenarioVersus> createState() => _EscenarioVersusState();
}

class _Paleta {
  const _Paleta(this.a, this.b, this.c, this.vineta, this.late);

  final Color a;
  final Color b;
  final Color c;
  final Color vineta;

  /// Si el viñeteado late (presión).
  final double late;

  static _Paleta de(AnimoVersus animo) => switch (animo) {
        AnimoVersus.calma => _Paleta(kAcentoSeda.withValues(alpha: 0.17), const Color(0xFFF3C9A8).withValues(alpha: 0.13),
            const Color(0xFFE9B7C0).withValues(alpha: 0.10), Colors.transparent, 0),
        AnimoVersus.presion => _Paleta(kAcentoOscuroSeda.withValues(alpha: 0.22), kFalloVersus.withValues(alpha: 0.16),
            const Color(0xFFF3C9A8).withValues(alpha: 0.12), kFalloVersus.withValues(alpha: 0.16), 1),
        AnimoVersus.acierto => _Paleta(kAciertoVersus.withValues(alpha: 0.20), const Color(0xFF9FD0E8).withValues(alpha: 0.16),
            kAcentoSeda.withValues(alpha: 0.08), Colors.transparent, 0),
        AnimoVersus.fallo => _Paleta(kFalloVersus.withValues(alpha: 0.17), kAcentoSeda.withValues(alpha: 0.12),
            const Color(0xFFF3C9A8).withValues(alpha: 0.10), kFalloVersus.withValues(alpha: 0.09), 0),
        AnimoVersus.golpe => _Paleta(kFalloVersus.withValues(alpha: 0.24), kAcentoOscuroSeda.withValues(alpha: 0.14),
            kFalloVersus.withValues(alpha: 0.10), kFalloVersus.withValues(alpha: 0.22), 0),
        AnimoVersus.fiesta => _Paleta(const Color(0xFFD9A93B).withValues(alpha: 0.20), kAcentoSeda.withValues(alpha: 0.18),
            kAciertoVersus.withValues(alpha: 0.10), Colors.transparent, 0),
      };

  static _Paleta mezcla(_Paleta x, _Paleta y, double t) => _Paleta(
        Color.lerp(x.a, y.a, t)!,
        Color.lerp(x.b, y.b, t)!,
        Color.lerp(x.c, y.c, t)!,
        Color.lerp(x.vineta, y.vineta, t)!,
        x.late + (y.late - x.late) * t,
      );
}

class _EscenarioVersusState extends State<EscenarioVersus> with TickerProviderStateMixin {
  late final AnimationController _deriva = AnimationController(vsync: this, duration: const Duration(seconds: 14));
  late final AnimationController _cambio = AnimationController(vsync: this, duration: const Duration(milliseconds: 900), value: 1);
  late _Paleta _desde = _Paleta.de(widget.animo);
  late _Paleta _hacia = _desde;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_quieto(context)) {
      _deriva.stop();
    } else if (!_deriva.isAnimating) {
      _deriva.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant EscenarioVersus old) {
    super.didUpdateWidget(old);
    if (old.animo == widget.animo) return;
    // Desde donde esté ahora mismo (aunque el cambio anterior no hubiera acabado).
    _desde = _Paleta.mezcla(_desde, _hacia, Curves.easeInOut.transform(_cambio.value));
    _hacia = _Paleta.de(widget.animo);
    _cambio.forward(from: 0);
  }

  @override
  void dispose() {
    _deriva.dispose();
    _cambio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_deriva, _cambio]),
            builder: (context, _) => CustomPaint(
              painter: _PintorEscenario(
                t: _deriva.value,
                paleta: _Paleta.mezcla(_desde, _hacia, Curves.easeInOut.transform(_cambio.value)),
              ),
            ),
          ),
        ),
        widget.child,
      ]);
}

class _PintorEscenario extends CustomPainter {
  _PintorEscenario({required this.t, required this.paleta});

  final double t;
  final _Paleta paleta;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final a = t * math.pi * 2;
    // El papel, opaco: la partida tapa lo que haya debajo (el círculo que la descubre se ve).
    canvas.drawRect(Offset.zero & size, Paint()..color = kFondoSeda);
    void mancha(Color color, Offset centro, double radio) {
      if (color.a <= 0.001) return;
      canvas.drawCircle(
        centro,
        radio,
        Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: centro, radius: radio)),
      );
    }

    mancha(paleta.a, Offset(w * (0.18 + 0.08 * math.sin(a)), h * (0.16 + 0.05 * math.cos(a * 1.3))), w * 0.85);
    mancha(paleta.b, Offset(w * (0.86 + 0.06 * math.cos(a * 0.8)), h * (0.48 + 0.07 * math.sin(a))), w * 0.75);
    mancha(paleta.c, Offset(w * (0.35 + 0.1 * math.sin(a * 0.6 + 1)), h * (0.92 + 0.04 * math.cos(a * 1.7))), w * 0.8);

    final vineta = paleta.vineta;
    if (vineta.a > 0.001) {
      // En presión late una vez por segundo (el deriva da una vuelta cada 14 s: 14 latidos).
      final latido = paleta.late <= 0 ? 1.0 : 0.65 + 0.35 * math.pow(math.sin(a * 14 / 2).abs(), 3);
      final rect = Offset.zero & size;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            radius: 0.95,
            colors: [vineta.withValues(alpha: 0), vineta.withValues(alpha: vineta.a * latido)],
            stops: const [0.55, 1],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_PintorEscenario old) => true;
}

// =============================================================================
// Sacudida de pantalla
// =============================================================================

/// Sacude lo que envuelve: un impacto corto y decreciente. Se dispara con
/// `GlobalKey<SacudidaVersusState>().currentState?.sacudir(fuerza)`.
class SacudidaVersus extends StatefulWidget {
  const SacudidaVersus({super.key, required this.child});

  final Widget child;

  @override
  State<SacudidaVersus> createState() => SacudidaVersusState();
}

class SacudidaVersusState extends State<SacudidaVersus> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  double _fuerza = 0;

  /// [fuerza] en puntos de desplazamiento máximo (4 un fallo, 10 un golpe, 16 caer).
  void sacudir(double fuerza) {
    if (_quieto(context)) return;
    _fuerza = fuerza;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, hijo) {
          final t = _c.value;
          final caida = (1 - t) * (1 - t);
          final dx = t == 0 || t == 1 ? 0.0 : math.sin(t * math.pi * 9) * _fuerza * caida;
          final dy = t == 0 || t == 1 ? 0.0 : math.cos(t * math.pi * 7) * _fuerza * 0.45 * caida;
          return Transform.translate(offset: Offset(dx, dy), child: hijo);
        },
      );
}

// =============================================================================
// Partículas
// =============================================================================

/// Una chispa: sale de [origen] con su ángulo y su velocidad, gira, cae y se apaga.
class Chispa {
  Chispa({required this.angulo, required this.velocidad, required this.tam, required this.color, required this.forma, required this.giro});

  final double angulo;
  final double velocidad;
  final double tam;
  final Color color;

  /// 0 círculo, 1 confeti (rectángulo), 2 raya (en la dirección del vuelo).
  final int forma;
  final double giro;
}

List<Chispa> chispasDe(math.Random azar, {required int cantidad, required List<Color> colores, double fuerza = 1, List<int> formas = const [0, 1, 2]}) => [
      for (var i = 0; i < cantidad; i++)
        Chispa(
          angulo: azar.nextDouble() * math.pi * 2,
          velocidad: (90 + azar.nextDouble() * 170) * fuerza,
          tam: 3 + azar.nextDouble() * 4,
          color: colores[azar.nextInt(colores.length)],
          forma: formas[azar.nextInt(formas.length)],
          giro: (azar.nextDouble() - 0.5) * 12,
        ),
    ];

/// Pinta [chispas] saliendo de [origen] en el instante [t] (0 a 1).
class PintorChispas extends CustomPainter {
  PintorChispas({required this.chispas, required this.origen, required this.t, this.gravedad = 260});

  final List<Chispa> chispas;
  final Offset origen;
  final double t;
  final double gravedad;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    // Sale disparada y frena (el aire), y la gravedad la va bajando.
    final avance = 1 - math.pow(1 - t, 2.2).toDouble();
    for (final c in chispas) {
      final dir = Offset(math.cos(c.angulo), math.sin(c.angulo));
      final p = origen + dir * c.velocidad * avance + Offset(0, gravedad * t * t);
      final alfa = (1 - math.pow(t, 2.4)).clamp(0.0, 1.0);
      final pintura = Paint()..color = c.color.withValues(alpha: c.color.a * alfa);
      switch (c.forma) {
        case 0:
          canvas.drawCircle(p, c.tam * 0.55 * (1 - 0.4 * t), pintura);
        case 1:
          canvas.save();
          canvas.translate(p.dx, p.dy);
          canvas.rotate(c.giro * t);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: c.tam * 1.4, height: c.tam * 0.7), const Radius.circular(1)), pintura);
          canvas.restore();
        default:
          final largo = c.tam * 2.4 * (1 - t);
          canvas.drawLine(
            p,
            p - dir * largo,
            pintura
              ..strokeWidth = c.tam * 0.45
              ..strokeCap = StrokeCap.round,
          );
      }
    }
  }

  @override
  bool shouldRepaint(PintorChispas old) => old.t != t || old.origen != origen;
}

/// Un estallido de chispas en [en] (coordenadas de pantalla), por delante de todo, que se quita solo.
void lanzarEstallido(
  BuildContext context, {
  required Offset en,
  List<Color> colores = const [kAcentoSeda, kAcentoOscuroSeda, Color(0xFFF3C9A8), Colors.white],
  int cantidad = 26,
  double fuerza = 1,
  Duration duracion = const Duration(milliseconds: 900),
  double gravedad = 260,
}) {
  if (_quieto(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final chispas = chispasDe(math.Random(), cantidad: cantidad, colores: colores, fuerza: fuerza);
  late OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => _Estallido(chispas: chispas, en: en, duracion: duracion, gravedad: gravedad, alAcabar: () => entrada.remove()),
  );
  overlay.insert(entrada);
}

/// El centro de [context] en pantalla (o null si aún no tiene sitio).
Offset? centroDe(BuildContext context) {
  final caja = context.findRenderObject();
  if (caja is! RenderBox || !caja.hasSize || !caja.attached) return null;
  return caja.localToGlobal(caja.size.center(Offset.zero));
}

/// El rectángulo de [context] en pantalla (o null).
Rect? rectDeVersus(BuildContext context) {
  final caja = context.findRenderObject();
  if (caja is! RenderBox || !caja.hasSize || !caja.attached) return null;
  return caja.localToGlobal(Offset.zero) & caja.size;
}

class _Estallido extends StatefulWidget {
  const _Estallido({required this.chispas, required this.en, required this.duracion, required this.gravedad, required this.alAcabar});

  final List<Chispa> chispas;
  final Offset en;
  final Duration duracion;
  final double gravedad;
  final VoidCallback alAcabar;

  @override
  State<_Estallido> createState() => _EstallidoState();
}

class _EstallidoState extends State<_Estallido> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duracion);

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.alAcabar();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(
              size: Size.infinite,
              painter: PintorChispas(chispas: widget.chispas, origen: widget.en, t: _c.value, gravedad: widget.gravedad),
            ),
          ),
        ),
      );
}

// =============================================================================
// Lo que vuela de un sitio a otro (los puntos que ganas, hasta su tramo)
// =============================================================================

/// Lleva [hijo] de [desde] a [hasta] por un arco, encogiéndose al llegar; [alLlegar], al posarse.
void lanzarVuelo(BuildContext context, {required Rect desde, required Rect hasta, required Widget hijo, VoidCallback? alLlegar}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  if (_quieto(context)) {
    alLlegar?.call();
    return;
  }
  late OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => _Vuelo(
      desde: desde,
      hasta: hasta,
      hijo: hijo,
      alAcabar: () {
        entrada.remove();
        alLlegar?.call();
      },
    ),
  );
  overlay.insert(entrada);
}

class _Vuelo extends StatefulWidget {
  const _Vuelo({required this.desde, required this.hasta, required this.hijo, required this.alAcabar});

  final Rect desde;
  final Rect hasta;
  final Widget hijo;
  final VoidCallback alAcabar;

  @override
  State<_Vuelo> createState() => _VueloState();
}

class _VueloState extends State<_Vuelo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 820));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.alAcabar();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            // Primero sube un poco y se hincha (se despega); después vuela en arco y se encoge.
            final despega = Curves.easeOutBack.transform((t / 0.25).clamp(0.0, 1.0));
            final vuela = Curves.easeInOutCubic.transform(((t - 0.18) / 0.82).clamp(0.0, 1.0));
            final a = widget.desde.center + Offset(0, -26 * despega);
            final b = widget.hasta.center;
            final control = Offset((a.dx + b.dx) / 2, math.min(a.dy, b.dy) - 90);
            final p = Offset(
              (1 - vuela) * (1 - vuela) * a.dx + 2 * (1 - vuela) * vuela * control.dx + vuela * vuela * b.dx,
              (1 - vuela) * (1 - vuela) * a.dy + 2 * (1 - vuela) * vuela * control.dy + vuela * vuela * b.dy,
            );
            final escala = (0.6 + 0.5 * despega) * (1 - 0.55 * vuela);
            return Stack(children: [
              Positioned(
                left: p.dx,
                top: p.dy,
                child: FractionalTranslation(
                  translation: const Offset(-0.5, -0.5),
                  child: Opacity(
                    opacity: t > 0.9 ? (1 - t) / 0.1 : 1,
                    child: Transform.scale(scale: escala, child: widget.hijo),
                  ),
                ),
              ),
            ]);
          },
        ),
      );
}

// =============================================================================
// Números que ruedan (odómetro)
// =============================================================================

/// Un número cuyas cifras ruedan como un cuentakilómetros: las unidades giran sin parar mientras
/// cuenta, y cada cifra de la izquierda avanza solo cuando la de su derecha da la vuelta.
class NumeroRodante extends StatelessWidget {
  const NumeroRodante({super.key, required this.valor, required this.estilo});

  final double valor;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) {
    // Medido con la letra de verdad (la del tema, Lexend): con la de por defecto, las cifras salían
    // separadas.
    final e = DefaultTextStyle.of(context).style.merge(estilo).copyWith(fontFeatures: const [FontFeature.tabularFigures()], height: 1.1);
    final pintor = TextPainter(text: TextSpan(text: '0', style: e), textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context))
      ..layout();
    final ancho = pintor.width;
    final alto = pintor.height;
    final negativo = valor < -0.5;
    final v = valor.abs();
    final cifras = math.max(1, v.floor().toString().length);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (negativo) Text('−', style: e),
      for (var p = cifras - 1; p >= 0; p--) _Rueda(valor: v, lugar: p, ancho: ancho, alto: alto, estilo: e),
    ]);
  }
}

class _Rueda extends StatelessWidget {
  const _Rueda({required this.valor, required this.lugar, required this.ancho, required this.alto, required this.estilo});

  final double valor;
  final int lugar;
  final double ancho;
  final double alto;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) {
    final escala = math.pow(10, lugar).toDouble();
    final pos = valor / escala;
    final cifra = pos.floor() % 10;
    // Las unidades giran con la fracción; las demás, solo en el último tramo (cuando la de la derecha
    // pasa de 9 a 0).
    final frac = pos - pos.floor();
    final giro = lugar == 0 ? frac : ((frac * escala - (escala - 1)).clamp(0.0, 1.0));
    return SizedBox(
      width: ancho,
      height: alto,
      child: ClipRect(
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned(left: 0, right: 0, top: -giro * alto, child: Text('$cifra', textAlign: TextAlign.center, style: estilo)),
          if (giro > 0.001)
            Positioned(left: 0, right: 0, top: (1 - giro) * alto, child: Text('${(cifra + 1) % 10}', textAlign: TextAlign.center, style: estilo)),
        ]),
      ),
    );
  }
}

// =============================================================================
// Iconos que se dibujan
// =============================================================================

enum TrazoVersus { bien, mal, nada }

/// Un ✓, una ✗ o un — que se dibuja trazo a trazo.
class IconoDibujado extends StatelessWidget {
  const IconoDibujado({super.key, required this.trazo, required this.color, this.lado = 30, this.retraso = Duration.zero});

  final TrazoVersus trazo;
  final Color color;
  final double lado;
  final Duration retraso;

  @override
  Widget build(BuildContext context) {
    final total = const Duration(milliseconds: 520) + retraso;
    final inicio = retraso.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: _quieto(context) ? 1 : 0, end: 1),
      duration: total,
      curve: Interval(inicio, 1, curve: Curves.easeOutCubic),
      builder: (context, v, _) => CustomPaint(size: Size.square(lado), painter: _PintorTrazo(trazo: trazo, color: color, progreso: v)),
    );
  }
}

class _PintorTrazo extends CustomPainter {
  _PintorTrazo({required this.trazo, required this.color, required this.progreso});

  final TrazoVersus trazo;
  final Color color;
  final double progreso;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final trazos = <Path>[
      ...switch (trazo) {
        TrazoVersus.bien => [
            Path()
              ..moveTo(s * 0.2, s * 0.52)
              ..lineTo(s * 0.42, s * 0.73)
              ..lineTo(s * 0.8, s * 0.3),
          ],
        TrazoVersus.mal => [
            Path()
              ..moveTo(s * 0.27, s * 0.27)
              ..lineTo(s * 0.73, s * 0.73),
            Path()
              ..moveTo(s * 0.73, s * 0.27)
              ..lineTo(s * 0.27, s * 0.73),
          ],
        TrazoVersus.nada => [
            Path()
              ..moveTo(s * 0.25, s * 0.5)
              ..lineTo(s * 0.75, s * 0.5),
          ],
      },
    ];
    final pintura = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.11
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final parte = 1 / trazos.length;
    for (final (i, camino) in trazos.indexed) {
      final p = ((progreso - i * parte) / parte).clamp(0.0, 1.0);
      if (p <= 0) continue;
      for (final m in camino.computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * p), pintura);
      }
    }
  }

  @override
  bool shouldRepaint(_PintorTrazo old) => old.progreso != progreso || old.color != color || old.trazo != trazo;
}

// =============================================================================
// Un brillo que barre
// =============================================================================

/// Un brillo blanco que cruza [child] en diagonal, una vez, cuando [activo] pasa a verdadero (o al
/// nacer activo). No toca al hijo: siempre el mismo `ShaderMask`.
class BrilloSeda extends StatefulWidget {
  const BrilloSeda({super.key, required this.activo, required this.child, this.retraso = Duration.zero, this.fuerza = 0.65});

  final bool activo;
  final Widget child;
  final Duration retraso;
  final double fuerza;

  @override
  State<BrilloSeda> createState() => _BrilloSedaState();
}

class _BrilloSedaState extends State<BrilloSeda> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900) + widget.retraso);

  @override
  void initState() {
    super.initState();
    if (widget.activo) _c.forward();
  }

  @override
  void didUpdateWidget(covariant BrilloSeda old) {
    super.didUpdateWidget(old);
    if (widget.activo && !old.activo) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inicio = widget.retraso.inMilliseconds / _c.duration!.inMilliseconds;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, hijo) {
        final v = Curves.easeInOutCubic.transform(((_c.value - inicio) / (1 - inicio)).clamp(0.0, 1.0));
        final activo = _c.value > inicio && _c.value < 1;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) {
            if (!activo) return const LinearGradient(colors: [Colors.transparent, Colors.transparent]).createShader(r);
            final x = -0.6 + 2.2 * v;
            return LinearGradient(
              begin: Alignment(x - 0.6, -1),
              end: Alignment(x + 0.6, 1),
              colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: widget.fuerza), Colors.white.withValues(alpha: 0)],
              stops: const [0.35, 0.5, 0.65],
            ).createShader(r);
          },
          child: hijo,
        );
      },
    );
  }
}

// =============================================================================
// El círculo que descubre (de la sala de espera a la partida)
// =============================================================================

/// Recorta a un círculo que crece desde [origen] hasta cubrir todo cuando [fraccion] es 1.
class ClipCirculoVersus extends CustomClipper<Path> {
  ClipCirculoVersus({required this.fraccion, this.origen = const Alignment(0, 0.82)});

  final double fraccion;
  final Alignment origen;

  @override
  Path getClip(Size size) {
    final c = origen.alongSize(size);
    final lejos = [Offset.zero, Offset(size.width, 0), Offset(0, size.height), Offset(size.width, size.height)]
        .map((p) => (p - c).distance)
        .reduce(math.max);
    return Path()..addOval(Rect.fromCircle(center: c, radius: lejos * fraccion));
  }

  @override
  bool shouldReclip(ClipCirculoVersus old) => old.fraccion != fraccion || old.origen != origen;
}

/// Desenfoque que entra y sale sin cambiar la estructura del árbol (siempre el mismo `ImageFiltered`).
Widget desenfocadoVersus(double sigma, Widget hijo) => ImageFiltered(
      enabled: sigma > 0.05,
      imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.decal),
      child: hijo,
    );
