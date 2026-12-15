import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../core/models/analytics.dart';
import '../../core/models/models.dart';
import '../../core/models/progreso_semana.dart' show numeroEs;
import 'tema_seda.dart';

// Las gráficas del Panel en tablero (variante D). Siguen las reglas de la guía de visualización:
//  - la forma la decide el dato: una cifra grande cuando es una cifra, una línea para la evolución,
//    una barra partida para un reparto, medidores para los porcentajes de cada fila;
//  - marcas finas (línea de 2, barras de 6-8 con puntas redondeadas), rejilla de un pelo y sólida;
//  - el texto nunca lleva el color del dato: el color va en la marca o en la muestra de al lado;
//  - colores comprobados con el validador de la guía (no a ojo): acierto azul y fallo coral
//    anaranjado (el verde y el rojo de siempre no se distinguen con daltonismo), y la actividad en
//    una sola escala de coral, de claro a oscuro.
//  - lo que se construye sin verse (la tira precarga las secciones) llega terminado: sin animar.

// --- Colores (validados) ------------------------------------------------------------------------

const Color kAciertoTablero = Color(0xFF2A7FA8);
const Color kAciertoSuaveTablero = Color(0xFFDDEBF3);
const Color kFalloTablero = Color(0xFFD9603B);
const Color kFalloSuaveTablero = Color(0xFFF8E1D8);
const Color kBlancoTablero = Color(0xFFB9B6B0);
const Color kVolumenTablero = Color(0xFF5B6F82);
const Color kVolumenSuaveTablero = Color(0xFFE6EAEE);
const Color kNadaTablero = Color(0xFFF1EAE7);
const Color kEntrasteTablero = Color(0xFFE6A090);
const Color kDailyTablero = Color(0xFFB9533E);

/// Texto secundario del tablero: el gris de la D, un punto más oscuro para leerse sobre blanco.
const Color kTextoSecundarioTablero = Color(0xFF6E6B65);

/// Cuánto dura una animación de entrada aquí: nada si se construye sin verse (o sin animaciones).
Duration duracionTablero(BuildContext context, int ms) =>
    (!TickerMode.valuesOf(context).enabled || MediaQuery.disableAnimationsOf(context))
        ? Duration.zero
        : Duration(milliseconds: ms);

const List<String> _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'];

/// «2026-11-12» → «12 nov».
String fechaCorta(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.day} ${_meses[d.month - 1]}';
}

// =============================================================================
// Cifra que cuenta
// =============================================================================

/// Un número que cuenta hasta su valor al aparecer y, si cambia, desde el que tenía.
class CifraTablero extends StatelessWidget {
  const CifraTablero({super.key, required this.valor, required this.estilo, this.formato});

  final num valor;
  final TextStyle estilo;
  final String Function(num v)? formato;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: valor.toDouble()),
        duration: duracionTablero(context, 900),
        curve: kCurvaSeda,
        builder: (context, v, _) => Text(
          formato?.call(v) ?? numeroEs(v.round()),
          maxLines: 1,
          softWrap: false,
          style: estilo,
        ),
      );
}

// =============================================================================
// Selector de periodo
// =============================================================================

/// «Semana · Mes · Todo»: una píldora con una pastilla blanca que se desliza con muelle.
class SelectorVentana extends StatelessWidget {
  const SelectorVentana({super.key, required this.valor, required this.alCambiar});

  final AnalyticsWindow valor;
  final ValueChanged<AnalyticsWindow> alCambiar;

  static String nombre(AnalyticsWindow w) => switch (w) {
        AnalyticsWindow.week => '7 días',
        AnalyticsWindow.month => '30 días',
        AnalyticsWindow.all => 'Todo',
      };

