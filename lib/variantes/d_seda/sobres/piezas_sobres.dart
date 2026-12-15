import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../tema_seda.dart';

// Piezas comunes de los sobres semanales de la D: la cabecera, las pastillas, la forma del sobre y
// el arrastre que gana al deslizamiento de las páginas.

/// El tamaño del sobre (apaisado, como el de unos resultados de laboratorio) para un ancho de
/// pantalla. Los dos semanales lo comparten.
Size tamanoSobre(double anchoPantalla) {
  final w = math.min(300.0, anchoPantalla - 64);
  return Size(w, w * 0.66);
}

/// Hasta dónde baja la solapa de arriba, en proporción al alto del sobre.
const double puntaSolapa = 0.56;

/// «SOBRE SEMANAL», el nombre y, debajo, lo que haga falta (las pastillas).
class CabeceraSobre extends StatelessWidget {
  const CabeceraSobre({super.key, required this.titulo, required this.pastillas});

  final String titulo;
  final List<Widget> pastillas;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        const Text(
          'SOBRE SEMANAL',
          style: TextStyle(color: kAcentoProfundoSeda, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.6),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            titulo,
            maxLines: 1,
            style: const TextStyle(color: kTintaSeda, fontSize: 27, fontWeight: FontWeight.w600, letterSpacing: -0.9),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: pastillas),
      ]);
}

/// Una pastilla de dato: plana (no se pulsa), con su icono.
class PastillaSobre extends StatelessWidget {
  const PastillaSobre({super.key, required this.texto, this.icono, this.coral = false});

  final String texto;
  final IconData? icono;
  final bool coral;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
        decoration: BoxDecoration(
          color: coral ? kAcentoSuaveSeda : kSuperficieSeda,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: coral ? kAcentoSeda.withValues(alpha: 0.5) : kLineaSeda),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icono != null) ...[
            Icon(icono, size: 14, color: coral ? kAcentoProfundoSeda : kGrisSeda),
            const SizedBox(width: 5),
          ],
          Text(
            texto,
            style: TextStyle(
              color: coral ? kAcentoProfundoSeda : kTintaSeda,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ]),
      );
}

/// Un arrastre que se queda el gesto en cuanto el dedo toca: las páginas (las secciones, a los
/// lados, y los sobres, arriba y abajo) ya no pueden quitárselo. Solo para zonas pequeñas que se
/// agarran a propósito, como la etiqueta del sobre de Pruebas.
///
/// Con [zona], solo los toques que caen dentro (en coordenadas del detector); los demás ni los mira
/// y siguen siendo de las páginas.
class ArrastreInmediato extends PanGestureRecognizer {
  ArrastreInmediato({super.debugOwner, this.zona});

  final bool Function(Offset local)? zona;

  @override
  bool isPointerAllowed(PointerEvent event) {
    final z = zona;
    if (z != null && !z(event.localPosition)) return false;
    return super.isPointerAllowed(event);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }

  @override
  String get debugDescription => 'arrastre inmediato';
}

/// La forma del sobre visto por detrás: el fondo (que se ve al abrir), los tres pliegues que forman
/// el bolsillo (izquierda, derecha y abajo) y la solapa de arriba, cada uno en su capa.
abstract final class FormaSobre {
  static Path bolsillo(Size s) {
    final centro = Offset(s.width / 2, s.height * 0.58);
    return Path()
      ..moveTo(0, s.height * 0.06)
      ..lineTo(centro.dx, centro.dy)
      ..lineTo(s.width, s.height * 0.06)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
  }

  static Path solapa(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width / 2, s.height * puntaSolapa)
    ..close();
}

/// Pinta el bolsillo del sobre: el papel, las costuras de los pliegues y, si se da, un dibujo
/// propio encima (la rejilla del papel de electro, el impreso del laboratorio).
class PintorBolsillo extends CustomPainter {
  PintorBolsillo({required this.papel, required this.sombraPliegue, this.encima});

  final List<Color> papel;
  final Color sombraPliegue;
  final void Function(Canvas canvas, Size size)? encima;

  @override
  void paint(Canvas canvas, Size size) {
    final bolsillo = FormaSobre.bolsillo(size);
    final rr = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12));
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawPath(
      bolsillo,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: papel)
            .createShader(Offset.zero & size),
    );
    if (encima != null) {
      canvas.save();
      canvas.clipPath(bolsillo);
      encima!(canvas, size);
      canvas.restore();
    }
    // Los pliegues de los lados, un pelo más oscuros que el de abajo: la luz viene de arriba.
    final centro = Offset(size.width / 2, size.height * 0.58);
    final izquierda = Path()
      ..moveTo(0, size.height * 0.06)
      ..lineTo(centro.dx, centro.dy)
      ..lineTo(0, size.height)
      ..close();
    final derecha = Path()
      ..moveTo(size.width, size.height * 0.06)
      ..lineTo(centro.dx, centro.dy)
      ..lineTo(size.width, size.height)
      ..close();
    final tinte = Paint()..color = sombraPliegue.withValues(alpha: 0.05);
    canvas.drawPath(izquierda, tinte);
    canvas.drawPath(derecha, tinte);
    // Las costuras.
    final costura = Paint()
      ..color = sombraPliegue.withValues(alpha: 0.18)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, size.height), centro, costura);
    canvas.drawLine(Offset(size.width, size.height), centro, costura);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PintorBolsillo old) => false;
}

/// La solapa de arriba. Al abrirse gira sobre el borde de arriba; pasada la mitad se le ve la cara
/// de dentro.
class PintorSolapa extends CustomPainter {
  PintorSolapa({required this.papel, required this.dentro, required this.sombraPliegue, required this.vuelta, this.encima});

  final List<Color> papel;
  final Color dentro;
  final Color sombraPliegue;

  /// Un dibujo propio en la cara de fuera (la rejilla del papel de electro).
  final void Function(Canvas canvas, Size size)? encima;

  /// Cuánto ha girado (0 cerrada, 1 abierta del todo).
  final double vuelta;

  @override
  void paint(Canvas canvas, Size size) {
    final solapa = FormaSobre.solapa(size);
    final deDentro = vuelta > 0.5;
    if (!deDentro) {
      // La sombra que deja sobre el bolsillo, más corta según se levanta.
      canvas.drawShadow(solapa.shift(Offset(0, 2 * (1 - vuelta * 2))), sombraPliegue.withValues(alpha: 0.5), 3, false);
    }
    canvas.drawPath(
      solapa,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: deDentro ? [dentro, Color.lerp(dentro, Colors.white, 0.25)!] : papel,
        ).createShader(Offset.zero & size),
    );
    if (!deDentro && encima != null) {
      canvas.save();
      canvas.clipPath(solapa);
      encima!(canvas, size);
      canvas.restore();
    }
    canvas.drawPath(
      solapa,
      Paint()
        ..color = sombraPliegue.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(PintorSolapa old) => old.vuelta != vuelta;
}

/// La solapa girando sobre su borde de arriba, con perspectiva: [t] 0 cerrada, 1 abierta.
/// Gira hacia quien mira (con el ángulo positivo, la punta se hundiría en el sobre).
Matrix4 giroSolapa(double t) => Matrix4.identity()
  ..setEntry(3, 2, 0.0016)
  ..rotateX(-math.pi * t);
