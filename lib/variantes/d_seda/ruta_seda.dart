import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Cuánto ha retrocedido la portada de la D (0 = en su sitio, 1 = al fondo) mientras una herramienta
/// se abre encima. Lo escribe [RutaSeda] fotograma a fotograma y lo lee el armazón de la D, que se
/// encoge, se redondea y se oscurece: la sensación de que la app se aparta para dejar paso.
final ValueNotifier<double> profundidadSeda = ValueNotifier<double>(0);

/// Un muelle de verdad como curva: subamortiguado (se pasa un 1 % y se posa), en vez de una curva de
/// Bézier. Es lo que hace que el movimiento se sienta físico y no «animado».
class CurvaMuelle extends Curve {
  const CurvaMuelle({this.amortiguacion = 0.82});

  /// Entre 0 y 1: más baja, más rebote.
  final double amortiguacion;

  @override
  double transformInternal(double t) {
    if (t >= 1) return 1;
    final z = amortiguacion;
    // La pulsación se elige para que el muelle esté posado (e^-6,5) al final de la duración.
    final w = 6.5 / z;
    final wd = w * math.sqrt(1 - z * z);
    final e = math.exp(-z * w * t);
    return 1 - e * (math.cos(wd * t) + (z * w / wd) * math.sin(wd * t));
  }
}

/// Lo que ocurre al abrir una herramienta en la variante D.
///
/// - La tarjeta tocada se levanta y crece hasta llenar la pantalla siguiendo un muelle (con un pelo
///   de rebote al posarse). Sus esquinas pasan de las de la tarjeta a las de la pantalla.
/// - La cara de la tarjeta crece con ella y se funde; debajo, la herramienta aparece pasando de
///   desenfocada a nítida.
/// - Detrás, la portada retrocede (ver [profundidadSeda]) y se desenfoca bajo un velo oscuro.
/// - Al cerrar, todo vuelve a su sitio. Con el gesto de atrás de Android, la herramienta se encoge
///   hacia su tarjeta siguiendo al dedo (la ruta de Flutter ya mueve su controlador con el gesto).
///
/// La herramienta se construye una vez, a tamaño completo: lo que se anima son transformaciones,
/// recortes y filtros. En reposo no hay nada de esto: solo la pantalla.
class RutaSeda<T> extends PageRoute<T> {
  RutaSeda({required this.desde, required this.builder, this.vistaPrevia, this.radio = 22, super.settings});

  /// El rectángulo de la tarjeta en pantalla.
  final Rect desde;
  final WidgetBuilder builder;

  /// La cara de la tarjeta, que crece y se funde mientras la herramienta aparece.
  final Widget? vistaPrevia;
  final double radio;

  static const CurvaMuelle _abrir = CurvaMuelle(amortiguacion: 0.84);

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 620);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 480);

  @override
  void install() {
    super.install();
    animation!.addListener(_alMover);
    animation!.addStatusListener(_alPosarse);
  }

  /// Un toque leve cuando la herramienta se posa: el dedo nota que ha llegado.
  void _alPosarse(AnimationStatus s) {
    if (s == AnimationStatus.completed) HapticFeedback.lightImpact();
  }

  void _alMover() {
    final v = animation!.value;
    final c = (animation!.status == AnimationStatus.reverse ? Curves.easeInOutCubic : _abrir).transform(v.clamp(0.0, 1.0));
    profundidadSeda.value = c.clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    animation?.removeListener(_alMover);
    animation?.removeStatusListener(_alPosarse);
    profundidadSeda.value = 0;
    super.dispose();
  }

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
    if (MediaQuery.disableAnimationsOf(context)) return FadeTransition(opacity: animation, child: child);
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final crudo = animation.value;
        if (crudo >= 1 && !animation.isAnimating) return child!;
        // Con el dedo (atrás predictivo), el valor tal cual: el movimiento es del dedo, no de una curva.
        final conDedo = navigator?.userGestureInProgress ?? false;
        final v = conDedo
            ? crudo
            : (animation.status == AnimationStatus.reverse ? Curves.easeInOutCubic : _abrir).transform(crudo.clamp(0.0, 1.0));
        return _Transicion(v: v, desde: desde, radio: radio, vistaPrevia: vistaPrevia, child: child!);
      },
    );
  }
}