  @override
  Widget build(BuildContext context) {
    const opciones = AnalyticsWindow.values;
    final i = opciones.indexOf(valor);
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: kNadaTablero, borderRadius: BorderRadius.circular(14)),
      child: LayoutBuilder(builder: (context, c) {
        final ancho = c.maxWidth / opciones.length;
        return Stack(children: [
          // La pastilla: viaja con un muelle que se pasa un pelo.
          TweenAnimationBuilder<double>(
            tween: Tween(end: i.toDouble()),
            duration: duracionTablero(context, 420),
            curve: const _MuelleSuave(),
            builder: (context, x, child) => Positioned(left: x * ancho, top: 0, bottom: 0, width: ancho, child: child!),
            child: Container(
              decoration: BoxDecoration(
                color: kSuperficieSeda,
                borderRadius: BorderRadius.circular(11),
                boxShadow: sombraSeda(0.9),
              ),
            ),
          ),
          Row(children: [
            for (final w in opciones)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: w == valor,
                  child: GestureDetector(
                    key: ValueKey('tablero.ventana.${w.name}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (w == valor) return;
                      HapticFeedback.selectionClick();
                      alCambiar(w);
                    },
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: TextStyle(
                          fontFamily: 'Lexend',
                          color: w == valor ? kTintaSeda : kTextoSecundarioTablero,
                          fontSize: 13.5,
                          fontWeight: w == valor ? FontWeight.w600 : FontWeight.w500,
                        ),
                        child: Text(nombre(w)),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ]);
      }),
    );
  }
}

/// Una curva de muelle subamortiguado (se pasa un 4 % y se posa).
class _MuelleSuave extends Curve {
  const _MuelleSuave();

  static final SpringSimulation _sim =
      SpringSimulation(const SpringDescription(mass: 1, stiffness: 180, damping: 20), 0, 1, 0);

  @override
  double transformInternal(double t) => _sim.x(t * 0.75);
}

// =============================================================================
// Curva de puntuación
// =============================================================================

/// La evolución de la puntuación de tus últimos dailys: una línea de 2 en coral con su velo, la
/// media como una raya fina y el último punto marcado y con su valor. Un toque (o mantener y
/// deslizar) señala un daily y dice su puntuación, su fecha y el tiempo por pregunta.
///
/// Mantener y no arrastrar en horizontal: así el dedo no se pelea con el deslizamiento entre
/// secciones de la D.
class CurvaPuntuacion extends StatefulWidget {
  const CurvaPuntuacion({super.key, required this.puntos, this.media, this.alto = 168});

  final List<TimeSeriesPoint> puntos;
  final double? media;
  final double alto;

  @override
  State<CurvaPuntuacion> createState() => _CurvaPuntuacionState();
}

class _CurvaPuntuacionState extends State<CurvaPuntuacion> {
  int? _elegido;

  List<TimeSeriesPoint> get _orden => [...widget.puntos]..sort((a, b) => a.date.compareTo(b.date));

  int _cercano(double x, double ancho, int n) {
    if (n <= 1) return 0;
    final g = _Geometria(ancho, widget.alto);
    final i = ((x - g.izquierda) / (g.anchoUtil / (n - 1))).round();
    return i.clamp(0, n - 1);
  }

  void _elegir(int? i) {
    if (i == _elegido) return;
    if (i != null) HapticFeedback.selectionClick();
    setState(() => _elegido = i);
  }

  @override
  Widget build(BuildContext context) {
    final puntos = _orden;
    if (puntos.isEmpty) return SizedBox(height: widget.alto);
    return LayoutBuilder(builder: (context, c) {
      final ancho = c.maxWidth;
      final elegido = _elegido != null && _elegido! < puntos.length ? _elegido : null;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final i = _cercano(d.localPosition.dx, ancho, puntos.length);
          _elegir(i == elegido ? null : i);
        },
        onLongPressStart: (d) => _elegir(_cercano(d.localPosition.dx, ancho, puntos.length)),
        onLongPressMoveUpdate: (d) => _elegir(_cercano(d.localPosition.dx, ancho, puntos.length)),
        child: TweenAnimationBuilder<double>(
          // La línea se dibuja de izquierda a derecha al aparecer.
          tween: Tween(begin: 0, end: 1),
          duration: duracionTablero(context, 1100),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => SizedBox(
            height: widget.alto,
            width: ancho,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _PintorCurva(puntos: puntos, media: widget.media, progreso: t, elegido: elegido),
                ),
              ),
              if (elegido != null) _Lectura(punto: puntos[elegido], x: _Geometria(ancho, widget.alto).xDe(elegido, puntos.length), ancho: ancho),
            ]),
          ),
        ),
      );
    });
  }
}

