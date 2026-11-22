import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../core/models/tutoriales.dart';
import '../../core/theme/app_theme.dart';
import '../../features/quiz/screens/quiz_screen.dart';
import '../../features/tutorial/tutorial_ancla.dart';
import '../../shared/sticker/sticker.dart';
import '../../shared/sticker/textures.dart';
import '../comun/secciones.dart';
import '../comun/selector_variantes.dart';
import 'kit_cartera.dart';
import 'portadas_cartera.dart';

/// Variante A · Cartera.
///
/// Cada sección es una tarjeta de pegatina. Una está fuera, a pantalla completa (al abrir, la del
/// daily); las demás asoman por abajo como lomos de un montón (el «canto»). Tocar un lomo saca esa
/// tarjeta, que crece desde su lomo, y la otra vuelve a su sitio. Arrastrar el canto hacia arriba
/// (o tirar de la pestaña de una tarjeta hacia abajo) abre la cartera entera: las cinco en cascada,
/// cada una con un resumen vivo.
///
/// Todo es UN parámetro continuo (`_vista`, 0 = tarjeta fuera, 1 = cartera) que siguen el dedo y un
/// muelle, más un cambio de tarjeta (`_cambio`). Las portadas se construyen una vez y se mueven
/// enteras con transformaciones: ningún fotograma de un gesto las reconstruye.
class ArmazonCartera extends StatefulWidget {
  const ArmazonCartera({super.key, required this.puerto, this.justOnboarded = false});

  final PuertoVariante puerto;
  final bool justOnboarded;

  @override
  State<ArmazonCartera> createState() => _ArmazonCarteraState();
}

class _ArmazonCarteraState extends State<ArmazonCartera> with TickerProviderStateMixin {
  static const List<Seccion> _orden = Seccion.values;
  static const double _anchoRail = 96;

  Seccion _abierta = Seccion.daily;
  Seccion? _saliente;
  final Set<Seccion> _montadas = {Seccion.daily};
  final Map<Seccion, Widget> _portadas = {};

