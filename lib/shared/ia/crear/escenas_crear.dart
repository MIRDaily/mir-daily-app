// Escenas animadas de las opciones de «Crear con IA». Puerto de la web: src/components/ia/crear/Escenas.tsx
// y las animaciones a-* de crearIA.css. Cada escena se pinta en el segundo `t` de su animación, sobre
// el mismo lienzo de 170×74 que el SVG de la web; con `t` grande se ve el fotograma final.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../sticker/sticker.dart';
import 'kit_crear.dart';

/// Avance de 0 a 1 de una animación que empieza en `retardo` y dura `dur` segundos.
double avance(double t, double retardo, double dur) => ((t - retardo) / dur).clamp(0.0, 1.0);

/// Curva con rebote (cubic-bezier(.3, 1.6, .5, 1) de la web).
double rebote(double x) => Curves.easeOutBack.transform(x);

void pintarTexto(Canvas c, String s, Offset base, {double size = 7, FontWeight peso = FontWeight.w700, Color color = kInk, double opacidad = 1, TextAlign align = TextAlign.left, double? ancho}) {
  if (opacidad <= 0) return;
  final tp = TextPainter(
    text: TextSpan(text: s, style: TextStyle(fontSize: size, fontWeight: peso, color: color.withValues(alpha: color.a * opacidad), height: 1, fontFamily: 'Lexend')),
    textDirection: TextDirection.ltr,
    textAlign: align,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: ancho ?? double.infinity);
  final b = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  final dx = align == TextAlign.center ? -tp.width / 2 : 0.0;
  tp.paint(c, Offset(base.dx + dx, base.dy - b));
}

/// Escala `pinta` desde `origen` (0 = nada, 1 = tamaño real), con su opacidad.
void conEscala(Canvas c, double escala, Offset origen, void Function() pinta) {
  if (escala <= 0) return;
  c.save();
  c.translate(origen.dx, origen.dy);
  c.scale(escala);
  c.translate(-origen.dx, -origen.dy);
  pinta();
  c.restore();
}

/// Un trazo que se va dibujando (stroke-dasharray).
void trazoParcial(Canvas c, Path p, double fraccion, Paint paint) {
  if (fraccion <= 0) return;
  for (final m in p.computeMetrics()) {
    c.drawPath(m.extractPath(0, m.length * fraccion), paint);
  }
}

abstract class _Escena extends CustomPainter {
  final double t;
  const _Escena(this.t);

  void pintar(Canvas c);

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / 170, size.height / 74);
    canvas.save();
    canvas.translate((size.width - 170 * k) / 2, (size.height - 74 * k) / 2);
    canvas.scale(k);
    pintar(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Escena old) => old.t != t;
}

// ---- Mapa: el nodo raíz, tres ramas que se dibujan y sus hojas -----------------------------------

class EscenaMapa extends StatelessWidget {
  final bool rico;
  final double t;
  final HerramientaIa herramienta;
  const EscenaMapa({super.key, required this.rico, required this.t, this.herramienta = HerramientaIa.mapa});

  @override
  Widget build(BuildContext context) => SizedBox(width: 170, height: 74, child: CustomPaint(painter: _PintorMapa(rico, t, TemaCrear.de(herramienta))));
}

class _PintorMapa extends _Escena {
  final bool rico;
  final TemaCrear tema;
  const _PintorMapa(this.rico, double t, this.tema) : super(t);

  static const _ricas = [
    ['Clínica: lumbalgia', 'HLA-B27 en el 90 %'],
    ['RM: edema óseo', 'Rx: sindesmofitos'],
    ['AINE a dosis plenas', 'Anti-TNF si fracasan'],
  ];
  static const _simples = [['Clínica'], ['RM'], ['AINE']];

  @override
  void pintar(Canvas c) {
    final borde = Paint()
      ..color = kInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final hojas = rico ? _ricas : _simples;
    for (var i = 0; i < 3; i++) {
      final y = 6.0 + i * 22;
      final rama = Path()
        ..moveTo(44, 37)
        ..cubicTo(56, 37, 54, y + 8, 66, y + 8);
      trazoParcial(c, rama, Curves.easeOut.transform(avance(t, 0.35 + i * 0.4, 0.55)), Paint()
        ..color = tema.accD
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6);
      final pop = avance(t, 0.65 + i * 0.4, 0.45);
      conEscala(c, rebote(pop), Offset(66, y + (rico ? 9.5 : 7.5)), () {
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(66, y, rico ? 98 : 46, rico ? 19 : 15), const Radius.circular(5));
        c.drawRRect(r, Paint()..color = Colors.white);
        c.drawRRect(r, borde);
        pintarTexto(c, hojas[i][0], Offset(71, y + (rico ? 8 : 10)), size: rico ? 6.5 : 7);
      });
      if (rico) {
        pintarTexto(c, hojas[i][1], Offset(71, y + 16), size: 6, peso: FontWeight.w500, color: kMuted, opacidad: avance(t, 1.9 + i * 0.3, 0.4));
      }
    }
    conEscala(c, rebote(avance(t, 0, 0.45)), const Offset(4, 37), () {
      final r = RRect.fromRectAndRadius(const Rect.fromLTWH(4, 29, 40, 16), const Radius.circular(6));
      c.drawRRect(r, Paint()..color = tema.acc);
      c.drawRRect(r, borde);
      pintarTexto(c, 'Esquema', const Offset(9, 40), size: 6.5, peso: FontWeight.w900, color: Colors.white);
    });
  }
}

