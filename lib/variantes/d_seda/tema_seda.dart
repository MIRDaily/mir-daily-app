import 'dart:async';
import 'dart:math' show Random;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';

import '../../core/services/haptics_service.dart';

// La estética de la variante D: el papel de la marca (el mismo que el del daily), tinta casi negra
// para el texto y el coral de MIRDaily como protagonista (la lente de la isla, lo destacado, los
// botones principales y los detalles vivos), Lexend con aire, superficies sin bordes de tinta ni
// sombras duras. Lo que la hace
// «premium» no es el color sino el movimiento: todo lo que se toca se hunde y vuelve con un muelle,
// y vibra suave.

const Color kFondoSeda = Color(0xFFFAF7F4); // el papel de la marca (AppColors.background)
const Color kSuperficieSeda = Colors.white;
const Color kTintaSeda = Color(0xFF151515);
const Color kGrisSeda = Color(0xFF8C8A85);
const Color kGrisClaroSeda = Color(0xFFB9B6B0);
const Color kLineaSeda = Color(0xFFEFE6E2);
const Color kAcentoSeda = Color(0xFFE8A598); // el coral de la marca
const Color kAcentoOscuroSeda = Color(0xFFD68C7F);
/// Coral con contraste suficiente para texto y cifras sobre el papel.
const Color kAcentoProfundoSeda = Color(0xFFC0685A);
const Color kAcentoSuaveSeda = Color(0xFFFBEDEA);

/// El degradado coral de lo principal (la lente, «Para ti», los botones).
const LinearGradient kDegradadoCoral = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFEBAA9C), Color(0xFFD9867A)],
);

/// La hora de la D (la cuenta atrás hasta el sobre de mañana). Los tests la fijan para que las
/// capturas no cambien con el reloj.
DateTime Function() relojSeda = DateTime.now;

/// El azar de la D (el barajado de las cartas del daily). Los tests le ponen semilla.
Random azarSeda = Random();

/// La vibración del daily de la D, por el vibrador nativo ([HapticsService]): en OnePlus, Oppo o
/// Realme, el háptico de Flutter suele quedar callado por un ajuste del sistema aunque el móvil
/// vibre. Si el canal nativo no está, cae al de Flutter.
abstract final class VibraSeda {
  /// Un tic finísimo: elegir, una carta que se da la vuelta, una que se posa.
  static void tic() => _patron(const [0, 9], const [0, 70], HapticFeedback.selectionClick);

  /// Un toque suave: pasar de pregunta, una carta que cae en la mano.
  static void toque() => unawaited(HapticsService.light());

  /// Un golpe: empezar, cuadrar el mazo, terminar.
  static void golpe() => unawaited(HapticsService.medium());

  /// Dos toques que suben: ha ido bien (el daily, enviado).
  static void bien() => _patron(const [0, 18, 70, 30], const [0, 110, 0, 210], HapticFeedback.mediumImpact);

  /// Algo no ha salido (el envío ha fallado).
  static void mal() => _patron(const [0, 40, 60, 40], const [0, 160, 0, 160], HapticFeedback.heavyImpact);

  /// La celebración (confeti).
  static void celebrar() => unawaited(HapticsService.strong());

  static void _patron(List<int> tiempos, List<int> fuerzas, Future<void> Function() reserva) {
    unawaited(HapticsService.pattern(tiempos, fuerzas).then((ok) {
      if (!ok) reserva();
    }));
  }
}

/// La curva «enfática» de la D: arranca rápido y se posa despacio.
const Cubic kCurvaSeda = Cubic(0.2, 0.9, 0.2, 1);

ThemeData temaSeda(ThemeData base) => base.copyWith(
  scaffoldBackgroundColor: kFondoSeda,
  colorScheme: base.colorScheme.copyWith(primary: kAcentoOscuroSeda, secondary: kAcentoSeda, surface: kSuperficieSeda),
  textTheme: base.textTheme.apply(bodyColor: kTintaSeda, displayColor: kTintaSeda, fontFamily: 'Lexend'),
  progressIndicatorTheme: const ProgressIndicatorThemeData(color: kAcentoOscuroSeda),
  splashFactory: NoSplash.splashFactory,
  highlightColor: Colors.transparent,
);