  /// 0 = la tarjeta abierta a pantalla completa; 1 = la cartera entera. Sin límites: el muelle se
  /// pasa un pelo y vuelve.
  late final AnimationController _vista = AnimationController.unbounded(vsync: this);
  late final AnimationController _cambio =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 480));
  late final AnimationController _entrada = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.justOnboarded ? 1500 : 700),
  );

  // Lo único que hace falta saber de `_vista` fuera de los fotogramas, destilado a booleanos: cambian
  // una vez por gesto (no 120 veces por segundo).
  bool _dailyVisible = true;
  bool _enCartera = false;
  double _alto = 800;

  @override
  void initState() {
    super.initState();
    widget.puerto.enganchar(this, irA: _irA, atras: _atras);
    _vista.addListener(_alMover);
    _cambio.addStatusListener((_) => _alMover());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(Duration(milliseconds: widget.justOnboarded ? 340 : 120), () {
        if (mounted) _entrada.forward();
      });
    });
  }

  @override
  void dispose() {
    widget.puerto.soltar(this);
    _vista.dispose();
    _cambio.dispose();
    _entrada.dispose();
    super.dispose();
  }

  void _alMover() {
    final p = _vista.value;
    final cambiando = _cambio.isAnimating;
    final dailyVisible = _abierta == Seccion.daily && p < 0.5;
    final enCartera = p > 0.5;
    widget.puerto.ponerEnRaiz(this, _abierta == Seccion.daily && p < 0.02 && !cambiando);
    if (dailyVisible == _dailyVisible && enCartera == _enCartera) return;
    setState(() {
      _dailyVisible = dailyVisible;
      _enCartera = enCartera;
    });
  }

  // ---------------------------------------------------------------------------
  // Movimiento
  // ---------------------------------------------------------------------------

  static const SpringDescription _muelle = SpringDescription(mass: 1, stiffness: 420, damping: 36);

  void _animarVista(double objetivo, {double velocidad = 0}) {
    if (objetivo == 1 && _vista.value < 0.5) HapticFeedback.lightImpact();
    _vista.animateWith(SpringSimulation(_muelle, _vista.value, objetivo, velocidad));
  }

  double get _recorrido => _alto * 0.55;

  void _arrastrar(double delta) {
    if (_cambio.isAnimating) return;
    _vista.value = (_vista.value + delta / _recorrido).clamp(0.0, 1.0);
  }

  void _soltar(double velocidadPx) {
    final v = velocidadPx / _recorrido;
    final objetivo = v > 0.8 ? 1.0 : (v < -0.8 ? 0.0 : (_vista.value > 0.35 ? 1.0 : 0.0));
    _animarVista(objetivo, velocidad: v);
  }

  void _abrirCartera() {
    if (_cambio.isAnimating) return;
    _animarVista(1);
  }

  /// Desde la cartera: la tarjeta tocada crece desde su sitio en la cascada.
  void _sacarDesdeCartera(Seccion s) {
    HapticFeedback.mediumImpact();
    setState(() {
      _abierta = s;
      _montadas.add(s);
    });
    _animarVista(0);
    _alMover();
  }

  /// Desde el canto: la tarjeta crece desde su lomo y la que estaba fuera vuelve al suyo.
  void _sacarDesdeCanto(Seccion s) {
    if (s == _abierta || _cambio.isAnimating) return;
    setState(() {
      _saliente = _abierta;
      _abierta = s;
      _montadas.add(s);
    });
    _alMover();
    _cambio.forward(from: 0).whenComplete(() {
      if (mounted) setState(() => _saliente = null);
      _alMover();
    });
  }

  void _sacar(Seccion s) => _vista.value > 0.5 ? _sacarDesdeCartera(s) : _sacarDesdeCanto(s);

  void _irA(Seccion s) {
    if (_vista.value > 0.02) {
      _sacarDesdeCartera(s);
    } else if (s != _abierta) {
      _sacarDesdeCanto(s);
    }
  }

  /// Tarjeta fuera → cartera → daily → (el sistema).
  void _atras() {
    if (_cambio.isAnimating) return;
    if (_vista.value > 0.5) {
      _sacarDesdeCartera(Seccion.daily);
    } else if (_abierta != Seccion.daily) {
      _animarVista(1);
    }
  }

  // ---------------------------------------------------------------------------
  // Geometría
  // ---------------------------------------------------------------------------

  Widget _portada(Seccion s) => _portadas[s] ??= switch (s) {
        Seccion.studio => const PortadaStudioCartera(),
        Seccion.versus => const PortadaVersusCartera(),
        Seccion.panel => const PortadaPanelCartera(),
        Seccion.perfil => const PortadaPerfilCartera(),
        Seccion.daily => const SizedBox.shrink(),
      };

  @override
  Widget build(BuildContext context) {
    final daily = QuizScreen(
      key: const ValueKey('quiz'),
      // Ningún gesto de la cartera nace en la zona del sobre (el canto está debajo de la leyenda de
      // siglas, que deja 104 px libres), así que no hace falta bloquear nada mientras se abre.
      onPackStateChanged: (_) {},
      isVisible: _dailyVisible,
      justOnboarded: widget.justOnboarded,
    );

    return ControlCartera(
      abrirCartera: _abrirCartera,
      arrastrar: _arrastrar,
      soltar: _soltar,
      sacar: _sacar,
      child: ColoredBox(
        color: AppColors.background,
        child: LayoutBuilder(builder: (context, c) {
          final size = c.biggest;
          _alto = size.height;
          final pad = MediaQuery.paddingOf(context);
          final g = _Geometria(size, pad, lateral: size.width > size.height && size.width >= 600);
          final contenidos = {
            for (final s in _montadas) s: s == Seccion.daily ? daily : _portada(s),
          };
          final canto = _Canto(
            geometria: g,
            abierta: _abierta,
            entrada: _entrada,
            justOnboarded: widget.justOnboarded,
            onLomo: _sacar,
            onArrastrar: (dy) => _arrastrar(-dy),
            onSoltar: (v) => _soltar(-v),
            onAsa: _abrirCartera,
          );
          return AnimatedBuilder(
            animation: Listenable.merge([_vista, _cambio]),
            builder: (context, _) => _pintar(g, contenidos, canto),
          );
        }),
      ),
    );
  }

  Widget _pintar(_Geometria g, Map<Seccion, Widget> contenidos, Widget canto) {
    final p = _vista.value;
    final pc = p.clamp(0.0, 1.0);
    final cambiando = _saliente != null;
    final c = Curves.easeOutCubic.transform(_cambio.value);

    final capas = <({int z, Widget w})>[];

    // La mesa sobre la que se abre la cartera.
    capas.add((
      z: -10,
      w: Positioned.fill(
        key: const ValueKey('a.mesa'),
        child: IgnorePointer(
          child: Opacity(
            opacity: pc,
            child: DecoratedBox(decoration: graphPaper(tint: kInk, step: 22)),
          ),
        ),
      ),
    ));
    capas.add((
      z: -9,
      w: Positioned(
        key: const ValueKey('a.titulo'),
        left: g.slot(0).left,
        right: g.size.width - g.slot(0).right,
        top: g.pad.top + 14,
        child: IgnorePointer(
          ignoring: pc < 0.9,
          child: Opacity(opacity: pc, child: _CabeceraCartera(onCerrar: () => _animarVista(0))),
        ),
      ),
    ));

    for (var i = 0; i < _orden.length; i++) {
      final s = _orden[i];
      final abierta = s == _abierta;

      // La cara: en la cascada para las que no están fuera; encima de su portada para la que sí,
      // fundiéndose mientras crece.
      final Rect rectCara;
      final double opCara;
      if (abierta) {
        rectCara = Rect.lerp(g.area, g.slot(i), pc)!;
        opCara = const Interval(0.25, 1).transform(pc);
      } else {
        rectCara = Rect.lerp(g.oculta(i), g.slot(i), Curves.easeOut.transform(pc))!;
        opCara = pc;
      }
      capas.add((
        z: i * 2 + 1 + (abierta && pc < 0.01 ? 100 : 0),
        w: Positioned.fromRect(
          key: ValueKey('a.capa.cara.${s.name}'),
          rect: rectCara,
          child: IgnorePointer(
            ignoring: pc < 0.9,
            child: Offstage(
              offstage: opCara <= 0.001,
              child: Opacity(
                opacity: opCara.clamp(0.0, 1.0),
                child: CaraTarjeta(seccion: s, alto: g.paso, onTap: () => _sacarDesdeCartera(s)),
              ),
            ),
          ),
        ),
      ));
    }

    // Las portadas montadas. Misma estructura siempre (posición, recorte, escala), con valores
    // neutros cuando están a pantalla completa: cambiar de forma la estructura desmontaría la
    // portada y perdería su estado (y el del sobre).
    for (final s in _montadas) {
      final i = _orden.indexOf(s);
      final esAbierta = s == _abierta;
      final esSaliente = s == _saliente;
      Rect rect = g.area;
      double radio = 0;
      double opacidad = 1;
      int z = i * 2;
      var vista = false;

      if (esAbierta && !cambiando) {
        rect = Rect.lerp(g.area, g.slot(i), pc)!;
        radio = lerpDouble(0, 24, pc)!;
        vista = pc < 0.995;
        z = pc < 0.01 ? 200 : i * 2;
      } else if (esAbierta && cambiando) {
        rect = Rect.lerp(g.lomo(i), g.area, c)!;
        radio = lerpDouble(16, 0, c)!;
        opacidad = (c / 0.3).clamp(0.0, 1.0);
        vista = true;
        z = 220;
      } else if (esSaliente) {
        final si = _orden.indexOf(_saliente!);
        rect = Rect.lerp(g.area, g.lomo(si), c)!;
        radio = lerpDouble(0, 16, c)!;
        opacidad = 1 - const Interval(0.55, 1).transform(c);
        vista = true;
        z = 210;
      }

      final activa = vista && (esSaliente || (esAbierta && (cambiando || pc < 0.98)));
      final interactiva = esAbierta && !cambiando && pc < 0.01;
      capas.add((
        z: z,
        w: Positioned.fromRect(
          key: ValueKey('a.capa.contenido.${s.name}'),
          rect: rect,
          child: IgnorePointer(
            ignoring: !interactiva,
            child: TickerMode(
              enabled: activa,
              child: Offstage(
                offstage: !vista,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radio),
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minWidth: g.area.width,
                    maxWidth: g.area.width,
                    minHeight: g.area.height,
                    maxHeight: g.area.height,
                    child: Transform.scale(
                      scale: (rect.width / g.area.width).clamp(0.01, 1.0),
                      alignment: Alignment.topCenter,
                      child: Opacity(opacity: opacidad, child: contenidos[s]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
    }

    // El canto, encima de todo, se hunde al abrirse la cartera.
    capas.add((
      z: 1000,
      w: Positioned.fromRect(
        key: const ValueKey('a.capa.canto'),
        rect: g.canto,
        child: IgnorePointer(
          ignoring: pc > 0.5,
          child: Opacity(
            opacity: (1 - pc * 1.6).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: g.lateral ? Offset(-pc * (g.canto.width + 24), 0) : Offset(0, pc * (g.canto.height + 24)),
              child: canto,
            ),
          ),
        ),
      ),
    ));

    capas.sort((a, b) => a.z.compareTo(b.z));
    return Stack(clipBehavior: Clip.none, children: [for (final c in capas) c.w]);
  }
}

/// Dónde va cada cosa, según el tamaño: en vertical el canto va abajo y los lomos en fila; en una
/// tablet apaisada va a la izquierda, de arriba abajo (como el raíl lateral de siempre).
class _Geometria {
  _Geometria(this.size, this.pad, {required this.lateral}) {
    final w = size.width;
    final h = size.height;
    area = lateral ? Rect.fromLTWH(_ArmazonCarteraState._anchoRail, 0, w - _ArmazonCarteraState._anchoRail, h) : Offset.zero & size;
    canto = lateral
        ? Rect.fromLTWH(0, 0, _ArmazonCarteraState._anchoRail, h)
        : Rect.fromLTWH(0, h - (78 + pad.bottom), w, 78 + pad.bottom);
    anchoCarta = lateral ? (w - 64).clamp(0.0, 620.0) : (w - 32).clamp(0.0, 560.0);
    altoCarta = (h * 0.56).clamp(200.0, 520.0);
    top0 = pad.top + 84;
    paso = ((h - pad.bottom - 24 - top0 - altoCarta) / 4).clamp(50.0, 130.0);
  }

  final Size size;
  final EdgeInsets pad;
  final bool lateral;
  late final Rect area;
  late final Rect canto;
  late final double anchoCarta;
  late final double altoCarta;
  late final double top0;
  late final double paso;

  Rect slot(int i) => Rect.fromLTWH((size.width - anchoCarta) / 2, top0 + i * paso, anchoCarta, altoCarta);

  /// Donde esperan las que no están fuera mientras la cartera está cerrada: hundidas en el canto.
  Rect oculta(int i) => slot(i).shift(Offset(0, size.height * 0.7));

  /// El lomo de cada tarjeta dentro del canto (en coordenadas de la pantalla).
  Rect lomo(int i) {
    if (lateral) {
      final alto = ((size.height - pad.vertical - 48 - 4 * 10) / 5).clamp(48.0, 96.0);
      final total = 5 * alto + 4 * 10;
      final top = (size.height - total) / 2;
      return Rect.fromLTWH(8, top + i * (alto + 10), canto.width - 16, alto);
    }
    const hueco = 6.0;
    final ancho = (size.width - 24 - 4 * hueco) / 5;
    return Rect.fromLTWH(12 + i * (ancho + hueco), canto.top + 16, ancho, 56);
  }
}

class _CabeceraCartera extends StatelessWidget {
  const _CabeceraCartera({required this.onCerrar});

  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // A la derecha queda sitio para la pastilla A·B·C.
      padding: const EdgeInsets.only(right: 84),
      child: Row(children: [
        GestureDetector(
          key: const ValueKey('a.cartera.cerrar'),
          onTap: onCerrar,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: kInk, width: 2),
              boxShadow: inkShadow(3),
            ),
            child: const Icon(Icons.keyboard_arrow_down_rounded, color: kInk),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Tu cartera', style: TextStyle(color: kInk, fontWeight: FontWeight.w900, fontSize: 26, letterSpacing: -0.6)),
            SizedBox(height: 2),
            Text('Toca una tarjeta para sacarla', style: TextStyle(color: kMuted, fontSize: 13)),
          ]),
        ),
      ]),
    );
  }
}

