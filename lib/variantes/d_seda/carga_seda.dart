import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models/progress.dart';
import '../../core/providers/progress_provider.dart';
import '../../core/services/app_warmup.dart';
import '../../features/splash/intro_music.dart';
import '../../features/splash/loading_screen.dart' show LoadingScreenImages, ParticlesBackground;
import 'saludo_carga_seda.dart';
import 'tema_seda.dart';

export 'saludo_carga_seda.dart' show kSaludosCargaSeda, nombreSaludoSeda;

/// La pantalla de carga de la variante D: lo mismo que la de siempre, con la estética de la D.
///
/// Lo que hace es lo de siempre, sin cambiar nada:
///  - arranca la música de entrada (se calla en Perfil → «Música al abrir»: aquí no hay botón, la
///    pantalla queda limpia);
///  - la barra mide la precarga real ([AppWarmup]: el sobre de hoy y los sprites), con su tiempo
///    mínimo;
///  - «Continuar» no aparece hasta que todo está listo, y es lo que da paso a la app.
///
/// Lo que cambia es cómo se ve y cómo se mueve:
///  - el papel de la marca con una aurora coral que deriva despacio, y las células detrás, más
///    suaves;
///  - el logo flotando con su halo;
///  - frases cortas que suben y se funden y, al acabar, una de ánimo con el nombre del usuario,
///    elegida según su perfil, su racha, el daily y la hora (`saludo_carga_seda.dart`);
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

  /// La frase de ánimo partida en tres (lo de antes del nombre, el nombre y lo de después). Se elige
  /// UNA vez, al estar listo, que es cuando el perfil ya ha llegado. `null` = sin nombre.
  (String, String, String)? _saludo;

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
      _elegirSaludo();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.warmup.start());
  }

  /// La última frase dicha, para no repetirla en la siguiente apertura.
  static const String _claveUltimoSaludo = 'seda.carga.ultimoSaludo';

  void _elegirSaludo() {
    final nombre = nombreSaludoSeda(widget.warmup.auth);
    if (nombre == null) return;
    final prefs = widget.warmup.prefs;
    final plantilla = elegirSaludoSeda(
      ContextoSaludoSeda(
        ahora: relojSeda(),
        perfil: widget.warmup.auth.profile,
        daily: widget.warmup.daily.status,
        progreso: _progreso(),
      ),
      azar: azarSeda,
      evitar: prefs?.getString(_claveUltimoSaludo),
    );
    prefs?.setString(_claveUltimoSaludo, plantilla);
    final i = plantilla.indexOf('{name}');
    _saludo = (plantilla.substring(0, i), nombre, plantilla.substring(i + '{name}'.length));
  }

  /// La racha, si el progreso ha llegado ya (se pide al iniciar sesión, en paralelo con la carga; no
  /// se le espera). En los tests de la carga sola no hay progreso.
  UserProgress? _progreso() {
    try {
      return context.read<ProgressProvider>().data?.progress;
    } on ProviderNotFoundException {
      return null;
    }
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
    _elegirSaludo();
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
                  child: CustomPaint(painter: AuroraSeda(_aurora, brillo: t)),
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
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 28),
                              child: SizedBox(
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
                                  // En una línea y entera: si un nombre largo no cabe, la frase se encoge
                                  // (nunca «…» ni dos líneas).
                                  child: FittedBox(
                                    key: ValueKey(_preparado ? -1 : _frase),
                                    fit: BoxFit.scaleDown,
                                    child: _frasePintada(),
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
            ],
          ),
        );
      },
    );
  }

  /// La frase de abajo con su letra de siempre. Con un halo del color del papel: se lee aunque pase
  /// una célula por detrás.
  static const TextStyle _estiloFrase = TextStyle(
    color: kGrisSeda,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    shadows: [
      Shadow(color: kFondoSeda, blurRadius: 10),
      Shadow(color: kFondoSeda, blurRadius: 4),
    ],
  );

  /// Mientras carga, la frase que toca; al acabar, la de ánimo con el nombre (en coral, como el
  /// nombre del saludo del Studio de la web) o, si no hay nombre, «Todo listo».
  Widget _frasePintada() {
    final saludo = _saludo;
    if (!_preparado || saludo == null) {
      return Text(_preparado ? 'Todo listo' : _frases[_frase], maxLines: 1, softWrap: false, style: _estiloFrase);
    }
    final (antes, nombre, despues) = saludo;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: antes),
          TextSpan(
            text: nombre,
            style: const TextStyle(color: kAcentoProfundoSeda, fontWeight: FontWeight.w600),
          ),
          TextSpan(text: despues),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      style: _estiloFrase,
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
}

/// Tres manchas de coral que derivan despacio sobre el papel. Repinta enganchada a su controlador.
/// La aurora coral del papel: tres manchas que derivan despacio. La comparten la carga y la bienvenida
/// de la D, para que una siga a la otra sin corte.
class AuroraSeda extends CustomPainter {
  AuroraSeda(this.t, {this.brillo = 0}) : super(repaint: t);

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
  bool shouldRepaint(covariant AuroraSeda old) => old.brillo != brillo;
}
