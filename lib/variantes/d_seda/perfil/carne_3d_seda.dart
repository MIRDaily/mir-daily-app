import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../shared/sticker/sticker.dart';
import '../../../shared/sticker/textures.dart';
import '../../comun/ajustes.dart';

// El carné como objeto: una tarjeta que flota en el aire sobre un velo y que se coge con el dedo.
//  - Arrastrar la inclina en 3D (con perspectiva) y al soltar vuelve con un muelle; un brillo la
//    recorre según el ángulo.
//  - Un deslizamiento rápido de lado (o «Dar la vuelta») la gira: detrás está el dorso.
//  - Flota con un vaivén leve que se para solo a los pocos segundos sin tocarla (no gasta
//    fotogramas mirando una tarjeta quieta) y vuelve al tocarla.
// Nada de esto existe hasta que se abre: la ruta se monta al tocar «Carné» y se desmonta al cerrar.
// Sin desenfoques ni zoom de fondo: un velo que se oscurece y la tarjeta que sube.

/// Abre el carné flotante. [vivo] es el del Perfil (los campos elegidos del carné).
Future<void> abrirCarne3D(BuildContext context, PerfilVivo vivo) {
  final tema = Theme.of(context).copyWith(scaffoldBackgroundColor: const Color(0xFFFAF6F4));
  return Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
    opaque: false,
    transitionDuration: const Duration(milliseconds: 560),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (_, __, ___) => ChangeNotifierProvider<PerfilVivo>.value(
      value: vivo,
      child: Theme(data: tema, child: const Carne3D()),
    ),
    // La propia página se anima con la animación de la ruta (velo y tarjeta por separado).
    transitionsBuilder: (_, __, ___, hijo) => hijo,
  ));
}

class Carne3D extends StatefulWidget {
  const Carne3D({super.key});

  @override
  State<Carne3D> createState() => _Carne3DState();
}

class _Carne3DState extends State<Carne3D> with TickerProviderStateMixin {
  /// Inclinación (radianes) alrededor de los ejes X e Y.
  late final AnimationController _rx = AnimationController.unbounded(vsync: this);
  late final AnimationController _ry = AnimationController.unbounded(vsync: this);

  /// El giro, en medias vueltas: 0 de frente, 1 del revés, 2 de frente otra vez…
  late final AnimationController _giro = AnimationController.unbounded(vsync: this);

  /// El vaivén de flotar. Se para solo tras [_reposo] sin tocarla.
  late final AnimationController _flota = AnimationController(vsync: this, duration: const Duration(milliseconds: 6400));
  static const Duration _reposo = Duration(seconds: 8);
  Timer? _dormir;

  bool _tocada = false;
  bool _sinMovimiento = false;

