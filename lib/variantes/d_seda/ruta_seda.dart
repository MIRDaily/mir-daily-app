import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'medir_seda.dart';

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
/// - La tarjeta tocada se convierte en una ventana que crece hasta llenar la pantalla siguiendo un
///   muelle (con un pelo de rebote al posarse). Sus esquinas pasan de las de la tarjeta a las de la
///   pantalla.
/// - La herramienta NO se encoge ni se deforma: está montada a pantalla completa y en su sitio desde
///   el primer fotograma, y la ventana la va descubriendo mientras aparece. Lo que se ve en cada
///   fotograma es un trozo de lo que se verá al final, nunca una versión en miniatura.
/// - La cara de la tarjeta viaja con la esquina de la ventana a su tamaño de siempre y se funde al
///   empezar: no se amplía (ampliada, el texto y los dibujos se veían enormes y borrosos).
/// - Detrás, la portada retrocede (ver [profundidadSeda]) y se desenfoca bajo un velo cálido.
/// - Al cerrar, todo vuelve a su sitio. Con el gesto de atrás de Android, la ventana se encoge
///   hacia su tarjeta siguiendo al dedo (la ruta de Flutter ya mueve su controlador con el gesto).
///
/// Dos cosas para que no dé tirones:
/// - El primer fotograma es el caro (es el que monta la herramienta). Su duración no cuenta como
///   tiempo de animación (ver [_RelojSinSalto]): si tardaba 100 ms, la tarjeta aparecía ya a medio
///   crecer, que es el «lag al abrir».
/// - La estructura de widgets es la misma durante la transición y en reposo, así que al acabar la
///   herramienta no se cambia de sitio en el árbol (antes se recolocaba y se volvía a maquetar en
///   el último fotograma). En reposo no queda ningún efecto: ni recorte, ni capa, ni filtro.
class RutaSeda<T> extends PageRoute<T> {
  RutaSeda({required this.desde, required this.builder, this.vistaPrevia, this.radio = 22, super.settings});

  /// El rectángulo de la tarjeta en pantalla.
  final Rect desde;
  final WidgetBuilder builder;

  /// La cara de la tarjeta, que viaja con la ventana y se funde mientras la herramienta aparece.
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
  AnimationController createAnimationController() => AnimationController(
        duration: transitionDuration,
        reverseDuration: reverseTransitionDuration,
        debugLabel: debugLabel,
        vsync: _RelojSinSalto(navigator!),
      );

  final MedidorSeda _medirAbrir = MedidorSeda('abrir');
  final MedidorSeda _medirCerrar = MedidorSeda('cerrar');

  @override
  void install() {
    super.install();
    // Al controlador, NO a `animation`: esa es un proxy que, durante el primer fotograma (Flutter
    // monta la ruta fuera de escena para medirla), vale «completa». Escuchándola, la portada se
    // iba de golpe al fondo ese fotograma y volvía en el siguiente (el salto del principio), y el
    // toque háptico de «posarse» sonaba al empezar.
    controller!.addListener(_alMover);
    controller!.addStatusListener(_alPosarse);
    _medirAbrir.empezar();
  }

  /// Un toque leve cuando la herramienta se posa: el dedo nota que ha llegado.
  void _alPosarse(AnimationStatus s) {
    if (s == AnimationStatus.completed) {
      HapticFeedback.lightImpact();
      _medirAbrir.terminar();
    }
    if (s == AnimationStatus.reverse) _medirCerrar.empezar();
    if (s == AnimationStatus.dismissed) _medirCerrar.terminar();
  }

  double _curva(double crudo) =>
      (controller!.status == AnimationStatus.reverse ? Curves.easeInOutCubic : _abrir).transform(crudo.clamp(0.0, 1.0));

  void _alMover() {
    profundidadSeda.value = _curva(controller!.value).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    controller?.removeListener(_alMover);
    controller?.removeStatusListener(_alPosarse);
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
        final reposo = crudo >= 1 && !animation.isAnimating;
        // Con el dedo (atrás predictivo), el valor tal cual: el movimiento es del dedo, no de una curva.
        final conDedo = navigator?.userGestureInProgress ?? false;
        final v = reposo ? 1.0 : (conDedo ? crudo : _curva(crudo));
        return _Transicion(v: v, reposo: reposo, desde: desde, radio: radio, vistaPrevia: vistaPrevia, child: child!);
      },
    );
  }
}

/// Un reloj que no deja que el primer fotograma de la animación cuente más que un fotograma.
///
/// El controlador de la ruta mide el tiempo real desde su primer tic, y ese primer tic coincide con
/// el fotograma que construye la herramienta entera, que en un móvil puede tardar 50-150 ms. Sin
/// esto, el segundo fotograma ya llegaba con esos 100 ms de animación consumidos: con el muelle,
/// que corre mucho al principio, la tarjeta aparecía de golpe a media apertura. Con esto, el
/// movimiento empieza desde el principio en cuanto la herramienta está montada.
///
/// Solo se toca ese primer paso: después el tiempo es el real, para que la duración sea la de
/// siempre.
class _RelojSinSalto implements TickerProvider {
  const _RelojSinSalto(this._base);

  final TickerProvider _base;

  /// Lo más que puede avanzar el primer paso: un fotograma a 60 Hz.
  static const Duration _primerPasoMax = Duration(milliseconds: 16);

