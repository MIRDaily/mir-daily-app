import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'catalogo_musica.dart';

/// Arte de portada generativo: cada álbum se pinta con formas sencillas en
/// vez de cargar una imagen. Pesa cero bytes y sale nítido a cualquier
/// tamaño, también en la etiqueta del disco girando en perspectiva.
class PortadaPainter extends CustomPainter {
  const PortadaPainter(this.album, {this.conTexto = true});

  final AlbumMusica album;
  final bool conTexto;

  @override
  void paint(Canvas canvas, Size size) => pintarPortada(canvas, size, album, conTexto: conTexto);

  @override
  bool shouldRepaint(PortadaPainter old) => old.album.id != album.id || old.conTexto != conTexto;
}

/// Pinta la portada de [album] en un cuadrado de [size].
void pintarPortada(Canvas canvas, Size size, AlbumMusica album, {bool conTexto = true}) {
  final s = size.shortestSide;
  final p = album.paleta;
  final r = Offset.zero & Size(s, s);
  canvas.save();
  canvas.clipRect(r);
  switch (album.arte) {
    case ArtePortada.marca:
      _marca(canvas, s, p);
    case ArtePortada.atardecer:
      _atardecer(canvas, s, p);
    case ArtePortada.cinta:
      _cinta(canvas, s, p);
    case ArtePortada.ondas:
      _ondas(canvas, s, p);
    case ArtePortada.estatica:
      _estatica(canvas, s, p);
    case ArtePortada.seda:
      _seda(canvas, s, p);
  }
  if (conTexto) {
    final tp = TextPainter(
      text: TextSpan(
        text: album.titulo.toUpperCase(),
        style: TextStyle(
          fontFamily: 'Lexend',
          fontSize: s * 0.105,
          fontWeight: FontWeight.w800,
          letterSpacing: s * 0.012,
          color: p.tinta,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: s * 0.84);
    tp.paint(canvas, Offset(s * 0.08, s * 0.86 - tp.height));
  }
  canvas.restore();
}

void _marca(Canvas c, double s, PaletaPortada p) {
  c.drawRect(Rect.fromLTWH(0, 0, s, s), Paint()..color = p.fondo);
  // Sol de papel con la sombra dura del kit.
  final centro = Offset(s * 0.6, s * 0.4);
  c.drawCircle(centro + Offset(s * 0.03, s * 0.03), s * 0.25, Paint()..color = p.tinta);
  c.drawCircle(centro, s * 0.25, Paint()..color = p.a);
  // Puntos de trama en la esquina.
  final punto = Paint()..color = p.b;
  for (var y = 0; y < 5; y++) {
    for (var x = 0; x < 5; x++) {
      c.drawCircle(Offset(s * (0.1 + x * 0.06), s * (0.1 + y * 0.06)), s * 0.012 * (1 + (4 - x - y) * 0.1).clamp(0.4, 1.6), punto);
    }
  }
  // Dos franjas abajo.
  c.drawRect(Rect.fromLTWH(0, s * 0.9, s, s * 0.1), Paint()..color = p.b);
}

void _atardecer(Canvas c, double s, PaletaPortada p) {
  c.drawRect(
    Rect.fromLTWH(0, 0, s, s),
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, s),
        [p.fondo, p.b, p.a],
        const [0, 0.62, 1],
      ),
  );
  // Sol retro con cortes horizontales.
  final sol = Offset(s * 0.5, s * 0.5);
  final rs = s * 0.24;
  c.save();
  final cortes = Path()..addRect(Rect.fromLTWH(0, 0, s, s));
  for (var i = 0; i < 4; i++) {
    final y = sol.dy + rs * (0.15 + i * 0.22);
    cortes.addRect(Rect.fromLTWH(0, y, s, s * (0.012 + i * 0.008)));
  }
  cortes.fillType = PathFillType.evenOdd;
  c.clipPath(cortes);
  c.drawCircle(sol, rs, Paint()..color = const Color(0xFFFFE29A));
  c.restore();
  // Colinas.
  final colina = Path()
    ..moveTo(0, s * 0.72)
    ..quadraticBezierTo(s * 0.3, s * 0.6, s * 0.55, s * 0.7)
    ..quadraticBezierTo(s * 0.8, s * 0.79, s, s * 0.66)
    ..lineTo(s, s)
    ..lineTo(0, s)
    ..close();
  c.drawPath(colina, Paint()..color = Color.lerp(p.fondo, Colors.black, 0.35)!);
}

void _cinta(Canvas c, double s, PaletaPortada p) {
  c.drawRect(Rect.fromLTWH(0, 0, s, s), Paint()..color = p.fondo);
  // Franjas diagonales de colores cálidos.
  final colores = [p.a, Color.lerp(p.a, p.b, 0.5)!, p.b, const Color(0xFFE9B44C)];
  c.save();
  c.translate(s * 0.5, s * 0.42);
  c.rotate(-math.pi / 7);
  for (var i = 0; i < colores.length; i++) {
    c.drawRect(
      Rect.fromLTWH(-s, (i - 2) * s * 0.075, s * 2, s * 0.07),
      Paint()..color = colores[i],
    );
  }
  c.restore();
  // Casete a trazo.
  final t = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = s * 0.018
    ..color = p.tinta;
  final cas = RRect.fromRectAndRadius(
    Rect.fromLTWH(s * 0.5, s * 0.46, s * 0.38, s * 0.22),
    Radius.circular(s * 0.03),
  );
  c.drawRRect(cas, Paint()..color = p.fondo);
  c.drawRRect(cas, t);
  c.drawCircle(Offset(s * 0.6, s * 0.555), s * 0.033, t);
  c.drawCircle(Offset(s * 0.78, s * 0.555), s * 0.033, t);
  c.drawLine(Offset(s * 0.57, s * 0.63), Offset(s * 0.81, s * 0.63), t);
}

