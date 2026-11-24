import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:provider/provider.dart';

import '../../core/providers/daily_provider.dart';
import '../../features/medguess/medguess_screen.dart';
import '../../features/profile/screens/avisos_screen.dart';
import '../../features/profile/screens/creditos_screen.dart';
import '../../features/quiz/screens/quiz_screen.dart';
import '../../features/results/results_screen.dart';
import '../../features/simulacro/simulacro_a_medida_sheet.dart';
import '../comun/acciones_versus.dart';
import '../comun/ajustes.dart';
import '../comun/destinos.dart';
import '../comun/secciones.dart';
import '../comun/selector_variantes.dart';
import 'isla_seda.dart';
import 'portadas_seda.dart';
import 'ruta_seda.dart';
import 'tema_seda.dart';

/// Variante D · Seda.
///
/// Lo de siempre —secciones a los lados, una barra abajo—, llevado al detalle: una isla de cristal
/// con una lente líquida que se puede arrastrar, atajos con pulsación larga, páginas con
/// profundidad (lo que se va retrocede y se oscurece; lo que llega pasa por encima), títulos grandes
/// que se pliegan, y muelles y háptica en todo lo que se toca.
class ArmazonSeda extends StatefulWidget {
  const ArmazonSeda({super.key, required this.puerto, this.justOnboarded = false});

  final PuertoVariante puerto;
  final bool justOnboarded;

  @override
  State<ArmazonSeda> createState() => _ArmazonSedaState();
}

const List<Seccion> _orden = [Seccion.studio, Seccion.versus, Seccion.daily, Seccion.panel, Seccion.perfil];
const int _iDaily = 2;
const int _iPanel = 3;

const List<ItemIsla> _items = [
  ItemIsla(clave: 'studio', nombre: 'Studio', icono: Icons.auto_stories_outlined, activo: Icons.auto_stories_rounded),
  ItemIsla(clave: 'versus', nombre: 'Versus', icono: Icons.bolt_outlined, activo: Icons.bolt_rounded),
  ItemIsla(clave: 'daily', nombre: 'Daily', icono: Icons.mail_outline_rounded, activo: Icons.mail_rounded),
  ItemIsla(clave: 'panel', nombre: 'Panel', icono: Icons.insights_outlined, activo: Icons.insights_rounded),
  ItemIsla(clave: 'perfil', nombre: 'Perfil', icono: Icons.person_outline_rounded, activo: Icons.person_rounded, perfil: true),
];

class _ArmazonSedaState extends State<ArmazonSeda> {
  late PageController _paginas = PageController(initialPage: _iDaily)..addListener(_alDesplazar);
  final ValueNotifier<double> _pagina = ValueNotifier(_iDaily.toDouble());
  final ValueNotifier<int> _mascara = ValueNotifier(1 << _iDaily);
  final ValueNotifier<bool> _recogida = ValueNotifier(false);
  final ValueNotifier<int?> _menu = ValueNotifier(null);
  final Map<int, Widget> _portadas = {};

  ThemeData? _base;
  ThemeData? _tema;

  ThemeData _temaDe(ThemeData base) {
    if (!identical(base, _base)) {
      _base = base;
      _tema = temaSeda(base);
    }
    return _tema!;
  }

  bool _dailyVisible = true;
  bool _enDaily = true;
  bool _panelVisto = false;
  bool _sobreAbriendose = false;
  double? _anchoAnterior;

  @override
  void initState() {
    super.initState();
    widget.puerto.enganchar(this, irA: (s) => _ir(_orden.indexOf(s)), atras: _atras);
    _menu.addListener(_alCambiarRaiz);
  }