/// Sombra suave de superficie (nada de sombras duras: en la D la profundidad es luz, no tinta).
List<BoxShadow> sombraSeda([double fuerza = 1]) => [
  BoxShadow(
    color: const Color(0xFF5A3027).withValues(alpha: 0.06 * fuerza),
    blurRadius: 18,
    offset: const Offset(0, 6),
  ),
  BoxShadow(
    color: const Color(0xFF5A3027).withValues(alpha: 0.035 * fuerza),
    blurRadius: 3,
    offset: const Offset(0, 1),
  ),
];

/// Lo que se pulsa se hunde (rápido) y vuelve con un muelle que se pasa un pelo: así el dedo nota
/// que ha tocado algo físico. Con una vibración suave al soltar.
class Pulsable extends StatefulWidget {
  const Pulsable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.escala = 0.965,
    this.haptica = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double escala;
  final bool haptica;

  @override
  State<Pulsable> createState() => _PulsableState();
}

class _PulsableState extends State<Pulsable> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(vsync: this, value: 1);
  static const SpringDescription _muelle = SpringDescription(mass: 1, stiffness: 520, damping: 20);

  void _hundir() => _c.animateTo(widget.escala, duration: const Duration(milliseconds: 90), curve: Curves.easeOut);

  void _soltar() => _c.animateWith(SpringSimulation(_muelle, _c.value, 1, 0));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activo = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: activo ? (_) => _hundir() : null,
      onTapCancel: activo ? _soltar : null,
      onTapUp: activo ? (_) => _soltar() : null,
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptica) HapticFeedback.selectionClick();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              _soltar();
              HapticFeedback.mediumImpact();
              widget.onLongPress!();
            },
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) => Transform.scale(scale: _c.value, child: child),
      ),
    );
  }
}

/// Ancho de lectura de una página de la D: el de siempre.
const double kAnchoPaginaSeda = 680;

/// Ancho de las páginas que aprovechan una tablet apaisada (Studio y el Panel en tablero).
const double kAnchoPaginaAnchaSeda = 1080;

/// Si es una tablet en horizontal: ahí Studio y el Panel se abren a lo ancho.
bool tabletApaisadaSeda(BuildContext context) {
  final s = MediaQuery.sizeOf(context);
  return s.width > s.height && s.shortestSide >= 600;
}

/// Una página de la D: título grande que, al bajar, se convierte en una barra compacta translúcida
/// con el título pequeño. Avisa del sentido del scroll ([alDesplazar]) para que la isla se recoja.
class PaginaSeda extends StatefulWidget {
  const PaginaSeda({
    super.key,
    required this.titulo,
    required this.hijos,
    this.subtitulo,
    this.cabecera,
    this.recargar,
    this.anchoMaximo = kAnchoPaginaSeda,
  });

  final String titulo;
  final String? subtitulo;

  /// Hasta dónde llega el contenido a lo ancho; en pantallas más anchas, centrado.
  final double anchoMaximo;

  /// Sustituye al título grande (el Perfil pone su avatar); la barra compacta sigue diciendo [titulo].
  final Widget? cabecera;
  final List<Widget> hijos;
  final Future<void> Function()? recargar;

  @override
  State<PaginaSeda> createState() => _PaginaSedaState();
}

class _PaginaSedaState extends State<PaginaSeda> {
  final ValueNotifier<double> _compacta = ValueNotifier(0);

  @override
  void dispose() {
    _compacta.dispose();
    super.dispose();
  }

