// Las animaciones en bucle de las dos tarjetas de Electros en la D · Seda. Ocupan el hueco que le
// sobra a cada tarjeta entre su frase y sus botones; si no hay sitio (un móvil bajo), no se pintan,
// así que nunca empujan nada ni hacen falta para que la pantalla quepa.
//
// Los trazos son de verdad: un latido del ritmo sinusal del Explorador, en cada derivación.
//  - Academia (APRENDE): una plumilla traza un latido de la II y, al pasar por cada onda, la marca y
//    le pone nombre: P, QRS y T.
//  - Explorador (PRACTICA): el latido pasa por las 12 derivaciones, una tras otra, y una píldora
//    marca debajo en cuál está.
// Con «reducir movimiento» se quedan quietas en un fotograma que se entiende solo.

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../core/models/ecg_core.dart';
import '../../core/models/ecg_patrones.dart';
import '../../shared/sticker/sticker.dart';
import 'explorador/explorador_ecg_screen.dart' show sintesisDe;

/* ════════════════════════════════════════════════════════════════════════
   Los latidos
═══════════════════════════════════════════════════════════════════════════ */

/// Un latido de cada derivación del ritmo sinusal, de 0,30 s antes de la R a 0,50 s después: la
/// línea de base en cero y un suavizado mínimo (el ruido muscular, a este tamaño, temblaba).
class _Latidos {
  static const double antes = 0.30;
  static const double despues = 0.50;
  static const double ventana = antes + despues;

  /// Muestras de cada derivación, en mV, repartidas a lo ancho de [ventana].
  static final Map<String, List<double>> porDerivacion = _sacar();

  static Map<String, List<double>> _sacar() {
    final s = sintesisDe(patronesEcg.firstWhere((p) => p.id == 'sinus'));
    final r = s.latidos.firstWhere((t) => t > 1.5, orElse: () => s.dur / 2);
    final i0 = ((r - antes) * s.fs).round();
    final n = (ventana * s.fs).round();
    const paso = 2; // 250 puntos por latido: de sobra para lo que mide
    final out = <String, List<double>>{};
    for (final d in ordenDerivaciones) {
      final buf = s.derivaciones[d]!;
      double suave(int i) {
        var suma = 0.0;
        var c = 0;
        for (var j = -4; j <= 4; j++) {
          final k = i + j;
          if (k >= 0 && k < buf.length) {
            suma += buf[k];
            c++;
          }
        }
        return c == 0 ? 0 : suma / c;
      }

      final crudo = [for (var k = 0; k <= n; k += paso) suave(i0 + k)];
      // La línea de base, una recta entre el principio y el final (los dos son isoeléctricos).
      double media(Iterable<double> v) => v.fold(0.0, (a, b) => a + b) / v.length;
      final a = media(crudo.take(8));
      final b = media(crudo.skip(crudo.length - 8));
      final ultimo = crudo.length - 1;
      out[d] = [for (var k = 0; k <= ultimo; k++) crudo[k] - (a + (b - a) * k / ultimo)];
    }
    return out;
  }

  /// Dónde cae el pico de cada onda de la II, como fracción de la ventana (0..1).
  static final ({double p, double r, double t}) ondasII = () {
    final v = porDerivacion['II']!;
    int pico(double desde, double hasta) {
      final i0 = (desde / ventana * (v.length - 1)).round();
      final i1 = (hasta / ventana * (v.length - 1)).round();
      var mejor = i0;
      for (var i = i0; i <= i1; i++) {
        if (v[i] > v[mejor]) mejor = i;
      }
      return mejor;
    }

    double f(int i) => i / (v.length - 1);
    return (
      p: f(pico(antes - 0.28, antes - 0.07)),
      r: f(pico(antes - 0.04, antes + 0.04)),
      t: f(pico(antes + 0.12, antes + 0.48)),
    );
  }();
}

// Las dos llenan el hueco que se les da (`size: Size.infinite`) sin pedir alto propio: su alto
// intrínseco es cero, así que no cuentan al decidir si la pantalla cabe.