  @override
  void dispose() {
    widget.puerto.soltar(this);
    _paginas.dispose();
    _pagina.dispose();
    _mascara.dispose();
    _recogida.dispose();
    _menu.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------- páginas

  /// En cada fotograma del deslizamiento: solo se publica la posición (la isla y las capas la
  /// escuchan); el `setState` solo cuando cambia algo de grano grueso, una o dos veces por gesto.
  void _alDesplazar() {
    final p = _paginas.page ?? _iDaily.toDouble();
    _pagina.value = p;
    var m = 0;
    for (var i = 0; i < _orden.length; i++) {
      if ((p - i).abs() < 0.999) m |= 1 << i;
    }
    _mascara.value = m;
    final dailyVisible = (p - _iDaily).abs() < 0.5;
    final enDaily = p.round() == _iDaily;
    final panelVisto = _panelVisto || (p - _iPanel).abs() < 0.5;
    _alCambiarRaiz();
    if (dailyVisible == _dailyVisible && enDaily == _enDaily && panelVisto == _panelVisto) return;
    setState(() {
      _dailyVisible = dailyVisible;
      _enDaily = enDaily;
      _panelVisto = panelVisto;
    });
  }

  void _alCambiarRaiz() {
    final p = _pagina.value;
    widget.puerto.ponerEnRaiz(this, (p - _iDaily).abs() < 0.01 && _menu.value == null);
  }

  void _ir(int i) {
    if (i < 0) return;
    _menu.value = null;
    _recogida.value = false;
    if (!_paginas.hasClients) return;
    final desde = _paginas.page ?? _iDaily.toDouble();
    final distancia = (i - desde).abs();
    _paginas.animateToPage(
      i,
      duration: Duration(milliseconds: (360 + 70 * distancia).round().clamp(360, 620)),
      curve: kCurvaSeda,
    );
  }

  void _atras() {
    if (_menu.value != null) {
      _menu.value = null;
    } else if (!_enDaily || (_pagina.value - _iDaily).abs() > 0.01) {
      _ir(_iDaily);
    }
  }

  /// Al girar o cambiar de ancho, el PageView no recoloca su desplazamiento: se rehace el
  /// controlador sembrado con la página actual (lo mismo que hace MainNavigation).
  void _recolocar(double ancho) {
    final antes = _anchoAnterior;
    _anchoAnterior = ancho;
    if (antes == null || (antes - ancho).abs() < 1) return;
    final actual = _paginas.hasClients ? (_paginas.page?.round() ?? _iDaily) : _iDaily;
    final viejo = _paginas;
    viejo.removeListener(_alDesplazar);
    _paginas = PageController(initialPage: actual)..addListener(_alDesplazar);
    WidgetsBinding.instance.addPostFrameCallback((_) => viejo.dispose());
  }

  // ---------------------------------------------------------------- atajos

  List<AtajoSeda> _atajos(int i) {
    final nav = Navigator.of(context, rootNavigator: true);
    switch (_orden[i]) {
      case Seccion.studio:
        return [
          AtajoSeda(id: 'amedida', titulo: 'Simulacro a tu medida', icono: Icons.auto_awesome_rounded, accion: (_) => abrirSimulacroAMedida(context)),
          for (final h in herramientasStudio)
            AtajoSeda(id: h.id, titulo: h.titulo, icono: h.icono, accion: (r) => abrirEnSeda(context, h.pantalla(), desde: r, radio: 14)),
        ];
      case Seccion.versus:
        final versus = context.read<AccionesVersus>();
        return [
          AtajoSeda(id: 'crear_sala', titulo: 'Crear sala', icono: Icons.add_rounded, accion: (_) => versus.crear(nav)),
          AtajoSeda(id: 'unirse', titulo: 'Unirse con código', icono: Icons.pin_outlined, accion: (_) => _ir(_orden.indexOf(Seccion.versus))),
          AtajoSeda(id: 'escanear', titulo: 'Escanear QR', icono: Icons.qr_code_scanner_rounded, accion: (_) => versus.escanear(nav)),
        ];
      case Seccion.daily:
        final hecho = context.read<DailyProvider>().status == DailyStatus.completed;
        return [
          if (hecho)
            AtajoSeda(id: 'resultados', titulo: 'Resultados de hoy', icono: Icons.fact_check_outlined, accion: (r) => abrirEnSeda(context, const ResultsScreen(), desde: r, radio: 14)),
          AtajoSeda(id: 'medguess', titulo: 'MedGuess de hoy', icono: Icons.spellcheck_rounded, accion: (r) => abrirEnSeda(context, const MedGuessScreen(), desde: r, radio: 14)),
        ];
      case Seccion.panel:
        return const [];
      case Seccion.perfil:
        return [
          AtajoSeda(id: 'inbox', titulo: 'Inbox', icono: Icons.inbox_outlined, accion: (r) => abrirEnSeda(context, const AvisosScreen(), desde: r, radio: 14)),
          AtajoSeda(id: 'notificaciones', titulo: 'Notificaciones', icono: Icons.notifications_none_rounded, accion: (_) => abrirNotificaciones(context)),
          AtajoSeda(id: 'creditos', titulo: 'Créditos de IA', icono: Icons.bolt_outlined, accion: (r) => abrirEnSeda(context, const CreditosScreen(), desde: r, radio: 14)),
          AtajoSeda(id: 'navegacion', titulo: 'Navegación', icono: Icons.dashboard_customize_outlined, accion: (_) => abrirSelectorVariantes(context)),
        ];
    }
  }

  // ---------------------------------------------------------------- pintura

  Widget _portada(int i) => _portadas[i] ??= switch (_orden[i]) {
        Seccion.studio => const PortadaStudioSeda(),
        Seccion.versus => const PortadaVersusSeda(),
        Seccion.panel => const PortadaPanelSeda(),
        Seccion.perfil => const PortadaPerfilSeda(),
        Seccion.daily => const SizedBox.shrink(),
      };

  bool _alScroll(ScrollUpdateNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final d = n.scrollDelta ?? 0;
    if (d > 4 && n.metrics.pixels > 60 && !_recogida.value) _recogida.value = true;
    if ((d < -4 || n.metrics.pixels < 20) && _recogida.value) _recogida.value = false;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tema = _temaDe(Theme.of(context));
    final size = MediaQuery.sizeOf(context);
    _recolocar(size.width);

    final paginas = <Widget>[
      for (var i = 0; i < _orden.length; i++)
        _CapaPagina(
          key: ValueKey('d.pagina.$i'),
          indice: i,
          pagina: _pagina,
          mascara: _mascara,
          child: i == _iDaily
              ? QuizScreen(
                  key: const ValueKey('quiz'),
                  onPackStateChanged: (abriendose) {
                    if (abriendose != _sobreAbriendose) setState(() => _sobreAbriendose = abriendose);
                  },
                  isVisible: _dailyVisible,
                  justOnboarded: widget.justOnboarded,
                )
              : _Viva(
                  child: Theme(
                    data: tema,
                    child: i == _iPanel && !_panelVisto ? const ColoredBox(color: kFondoSeda) : _portada(i),
                  ),
                ),
        ),
    ];

    // Mientras una herramienta se abre encima (ver RutaSeda), la portada entera —páginas e isla—
    // retrocede: se encoge, redondea sus esquinas y deja ver un fondo casi negro (cálido).
    return ColoredBox(
      color: const Color(0xFF1E1412),
      child: ValueListenableBuilder<double>(
        valueListenable: profundidadSeda,
        child: _contenido(size, tema, paginas),
        builder: (context, p, contenido) => Transform.scale(
          scale: 1 - 0.075 * p,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34 * p),
            clipBehavior: p > 0.001 ? Clip.antiAlias : Clip.none,
            child: contenido,
          ),
        ),
      ),
    );
  }

  Widget _contenido(Size size, ThemeData tema, List<Widget> paginas) {
    // La zona del sobre: mientras se abre, un arrastre que nazca ahí es del sobre, no de las páginas.
    final zona = Rect.fromCenter(center: Offset(size.width / 2, size.height / 2 - 30), width: 300, height: 400);
    return ColoredBox(
      color: kFondoSeda,
      child: Stack(children: [
        Positioned.fill(
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: _alScroll,
            child: _PaginasConZona(
              controlador: _paginas,
              zona: _enDaily && _sobreAbriendose ? zona : null,
              alCambiar: (_) => _recogida.value = false,
              children: paginas,
            ),
          ),
        ),
        Positioned.fill(
          child: Theme(
            data: tema,
            child: IslaSeda(
              items: _items,
              pagina: _pagina,
              recogida: _recogida,
              menu: _menu,
              alIr: _ir,
              alDesplegar: () => _recogida.value = false,
              atajos: _atajos,
              justOnboarded: widget.justOnboarded,
            ),
          ),
        ),
      ]),
    );
  }
}