  bool _alScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final v = ((n.metrics.pixels - 36) / 36).clamp(0.0, 1.0);
    if ((v - _compacta.value).abs() > 0.01 || v == 0 || v == 1) _compacta.value = v;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final ancho = MediaQuery.sizeOf(context).width;
    final lateral = ancho > widget.anchoMaximo + 40 ? (ancho - widget.anchoMaximo) / 2 : 20.0;
    final lista = ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      // Las portadas son cortas: se construyen enteras para que la mascota pueda señalar cualquier
      // tarjeta, también las de debajo del borde.
      scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
      padding: EdgeInsets.fromLTRB(lateral, pad.top + 22, lateral, 150),
      children: [
        // A la derecha queda sitio para la pastilla A·B·C·D.
        Padding(
          // A la derecha queda sitio para la pastilla A·B·C·D (la cabecera propia va centrada y no lo necesita).
          padding: EdgeInsets.only(right: widget.cabecera == null ? 70 : 0, bottom: 22),
          child: _EntradaTitulo(
            child:
                widget.cabecera ??
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.titulo,
                      style: const TextStyle(
                        color: kTintaSeda,
                        fontSize: 36,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -1.4,
                        height: 1.05,
                      ),
                    ),
                    if (widget.subtitulo != null) ...[
                      const SizedBox(height: 6),
                      Text(widget.subtitulo!, style: const TextStyle(color: kGrisSeda, fontSize: 15, height: 1.35)),
                    ],
                  ],
                ),
          ),
        ),
        ...widget.hijos,
      ],
    );
    return ColoredBox(
      color: kFondoSeda,
      child: Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: _alScroll,
            child: widget.recargar == null
                ? lista
                : RefreshIndicator(
                    color: kTintaSeda,
                    backgroundColor: kSuperficieSeda,
                    displacement: pad.top + 40,
                    onRefresh: widget.recargar!,
                    child: lista,
                  ),
          ),
          // La barra compacta: aparece al pasar el título.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: ValueListenableBuilder<double>(
              valueListenable: _compacta,
              builder: (context, v, _) {
                if (v <= 0) return const SizedBox.shrink();
                return IgnorePointer(
                  child: Opacity(
                    opacity: v,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                        child: Container(
                          padding: EdgeInsets.only(top: pad.top + 12, bottom: 12),
                          decoration: BoxDecoration(
                            color: kFondoSeda.withValues(alpha: 0.82),
                            border: Border(
                              bottom: BorderSide(color: Colors.black.withValues(alpha: 0.06 * v)),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Transform.translate(
                            offset: Offset(0, 6 * (1 - v)),
                            child: Text(
                              widget.titulo,
                              style: const TextStyle(color: kTintaSeda, fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// La cabecera entra subiendo un poco y apareciendo, la primera vez que se ve la página.
class _EntradaTitulo extends StatefulWidget {
  const _EntradaTitulo({required this.child});

  final Widget child;

  @override
  State<_EntradaTitulo> createState() => _EntradaTituloState();
}

class _EntradaTituloState extends State<_EntradaTitulo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  bool _decidido = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decidido) return;
    _decidido = true;
    // Construido fuera de la vista (la tira de secciones precarga las que no se ven): ya en su
    // sitio. Así, al deslizar hasta su sección, llega terminado y no entrando a medias.
    if (TickerMode.valuesOf(context).enabled) {
      _c.forward();
    } else {
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final v = kCurvaSeda.transform(_c.value);
        return Opacity(
          opacity: Curves.easeOut.transform(_c.value),
          child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: child),
        );
      },
    );
  }
}

/// Rótulo de bloque, discreto.
class RotuloSeda extends StatelessWidget {
  const RotuloSeda(this.texto, {super.key, this.arriba = 26});

  final String texto;
  final double arriba;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(4, arriba, 4, 10),
    child: Text(
      texto,
      style: const TextStyle(color: kGrisSeda, fontSize: 13, fontWeight: FontWeight.w500),
    ),
  );
}

/// Una superficie blanca de esquinas amplias, con la sombra suave de la D.
class SuperficieSeda extends StatelessWidget {
  const SuperficieSeda({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radio = 24,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radio;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? kSuperficieSeda,
      borderRadius: BorderRadius.circular(radio),
      boxShadow: sombraSeda(),
    ),
    child: child,
  );
}

/// Un grupo de filas de esquinas redondeadas, al estilo de los ajustes del sistema.
class GrupoSeda extends StatelessWidget {
  const GrupoSeda({super.key, required this.filas});

  final List<Widget> filas;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: kSuperficieSeda,
      borderRadius: BorderRadius.circular(18),
      boxShadow: sombraSeda(0.6),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < filas.length; i++) ...[
          filas[i],
          if (i != filas.length - 1)
            const Padding(
              padding: EdgeInsets.only(left: 58),
              child: Divider(height: 1, thickness: 0.6, color: kLineaSeda),
            ),
        ],
      ],
    ),
  );
}