class _Transicion extends StatelessWidget {
  const _Transicion({required this.v, required this.desde, required this.radio, required this.vistaPrevia, required this.child});

  /// 0 = la tarjeta en su sitio, 1 = la herramienta a pantalla completa (puede pasarse un pelo).
  final double v;
  final Rect desde;
  final double radio;
  final Widget? vistaPrevia;
  final Widget child;

  double _tramo(double desdeT, double hastaT) => ((v - desdeT) / (hastaT - desdeT)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final pantalla = MediaQuery.sizeOf(context);
    final lleno = Offset.zero & pantalla;
    final rect = Rect.lerp(desde, lleno, v)!;
    final vc = v.clamp(0.0, 1.0);
    // Las esquinas: de las de la tarjeta a las de una pantalla de móvil, y rectas justo al final.
    final esquinas = (ui.lerpDouble(radio, 34, vc)! * (1 - _tramo(0.9, 1))).clamp(0.0, 60.0);
    final escalaHerramienta = (rect.width / pantalla.width).clamp(0.05, 1.2);
    final escalaCara = (rect.width / desde.width).clamp(0.05, 10.0);

    final cara = 1 - Curves.easeOut.transform(_tramo(0.0, 0.42));
    final herramienta = Curves.easeOut.transform(_tramo(0.12, 0.6));
    final desenfoqueHerramienta = 14 * (1 - Curves.easeOutCubic.transform(_tramo(0.1, 0.72)));
    final sombra = math.sin(vc * math.pi);

    return Stack(children: [
      // Lo de detrás: desenfoque y un velo oscuro que crecen con la apertura.
      Positioned.fill(
        child: IgnorePointer(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 22 * vc, sigmaY: 22 * vc),
            child: ColoredBox(color: const Color(0xFF3A1F1A).withValues(alpha: 0.24 * vc)),
          ),
        ),
      ),
      Positioned.fromRect(
        rect: rect,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(esquinas),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.22 * sombra), blurRadius: 50, offset: Offset(0, 24 * sombra)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(esquinas),
            child: Stack(children: [
              const Positioned.fill(child: ColoredBox(color: Colors.white)),
              // La herramienta: a tamaño completo, escalada al ancho del rectángulo, de desenfocada a nítida.
              Positioned.fill(
                child: Opacity(
                  opacity: herramienta,
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: desenfoqueHerramienta, sigmaY: desenfoqueHerramienta),
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      minWidth: pantalla.width,
                      maxWidth: pantalla.width,
                      minHeight: pantalla.height,
                      maxHeight: pantalla.height,
                      child: Transform.scale(scale: escalaHerramienta, alignment: Alignment.topCenter, child: child),
                    ),
                  ),
                ),
              ),
              // La cara de la tarjeta, creciendo con el rectángulo y fundiéndose.
              if (vistaPrevia != null && cara > 0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: cara,
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        minWidth: desde.width,
                        maxWidth: desde.width,
                        minHeight: desde.height,
                        maxHeight: desde.height,
                        child: Transform.scale(
                          scale: escalaCara,
                          alignment: Alignment.topLeft,
                          // La cara se pinta fuera de la pantalla de la herramienta: necesita su
                          // Material para heredar el estilo de texto del tema.
                          child: Material(type: MaterialType.transparency, child: vistaPrevia),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// Abre [pantalla] desde la tarjeta [desde] con la transición de la D. Sin rectángulo de origen
/// (no se sabe de dónde sale), crece desde el centro.
Future<T?> abrirEnSeda<T>(BuildContext context, Widget pantalla, {Rect? desde, Widget? vistaPrevia, double radio = 22}) {
  final navegador = Navigator.of(context, rootNavigator: true);
  final tam = MediaQuery.sizeOf(context);
  final origen = desde ?? Rect.fromCenter(center: tam.center(Offset.zero), width: tam.width * 0.6, height: tam.height * 0.4);
  return navegador.push<T>(RutaSeda<T>(desde: origen, vistaPrevia: vistaPrevia, radio: radio, builder: (_) => pantalla));
}