/// Dónde cae cada cosa en la gráfica: margen para las etiquetas del eje a la izquierda y franja de
/// fechas abajo (la gráfica mide el alto entero, fechas incluidas: nada de scroll dentro).
class _Geometria {
  _Geometria(this.ancho, this.alto);

  final double ancho;
  final double alto;

  double get izquierda => 34;
  double get derecha => ancho - 10;
  double get arriba => 14;
  double get abajo => alto - 22;
  double get anchoUtil => derecha - izquierda;

  double xDe(int i, int n) => n <= 1 ? (izquierda + derecha) / 2 : izquierda + anchoUtil * i / (n - 1);
}

/// Unas marcas limpias para el eje: 3 o 4 valores redondos que cubren los datos.
({double min, double max, double paso}) _escala(double minimo, double maximo) {
  var lo = minimo;
  var hi = maximo;
  if ((hi - lo).abs() < 1) {
    lo -= 50;
    hi += 50;
  }
  const pasos = [10.0, 20.0, 25.0, 50.0, 100.0, 200.0, 250.0, 500.0];
  var paso = pasos.last;
  for (final p in pasos) {
    if ((hi - lo) / p <= 4) {
      paso = p;
      break;
    }
  }
  final min = math.max(0.0, (lo / paso).floor() * paso);
  final max = (hi / paso).ceil() * paso;
  return (min: min, max: max == min ? min + paso : max, paso: paso);
}

class _PintorCurva extends CustomPainter {
  _PintorCurva({required this.puntos, required this.media, required this.progreso, required this.elegido});

  final List<TimeSeriesPoint> puntos;
  final double? media;
  final double progreso;
  final int? elegido;

