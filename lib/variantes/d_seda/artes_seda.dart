import 'dart:math' as math;

import 'package:flutter/material.dart';

// Las ilustraciones animadas de las herramientas que en el Studio de siempre solo tenían icono
// (Mapas, Resúmenes, Biblioteca y Minijuegos). Son de la misma familia que las cuatro que ya existían
// (`studio_card_art.dart`: los mazos que rotan, la flashcard que se voltea, el abanico del examen y
// el monitor del ECG): tinta, coral y blanco, dibujadas a mano y animadas solas en bucle, con un tramo
// de reposo para que el dibujo se lea quieto.
//
// Cada una repinta enganchada a su controlador (no reconstruye widgets por fotograma), va en su
// `RepaintBoundary` y respeta «reducir animaciones»: entonces se queda en su fotograma más claro.
// Con la página fuera de la vista, el `TickerMode` del armazón las para.

const Color _tinta = Color(0xFF2C3E50);
const Color _coral = Color(0xFFE8A598);
const Color _coralOscuro = Color(0xFFD68C7F);
const Color _gris = Color(0xFFDCD6D2);
const Color _verde = Color(0xFF8BA888);

/// Base común: un controlador en bucle y un pintor enganchado a él.
abstract class _ArteAnimado extends StatefulWidget {
  const _ArteAnimado({super.key, required this.size});

  final double size;
  Duration get duracion;

  /// El fotograma que se enseña con las animaciones reducidas.
  double get quieto;
  CustomPainter pintor(Animation<double> t);

  @override
  State<_ArteAnimado> createState() => _ArteAnimadoState();
}

class _ArteAnimadoState extends State<_ArteAnimado> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duracion);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = widget.quieto;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(size: Size.square(widget.size), painter: widget.pintor(_c)),
      );
}

double _tramo(double t, double desde, double hasta) => ((t - desde) / (hasta - desde)).clamp(0.0, 1.0);

Paint _trazo(double s, {Color color = _tinta, double grosor = 0.045}) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = s * grosor
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _relleno(Color c) => Paint()..color = c;

// =============================================================================
// Mapas mentales: del nodo central brotan tres ramas, y en su punta, sus nodos.
// =============================================================================

class ArteMapas extends _ArteAnimado {
  const ArteMapas({super.key, super.size = 50});

  @override
  Duration get duracion => const Duration(milliseconds: 3400);

  @override
  double get quieto => 0.6;

  @override
  CustomPainter pintor(Animation<double> t) => _MapasPainter(t);
}

class _MapasPainter extends CustomPainter {
  _MapasPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final v = t.value;
    // Crece (0–0,5), se queda (0,5–0,82) y se recoge (0,82–1).
    final recoge = Curves.easeIn.transform(_tramo(v, 0.82, 1));
    final centro = Offset(s * 0.24, s * 0.5);
    final hojas = [Offset(s * 0.80, s * 0.18), Offset(s * 0.84, s * 0.5), Offset(s * 0.80, s * 0.82)];
    final colores = [_coral, Colors.white, _coralOscuro];

    for (var i = 0; i < 3; i++) {
      final crece = Curves.easeOutCubic.transform(_tramo(v, 0.05 + i * 0.1, 0.32 + i * 0.1));
      if (crece <= 0) continue;
      final rama = Path()
        ..moveTo(centro.dx + s * 0.1, centro.dy)
        ..cubicTo(centro.dx + s * 0.32, centro.dy, hojas[i].dx - s * 0.3, hojas[i].dy, hojas[i].dx - s * 0.1, hojas[i].dy);
      final metrica = rama.computeMetrics().first;
      final parcial = metrica.extractPath(0, metrica.length * crece);
      canvas.drawPath(parcial, _trazo(s, grosor: 0.04)..color = _tinta.withValues(alpha: 1 - recoge));

      // El nodo salta al llegar la rama.
      final salto = Curves.elasticOut.transform(_tramo(v, 0.26 + i * 0.1, 0.5 + i * 0.1));
      if (salto <= 0) continue;
      final r = Rect.fromCenter(center: hojas[i], width: s * 0.22 * salto * (1 - recoge), height: s * 0.16 * salto * (1 - recoge));
      final rr = RRect.fromRectAndRadius(r, Radius.circular(s * 0.05));
      canvas.drawRRect(rr, _relleno(colores[i]));
      canvas.drawRRect(rr, _trazo(s, grosor: 0.04));
    }

    // El nodo central, con un latido suave.
    final latido = 1 + 0.06 * math.sin(v * math.pi * 2);
    final c = RRect.fromRectAndRadius(
      Rect.fromCenter(center: centro, width: s * 0.3 * latido, height: s * 0.22 * latido),
      Radius.circular(s * 0.07),
    );
    canvas.drawRRect(c, _relleno(Colors.white));
    canvas.drawRRect(c, _trazo(s));
    canvas.drawLine(Offset(centro.dx - s * 0.07, centro.dy), Offset(centro.dx + s * 0.07, centro.dy), _trazo(s, grosor: 0.035));
  }

  @override
  bool shouldRepaint(covariant _MapasPainter old) => false;
}

