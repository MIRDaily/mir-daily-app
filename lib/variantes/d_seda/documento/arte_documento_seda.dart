// La ilustración de «Del documento a…» (solo la D): una hoja de la que salen, una detrás de otra, una
// rama de mapa (coral), una tarjeta (azul) y un párrafo con hueco (verde), los colores de cada
// herramienta. Mientras se lee el archivo, una banda de luz recorre los renglones.
// Y `SiHayIaSeda`, que solo enseña su hijo si la IA está disponible para la cuenta.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/ia_service.dart';
import '../../../shared/ia/crear/escenas_crear.dart' show avance, rebote;
import '../../../shared/ia/crear/kit_crear.dart' show HerramientaIa, TemaCrear, sinMovimiento;
import '../../../shared/sticker/sticker.dart' show kInk;
import '../tema_seda.dart';

class ArteDocumentoSeda extends StatefulWidget {
  /// Leyendo el archivo: la banda de luz en vez de las piezas que salen.
  final bool leyendo;

  /// Con el trazo de tinta de las pegatinas (el Studio con pegatina).
  final bool tinta;

  const ArteDocumentoSeda({super.key, this.leyendo = false, this.tinta = false});

  @override
  State<ArteDocumentoSeda> createState() => _ArteDocumentoSedaState();
}

class _ArteDocumentoSedaState extends State<ArteDocumentoSeda> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (sinMovimiento(context)) {
      _c.value = 0.62; // un fotograma con las tres piezas fuera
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
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _PintorArte(_c.value, widget.leyendo, widget.tinta), size: Size.infinite),
        ),
      );
}

class _PintorArte extends CustomPainter {
  final double v; // 0-1 del ciclo
  final bool leyendo;
  final bool tinta;
  _PintorArte(this.v, this.leyendo, this.tinta);

  static const double w = 150;
  static const double h = 130;

