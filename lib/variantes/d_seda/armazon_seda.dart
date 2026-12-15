import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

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
import 'daily/resultados_daily_seda.dart';
import 'estilo_daily_seda.dart';
import 'estilo_panel_seda.dart';
import 'estilo_studio_seda.dart';
import 'isla_seda.dart';
import 'perfil/estilo_perfil_seda.dart';
import 'ruta_seda.dart';
import 'sobres/carrusel_sobres_seda.dart';
import 'tema_seda.dart';
import 'versus/estilo_versus_seda.dart';
import 'versus/sala_versus_seda.dart';

/// Variante D · Seda.
///
/// Lo de siempre —secciones a los lados, una barra abajo—, llevado al detalle: una isla de cristal
/// con una lente líquida que se puede arrastrar, atajos con pulsación larga, las secciones en una
/// tira continua (como la app de siempre: se mueven juntas, pegadas al dedo), títulos grandes que se
/// pliegan, y muelles y háptica en todo lo que se toca.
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

  /// Cuál de los dos Studio se ve (el liso o el de pegatina): lo elige el Perfil.
  final EstiloStudioSeda _estiloStudio = EstiloStudioSeda()..cargar();

  /// Si el Panel es el tablero o el de siempre: también lo elige el Perfil.
  final EstiloPanelSeda _estiloPanel = EstiloPanelSeda()..cargar();

  /// Si lo que sigue al sobre (cartas, quiz y resultados) es lo renovado o lo de siempre.
  final EstiloDailySeda _estiloDaily = EstiloDailySeda()..cargar();

  /// Cuál de los tres Perfil se ve (el de siempre, Retrato o Capas): se elige en el propio Perfil.
  final EstiloPerfilSeda _estiloPerfil = EstiloPerfilSeda()..cargar();

  /// Si Versus (la pestaña, la sala, la partida y el podio) es el renovado o el de siempre.
  final EstiloVersusSeda _estiloVersus = EstiloVersusSeda()..cargar();

  /// Las acciones de Versus del armazón común: con «Versus renovado», sus salas se abren en la D.
  AccionesVersus? _acciones;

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

  /// Los tres sobres del daily (Electros, el daily y Pruebas), en vertical. Cuál se ve.
  final GlobalKey<CarruselSobresSedaState> _carrusel = GlobalKey();
  SobreSeda _sobre = SobreSeda.daily;

  /// Todas las secciones ya construidas (ver [_programarPrecarga]).
  bool _precargado = false;
  Timer? _precarga;

  @override
  void initState() {
    super.initState();
    widget.puerto.enganchar(this, irA: (s) => _ir(_orden.indexOf(s)), atras: _atras);
    _menu.addListener(_alCambiarRaiz);
    _estiloVersus.addListener(_ponerSalaVersus);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _programarPrecarga(Duration(milliseconds: widget.justOnboarded ? 3200 : 1800)),
    );
  }

  /// En una tira continua, una sección que se construye al llegar a ella se ve: aparece en blanco
  /// o se monta a medio deslizamiento (y el Panel, que espera a verse para no cargar sus gráficas
  /// al abrir, salía vacío hasta pasar la mitad). Así que, cuando la app lleva un rato quieta, se
  /// construyen todas en segundo plano; nunca a mitad de un gesto. Sus animaciones siguen
  /// paradas hasta que se ven ([_CapaPagina]).
  void _programarPrecarga(Duration espera) {
    _precarga?.cancel();
    _precarga = Timer(espera, () {
      if (!mounted || _precargado) return;
      final quieta = !_paginas.hasClients || !_paginas.position.isScrollingNotifier.value;
      if (!quieta) return _programarPrecarga(const Duration(milliseconds: 600));
      setState(() {
        _precargado = true;
        _panelVisto = true;
      });
    });
  }

  @override
  void dispose() {
    _precarga?.cancel();
    widget.puerto.soltar(this);
    _paginas.dispose();
    _pagina.dispose();
    _mascara.dispose();
    _recogida.dispose();
    _menu.dispose();
    _estiloStudio.dispose();
    _estiloPanel.dispose();
    _estiloDaily.dispose();
    _estiloPerfil.dispose();
    _estiloVersus.removeListener(_ponerSalaVersus);
    _estiloVersus.dispose();
    // La D se va (en `todas`, al cambiar de variante): las salas vuelven a ser las de siempre.
    if (_acciones?.rutaSala == rutaSalaVersusSeda) _acciones?.rutaSala = null;
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _acciones ??= context.read<AccionesVersus?>();
    _ponerSalaVersus();
  }

  /// Con «Versus renovado», la sala que abre `AccionesVersus` (crear, unirse, enlace o QR) es la de la D.
  void _ponerSalaVersus() {
    final acciones = _acciones;
    if (acciones == null || !_estiloVersus.listo) return;
    acciones.rutaSala = _estiloVersus.renovado ? rutaSalaVersusSeda : null;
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
    // En cuanto asoma (no a mitad): en la tira continua se ve desde el primer píxel.
    final panelVisto = _panelVisto || (p - _iPanel).abs() < 0.999;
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
    // En la raíz solo con el sobre del daily: desde Pruebas o Electros, «atrás» vuelve a él.
    widget.puerto.ponerEnRaiz(this, (p - _iDaily).abs() < 0.01 && _menu.value == null && _sobre == SobreSeda.daily);
  }

  void _alCambiarSobre(SobreSeda s) {
    if (s == _sobre) return;
    setState(() => _sobre = s);
    _alCambiarRaiz();
  }

  void _ir(int i) {
    if (i < 0) return;
    _menu.value = null;
    _recogida.value = false;
    if (!_paginas.hasClients) return;
    final desde = _paginas.page ?? _iDaily.toDouble();
    final distancia = (i - desde).abs();
    if (distancia < 0.01) {
      // Ya en el daily: su botón de la isla devuelve al sobre del día si se estaba en otro.
      if (i == _iDaily && _sobre != SobreSeda.daily) _carrusel.currentState?.irA(SobreSeda.daily);
      return;
    }
    // A la de al lado, con la curva de la D (arranca rápido y se posa). Más lejos, la tira pasa por
    // las de en medio con la curva estándar de Android: sale de cero, así que el primer fotograma no
    // se come media pantalla (con un arranque brusco se veía como un salto), pero acelera enseguida
    // (con una que acelera despacio, los primeros 100 ms apenas se movía y parecía no responder).
    final lejos = distancia > 1.2;
    _paginas.animateToPage(
      i,
      duration: Duration(milliseconds: (lejos ? 380 + 70 * (distancia - 1) : 380).round().clamp(320, 600)),
      curve: lejos ? Curves.fastOutSlowIn : kCurvaSeda,
    );
  }

  void _atras() {
    if (_menu.value != null) {
      _menu.value = null;
    } else if (_enDaily && _sobre != SobreSeda.daily) {
      _carrusel.currentState?.irA(SobreSeda.daily);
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
            AtajoSeda(
              id: 'resultados',
              titulo: 'Resultados de hoy',
              icono: Icons.fact_check_outlined,
              accion: (r) => abrirEnSeda(
                context,
                _estiloDaily.renovado ? const ResultadosDailySeda() : const ResultsScreen(),
                desde: r,
                radio: 14,
              ),
            ),
          AtajoSeda(id: 'medguess', titulo: 'MedGuess de hoy', icono: Icons.spellcheck_rounded, accion: (r) => abrirEnSeda(context, const MedGuessScreen(), desde: r, radio: 14)),
          AtajoSeda(
            id: 'pruebas',
            titulo: 'Pruebas de la semana',
            icono: Icons.science_outlined,
            accion: (_) {
              _ir(_iDaily);
              _carrusel.currentState?.irA(SobreSeda.pruebas);
            },
          ),
        ];
      case Seccion.panel:
        return const [];
      case Seccion.perfil:
        return [
          AtajoSeda(id: 'inbox', titulo: 'Inbox', icono: Icons.inbox_outlined, accion: (r) => abrirEnSeda(context, const AvisosScreen(), desde: r, radio: 14)),
          AtajoSeda(id: 'notificaciones', titulo: 'Notificaciones', icono: Icons.notifications_none_rounded, accion: (_) => abrirNotificaciones(context)),
          AtajoSeda(id: 'creditos', titulo: 'Créditos de IA', icono: Icons.bolt_outlined, accion: (r) => abrirEnSeda(context, const CreditosScreen(), desde: r, radio: 14)),
          AtajoSeda(id: 'navegacion', titulo: 'Navegación', icono: Icons.dashboard_customize_outlined, accion: (_) => abrirSelectorVariantes(context)),
          AtajoSeda(id: 'estilo_perfil', titulo: 'Estilo del perfil', icono: Icons.palette_outlined, accion: (_) => abrirSelectorPerfil(context, _estiloPerfil)),
        ];
    }
  }

  // ---------------------------------------------------------------- pintura

  Widget _portada(int i) => _portadas[i] ??= switch (_orden[i]) {
        Seccion.studio => const StudioSeda(),
        Seccion.versus => const VersusSeda(),
        Seccion.panel => const PanelSeda(),
        Seccion.perfil => const PerfilSeda(),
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
          mascara: _mascara,
          child: i == _iDaily
              // Los tres sobres en vertical, con el del daily en medio. Ese es el de siempre; lo que
              // sigue al abrirlo, según «Daily renovado» (siempre envuelto, encendido o no, para que
              // al cambiarlo no se vuelva a montar). Se conserva entero aunque la tira lo saque de su
              // caché: el sobre ya no puede pedirlo él (su keep-alive es ahora de la tira vertical).
              ? _Viva(
                  child: CarruselSobresSeda(
                    key: _carrusel,
                    visible: _dailyVisible,
                    tema: tema,
                    alCambiar: _alCambiarSobre,
                    daily: (visible) => DailyAlternativoSeda(
                      child: QuizScreen(
                        key: const ValueKey('quiz'),
                        onPackStateChanged: (abriendose) {
                          if (abriendose != _sobreAbriendose) setState(() => _sobreAbriendose = abriendose);
                        },
                        isVisible: visible,
                        justOnboarded: widget.justOnboarded,
                      ),
                    ),
                  ),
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
        builder: (context, p, contenido) => Transform.scale(
          scale: 1 - 0.075 * p,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34 * p),
            clipBehavior: p > 0.001 ? Clip.antiAlias : Clip.none,
            child: contenido,
          ),
        ),
        // Su propia capa: mientras retrocede solo cambian la escala y el recorte, y la portada no
        // tiene que volver a pintarse en cada fotograma de la transición.
        child: RepaintBoundary(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<EstiloStudioSeda>.value(value: _estiloStudio),
              ChangeNotifierProvider<EstiloPanelSeda>.value(value: _estiloPanel),
              ChangeNotifierProvider<EstiloDailySeda>.value(value: _estiloDaily),
              ChangeNotifierProvider<EstiloPerfilSeda>.value(value: _estiloPerfil),
              ChangeNotifierProvider<EstiloVersusSeda>.value(value: _estiloVersus),
            ],
            child: _contenido(size, tema, paginas),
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
              zona: _enDaily && _sobreAbriendose && _sobre == SobreSeda.daily ? zona : null,
              alCambiar: (_) => _recogida.value = false,
              precargar: _precargado,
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