/// El paso de la animación: se mueve en bucle salvo con «reducir movimiento», que la deja quieta en
/// [quieto] (un fotograma que se entiende sin moverse).
mixin _BucleSeda<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  Duration get periodo;
  double get quieto;

  late final AnimationController bucle = AnimationController(vsync: this, duration: periodo);
  bool? _sinMovimiento;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sin = MediaQuery.disableAnimationsOf(context);
    if (sin == _sinMovimiento) return;
    _sinMovimiento = sin;
    if (sin) {
      bucle
        ..stop()
        ..value = quieto;
    } else {
      bucle.repeat();
    }
  }

  @override
  void dispose() {
    bucle.dispose();
    super.dispose();
  }
}

/// Lo mínimo que tiene que medir el hueco para que se pinten. Por debajo, no hay animación.
const double huecoMinimoAnimaciones = 44;

/// El aire que se deja arriba y abajo dentro del hueco (que toca la frase y los botones): menos
/// cuanto más justo va.
double _margen(double alto) => alto >= 64 ? 12 : 6;

double _tramo(double t, double desde, double hasta) => ((t - desde) / (hasta - desde)).clamp(0.0, 1.0);

TextPainter _texto(String s, TextStyle estilo) =>
    TextPainter(text: TextSpan(text: s, style: estilo), textDirection: TextDirection.ltr)..layout();

/* ════════════════════════════════════════════════════════════════════════
   Academia: P, QRS y T
═══════════════════════════════════════════════════════════════════════════ */

/// Una plumilla traza un latido de la II y, al pasar por cada onda, la sombrea y le pone nombre.
class LeccionOndas extends StatefulWidget {
  const LeccionOndas({super.key, required this.color});

  final Color color;

  @override
  State<LeccionOndas> createState() => _LeccionOndasState();
}

class _LeccionOndasState extends State<LeccionOndas> with SingleTickerProviderStateMixin, _BucleSeda {
  @override
  Duration get periodo => const Duration(milliseconds: 4800);

  @override
  double get quieto => 0.6; // el latido entero, con sus tres nombres

  @override
  Widget build(BuildContext context) {
    final familia = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(size: Size.infinite, painter: _PintorLeccion(bucle, widget.color, familia)),
      ),
    );
  }
}

class _PintorLeccion extends CustomPainter {
  _PintorLeccion(this.anim, this.color, this.familia) : super(repaint: anim);

  final Animation<double> anim;
  final Color color;
  final String? familia;

  // El bucle, en segundos: traza, se queda a la vista, se desvanece y vuelve a empezar.
  static const double _periodo = 4.8;
  static const double _traza = 2.4;
  static const double _desvanece = 4.1;
  static const double _vacio = 4.6;

  late final Map<String, TextPainter> _nombres = {
    for (final n in const ['P', 'QRS', 'T'])
      n: _texto(n, TextStyle(fontFamily: familia, fontSize: 9.5, fontWeight: FontWeight.w900, color: kInk, letterSpacing: 0.4)),
  };