/// Una fila de un [GrupoSeda]: icono en su cuadradito de color, título (y debajo, el detalle) y, al
/// final, un interruptor, un globo o un chevrón. Se ilumina al pulsar.
class FilaSeda extends StatefulWidget {
  const FilaSeda({
    super.key,
    required this.icono,
    required this.color,
    required this.titulo,
    required this.onTap,
    this.detalle,
    this.interruptor,
    this.alCambiar,
    this.globo = 0,
    this.destructiva = false,
  });

  final IconData icono;
  final Color color;
  final String titulo;
  final String? detalle;
  final VoidCallback onTap;
  final bool? interruptor;
  final ValueChanged<bool>? alCambiar;
  final int globo;
  final bool destructiva;

  @override
  State<FilaSeda> createState() => _FilaSedaState();
}

class _FilaSedaState extends State<FilaSeda> {
  bool _abajo = false;

  @override
  Widget build(BuildContext context) {
    Widget final_;
    if (widget.interruptor != null && widget.alCambiar != null) {
      final_ = Switch(
        value: widget.interruptor!,
        onChanged: (v) {
          HapticFeedback.selectionClick();
          widget.alCambiar!(v);
        },
        activeThumbColor: Colors.white,
        activeTrackColor: kAcentoOscuroSeda,
        inactiveThumbColor: Colors.white,
        inactiveTrackColor: kLineaSeda,
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      );
    } else if (widget.globo > 0) {
      final_ = GloboSeda(n: widget.globo);
    } else {
      final_ = const Icon(Icons.chevron_right_rounded, color: kGrisClaroSeda, size: 22);
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _abajo = true),
      onTapCancel: () => setState(() => _abajo = false),
      onTapUp: (_) => setState(() => _abajo = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        color: _abajo ? const Color(0xFFF9EFEB) : Colors.transparent,
        padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
        child: Row(
          children: [
            if (!widget.destructiva) ...[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(8)),
                child: Icon(widget.icono, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: widget.destructiva ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.titulo,
                    style: TextStyle(
                      color: widget.destructiva ? const Color(0xFFD9534F) : kTintaSeda,
                      fontSize: 15.5,
                      fontWeight: widget.destructiva ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  if (widget.detalle != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      widget.detalle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kGrisSeda, fontSize: 12.5),
                    ),
                  ],
                ],
              ),
            ),
            if (!widget.destructiva) ...[const SizedBox(width: 8), final_],
          ],
        ),
      ),
    );
  }
}

/// El globo de un número (avisos sin leer): salta al cambiar.
class GloboSeda extends StatelessWidget {
  const GloboSeda({super.key, required this.n});

  final int n;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(n),
      tween: Tween(begin: 0.4, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.elasticOut,
      builder: (context, v, child) => Transform.scale(scale: v, child: child),
      child: Container(
        constraints: const BoxConstraints(minWidth: 22),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: kAcentoOscuroSeda, borderRadius: BorderRadius.circular(99)),
        child: Text(
          n > 9 ? '9+' : '$n',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5),
        ),
      ),
    );
  }
}

/// Botón principal: negro, de esquinas amplias, a lo ancho.
class BotonSeda extends StatelessWidget {
  const BotonSeda({
    super.key,
    required this.texto,
    required this.onTap,
    this.icono,
    this.claro = false,
    this.ocupado = false,
  });

  final String texto;
  final IconData? icono;
  final VoidCallback? onTap;
  final bool claro;
  final bool ocupado;

  @override
  Widget build(BuildContext context) {
    final activo = onTap != null && !ocupado;
    final tinta = claro ? kTintaSeda : Colors.white;
    return Pulsable(
      onTap: activo ? onTap : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: activo || ocupado ? 1 : 0.4,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: claro ? kSuperficieSeda : null,
            gradient: claro ? null : kDegradadoCoral,
            borderRadius: BorderRadius.circular(18),
            border: claro ? Border.all(color: kLineaSeda) : null,
            boxShadow: claro
                ? null
                : [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6))],
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: ocupado
                ? SizedBox(
                    key: const ValueKey('ocupado'),
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: tinta),
                  )
                : Row(
                    key: ValueKey(texto),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icono != null) ...[Icon(icono, color: tinta, size: 20), const SizedBox(width: 8)],
                      // Flexible: en un móvil estrecho, un texto largo se corta en vez de desbordar.
                      Flexible(
                        child: Text(
                          texto,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: tinta, fontWeight: FontWeight.w600, fontSize: 15.5),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