  @override
  void paint(Canvas canvas, Size size) {
    final g = _Geometria(size.width, size.height);
    final n = puntos.length;
    final valores = [for (final p in puntos) p.score];
    final esc = _escala(
      [...valores, if (media != null) media!].reduce(math.min),
      [...valores, if (media != null) media!].reduce(math.max),
    );
    double y(double v) => g.abajo - (v - esc.min) / (esc.max - esc.min) * (g.abajo - g.arriba);

    // Rejilla: rayas de un pelo, sólidas, con su valor a la izquierda (números alineados).
    final rejilla = Paint()
      ..color = kLineaSeda
      ..strokeWidth = 1;
    for (var v = esc.min; v <= esc.max + 0.1; v += esc.paso) {
      final yy = y(v).roundToDouble() + 0.5;
      canvas.drawLine(Offset(g.izquierda, yy), Offset(g.derecha, yy), rejilla);
      _texto(canvas, numeroEs(v.round()), Offset(g.izquierda - 6, yy), alinear: _Alineado.derechaCentro, tam: 10.5);
    }

    // Fechas: la primera y la última.
    if (n > 1) {
      _texto(canvas, fechaCorta(puntos.first.date), Offset(g.izquierda, size.height - 2), alinear: _Alineado.izquierdaAbajo);
      _texto(canvas, fechaCorta(puntos.last.date), Offset(g.derecha, size.height - 2), alinear: _Alineado.derechaAbajo);
    }

    final pts = [for (var i = 0; i < n; i++) Offset(g.xDe(i, n), y(valores[i]))];
    final hasta = g.izquierda + g.anchoUtil * progreso;

    // La media: una raya fina con su etiqueta, para leer cada punto contra ella.
    if (media != null) {
      final ym = y(media!);
      canvas.drawLine(
        Offset(g.izquierda, ym),
        Offset(g.derecha, ym),
        Paint()
          ..color = kTextoSecundarioTablero.withValues(alpha: 0.55)
          ..strokeWidth = 1,
      );
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, n > 1 ? hasta + 6 : size.width, size.height));
    if (n > 1) {
      final linea = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (var i = 1; i < n; i++) {
        // Una curva suave entre puntos (sin pasarse de los valores).
        final a = pts[i - 1];
        final b = pts[i];
        final mx = (a.dx + b.dx) / 2;
        linea.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
      }
      final velo = Path.from(linea)
        ..lineTo(pts.last.dx, g.abajo)
        ..lineTo(pts.first.dx, g.abajo)
        ..close();
      canvas.drawPath(
        velo,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, g.arriba),
            Offset(0, g.abajo),
            [kAcentoProfundoSeda.withValues(alpha: 0.16), kAcentoProfundoSeda.withValues(alpha: 0.0)],
          ),
      );
      canvas.drawPath(
        linea,
        Paint()
          ..color = kAcentoProfundoSeda
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.restore();

    // La etiqueta de la media, encima de todo y sobre su propio trocito de superficie: la curva pasa
    // por detrás sin taparla.
    if (media != null) {
      _texto(canvas, 'media ${numeroEs(media!.round())}', Offset(g.izquierda + 4, y(media!)), alinear: _Alineado.izquierdaCentro, tam: 10.5, fondo: true);
    }

    // El último punto, con su valor: es el que cuenta la historia.
    if (progreso >= 0.98 || n == 1) {
      _punto(canvas, pts.last, kAcentoProfundoSeda);
      if (elegido == null) {
        _texto(canvas, numeroEs(valores.last.round()), pts.last + const Offset(0, -10),
            alinear: _Alineado.derechaAbajo, tam: 11.5, fuerte: true);
      }
    }

    // El señalado: su raya vertical y su punto.
    if (elegido != null) {
      final p = pts[elegido!];
      canvas.drawLine(
        Offset(p.dx, g.arriba - 6),
        Offset(p.dx, g.abajo),
        Paint()
          ..color = kTintaSeda.withValues(alpha: 0.35)
          ..strokeWidth = 1,
      );
      _punto(canvas, p, kAcentoProfundoSeda);
    }
  }

  /// Un punto de 9 con un anillo de 2 del color de la superficie, para que se lea sobre la línea.
  void _punto(Canvas canvas, Offset c, Color color) {
    canvas.drawCircle(c, 6.5, Paint()..color = kSuperficieSeda);
    canvas.drawCircle(c, 4.5, Paint()..color = color);
  }

  void _texto(Canvas canvas, String s, Offset en,
      {required _Alineado alinear, double tam = 11, bool fuerte = false, bool fondo = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: 'Lexend',
          fontSize: tam,
          color: fuerte ? kTintaSeda : kTextoSecundarioTablero,
          fontWeight: fuerte ? FontWeight.w600 : FontWeight.w400,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final o = switch (alinear) {
      _Alineado.derechaCentro => Offset(en.dx - tp.width, en.dy - tp.height / 2),
      _Alineado.izquierdaCentro => Offset(en.dx + 6, en.dy - tp.height / 2),
      _Alineado.izquierdaAbajo => Offset(en.dx, en.dy - tp.height),
      _Alineado.derechaAbajo => Offset(en.dx - tp.width, en.dy - tp.height),
    };
    if (fondo) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 6, o.dy - 2, tp.width + 12, tp.height + 4), const Radius.circular(8)),
        Paint()..color = kSuperficieSeda,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 6, o.dy - 2, tp.width + 12, tp.height + 4), const Radius.circular(8)),
        Paint()
          ..color = kLineaSeda
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    tp.paint(canvas, o);
  }

  @override
  bool shouldRepaint(_PintorCurva old) =>
      old.progreso != progreso || old.elegido != elegido || old.media != media || !identical(old.puntos, puntos);
}

enum _Alineado { derechaCentro, izquierdaCentro, izquierdaAbajo, derechaAbajo }

