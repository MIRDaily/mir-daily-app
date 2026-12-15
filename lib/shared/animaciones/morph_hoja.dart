/* ════════════════════════════════════════════════════════════════════════
   Morph de la hoja del simulacro a la pantalla de la primera pregunta.

   La entrada (entrada_simulacro.dart) deja la hoja alzada y quieta en un
   rectángulo. Aquí ese rectángulo es un contenedor que crece con un muelle
   hasta ocupar toda la pantalla. Dentro, la pregunta ya está maquetada a
   tamaño completo y se ve en miniatura, escalada al contenedor:

     0,00 – 0,30  la cara de la hoja (cabecera, burbujas) se funde
     0,10 – 0,65  la pregunta pasa de desenfocada a nítida
     0,12 – 0,55  y aparece
     0,30 – 0,90  el papel blanco toma el color del fondo
     0,50 – 0,95  se van el borde de tinta y la sombra dura

   El contenedor crece todo el rato con un muelle que se pasa un pelo y
   vuelve, así que aterriza en vez de pararse en seco.

   Sin `desde` hace un fundido normal: es lo que usa la pantalla para entrar
   y salir de las preguntas en los demás casos. El árbol tiene SIEMPRE la
   misma forma, con morph o sin él, para no volver a montar la pregunta a
   mitad de transición.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../sticker/sticker.dart';
import 'hoja_simulacro.dart';

/// Lo que dura el morph de la hoja a la pregunta.
const Duration kDuracionMorphHoja = Duration(milliseconds: 620);

/// Un muelle un poco amortiguado (se pasa un 1,5 % y vuelve), ajustado para
/// estar quieto al acabar [kDuracionMorphHoja].
class _CurvaMuelle extends Curve {
  const _CurvaMuelle();

  static final SpringSimulation _muelle = SpringSimulation(
    SpringDescription.withDampingRatio(mass: 1, stiffness: 140, ratio: 0.8),
    0,
    1,
    0,
  );
  static final double _segundos = kDuracionMorphHoja.inMicroseconds / 1e6;

  @override
  double transformInternal(double t) => _muelle.x(t * _segundos);
}

double _tramo(double p, double desde, double hasta) => ((p - desde) / (hasta - desde)).clamp(0.0, 1.0);

class MorphHoja extends StatelessWidget {
  final Animation<double> animation;

  /// Dónde estaba la hoja alzada, en las coordenadas de este widget. Null:
  /// fundido normal.
  final Rect? desde;

  /// Segundo del bucle en que se paró la hoja: con él se pinta su cara tal
  /// como estaba.
  final double t;

  /// Color del fondo de la pantalla: el papel acaba en él.
  final Color fondo;

  final Widget child;

  const MorphHoja({
    super.key,
    required this.animation,
    required this.desde,
    required this.t,
    required this.fondo,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, caja) {
        final lleno = Offset.zero & caja.biggest;
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final p = animation.value;
            final d = desde;
            final morph = d != null && lleno.width > 0;

            final crece = morph ? const _CurvaMuelle().transform(p) : 1.0;
            final rect = morph ? Rect.lerp(d, lleno, crece)! : lleno;
            // Píxeles por unidad de hoja al empezar: con eso, el borde y la
            // sombra miden lo mismo que en el dibujo de la entrada.
            final s0 = morph ? d.width / kAnchoHoja : 0.0;
            final forma = RRect.fromRectAndRadius(
              rect,
              Radius.circular(morph ? kRadioHoja * s0 * (1 - crece).clamp(0.0, 1.0) : 0),
            );
            final escala = rect.width / lleno.width;

            final aparece = morph ? Curves.easeOut.transform(_tramo(p, 0.12, 0.55)) : p;
            final desenfoque = morph ? 7 * (1 - Curves.easeOut.transform(_tramo(p, 0.1, 0.65))) : 0.0;
            final cara = morph ? 1 - Curves.easeIn.transform(_tramo(p, 0, 0.3)) : 0.0;
            final marco = morph ? 1 - _tramo(p, 0.5, 0.95) : 0.0;
            final papel = morph ? Color.lerp(Colors.white, fondo, _tramo(p, 0.3, 0.9))! : Colors.transparent;

            return Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: CustomPaint(painter: _Marco(forma, alfa: marco, sombra: kSombraHoja * s0)),
                ),
                ClipPath(
                  clipper: _Recorte(forma),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      IgnorePointer(child: CustomPaint(painter: _Papel(forma, papel))),
                      Transform(
                        transform: Matrix4.translationValues(rect.left, rect.top, 0)
                          ..multiply(Matrix4.diagonal3Values(escala, escala, 1)),
                        child: ImageFiltered(
                          enabled: desenfoque > 0.05,
                          imageFilter: ui.ImageFilter.blur(sigmaX: desenfoque, sigmaY: desenfoque),
                          child: Opacity(opacity: aparece, child: child),
                        ),
                      ),
                      IgnorePointer(
                        child: CustomPaint(painter: _Cara(t, rect: rect, alfa: cara)),
                      ),
                    ],
                  ),
                ),
                IgnorePointer(
                  child: CustomPaint(painter: _Marco(forma, alfa: marco, grosor: kBordeHoja * s0)),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _Recorte extends CustomClipper<Path> {
  final RRect forma;
  _Recorte(this.forma);

  @override
  Path getClip(Size size) => Path()..addRRect(forma);

  @override
  bool shouldReclip(covariant _Recorte old) => old.forma != forma;
}

class _Papel extends CustomPainter {
  final RRect forma;
  final Color color;
  _Papel(this.forma, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a == 0) return;
    canvas.drawRRect(forma, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _Papel old) => old.forma != forma || old.color != color;
}

/// La sombra dura (con [sombra]) o el borde de tinta (con [grosor]) del
/// contenedor, que se van con [alfa].
class _Marco extends CustomPainter {
  final RRect forma;
  final double alfa;
  final Offset? sombra;
  final double grosor;
  _Marco(this.forma, {required this.alfa, this.sombra, this.grosor = 0});

  @override
  void paint(Canvas canvas, Size size) {
    if (alfa <= 0) return;
    final tinta = kInk.withValues(alpha: alfa);
    final s = sombra;
    if (s != null) {
      canvas.drawRRect(forma.shift(s), Paint()..color = tinta);
    } else if (grosor > 0) {
      canvas.drawRRect(
        forma,
        Paint()
          ..color = tinta
          ..style = PaintingStyle.stroke
          ..strokeWidth = grosor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _Marco old) =>
      old.forma != forma || old.alfa != alfa || old.sombra != sombra || old.grosor != grosor;
}

/// La cara de la hoja (cabecera, burbujas y marcas), crecida con el
/// contenedor, que se funde con [alfa].
class _Cara extends CustomPainter {
  final double t;
  final Rect rect;
  final double alfa;
  _Cara(this.t, {required this.rect, required this.alfa});

  @override
  void paint(Canvas canvas, Size size) {
    if (alfa <= 0) return;
    canvas.saveLayer(null, Paint()..color = Colors.black.withValues(alpha: alfa));
    canvas.translate(rect.left, rect.top);
    PintorHojaSimulacro(t).pintarCara(canvas, rect.width / kAnchoHoja);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Cara old) => old.t != t || old.rect != rect || old.alfa != alfa;
}