/// Una página con profundidad: la que queda a la izquierda de la vista (la que se va, o la que
/// vuelve) se mueve solo un tercio, se encoge un poco y se oscurece; la de la derecha pasa por encima
/// con una sombra corta en su canto. Con la página quieta no hay ninguna transformación.
class _CapaPagina extends StatelessWidget {
  const _CapaPagina({super.key, required this.indice, required this.pagina, required this.mascara, required this.child});

  final int indice;
  final ValueListenable<double> pagina;
  final ValueListenable<int> mascara;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final ancho = c.maxWidth;
      return ValueListenableBuilder<int>(
        valueListenable: mascara,
        child: child,
        builder: (context, m, hijo) => TickerMode(
          enabled: (m & (1 << indice)) != 0,
          child: ValueListenableBuilder<double>(
            valueListenable: pagina,
            child: hijo,
            builder: (context, p, hijo) {
              final d = (p - indice).clamp(-1.0, 1.0);
              final atras = d > 0 ? d : 0.0; // a la izquierda: se queda detrás
              final encima = d < 0 ? -d : 0.0; // a la derecha: pasa por encima
              return Transform.translate(
                offset: Offset(atras * ancho * 0.68, 0),
                child: Transform.scale(
                  scale: 1 - 0.06 * atras,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned.fill(child: hijo!),
                    // Lo de detrás se apaga un poco.
                    Positioned.fill(
                      child: IgnorePointer(child: ColoredBox(color: Colors.black.withValues(alpha: 0.14 * atras))),
                    ),
                    // El canto de lo que pasa por encima.
                    if (encima > 0.001 && encima < 0.999)
                      Positioned(
                        left: -22,
                        top: 0,
                        bottom: 0,
                        width: 22,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [
                                Colors.black.withValues(alpha: 0),
                                Colors.black.withValues(alpha: 0.10 * (1 - encima)),
                              ]),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              );
            },
          ),
        ),
      );
    });
  }
}