  static const SpringDescription _muelleInclina = SpringDescription(mass: 1, stiffness: 170, damping: 13);
  static const SpringDescription _muelleGiro = SpringDescription(mass: 1, stiffness: 110, damping: 17);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sinMovimiento = MediaQuery.disableAnimationsOf(context);
    if (!_tocada) _despertar();
  }

  @override
  void dispose() {
    _dormir?.cancel();
    _rx.dispose();
    _ry.dispose();
    _giro.dispose();
    _flota.dispose();
    super.dispose();
  }

  /// Vuelve a flotar y programa el reposo.
  void _despertar() {
    if (_sinMovimiento) return;
    if (!_flota.isAnimating) _flota.repeat();
    _dormir?.cancel();
    _dormir = Timer(_reposo, () {
      if (mounted) _flota.stop();
    });
  }

  void _empieza(DragStartDetails _) {
    _rx.stop();
    _ry.stop();
    _despertar();
    if (!_tocada) setState(() => _tocada = true);
  }

  void _sigue(DragUpdateDetails d) {
    // Como girar un objeto: lo que está delante va hacia donde va el dedo.
    _ry.value = (_ry.value - d.delta.dx * 0.0085).clamp(-0.8, 0.8);
    _rx.value = (_rx.value + d.delta.dy * 0.0075).clamp(-0.6, 0.6);
  }

  void _suelta(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond;
    if (v.dx.abs() > 750 && v.dx.abs() > v.dy.abs()) {
      _girar(v.dx > 0 ? -1 : 1);
    }
    _ry.animateWith(SpringSimulation(_muelleInclina, _ry.value, 0, -v.dx * 0.0016));
    _rx.animateWith(SpringSimulation(_muelleInclina, _rx.value, 0, v.dy * 0.0014));
    _despertar();
  }

  void _girar(int sentido) {
    HapticFeedback.lightImpact();
    final destino = _giro.value.roundToDouble() + sentido;
    _giro.animateWith(SpringSimulation(_muelleGiro, _giro.value, destino, _giro.velocity));
    _despertar();
    if (!_tocada) setState(() => _tocada = true);
  }

  void _cerrar() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    final ruta = ModalRoute.of(context)!.animation!;
    final vivo = context.read<PerfilVivo>();
    final pad = MediaQuery.paddingOf(context);
    final ancho = math.min(MediaQuery.sizeOf(context).width - 40, 380.0);

    // Las dos caras, hechas una vez: lo que se mueve en cada fotograma es solo la transformación.
    final frente = RepaintBoundary(child: CarneUsuario(vivo: vivo));
    const dorso = RepaintBoundary(child: _Dorso());

    return Material(
      type: MaterialType.transparency,
      child: Stack(children: [
        // El velo: oscurece y se toca para cerrar.
        Positioned.fill(
          child: GestureDetector(
            key: const ValueKey('carne3d.velo'),
            onTap: _cerrar,
            child: FadeTransition(
              opacity: CurvedAnimation(parent: ruta, curve: Curves.easeOut),
              child: const ColoredBox(color: Color(0xB01E1412)),
            ),
          ),
        ),
        Center(
          child: SizedBox(
            width: ancho,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(
                key: const ValueKey('carne3d.tarjeta'),
                onPanStart: _empieza,
                onPanUpdate: _sigue,
                onPanEnd: _suelta,
                child: AnimatedBuilder(
                  animation: Listenable.merge([ruta, _rx, _ry, _giro, _flota]),
                  builder: (context, _) => _tarjeta(ruta.value, frente, dorso),
                ),
              ),
              const SizedBox(height: 60),
              FadeTransition(
                opacity: CurvedAnimation(parent: ruta, curve: const Interval(0.45, 1, curve: Curves.easeOut)),
                child: Column(children: [
                  _BotonVuelta(onTap: () => _girar(1)),
                  const SizedBox(height: 12),
                  AnimatedOpacity(
                    opacity: _tocada ? 0 : 1,
                    duration: const Duration(milliseconds: 400),
                    child: const Text(
                      'Arrástrala para inclinarla',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xB3FFFFFF), fontSize: 12.5),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
        Positioned(
          top: pad.top + 10,
          right: 14,
          child: FadeTransition(
            opacity: ruta,
            child: _BotonRedondo(key: const ValueKey('carne3d.cerrar'), icono: Icons.close_rounded, onTap: _cerrar),
          ),
        ),
      ]),
    );
  }

  Widget _tarjeta(double r, Widget frente, Widget dorso) {
    final entra = Curves.easeOutCubic.transform(r.clamp(0.0, 1.0));
    final f = _flota.value * 2 * math.pi;
    final vaiven = _flota.isAnimating || _flota.value > 0;
    final flotaY = vaiven ? math.sin(f) * 6 : 0.0;
    final anguloY = _ry.value + math.pi * _giro.value + (vaiven ? math.sin(f) * 0.05 : 0);
    final anguloX = _rx.value + (vaiven ? math.cos(f) * 0.035 : 0) + (1 - entra) * 0.45;
    final delReves = math.cos(anguloY) < 0;

    final m = Matrix4.identity()
      ..setEntry(3, 2, 0.0011)
      ..translateByDouble(0, (1 - entra) * 90 + flotaY, 0, 1)
      ..rotateX(anguloX)
      ..rotateY(anguloY);

    // El brillo: una franja de luz que cruza la cara según la inclinación.
    final inclinada = (_rx.value.abs() + _ry.value.abs()) * 2.4;
    final brillo = inclinada.clamp(0.0, 0.7);
    final desplaza = (_ry.value * -2.2 + _rx.value * 1.2).clamp(-1.6, 1.6);

    final caras = Stack(children: [
      Visibility(visible: !delReves, maintainSize: true, maintainAnimation: true, maintainState: true, child: frente),
      if (delReves)
        Positioned.fill(
          child: Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: dorso),
        ),
      if (brillo > 0.01)
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(-1.4 + desplaza, -1),
                    end: Alignment(1.4 + desplaza, 1),
                    colors: [
                      Colors.white.withValues(alpha: 0),
                      Colors.white.withValues(alpha: 0.32 * brillo),
                      Colors.white.withValues(alpha: 0),
                    ],
                    stops: const [0.38, 0.5, 0.62],
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);

    // La sombra en el suelo: más pequeña y más clara cuanto más sube la tarjeta.
    final altura = (flotaY + 6) / 12; // 0 abajo, 1 arriba
    final sombra = Transform.translate(
      offset: Offset(-_ry.value * 30, 0),
      child: Container(
        width: 260 - 30 * altura,
        height: 26,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          gradient: RadialGradient(
            colors: [Colors.black.withValues(alpha: (0.34 - 0.1 * altura) * entra), Colors.black.withValues(alpha: 0)],
          ),
        ),
      ),
    );

    return Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
      Positioned(bottom: -34, child: sombra),
      Opacity(
        opacity: Curves.easeOut.transform((r * 1.6).clamp(0.0, 1.0)),
        child: Transform(alignment: Alignment.center, transform: m, child: caras),
      ),
    ]);
  }
}