void _ondas(Canvas c, double s, PaletaPortada p) {
  c.drawRect(Rect.fromLTWH(0, 0, s, s), Paint()..color = p.fondo);
  final estrella = Paint()..color = p.b.withValues(alpha: 0.7);
  final r = math.Random(3);
  for (var i = 0; i < 22; i++) {
    c.drawCircle(Offset(r.nextDouble() * s, r.nextDouble() * s * 0.55), s * (0.004 + r.nextDouble() * 0.006), estrella);
  }
  final centro = Offset(s * 0.5, s * 1.02);
  for (var i = 0; i < 7; i++) {
    c.drawCircle(
      centro,
      s * (0.12 + i * 0.1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.03
        ..color = Color.lerp(p.b, p.a, i / 6)!.withValues(alpha: 1 - i * 0.12),
    );
  }
  c.drawCircle(Offset(s * 0.74, s * 0.24), s * 0.07, Paint()..color = p.b);
}

void _estatica(Canvas c, double s, PaletaPortada p) {
  c.drawRect(Rect.fromLTWH(0, 0, s, s), Paint()..color = p.fondo);
  // Rejilla de puntos de tamaño aleatorio: el «ruido».
  final r = math.Random(11);
  final punto = Paint()..color = p.tinta.withValues(alpha: 0.75);
  const n = 14;
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final k = r.nextDouble();
      if (k < 0.15) continue;
      c.drawCircle(
        Offset(s * (x + 0.5) / n, s * (y + 0.5) / n * 0.7),
        s * 0.026 * k,
        punto,
      );
    }
  }
  // Los tres colores del ruido, de grave a agudo.
  final colores = [p.a, p.b, Colors.white];
  for (var i = 0; i < 3; i++) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * (0.08 + i * 0.29), s * 0.72 - s * 0.012, s * 0.25, s * 0.03),
      Radius.circular(s * 0.015),
    );
    c.drawRRect(rect, Paint()..color = colores[i]);
    c.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.008
        ..color = p.tinta,
    );
  }
}

/// El disco de la variante Seda: el papel con la aurora coral de su pantalla
/// de carga y unos hilos de seda que ondean de lado a lado.
void _seda(Canvas c, double s, PaletaPortada p) {
  c.drawRect(Rect.fromLTWH(0, 0, s, s), Paint()..color = p.fondo);
  void mancha(Offset o, double r, Color color, double alfa) {
    c.drawCircle(
      o,
      r,
      Paint()..shader = ui.Gradient.radial(o, r, [color.withValues(alpha: alfa), color.withValues(alpha: 0)]),
    );
  }

  mancha(Offset(s * 0.2, s * 0.18), s * 0.8, p.a, 0.62);
  mancha(Offset(s * 0.92, s * 0.52), s * 0.62, p.b, 0.42);
  mancha(Offset(s * 0.32, s * 0.98), s * 0.7, const Color(0xFFF3C7A8), 0.7);
  // Los hilos: curvas suaves, del más grueso y oscuro al más fino y claro.
  for (var i = 0; i < 5; i++) {
    final y = s * (0.3 + i * 0.07);
    final hilo = Path()
      ..moveTo(-s * 0.05, y + s * 0.09)
      ..cubicTo(s * 0.3, y - s * 0.13, s * 0.62, y + s * 0.2, s * 1.05, y - s * 0.03);
    c.drawPath(
      hilo,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * (0.016 - i * 0.0022)
        ..color = Color.lerp(p.b, Colors.white, i / 5)!.withValues(alpha: 0.95 - i * 0.12),
    );
  }
  // El brillo del halo del logo, arriba a la derecha.
  final brillo = Offset(s * 0.74, s * 0.22);
  c.drawCircle(
    brillo,
    s * 0.13,
    Paint()..shader = ui.Gradient.radial(brillo, s * 0.13, [Colors.white.withValues(alpha: 0.9), Colors.white.withValues(alpha: 0)]),
  );
  c.drawCircle(brillo, s * 0.035, Paint()..color = Colors.white);
}

/// La etiqueta central del disco: la portada recortada en círculo con el
/// agujero del eje. Se graba una vez por álbum y luego se reutiliza en cada
/// fotograma.
ui.Picture grabarEtiqueta(AlbumMusica album, {double tam = 200}) {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  final r = tam / 2;
  c.translate(-r, -r);
  c.save();
  c.clipPath(Path()..addOval(Rect.fromLTWH(0, 0, tam, tam)));
  pintarPortada(c, Size(tam, tam), album, conTexto: false);
  c.restore();
  // Aro fino y nombre en arco corto sobre la etiqueta.
  c.drawCircle(
    Offset(r, r),
    r * 0.98,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = tam * 0.02
      ..color = album.paleta.tinta.withValues(alpha: 0.35),
  );
  final tp = TextPainter(
    text: TextSpan(
      text: album.titulo.toUpperCase(),
      style: TextStyle(
        fontFamily: 'Lexend',
        fontSize: tam * 0.1,
        fontWeight: FontWeight.w800,
        letterSpacing: tam * 0.01,
        color: album.paleta.tinta,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout(maxWidth: tam * 0.7);
  tp.paint(c, Offset(r - tp.width / 2, r + tam * 0.16));
  c.drawCircle(Offset(r, r), tam * 0.05, Paint()..color = const Color(0xFF1A1A1A));
  return rec.endRecording();
}