  @override
  void paint(Canvas canvas, Size size) {
    // Con aire arriba y abajo: el hueco toca la frase y los botones.
    final alto = math.min(size.height - _margen(size.height), 120.0);
    // Por debajo de 52 px, la versión justa: los nombres más pegados al trazo.
    if (size.height < huecoMinimoAnimaciones || size.width < 180) return;
    final t = anim.value * _periodo;
    final alfa = 1 - _tramo(t, _desvanece, _vacio);
    if (alfa <= 0) return;

    final arriba = (size.height - alto) / 2;
    final y0 = arriba + (alto < 52 ? 20 : 24); // por encima, los nombres
    final y1 = arriba + alto - 6;
    final ancho = size.width;
    final anchoLatido = (alto * 2.6).clamp(150.0, ancho * 0.7);
    final x0 = (ancho - anchoLatido) / 2;

    final v = _Latidos.porDerivacion['II']!;
    final maxV = v.reduce(math.max);
    final minV = v.reduce(math.min);
    final escala = (y1 - y0) / (maxV - minV);
    final base = y0 + maxV * escala;
    double xDe(double f) => x0 + f * anchoLatido;

    // El trazo hasta donde ha llegado la plumilla: plano hasta el latido, el latido y plano después.
    final pluma = ancho * Curves.easeInOutSine.transform(_tramo(t, 0, _traza));
    final camino = Path()..moveTo(0, base);
    var yPluma = base;
    if (pluma <= x0) {
      camino.lineTo(pluma, base);
    } else {
      camino.lineTo(x0, base);
      var acabado = true;
      for (var i = 0; i < v.length; i++) {
        final x = xDe(i / (v.length - 1));
        final y = base - v[i] * escala;
        if (x > pluma) {
          acabado = false;
          break;
        }
        camino.lineTo(x, y);
        yPluma = y;
      }
      if (acabado) {
        camino.lineTo(pluma, base);
        yPluma = base;
      }
    }

    // Los nombres: cada onda se sombrea y se rotula cuando la plumilla pasa por su pico.
    final ondas = _Latidos.ondasII;
    final marcas = [
      ('P', ondas.p, 0.07),
      ('QRS', ondas.r, 0.06),
      ('T', ondas.t, 0.12),
    ];
    for (final (nombre, f, media) in marcas) {
      final x = xDe(f);
      final llega = _tramo(pluma, x, x + 26);
      if (llega <= 0) continue;
      final a = alfa * llega;
      final banda = Rect.fromLTRB(xDe(f - media), y0 - 2, xDe(f + media), y1 + 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(banda, const Radius.circular(6)),
        Paint()..color = color.withValues(alpha: 0.16 * a),
      );
      final tp = _nombres[nombre]!;
      final escalaNombre = lerpDouble(0.6, 1, Curves.easeOutBack.transform(llega))!;
      final caja = Rect.fromCenter(
        center: Offset(x, arriba + 10),
        width: tp.width + 12,
        height: tp.height + 4,
      );
      canvas.save();
      canvas.translate(caja.center.dx, caja.center.dy);
      canvas.scale(escalaNombre);
      canvas.translate(-caja.center.dx, -caja.center.dy);
      final pildora = RRect.fromRectAndRadius(caja, const Radius.circular(99));
      canvas.drawRRect(pildora, Paint()..color = Color.lerp(Colors.white, color, 0.28)!.withValues(alpha: a));
      canvas.drawRRect(
        pildora,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = kInk.withValues(alpha: a),
      );
      canvas.saveLayer(caja.inflate(2), Paint()..color = Colors.white.withValues(alpha: a));
      tp.paint(canvas, Offset(caja.center.dx - tp.width / 2, caja.center.dy - tp.height / 2));
      canvas.restore();
      canvas.restore();
    }

    // El trazo, que se funde en los dos bordes de la tarjeta.
    canvas.drawPath(
      camino,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [kInk.withValues(alpha: 0), kInk.withValues(alpha: alfa), kInk.withValues(alpha: alfa), kInk.withValues(alpha: 0)],
          stops: const [0, 0.14, 0.86, 1],
        ).createShader(Offset.zero & size),
    );

    // La plumilla, mientras traza.
    final cabeza = 1 - _tramo(t, _traza, _traza + 0.3);
    if (cabeza > 0 && pluma > 0) {
      final c = Offset(pluma, yPluma);
      canvas.drawCircle(c, 7, Paint()..color = color.withValues(alpha: 0.28 * cabeza));
      canvas.drawCircle(c, 3.2, Paint()..color = color.withValues(alpha: cabeza));
    }
  }

  @override
  bool shouldRepaint(_PintorLeccion old) => old.color != color || old.familia != familia;
}

/* ════════════════════════════════════════════════════════════════════════
   Explorador: las 12 derivaciones
═══════════════════════════════════════════════════════════════════════════ */

/// El latido pasa por las 12 derivaciones, una tras otra (se ve cómo cambia: aVR al revés, la R que
/// crece de V1 a V6), y debajo una píldora marca en cuál está, como la lente de la isla.
class LecturaDoceDerivaciones extends StatefulWidget {
  const LecturaDoceDerivaciones({super.key, required this.color});

  final Color color;

  @override
  State<LecturaDoceDerivaciones> createState() => _LecturaDoceDerivacionesState();
}

class _LecturaDoceDerivacionesState extends State<LecturaDoceDerivaciones>
    with SingleTickerProviderStateMixin, _BucleSeda {
  @override
  Duration get periodo => Duration(milliseconds: (_PintorDoce._porDerivacion * 1000 * 12).round());

  @override
  double get quieto => (1 + 0.8) / 12; // la II, ya asentada

  @override
  Widget build(BuildContext context) {
    final familia = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(size: Size.infinite, painter: _PintorDoce(bucle, widget.color, familia)),
      ),
    );
  }
}

class _PintorDoce extends CustomPainter {
  _PintorDoce(this.anim, this.color, this.familia) : super(repaint: anim);