  @override
  void paint(Canvas c, Size size) {
    final k = math.min(size.width / w, size.height / h);
    c.save();
    c.translate((size.width - w * k) / 2, (size.height - h * k) / 2);
    c.scale(k);

    // La hoja, que flota un pelo.
    final flota = leyendo ? 0.0 : math.sin(v * 2 * math.pi) * 2;
    final hoja = RRect.fromRectAndRadius(Rect.fromLTWH(28, 14 + flota, 72, 98), const Radius.circular(12));
    if (!tinta) {
      c.drawRRect(hoja.shift(const Offset(0, 6)), Paint()
        ..color = const Color(0x22000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    }
    c.drawRRect(hoja, Paint()..color = Colors.white);
    c.drawRRect(hoja, Paint()
      ..color = tinta ? kInk : kLineaSeda
      ..style = PaintingStyle.stroke
      ..strokeWidth = tinta ? 1.8 : 1.5);
    // Esquina doblada.
    final dobla = Path()
      ..moveTo(86, 14 + flota)
      ..lineTo(100, 28 + flota)
      ..lineTo(86, 28 + flota)
      ..close();
    c.drawPath(dobla, Paint()..color = kAcentoSuaveSeda);

    // Renglones (los leídos, más oscuros).
    const anchos = [44.0, 50.0, 36.0, 48.0, 40.0, 30.0];
    final banda = leyendo ? (v * 2 % 1) : -1.0;
    for (var i = 0; i < anchos.length; i++) {
      final y = 38.0 + i * 11 + flota;
      final leido = leyendo && (y - 30) / 66 < banda;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(38, y, anchos[i], 4.5), const Radius.circular(2.3)),
          Paint()..color = leido ? const Color(0xFFD3C7C2) : const Color(0xFFEDE5E1));
    }
    if (leyendo) {
      final y = 30 + banda * 70;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(32, y, 64, 12), const Radius.circular(4)), Paint()..color = kAcentoSeda.withValues(alpha: 0.32));
      c.restore();
      return;
    }

    // Las tres piezas: salen de la hoja con rebote, se quedan y se van al final del ciclo.
    final t = v * 3.6; // segundos
    final fuera = 1 - avance(t, 3.1, 0.4);
    const destinos = [Offset(122, 34), Offset(128, 70), Offset(118, 104)];
    final temas = [TemaCrear.de(HerramientaIa.mapa), TemaCrear.de(HerramientaIa.flashcards), TemaCrear.de(HerramientaIa.resumen)];
    for (var i = 0; i < 3; i++) {
      final p = avance(t, 0.3 + i * 0.5, 0.6);
      if (p <= 0 || fuera <= 0) continue;
      final e = rebote(p);
      final o = Offset.lerp(const Offset(86, 62), destinos[i], Curves.easeOutCubic.transform(p))!;
      c.save();
      c.translate(o.dx, o.dy);
      c.scale(0.4 + 0.6 * e * fuera);
      c.rotate((i - 1) * 0.12 * (1 - p) + (i - 1) * 0.06);
      final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 30, height: 26), const Radius.circular(8));
      final op = fuera.clamp(0.0, 1.0);
      c.drawRRect(r, Paint()..color = temas[i].acc.withValues(alpha: op));
      if (tinta) {
        c.drawRRect(r, Paint()
          ..color = kInk.withValues(alpha: op)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
      }
      final blanco = Paint()..color = Colors.white.withValues(alpha: op);
      switch (i) {
        case 0: // una rama: un nodo y dos hojas
          final linea = Paint()
            ..color = Colors.white.withValues(alpha: op)
            ..strokeWidth = 1.6
            ..style = PaintingStyle.stroke;
          c.drawLine(const Offset(-6, 0), const Offset(4, -6), linea);
          c.drawLine(const Offset(-6, 0), const Offset(4, 6), linea);
          c.drawCircle(const Offset(-7, 0), 3, blanco);
          c.drawCircle(const Offset(6, -6), 2.4, blanco);
          c.drawCircle(const Offset(6, 6), 2.4, blanco);
        case 1: // una tarjeta con su «?»
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-9, -7, 18, 14), const Radius.circular(3)), blanco);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -3, 10, 2.4), const Radius.circular(1.2)), Paint()..color = temas[i].acc.withValues(alpha: op));
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, 1.5, 7, 2.4), const Radius.circular(1.2)), Paint()..color = temas[i].acc.withValues(alpha: op * 0.6));
        default: // un renglón con un hueco
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-10, -5, 8, 3), const Radius.circular(1.5)), blanco);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, -6.5, 10, 6), const Radius.circular(3)), Paint()
            ..color = Colors.white.withValues(alpha: op)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-10, 2, 20, 3), const Radius.circular(1.5)), blanco);
      }
      c.restore();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_PintorArte old) => old.v != v || old.leyendo != leyendo || old.tinta != tinta;
}

/// Enseña su hijo solo si la IA (de mapas, flashcards o resúmenes) está disponible para la cuenta. Se
/// pregunta una vez por ejecución de la app: el permiso lo valida igualmente el servidor al generar.
class SiHayIaSeda extends StatefulWidget {
  final Widget child;
  const SiHayIaSeda({super.key, required this.child});

  /// Lo sabido en esta ejecución (null = aún no se sabe). Los tests lo ponen a mano.
  static bool? disponible;

  @override
  State<SiHayIaSeda> createState() => _SiHayIaSedaState();
}

class _SiHayIaSedaState extends State<SiHayIaSeda> {
  @override
  void initState() {
    super.initState();
    if (SiHayIaSeda.disponible == null) _preguntar();
  }

  Future<void> _preguntar() async {
    IaService ia;
    try {
      ia = context.read<IaService>();
    } on ProviderNotFoundException {
      return;
    }
    final r = await Future.wait([ia.estado(IaArea.mapas), ia.estado(IaArea.flashcards), ia.estado(IaArea.resumenes)]);
    if (!mounted) return;
    setState(() => SiHayIaSeda.disponible = r.any((e) => e != null));
  }

  @override
  Widget build(BuildContext context) => AnimatedSize(
        duration: const Duration(milliseconds: 420),
        curve: kCurvaSeda,
        alignment: Alignment.topCenter,
        child: SiHayIaSeda.disponible == true ? widget.child : const SizedBox(width: double.infinity),
      );
}