/// La lectura del daily señalado: la puntuación delante (es lo que se busca) y luego la fecha y el
/// tiempo por pregunta.
class _Lectura extends StatelessWidget {
  const _Lectura({required this.punto, required this.x, required this.ancho});

  final TimeSeriesPoint punto;
  final double x;
  final double ancho;

  @override
  Widget build(BuildContext context) {
    const anchoCaja = 132.0;
    final izquierda = (x - anchoCaja / 2).clamp(0.0, ancho - anchoCaja);
    return Positioned(
      left: izquierda,
      top: -46,
      width: anchoCaja,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
          decoration: BoxDecoration(
            color: kSuperficieSeda,
            borderRadius: BorderRadius.circular(12),
            boxShadow: sombraSeda(1.6),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('${numeroEs(punto.score.round())} puntos',
                style: const TextStyle(color: kTintaSeda, fontSize: 13.5, fontWeight: FontWeight.w600)),
            Text('${fechaCorta(punto.date)} · ${punto.avgTime.round()} s/preg.',
                style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 11.5)),
          ]),
        ),
      ),
    );
  }
}

// =============================================================================
// Tira de actividad
// =============================================================================

/// Los últimos 30 días, uno por barrita: vacía si no entraste, coral claro si entraste y coral
/// oscuro si hiciste el daily. Una sola escala de color, de claro a oscuro.
class TiraActividad extends StatelessWidget {
  const TiraActividad({super.key, required this.dias});

  final List<HeatDay> dias;

  static Color colorDe(int nivel) => switch (nivel) {
        >= 2 => kDailyTablero,
        1 => kEntrasteTablero,
        _ => kNadaTablero,
      };

  /// Los 30 últimos, en orden (el servidor manda 30; si mandara más, se ven solo los últimos).
  static List<HeatDay> ultimos(List<HeatDay> dias) {
    final orden = [...dias]..sort((a, b) => a.date.compareTo(b.date));
    return orden.length <= 30 ? orden : orden.sublist(orden.length - 30);
  }

  @override
  Widget build(BuildContext context) {
    final orden = ultimos(dias);
    final dur = duracionTablero(context, 900);
    return SizedBox(
      height: 34,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, d) in orden.indexed) ...[
          if (i > 0) const SizedBox(width: 3),
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              // Suben una detrás de otra, de izquierda a derecha.
              duration: dur,
              curve: Interval((i / orden.length) * 0.55, 0.45 + (i / orden.length) * 0.55, curve: Curves.easeOutBack),
              builder: (context, t, _) => Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  heightFactor: (d.level > 0 ? 1.0 : 0.55) * t.clamp(0.0, 1.1),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: colorDe(d.level), borderRadius: BorderRadius.circular(3)),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

// =============================================================================
// Barra partida y medidores
// =============================================================================

/// Una parte de un reparto.
class ParteReparto {
  const ParteReparto(this.valor, this.color);

  final num valor;
  final Color color;
}

/// Un todo partido en sus partes: una barra fina de 8, puntas redondas, 2 de hueco entre partes y
/// sin texto (las cifras van en la leyenda de debajo). Al cambiar, las partes se mueven a su sitio.
class BarraReparto extends StatelessWidget {
  const BarraReparto({super.key, required this.partes, this.alto = 8});

  final List<ParteReparto> partes;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final total = partes.fold<num>(0, (a, p) => a + p.valor);
    final fracciones = [for (final p in partes) total <= 0 ? 0.0 : p.valor / total];
    final visibles = [for (var i = 0; i < partes.length; i++) if (fracciones[i] > 0) i];
    return SizedBox(
      height: alto,
      child: LayoutBuilder(builder: (context, c) {
        final util = c.maxWidth - math.max(0, visibles.length - 1) * 2.0;
        // Cada parte crece desde cero al aparecer y, al cambiar de periodo, va de su ancho al nuevo:
        // la suma nunca pasa del ancho, así que no se sale nada.
        return Row(children: [
          for (final (k, i) in visibles.indexed) ...[
            if (k > 0) const SizedBox(width: 2),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fracciones[i]),
              duration: duracionTablero(context, 900),
              curve: kCurvaSeda,
              builder: (context, v, _) => Container(
                width: util * v,
                decoration: BoxDecoration(color: partes[i].color, borderRadius: BorderRadius.circular(alto / 2)),
              ),
            ),
          ],
        ]);
      }),
    );
  }
}

