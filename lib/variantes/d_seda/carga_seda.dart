import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/services/app_warmup.dart';
import '../../features/splash/intro_music.dart';
import '../../features/splash/loading_screen.dart' show LoadingScreenImages, ParticlesBackground;
import 'tema_seda.dart';

/// La pantalla de carga de la variante D: lo mismo que la de siempre, con la estética de la D.
///
/// Lo que hace es lo de siempre, sin cambiar nada:
///  - arranca la música de entrada, que se puede callar desde aquí;
///  - la barra mide la precarga real ([AppWarmup]: el sobre de hoy y los sprites), con su tiempo
///    mínimo;
///  - «Continuar» no aparece hasta que todo está listo, y es lo que da paso a la app.
///
/// Lo que cambia es cómo se ve y cómo se mueve:
///  - el papel de la marca con una aurora coral que deriva despacio, y las células detrás, más
///    suaves;
///  - el logo flotando con su halo;
///  - frases cortas que suben y se funden;
///  - una barra fina que, al estar todo listo, se transforma en el botón (con un toque háptico);
///  - una salida en la que el logo se acerca y se desenfoca mientras las células caen.
class CargaSeda extends StatefulWidget {
  const CargaSeda({super.key, required this.warmup, required this.onContinue});

  final AppWarmup warmup;
  final VoidCallback onContinue;

  @override
  State<CargaSeda> createState() => _CargaSedaState();
}

class _CargaSedaState extends State<CargaSeda> with TickerProviderStateMixin {
  static const List<String> _frases = [
    'Despertando a las neuronas…',
    'Afilando el fonendo…',
    'Calibrando el ojo clínico…',
    'Convenciendo a los eritrocitos…',
    'Motivando a los macrófagos…',
    'Preparando tu sobre…',
  ];

  late final AnimationController _aurora = AnimationController(vsync: this, duration: const Duration(seconds: 14));
  late final AnimationController _flota = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  late final AnimationController _tiempo = AnimationController(vsync: this, duration: widget.warmup.minimumDuration);
  late final AnimationController _listo = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late final AnimationController _salida = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  late final IntroMusic _musica = context.read<IntroMusic>();
  late int _frase = math.Random().nextInt(_frases.length);
  Timer? _reloj;
  bool _preparado = false;
  bool _saliendo = false;
  bool _congelado = false;