/// Una sección de la tira. Sin transformaciones: la tira es continua, como la app de siempre, y
/// las secciones se mueven juntas. Lo único que hace es parar las animaciones de lo que no se ve
/// (ni un trozo): una sección precargada no gasta fotogramas.
class _CapaPagina extends StatelessWidget {
  const _CapaPagina({super.key, required this.indice, required this.mascara, required this.child});

  final int indice;
  final ValueListenable<int> mascara;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: mascara,
      child: child,
      builder: (context, m, hijo) => TickerMode(enabled: (m & (1 << indice)) != 0, child: hijo!),
    );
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

/// La tira de la D: un `PageView`, como la app de siempre, con muelle propio (asienta rápido y sin
/// rebote de goma) y dos añadidos:
///  - mientras el sobre se abre, los arrastres que nacen en su zona no mueven las secciones;
///  - con [precargar], mantiene construidas todas las secciones y no solo las vecinas, para que al
///    deslizar ninguna se monte por el camino.
class _PaginasConZona extends StatefulWidget {
  const _PaginasConZona({
    required this.controlador,
    required this.zona,
    required this.alCambiar,
    required this.precargar,
    required this.children,
  });

  final PageController controlador;
  final Rect? zona;
  final ValueChanged<int> alCambiar;
  final bool precargar;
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
        // 1 = las vecinas (lo de `allowImplicitScrolling`); precargando, todas.
        scrollCacheExtent: ScrollCacheExtent.viewport(widget.precargar ? (widget.children.length - 1).toDouble() : 1),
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