  final Animation<double> anim;
  final Color color;
  final String? familia;

  /// Segundos en cada derivación, y lo que tarda en pasar de una a la siguiente.
  static const double _porDerivacion = 0.9;
  static const double _cambio = 0.4;

  /// Lo más alto y lo más hondo entre las 12: una sola escala, como en el papel, para que se vea
  /// cuánto cambia el latido de una a otra.
  static final double _maxArriba =
      _Latidos.porDerivacion.values.expand((v) => v).fold(0.0, (m, v) => math.max(m, v));
  static final double _maxAbajo =
      _Latidos.porDerivacion.values.expand((v) => v).fold(0.0, (m, v) => math.max(m, -v));

  TextPainter _nombre(String d, Color c, FontWeight peso) =>
      _texto(d, TextStyle(fontFamily: familia, fontSize: 8.5, fontWeight: peso, color: c, letterSpacing: 0.2));
  late final List<TextPainter> _nombres = [for (final d in ordenDerivaciones) _nombre(d, kMuted, FontWeight.w800)];
  late final List<TextPainter> _nombresSobrePildora = [
    for (final d in ordenDerivaciones) _nombre(d, Colors.white, FontWeight.w900),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Con aire arriba y abajo: el hueco toca la frase y los botones.
    final alto = math.min(size.height - _margen(size.height), 120.0);
    if (size.height < huecoMinimoAnimaciones || size.width < 220) return;
    final arriba = (size.height - alto) / 2;
    final ancho = size.width;
    const altoFila = 16.0;
    final y0 = arriba + 2;
    final y1 = arriba + alto - altoFila - (alto < 52 ? 5 : 8);
    final escala = (y1 - y0) / (_maxArriba + _maxAbajo);
    final base = y0 + _maxArriba * escala;
    final anchoLatido = (alto * 2.6).clamp(150.0, ancho * 0.7);
    final x0 = (ancho - anchoLatido) / 2;

    // En qué derivación está y cuánto lleva de la transición desde la anterior.
    final t = anim.value * 12;
    final actual = t.floor() % 12;
    final previa = (actual + 11) % 12;
    final paso = Curves.easeInOutCubic.transform(_tramo(t - t.floor(), 0, _cambio / _porDerivacion));

    // El latido, que se transforma de la derivación anterior a esta.
    final a = _Latidos.porDerivacion[ordenDerivaciones[previa]]!;
    final b = _Latidos.porDerivacion[ordenDerivaciones[actual]]!;
    final camino = Path()
      ..moveTo(0, base)
      ..lineTo(x0, base);
    for (var k = 0; k < b.length; k++) {
      camino.lineTo(x0 + anchoLatido * k / (b.length - 1), base - lerpDouble(a[k], b[k], paso)! * escala);
    }
    camino.lineTo(ancho, base);
    canvas.drawPath(
      camino,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [kInk.withValues(alpha: 0), kInk, kInk, kInk.withValues(alpha: 0)],
          stops: const [0, 0.14, 0.86, 1],
        ).createShader(Offset.zero & size),
    );

    // La fila de las 12, con la píldora que viaja a la de ahora. Lo que queda bajo la píldora se
    // escribe en blanco, así que el nombre cambia de color a medida que pasa por encima.
    final celda = ancho / 12;
    double centro(int i) => celda * (i + 0.5);
    final yFila = arriba + alto - altoFila;
    for (var i = 0; i < 12; i++) {
      final tp = _nombres[i];
      tp.paint(canvas, Offset(centro(i) - tp.width / 2, yFila + (altoFila - tp.height) / 2));
    }
    final pildora = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(lerpDouble(centro(previa), centro(actual), paso)!, yFila + altoFila / 2),
        width: math.max(celda - 2, _nombres.fold(0.0, (m, tp) => math.max(m, tp.width)) + 8),
        height: altoFila,
      ),
      const Radius.circular(99),
    );
    canvas.drawRRect(pildora, Paint()..color = color);
    canvas.drawRRect(
      pildora,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = kInk,
    );
    canvas.save();
    canvas.clipRRect(pildora);
    for (var i = 0; i < 12; i++) {
      final tp = _nombresSobrePildora[i];
      tp.paint(canvas, Offset(centro(i) - tp.width / 2, yFila + (altoFila - tp.height) / 2));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PintorDoce old) => old.color != color || old.familia != familia;
}