  @override
  void initState() {
    super.initState();
    _musica.start();
    _tiempo.forward();
    _reloj = Timer.periodic(const Duration(milliseconds: 1700), (_) {
      if (mounted && !_preparado) setState(() => _frase = (_frase + 1) % _frases.length);
    });
    _salida.addStatusListener((s) {
      if (s != AnimationStatus.completed || !mounted) return;
      setState(() => _congelado = true);
      widget.onContinue();
    });
    widget.warmup.ready.addListener(_alEstarListo);
    if (widget.warmup.ready.value) {
      _preparado = true;
      _listo.value = 1;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.warmup.start());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _aurora.stop();
      _flota.stop();
    } else {
      if (!_aurora.isAnimating) _aurora.repeat();
      if (!_flota.isAnimating) _flota.repeat(reverse: true);
    }
  }

  void _alEstarListo() {
    if (!mounted || !widget.warmup.ready.value || _preparado) return;
    setState(() => _preparado = true);
    HapticFeedback.lightImpact();
    _listo.forward();
  }

  void _continuar() {
    if (_saliendo || !_preparado) return;
    HapticFeedback.mediumImpact();
    setState(() => _saliendo = true);
    _reloj?.cancel();
    // La música NO se apaga aquí: si toca onboarding, sigue sonando (la apaga _OnboardingGate).
    _salida.forward();
  }

  @override
  void dispose() {
    widget.warmup.ready.removeListener(_alEstarListo);
    _reloj?.cancel();
    _aurora.dispose();
    _flota.dispose();
    _tiempo.dispose();
    _listo.dispose();
    _salida.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    return AnimatedBuilder(
      animation: _salida,
      builder: (context, _) {
        final t = _salida.value;
        final interfaz = 1 - Curves.easeIn.transform((t / 0.4).clamp(0.0, 1.0));
        final logo = Curves.easeInCubic.transform((t / 0.75).clamp(0.0, 1.0));
        return Scaffold(
          backgroundColor: kFondoSeda,
          body: Stack(
            children: [
              // La aurora coral, que deriva despacio (y se ilumina un poco al salir).
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _Aurora(_aurora, brillo: t)),
                ),
              ),
              // Las células de la marca, detrás y más suaves; al salir, caen.
              Positioned.fill(
                child: Opacity(
                  opacity: 0.42,
                  child: ParticlesBackground(animate: !_congelado, fallBoost: 6 * Curves.easeIn.transform(t)),
                ),
              ),
              Positioned.fill(
                child: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Spacer(flex: 3),
                      _logo(ancho, logo),
                      const Spacer(flex: 2),
                      Opacity(
                        opacity: interfaz,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: 22,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 520),
                                switchInCurve: kCurvaSeda,
                                switchOutCurve: Curves.easeIn,
                                transitionBuilder: (hijo, a) => FadeTransition(
                                  opacity: a,
                                  child: SlideTransition(
                                    position: Tween(begin: const Offset(0, 0.5), end: Offset.zero).animate(a),
                                    child: hijo,
                                  ),
                                ),
                                child: Text(
                                  _preparado ? 'Todo listo' : _frases[_frase],
                                  key: ValueKey(_preparado ? -1 : _frase),
                                  // Un halo del color del papel: se lee aunque pase una célula por detrás.
                                  style: const TextStyle(
                                    color: kGrisSeda,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    shadows: [
                                      Shadow(color: kFondoSeda, blurRadius: 10),
                                      Shadow(color: kFondoSeda, blurRadius: 4),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),
                            _control(),
                          ],
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                ),
              ),
              // Callar la música sin salir de aquí.
              Positioned(
                top: 0,
                right: 0,
                child: SafeArea(
                  child: Opacity(
                    opacity: interfaz,
                    child: Padding(padding: const EdgeInsets.all(12), child: _silencio()),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _logo(double ancho, double salida) {
    final lado = math.min(ancho * 0.72, 340.0);
    return AnimatedBuilder(
      animation: _flota,
      builder: (context, hijo) {
        final f = Curves.easeInOutSine.transform(_flota.value);
        return Transform.translate(
          offset: Offset(0, -6 + 12 * f - 18 * salida),
          child: Transform.scale(
            scale: 1 + 0.1 * salida,
            child: Opacity(
              opacity: 1 - salida,
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 14 * salida, sigmaY: 14 * salida),
                child: hijo,
              ),
            ),
          ),
        );
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          // El halo coral detrás del logo.
          Container(
            width: lado * 0.95,
            height: lado * 0.95,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [kAcentoSeda.withValues(alpha: 0.32), kAcentoSeda.withValues(alpha: 0)]),
            ),
          ),
          Image(
            image: const AssetImage(LoadingScreenImages.logo),
            width: lado,
            fit: BoxFit.contain,
            frameBuilder: (context, child, frame, sincrono) {
              if (sincrono) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
                child: child,
              );
            },
          ),
        ],
      ),
    );
  }

  /// La barra fina de progreso que, al estar todo listo, se transforma en el botón.
  Widget _control() {
    return ValueListenableBuilder<double>(
      valueListenable: widget.warmup.progress,
      builder: (context, trabajo, _) => TweenAnimationBuilder<double>(
        tween: Tween(end: trabajo),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
        builder: (context, suave, _) => AnimatedBuilder(
          animation: Listenable.merge([_tiempo, _listo]),
          builder: (context, _) {
            // Como en la de siempre: avanza con el MENOR entre el trabajo real y el tiempo mínimo.
            final avance = math.min(_tiempo.value, suave);
            final e = Curves.easeOutBack.transform(_listo.value.clamp(0.0, 1.0)).clamp(0.0, 1.08);
            final eSuave = kCurvaSeda.transform(_listo.value);
            final ancho = ui.lerpDouble(220, 290, e)!;
            final alto = ui.lerpDouble(5, 56, eSuave)!;
            final relleno = _preparado ? 1.0 : avance;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  key: const ValueKey('carga.continuar'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _preparado ? _continuar : null,
                  child: Container(
                    width: ancho,
                    height: alto,
                    decoration: BoxDecoration(
                      color: kAcentoSeda.withValues(alpha: 0.18 * (1 - eSuave)),
                      borderRadius: BorderRadius.circular(alto / 2.6),
                      boxShadow: [
                        BoxShadow(
                          color: kAcentoOscuroSeda.withValues(alpha: 0.38 * eSuave),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        // El relleno coral: crece con la carga y al final ocupa el botón entero.
                        FractionallySizedBox(
                          widthFactor: relleno.clamp(0.0, 1.0),
                          heightFactor: 1,
                          child: const DecoratedBox(decoration: BoxDecoration(gradient: kDegradadoCoral)),
                        ),
                        if (_preparado)
                          Center(
                            child: Opacity(
                              opacity: ((_listo.value - 0.45) / 0.55).clamp(0.0, 1.0),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Continuar',
                                    style: TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w600),
                                  ),
                                  SizedBox(width: 8),
                                  Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Opacity(
                  opacity: 1 - eSuave.clamp(0.0, 1.0),
                  child: Text(
                    '${(avance * 100).round()} %',
                    style: const TextStyle(
                      color: kGrisClaroSeda,
                      fontSize: 12,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _silencio() {
    return ValueListenableBuilder<bool>(
      valueListenable: _musica.silenciada,
      builder: (context, silenciada, _) => GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          _musica.toggleSilencio();
        },
        child: ClipOval(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.6),
                border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
              ),
              child: Icon(
                silenciada ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                size: 20,
                color: kAcentoOscuroSeda,
                semanticLabel: silenciada ? 'Activar la música' : 'Silenciar la música',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tres manchas de coral que derivan despacio sobre el papel. Repinta enganchada a su controlador.
class _Aurora extends CustomPainter {
  _Aurora(this.t, {required this.brillo}) : super(repaint: t);

  final Animation<double> t;
  final double brillo;

  @override
  void paint(Canvas canvas, Size size) {
    final a = t.value * math.pi * 2;
    void mancha(Offset c, double r, Color color, double alfa) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alfa),
              color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    final w = size.width, h = size.height;
    final extra = 0.08 * brillo;
    mancha(Offset(w * (0.2 + 0.08 * math.sin(a)), h * (0.18 + 0.05 * math.cos(a))), w * 0.9, kAcentoSeda, 0.20 + extra);
    mancha(
      Offset(w * (0.85 + 0.06 * math.cos(a * 1.3)), h * (0.55 + 0.06 * math.sin(a))),
      w * 0.8,
      kAcentoOscuroSeda,
      0.13 + extra,
    );
    mancha(
      Offset(w * (0.35 + 0.1 * math.cos(a * 0.7)), h * (0.92 + 0.03 * math.sin(a * 1.6))),
      w * 0.85,
      const Color(0xFFF3C7A8),
      0.18 + extra,
    );
  }

  @override
  bool shouldRepaint(covariant _Aurora old) => old.brillo != brillo;
}