/// El dorso del carné: el mismo papel plastificado, el logo, el código de barras de la cuenta (el
/// mismo que el de la cara) y el usuario.
class _Dorso extends StatelessWidget {
  const _Dorso();

  @override
  Widget build(BuildContext context) {
    final perfil = context.watch<AuthProvider>().profile;
    final usuario = perfil?.username;
    final desde = perfil?.createdAt;
    const meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    return StickerCard(
      depth: 6,
      radius: 26,
      texture: laminatedPaper(),
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      child: Column(children: [
        const Spacer(),
        // El logo trae aire alrededor: se recorta a la pastilla.
        Image.asset('assets/images/logo_mirdaily.png', width: 190, height: 68, fit: BoxFit.cover),
        const SizedBox(height: 6),
        const Text('Carné de estudio', style: TextStyle(color: kInk, fontSize: 13, fontWeight: FontWeight.w600)),
        const Spacer(),
        Opacity(opacity: 0.55, child: SerialBarcode(seed: perfil?.id ?? 'mirdaily', height: 30, bars: 30)),
        const SizedBox(height: 8),
        Text(
          [
            if (usuario != null && usuario.isNotEmpty) '@$usuario',
            if (desde != null) 'desde ${meses[desde.month - 1]} ${desde.year}',
          ].join('  ·  '),
          maxLines: 1,
          style: TextStyle(color: kInk.withValues(alpha: 0.7), fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ]),
    );
  }
}

class _BotonVuelta extends StatelessWidget {
  const _BotonVuelta({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        key: const ValueKey('carne3d.vuelta'),
        color: Colors.white.withValues(alpha: 0.14),
        shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.28))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashFactory: InkRipple.splashFactory,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.flip_rounded, size: 18, color: Colors.white),
              SizedBox(width: 8),
              Text('Dar la vuelta', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

class _BotonRedondo extends StatelessWidget {
  const _BotonRedondo({super.key, required this.icono, required this.onTap});

  final IconData icono;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashFactory: InkRipple.splashFactory,
          child: SizedBox(width: 44, height: 44, child: Icon(icono, color: Colors.white, size: 22)),
        ),
      );
}