// =============================================================================
// Resúmenes: un párrafo con datos tapados; un hueco se destapa y se vuelve a tapar.
// =============================================================================

class ArteResumenes extends _ArteAnimado {
  const ArteResumenes({super.key, super.size = 50});

  @override
  Duration get duracion => const Duration(milliseconds: 3600);

  @override
  double get quieto => 0.35;

  @override
  CustomPainter pintor(Animation<double> t) => _ResumenesPainter(t);
}

class _ResumenesPainter extends CustomPainter {
  _ResumenesPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final v = t.value;
    // La hoja, un pelo inclinada.
    canvas.save();
    canvas.translate(s / 2, s / 2);
    canvas.rotate(-0.05);
    canvas.translate(-s / 2, -s / 2);
    final hoja = RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.1, s * 0.1, s * 0.8, s * 0.8), Radius.circular(s * 0.1));
    canvas.drawRRect(hoja, _relleno(Colors.white));
    canvas.drawRRect(hoja, _trazo(s));

    // Cuatro líneas de texto; en dos de ellas, un dato tapado.
    final lineas = [0.30, 0.44, 0.58, 0.72];
    final anchos = [0.58, 0.48, 0.6, 0.38];
    for (var i = 0; i < 4; i++) {
      final y = s * lineas[i];
      canvas.drawLine(Offset(s * 0.22, y), Offset(s * (0.22 + anchos[i]), y), _trazo(s, color: _gris, grosor: 0.05));
    }

    // Dos huecos que se destapan por turnos: el primero en la primera mitad, el segundo en la otra.
    void hueco(Rect r, double destapa) {
      // Debajo, el dato (en tinta).
      canvas.drawLine(r.centerLeft.translate(s * 0.02, 0), r.centerRight.translate(-s * 0.02, 0), _trazo(s, grosor: 0.05));
      // Encima, la tapa coral, que se levanta hacia arriba y se desvanece.
      final d = Curves.easeOutBack.transform(destapa);
      final tapa = RRect.fromRectAndRadius(r.shift(Offset(0, -s * 0.1 * d)), Radius.circular(s * 0.04));
      canvas.drawRRect(tapa, _relleno(_coral.withValues(alpha: (1 - destapa * 0.85).clamp(0.0, 1.0))));
    }

    double ciclo(double a, double b) =>
        _tramo(v, a, a + 0.12) * (1 - _tramo(v, b, b + 0.12)); // sube, se queda, baja
    hueco(Rect.fromLTWH(s * 0.40, s * 0.40, s * 0.26, s * 0.08), ciclo(0.08, 0.36));
    hueco(Rect.fromLTWH(s * 0.26, s * 0.54, s * 0.3, s * 0.08), ciclo(0.56, 0.84));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ResumenesPainter old) => false;
}

// =============================================================================
// Biblioteca: lomos en una balda; uno se inclina hacia fuera y vuelve a su sitio.
// =============================================================================

class ArteBiblioteca extends _ArteAnimado {
  const ArteBiblioteca({super.key, super.size = 50});

  @override
  Duration get duracion => const Duration(milliseconds: 3200);

  @override
  double get quieto => 0.4;

  @override
  CustomPainter pintor(Animation<double> t) => _BibliotecaPainter(t);
}

class _BibliotecaPainter extends CustomPainter {
  _BibliotecaPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final v = t.value;
    final balda = s * 0.84;
    // Sale (0,1–0,4), se queda, vuelve con un rebote (0,62–0,9).
    final sale = Curves.easeOutCubic.transform(_tramo(v, 0.1, 0.4));
    final vuelve = Curves.elasticOut.transform(_tramo(v, 0.62, 1));
    final fuera = sale * (1 - vuelve);

    final libros = [
      (x: 0.12, ancho: 0.15, alto: 0.56, color: Colors.white),
      (x: 0.28, ancho: 0.17, alto: 0.66, color: _coral),
      (x: 0.46, ancho: 0.13, alto: 0.50, color: _gris),
      (x: 0.60, ancho: 0.16, alto: 0.62, color: Colors.white),
    ];
    void libro(int i) {
      final l = libros[i];
      final r = Rect.fromLTWH(s * l.x, balda - s * l.alto, s * l.ancho, s * l.alto);
      canvas.save();
      if (i == 1) {
        // Sale hacia arriba de la balda, como cuando se tira de un libro, con un giro leve.
        canvas.translate(0, -s * 0.2 * fuera);
        canvas.translate(r.center.dx, r.bottom);
        canvas.rotate(0.12 * fuera);
        canvas.translate(-r.center.dx, -r.bottom);
      }
      final rr = RRect.fromRectAndRadius(r, Radius.circular(s * 0.03));
      canvas.drawRRect(rr, _relleno(l.color));
      canvas.drawRRect(rr, _trazo(s, grosor: 0.04));
      // Las dos bandas del lomo.
      for (final f in [0.2, 0.78]) {
        final y = r.top + r.height * f;
        canvas.drawLine(Offset(r.left + s * 0.03, y), Offset(r.right - s * 0.03, y), _trazo(s, grosor: 0.03));
      }
      canvas.restore();
    }