/// Una fila de medidor: nombre (y debajo, el detalle) con su cifra a la derecha y, abajo, la barra
/// sobre su pista (un tono más claro del mismo color). Si se puede tocar, lleva su flecha.
class FilaMedidor extends StatelessWidget {
  const FilaMedidor({
    super.key,
    required this.nombre,
    required this.fraccion,
    required this.cifra,
    required this.color,
    required this.pista,
    this.detalle,
    this.delante,
    this.alTocar,
    this.orden = 0,
  });

  final String nombre;
  final String? detalle;
  final double fraccion;
  final String cifra;
  final Color color;
  final Color pista;

  /// Algo antes del nombre (el puesto de un punto débil).
  final Widget? delante;
  final VoidCallback? alTocar;

  /// Para que las barras de una lista entren una detrás de otra.
  final int orden;

  @override
  Widget build(BuildContext context) {
    final cuerpo = Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(children: [
        if (delante != null) ...[delante!, const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(nombre,
                      maxLines: 2,
                      style: const TextStyle(color: kTintaSeda, fontSize: 14, fontWeight: FontWeight.w500, height: 1.3)),
                  if (detalle != null)
                    Text(detalle!,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12)),
                ]),
              ),
              const SizedBox(width: 12),
              Text(cifra,
                  style: const TextStyle(
                    color: kTintaSeda,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  )),
              if (alTocar != null) ...[
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right_rounded, size: 20, color: kGrisClaroSeda),
              ],
            ]),
            const SizedBox(height: 8),
            _Medidor(fraccion: fraccion, color: color, pista: pista, orden: orden),
          ]),
        ),
      ]),
    );
    if (alTocar == null) return cuerpo;
    return Pulsable(escala: 0.98, onTap: alTocar, child: cuerpo);
  }
}

class _Medidor extends StatelessWidget {
  const _Medidor({required this.fraccion, required this.color, required this.pista, required this.orden});

  final double fraccion;
  final Color color;
  final Color pista;
  final int orden;

  @override
  Widget build(BuildContext context) {
    final f = fraccion.clamp(0.0, 1.0);
    final retraso = (orden * 0.06).clamp(0.0, 0.4);
    return SizedBox(
      height: 6,
      child: DecoratedBox(
        decoration: BoxDecoration(color: pista, borderRadius: BorderRadius.circular(3)),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: f),
          duration: duracionTablero(context, 900),
          curve: Interval(retraso, 1, curve: kCurvaSeda),
          builder: (context, v, _) => Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: v,
              child: DecoratedBox(
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La leyenda de un reparto en columnas iguales: la muestra y el nombre arriba, la cifra debajo.
class LeyendaReparto extends StatelessWidget {
  const LeyendaReparto({super.key, required this.partes});

  final List<({Color color, String nombre, String cifra})> partes;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final p in partes)
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              MuestraLeyenda(color: p.color, nombre: p.nombre),
              const SizedBox(height: 3),
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Text(p.cifra,
                    style: const TextStyle(color: kTintaSeda, fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
      ]);
}

/// Una muestra de color con su nombre y su cifra, para las leyendas.
class MuestraLeyenda extends StatelessWidget {
  const MuestraLeyenda({super.key, required this.color, required this.nombre, this.cifra});

  final Color color;
  final String nombre;
  final String? cifra;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(nombre, style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12)),
        if (cifra != null) ...[
          const SizedBox(width: 5),
          Text(cifra!,
              style: const TextStyle(
                color: kTintaSeda,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              )),
        ],
      ]);
}