/// Conserva la página (su scroll, lo cargado) aunque el PageView la saque de su caché.
class _Viva extends StatefulWidget {
  const _Viva({required this.child});

  final Widget child;

  @override
  State<_Viva> createState() => _VivaState();
}

class _VivaState extends State<_Viva> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// El PageView de la D: muelle propio (asienta rápido y sin rebote de goma) y, mientras el sobre
/// se abre, los arrastres que nacen en su zona no mueven las páginas.
class _PaginasConZona extends StatefulWidget {
  const _PaginasConZona({required this.controlador, required this.zona, required this.alCambiar, required this.children});

  final PageController controlador;
  final Rect? zona;
  final ValueChanged<int> alCambiar;
  final List<Widget> children;

  @override
  State<_PaginasConZona> createState() => _PaginasConZonaState();
}

class _PaginasConZonaState extends State<_PaginasConZona> {
  bool _bloqueado = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) {
        final b = widget.zona != null && widget.zona!.contains(e.position);
        if (b != _bloqueado) setState(() => _bloqueado = b);
      },
      onPointerUp: (_) => _bloqueado = false,
      onPointerCancel: (_) => _bloqueado = false,
      child: PageView(
        controller: widget.controlador,
        physics: _bloqueado ? const NeverScrollableScrollPhysics() : const _FisicaSeda(parent: BouncingScrollPhysics()),
        allowImplicitScrolling: true,
        onPageChanged: widget.alCambiar,
        children: widget.children,
      ),
    );
  }
}

class _FisicaSeda extends PageScrollPhysics {
  const _FisicaSeda({super.parent});

  @override
  _FisicaSeda applyTo(ScrollPhysics? ancestor) => _FisicaSeda(parent: buildParent(ancestor));

  @override
  SpringDescription get spring => const SpringDescription(mass: 0.6, stiffness: 240, damping: 24);
}