    // El que sale se pinta el último, por encima de sus vecinos.
    for (final i in [0, 2, 3, 1]) {
      libro(i);
    }
    // El último, apoyado en diagonal contra los demás.
    canvas.save();
    canvas.translate(s * 0.9, balda);
    canvas.rotate(0.3);
    final ultimo = RRect.fromRectAndRadius(Rect.fromLTWH(-s * 0.14, -s * 0.5, s * 0.14, s * 0.5), Radius.circular(s * 0.03));
    canvas.drawRRect(ultimo, _relleno(_coralOscuro));
    canvas.drawRRect(ultimo, _trazo(s, grosor: 0.04));
    canvas.restore();
    // La balda.
    canvas.drawLine(Offset(s * 0.06, balda), Offset(s * 0.94, balda), _trazo(s, grosor: 0.055));
  }

  @override
  bool shouldRepaint(covariant _BibliotecaPainter old) => false;
}

// =============================================================================
// Minijuegos: una carta se desliza a un lado (como en GramSwipe) y la siguiente sube.
// =============================================================================

class ArteMinijuegos extends _ArteAnimado {
  const ArteMinijuegos({super.key, super.size = 50});

  @override
  Duration get duracion => const Duration(milliseconds: 4000);

  @override
  double get quieto => 0.0;

  @override
  CustomPainter pintor(Animation<double> t) => _MinijuegosPainter(t);
}

class _MinijuegosPainter extends CustomPainter {
  _MinijuegosPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  void _carta(Canvas canvas, double s, {required Offset centro, required double giro, required double escala, required double opacidad, int? marca}) {
    canvas.save();
    canvas.translate(centro.dx, centro.dy);
    canvas.rotate(giro);
    canvas.scale(escala);
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s * 0.5, height: s * 0.66), Radius.circular(s * 0.07));
    canvas.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: opacidad));
    canvas.drawRRect(r, _relleno(Colors.white));
    canvas.drawRRect(r, _trazo(s));
    // Una «bacteria» en la carta (lo que se clasifica en GramSwipe).
    canvas.drawOval(Rect.fromCenter(center: Offset(0, -s * 0.06), width: s * 0.26, height: s * 0.14), _relleno(_coral));
    canvas.drawOval(Rect.fromCenter(center: Offset(0, -s * 0.06), width: s * 0.26, height: s * 0.14), _trazo(s, grosor: 0.035));
    canvas.drawLine(Offset(-s * 0.12, s * 0.15), Offset(s * 0.12, s * 0.15), _trazo(s, color: _gris, grosor: 0.045));
    if (marca != null) {
      // El sello del lado elegido: ✓ verde a la derecha, ✕ coral a la izquierda.
      final p = _trazo(s, color: marca > 0 ? _verde : _coralOscuro, grosor: 0.06);
      if (marca > 0) {
        canvas.drawPath(
          Path()
            ..moveTo(-s * 0.1, -s * 0.2)
            ..lineTo(-s * 0.03, -s * 0.13)
            ..lineTo(s * 0.11, -s * 0.27),
          p,
        );
      } else {
        canvas.drawLine(Offset(-s * 0.08, -s * 0.26), Offset(s * 0.08, -s * 0.12), p);
        canvas.drawLine(Offset(s * 0.08, -s * 0.26), Offset(-s * 0.08, -s * 0.12), p);
      }
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final v = t.value;
    // Dos golpes por ciclo: a la derecha y luego a la izquierda.
    final mitad = v < 0.5 ? 0 : 1;
    final u = (v % 0.5) / 0.5;
    final lado = mitad == 0 ? 1.0 : -1.0;
    final desliza = Curves.easeInCubic.transform(_tramo(u, 0.35, 0.75));
    final sube = Curves.easeOutBack.transform(_tramo(u, 0.6, 1));
    final centro = Offset(s * 0.5, s * 0.52);

    // La de debajo sube a su sitio mientras la de arriba se va.
    _carta(canvas, s,
        centro: centro.translate(0, s * 0.05 * (1 - sube)), giro: 0.06 * (1 - sube), escala: 0.88 + 0.12 * sube, opacidad: 0.7 + 0.3 * sube);
    if (desliza < 1) {
      final marca = _tramo(u, 0.15, 0.35) > 0 ? (lado > 0 ? 1 : -1) : null;
      _carta(canvas, s,
          centro: centro.translate(lado * s * 0.6 * desliza, -s * 0.04 * desliza),
          giro: lado * (0.04 + 0.5 * desliza) * _tramo(u, 0.1, 1),
          escala: 1,
          opacidad: 1 - desliza,
          marca: marca);
    }
  }

  @override
  bool shouldRepaint(covariant _MinijuegosPainter old) => false;
}