  @override
  Ticker createTicker(TickerCallback onTick) {
    // Cuánto se ha descontado del tiempo real en esta carrera del ticker. Cada vez que arranca
    // (abrir, cerrar) el primer tic llega con 0 y vuelve a empezar la cuenta.
    var descuento = Duration.zero;
    var tics = 0;
    return _base.createTicker((transcurrido) {
      if (transcurrido == Duration.zero) {
        tics = 0;
        descuento = Duration.zero;
      }
      tics++;
      if (tics == 2 && transcurrido > _primerPasoMax) descuento = transcurrido - _primerPasoMax;
      onTick(transcurrido - descuento);
    });
  }
}

class _Transicion extends StatelessWidget {
  const _Transicion({
    required this.v,
    required this.reposo,
    required this.desde,
    required this.radio,
    required this.vistaPrevia,
    required this.child,
  });

  /// 0 = la tarjeta en su sitio, 1 = la herramienta a pantalla completa (puede pasarse un pelo).
  final double v;

  /// Abierta y quieta: sin recorte, ni capas, ni filtros. Solo la herramienta.
  final bool reposo;
  final Rect desde;
  final double radio;
  final Widget? vistaPrevia;
  final Widget child;

  double _tramo(double desdeT, double hastaT) => ((v - desdeT) / (hastaT - desdeT)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final pantalla = MediaQuery.sizeOf(context);
    final lleno = Offset.zero & pantalla;
    final rect = reposo ? lleno : Rect.lerp(desde, lleno, v)!;
    final vc = reposo ? 1.0 : v.clamp(0.0, 1.0);
    // Las esquinas: de las de la tarjeta a las de una pantalla de móvil, y rectas justo al final.
    final esquinas = reposo ? 0.0 : (ui.lerpDouble(radio, 34, vc)! * (1 - _tramo(0.92, 1))).clamp(0.0, 60.0);

    final cara = reposo ? 0.0 : 1 - Curves.easeOut.transform(_tramo(0.0, 0.3));
    final herramienta = reposo ? 1.0 : Curves.easeOut.transform(_tramo(0.06, 0.45));
    final sombra = reposo ? 0.0 : math.sin(vc * math.pi);
    final fondo = Theme.of(context).scaffoldBackgroundColor;

    // La estructura es SIEMPRE la misma (mismos hijos, mismo orden) para que la herramienta no se
    // recoloque en el árbol al acabar; en reposo, cada pieza se queda en nada.
    return Stack(fit: StackFit.expand, children: [
      // 0 · Lo de detrás: desenfoque y velo cálido que crecen con la apertura. Cuando la herramienta
      // tapa la pantalla entera ya no se ve, y se quita.
      if (vc > 0.001 && vc < 0.999)
        IgnorePointer(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18 * vc, sigmaY: 18 * vc),
            child: ColoredBox(color: const Color(0xFF3A1F1A).withValues(alpha: 0.24 * vc)),
          ),
        )
      else
        const SizedBox.shrink(),
      // 1 · La sombra de la ventana, que se levanta a mitad de camino.
      if (sombra > 0.01)
        Positioned.fromRect(
          rect: rect,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(esquinas),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.2 * sombra), blurRadius: 40, offset: Offset(0, 20 * sombra)),
                ],
              ),
            ),
          ),
        )
      else
        const SizedBox.shrink(),
      // 2 · La ventana: la herramienta a pantalla completa, recortada al rectángulo que crece.
      ClipRRect(
        clipper: _Ventana(RRect.fromRectAndRadius(rect, Radius.circular(esquinas))),
        clipBehavior: reposo ? Clip.none : Clip.antiAlias,
        child: Stack(fit: StackFit.expand, children: [
          // El papel de la herramienta, mientras ella aparece.
          IgnorePointer(child: ColoredBox(color: reposo ? Colors.transparent : fondo)),
          Opacity(opacity: herramienta, child: child),
          if (vistaPrevia != null && cara > 0)
            Positioned(
              left: rect.left,
              top: rect.top,
              width: desde.width,
              height: desde.height,
              child: IgnorePointer(
                child: Opacity(
                  opacity: cara,
                  // La cara se pinta fuera de la pantalla de la herramienta: necesita su Material
                  // para heredar el estilo de texto del tema.
                  child: Material(type: MaterialType.transparency, child: vistaPrevia),
                ),
              ),
            )
          else
            const SizedBox.shrink(),
        ]),
      ),
    ]);
  }
}

/// El recorte de la ventana: un rectángulo redondeado en coordenadas de pantalla.
class _Ventana extends CustomClipper<RRect> {
  const _Ventana(this.rrect);

  final RRect rrect;

  @override
  RRect getClip(Size size) => rrect;

  @override
  bool shouldReclip(_Ventana oldClipper) => oldClipper.rrect != rrect;
}

/// Abre [pantalla] desde la tarjeta [desde] con la transición de la D. Sin rectángulo de origen
/// (no se sabe de dónde sale), crece desde el centro.
Future<T?> abrirEnSeda<T>(BuildContext context, Widget pantalla, {Rect? desde, Widget? vistaPrevia, double radio = 22}) {
  final navegador = Navigator.of(context, rootNavigator: true);
  final tam = MediaQuery.sizeOf(context);
  final origen = desde ?? Rect.fromCenter(center: tam.center(Offset.zero), width: tam.width * 0.6, height: tam.height * 0.4);
  return navegador.push<T>(RutaSeda<T>(desde: origen, vistaPrevia: vistaPrevia, radio: radio, builder: (_) => pantalla));
}
