import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// Una pantalla que nace de la tarjeta que la abre: crece desde su rectángulo hasta llenar la
/// pantalla, y al cerrarla vuelve a encogerse en el mismo sitio. Es lo que da sentido espacial a
/// «abrir una herramienta» sin tocar la herramienta: su pantalla se construye tal cual, a tamaño
/// completo, y lo que se anima es una escala uniforme y un recorte (nada se re-maqueta por fotograma).
class RutaEspacial<T> extends PageRoute<T> {
  RutaEspacial({required this.desde, required this.builder, this.radio = 22, super.settings});

  final Rect desde;
  final WidgetBuilder builder;
  final double radio;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 440);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 340);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curva = CurvedAnimation(
      parent: animation,
      curve: const Cubic(0.2, 0.9, 0.25, 1),
      reverseCurve: Curves.easeInCubic,
    );
    return AnimatedBuilder(
      animation: curva,
      child: child,
      builder: (context, child) {
        final v = curva.value;
        if (v >= 0.999) return child!;
        final size = MediaQuery.sizeOf(context);
        final lleno = Offset.zero & size;
        final rect = Rect.lerp(desde, lleno, v)!;
        final escala = (rect.width / size.width).clamp(0.05, 1.0);
        final r = lerpDouble(radio, 0, v)!;
        return Stack(
          children: [
            // Un velo suave detrás: lo de debajo se aparta sin desaparecer.
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(color: Colors.black.withValues(alpha: 0.16 * v)),
              ),
            ),
            Positioned.fromRect(
              rect: rect,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(r),
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minWidth: size.width,
                  maxWidth: size.width,
                  minHeight: size.height,
                  maxHeight: size.height,
                  child: Transform.scale(
                    scale: escala,
                    alignment: Alignment.topCenter,
                    child: Opacity(
                      opacity: Curves.easeOut.transform((v / 0.35).clamp(0.0, 1.0)),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