/// El canto del montón: un lomo por tarjeta (el de la que está fuera, como hueco), un asa para abrir
/// la cartera y la pulsación larga para cambiar de variante. Es el elemento principal de
/// navegación de la A, y la ancla del «en la barra está todo lo demás» del tutorial del daily.
class _Canto extends StatelessWidget {
  const _Canto({
    required this.geometria,
    required this.abierta,
    required this.entrada,
    required this.justOnboarded,
    required this.onLomo,
    required this.onArrastrar,
    required this.onSoltar,
    required this.onAsa,
  });

  final _Geometria geometria;
  final Seccion abierta;
  final Animation<double> entrada;
  final bool justOnboarded;
  final ValueChanged<Seccion> onLomo;
  final ValueChanged<double> onArrastrar;
  final ValueChanged<double> onSoltar;
  final VoidCallback onAsa;

  @override
  Widget build(BuildContext context) {
    final g = geometria;
    final curva = CurvedAnimation(parent: entrada, curve: justOnboarded ? Curves.easeOutBack : Curves.easeOutCubic);
    final lomos = [
      for (var i = 0; i < Seccion.values.length; i++)
        Positioned.fromRect(
          rect: g.lomo(i).shift(-g.canto.topLeft),
          child: LomoCartera(
            seccion: Seccion.values[i],
            fuera: Seccion.values[i] == abierta,
            vertical: g.lateral,
            onTap: () => onLomo(Seccion.values[i]),
          ),
        ),
    ];

    final cuerpo = DecoratedBox(
      decoration: BoxDecoration(
        gradient: g.lateral
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.background.withValues(alpha: 0), AppColors.background, AppColors.background],
                stops: const [0, 0.32, 1],
              ),
        color: g.lateral ? AppColors.background : null,
        border: g.lateral ? const Border(right: BorderSide(color: kHairline, width: 2)) : null,
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        ...lomos,
        // El asa: dice que de aquí se tira.
        if (!g.lateral)
          Positioned(
            top: 2,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                key: const ValueKey('a.asa'),
                onTap: onAsa,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 4),
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(color: kInk.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(3)),
                  ),
                ),
              ),
            ),
          )
        else
          Positioned(
            top: g.pad.top + 12,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                key: const ValueKey('a.asa'),
                onTap: onAsa,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: kInk, width: 2),
                    boxShadow: inkShadow(3),
                  ),
                  child: const Icon(Icons.view_agenda_rounded, color: kInk, size: 20),
                ),
              ),
            ),
          ),
      ]),
    );

    return TutorialAncla(
      nombre: anclaNavPestanas,
      child: GestureDetector(
        key: const ValueKey('a.canto'),
        behavior: HitTestBehavior.translucent,
        onLongPress: () {
          HapticFeedback.heavyImpact();
          abrirSelectorVariantes(context);
        },
        onVerticalDragUpdate: g.lateral ? null : (d) => onArrastrar(d.delta.dy),
        onVerticalDragEnd: g.lateral ? null : (d) => onSoltar(d.primaryVelocity ?? 0),
        onHorizontalDragUpdate: g.lateral ? (d) => onArrastrar(-d.delta.dx) : null,
        onHorizontalDragEnd: g.lateral ? (d) => onSoltar(-(d.primaryVelocity ?? 0)) : null,
        child: AnimatedBuilder(
          animation: curva,
          child: cuerpo,
          builder: (context, child) {
            final v = curva.value;
            final desde = justOnboarded ? 1.6 : 1.0;
            return Opacity(
              opacity: entrada.value.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: g.lateral
                    ? Offset(-(1 - v) * desde * g.canto.width, 0)
                    : Offset(0, (1 - v) * desde * g.canto.height),
                child: Transform.scale(scale: justOnboarded ? 0.8 + 0.2 * v : 1, child: child),
              ),
            );
          },
        ),
      ),
    );
  }
}