// ---- Flashcards: caen `n` tarjetas y la de arriba se «gira» de la pregunta a la respuesta ------------

class EscenaMonton extends StatelessWidget {
  final int n;
  final double t;
  const EscenaMonton({super.key, required this.n, required this.t});

  @override
  Widget build(BuildContext context) => SizedBox(width: 170, height: 74, child: CustomPaint(painter: _PintorMonton(n, t, TemaCrear.de(HerramientaIa.flashcards))));
}

class _PintorMonton extends _Escena {
  final int n;
  final TemaCrear tema;
  const _PintorMonton(this.n, double t, this.tema) : super(t);

  @override
  void pintar(Canvas c) {
    final borde = Paint()
      ..color = kInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    double rad(double g) => g * math.pi / 180;
    void rotarEn(double grados, Offset o, void Function() f) {
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(rad(grados));
      c.translate(-o.dx, -o.dy);
      f();
      c.restore();
    }

    for (var i = 0; i < n; i++) {
      rotarEn((i - (n - 1) / 2) * 3, const Offset(85, 46), () {
        final x = 56.0 + i * 2;
        final y = 36.0 - i * 4;
        final p = avance(t, i * 0.22, 0.5);
        if (p <= 0) return;
        final e = Curves.easeOutBack.transform(p);
        final centro = Offset(x + 29, y + 17);
        c.save();
        c.translate(60 * (1 - e), -46 * (1 - e));
        c.translate(centro.dx, centro.dy);
        c.rotate(rad(28 * (1 - e)));
        c.translate(-centro.dx, -centro.dy);
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, 58, 34), const Radius.circular(6));
        final op = p.clamp(0.0, 1.0);
        c.drawRRect(r, Paint()..color = Colors.white.withValues(alpha: op));
        c.drawRRect(r, borde..color = kInk.withValues(alpha: op));
        c.restore();
      });
    }

    final x = 56.0 + (n - 1) * 2;
    final y = 36.0 - (n - 1) * 4;
    final t0 = n * 0.22 + 0.5;
    rotarEn(((n - 1) / 2) * 3, const Offset(85, 46), () {
      // Pregunta: aparece y se va (a-fadeout).
      final fuera = 1 - avance(t, t0 + 0.6, 0.25);
      final dentro = avance(t, t0, 0.4);
      final op = fuera * dentro;
      if (op > 0) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 6, y + 6, 22, 4), const Radius.circular(2)), Paint()..color = tema.acc.withValues(alpha: op));
        pintarTexto(c, '?', Offset(x + 24, y + 25), size: 13, peso: FontWeight.w900, opacidad: op);
      }
      // Respuesta.
      final a1 = avance(t, t0 + 0.8, 0.4);
      final a2 = avance(t, t0 + 0.95, 0.4);
      if (a1 > 0) c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 8, y + 12, 36, 4), const Radius.circular(2)), Paint()..color = kInk.withValues(alpha: a1));
      if (a2 > 0) c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 8, y + 20, 26, 4), const Radius.circular(2)), Paint()..color = const Color(0xFFC9D1D8).withValues(alpha: a2));
    });
  }
}

// ---- Fondo de puntos (la caja de la generación) ----------------------------------------------------

class FondoPuntos extends CustomPainter {
  const FondoPuntos();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0x2E7D8A96);
    for (var y = 1.0; y < size.height; y += 16) {
      for (var x = 1.0; x < size.width; x += 16) {
        canvas.drawCircle(Offset(x, y), 1, p);
      }
    }
  }

  @override
  bool shouldRepaint(FondoPuntos old) => false;
}

/// Rayas diagonales que avanzan (la barra de progreso, .cia-rayas).
class PintorRayas extends CustomPainter {
  final double fase; // 0-1
  final Color a;
  final Color b;
  const PintorRayas(this.fase, this.a, this.b);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = a);
    final p = Paint()..color = b;
    const paso = 20.0;
    final desplaza = fase * paso;
    for (var x = -size.height - paso + desplaza; x < size.width + size.height; x += paso) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + 10, size.height)
        ..lineTo(x + 10 + size.height, 0)
        ..lineTo(x + size.height, 0)
        ..close();
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(PintorRayas old) => old.fase != fase || old.a != a;
}
