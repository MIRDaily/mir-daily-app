import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models/tutoriales.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/daily_provider.dart';
import '../../core/services/api_service.dart';
import '../../features/profile/screens/avisos_screen.dart' show GloboAvisos;
import '../../features/progress/widgets/anillo_nivel.dart';
import '../../features/quiz/screens/quiz_screen.dart';
import '../../features/results/results_screen.dart';
import '../../features/resumenes/resumenes_api.dart';
import '../../features/resumenes/resumenes_screen.dart';
import '../../features/simulacro/simulacro_a_medida_sheet.dart';
import '../../features/flashcards/flashcards_screen.dart';
import '../../features/tutorial/tutorial_ancla.dart';
import '../comun/acciones_versus.dart';
import '../comun/ajustes.dart';
import '../comun/destinos.dart';
import '../comun/escaparate_premium.dart';
import '../comun/secciones.dart';
import '../comun/selector_variantes.dart';
import 'hoy_datos.dart';
import 'paginas_hoy.dart';
import 'paleta.dart';
import 'tema_hoy.dart';

/// Las páginas de la C: la portada de hoy y los cuatro capítulos.
enum PaginaHoy { hoy, studio, versus, datos, tu }

PaginaHoy? paginaDe(Seccion s) => switch (s) {
      Seccion.daily => null,
      Seccion.studio => PaginaHoy.studio,
      Seccion.versus => PaginaHoy.versus,
      Seccion.panel => PaginaHoy.datos,
      Seccion.perfil => PaginaHoy.tu,
    };

/// Lo que la C ofrece a sus páginas.
class ControlHoy extends InheritedWidget {
  const ControlHoy({
    super.key,
    required this.abrir,
    required this.volver,
    required this.alDaily,
    required this.paleta,
    required this.datos,
    required this.temaBase,
    required super.child,
  });

  final ValueChanged<PaginaHoy> abrir;
  final VoidCallback volver;
  final VoidCallback alDaily;
  final VoidCallback paleta;
  final HoyDatos datos;

  /// El tema de siempre, para lo que viene del mundo sticker (el Panel, el carné, el progreso).
  final ThemeData temaBase;

  static ControlHoy of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ControlHoy>()!;

  @override
  bool updateShouldNotify(ControlHoy oldWidget) => !identical(temaBase, oldWidget.temaBase);
}

/// Variante C · Hoy.
///
/// Debajo del daily hay una barra: «Buscar o ir a…». Tocarla abre una paleta que encuentra cualquier
/// destino (herramientas, ajustes, acciones). Deslizarla hacia arriba —o tocar HOY— sube la portada
/// de hoy, un periódico que se rehace cada día con lo pendiente. Studio, Versus, Panel y Perfil son
/// capítulos de su índice, y se apilan como páginas: el atrás vuelve a la anterior.
class ArmazonHoy extends StatefulWidget {
  const ArmazonHoy({super.key, required this.puerto, this.justOnboarded = false});

  final PuertoVariante puerto;
  final bool justOnboarded;

  @override
  State<ArmazonHoy> createState() => _ArmazonHoyState();
}

class _ArmazonHoyState extends State<ArmazonHoy> with TickerProviderStateMixin {
  final List<PaginaHoy> _pila = [];
  final Map<PaginaHoy, Widget> _paginas = {};

  late final AnimationController _mov = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final AnimationController _entrada = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.justOnboarded ? 1500 : 700),
  );

  /// La página que está subiendo (se apila) o bajando (se quita).
  PaginaHoy? _sube;
  PaginaHoy? _baja;
  bool _arrastrando = false;
  bool _dailyVisible = true;

  late final HoyDatos _datos = HoyDatos(api: context.read<ApiService>(), resumenes: context.read<ResumenesApi>());

  ThemeData? _base;
  ThemeData? _tema;

  @override
  void initState() {
    super.initState();
    widget.puerto.enganchar(this, irA: _irA, atras: _volver);
    _mov.addListener(_derivar);
    _mov.addStatusListener(_alTerminar);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(Duration(milliseconds: widget.justOnboarded ? 340 : 120), () {
        if (mounted) _entrada.forward();
      });
    });
  }

  @override
  void dispose() {
    widget.puerto.soltar(this);
    _mov.dispose();
    _entrada.dispose();
    _datos.dispose();
    super.dispose();
  }

  ThemeData _temaDe(ThemeData base) {
    if (!identical(base, _base)) {
      _base = base;
      _tema = temaHoy(base);
    }
    return _tema!;
  }

  void _derivar() {
    final v = _mov.value;
    bool visible;
    if (_pila.isEmpty) {
      visible = _baja == null || v > 0.5;
    } else {
      visible = _pila.length == 1 && _sube != null && v < 0.5;
    }
    widget.puerto.ponerEnRaiz(this, _pila.isEmpty && _baja == null && !_arrastrando);
    if (visible != _dailyVisible) setState(() => _dailyVisible = visible);
  }

  void _alTerminar(AnimationStatus s) {
    if (!mounted) return;
    if (s == AnimationStatus.completed) {
      setState(() {
        _sube = null;
        _baja = null;
        _arrastrando = false;
      });
    } else if (s == AnimationStatus.dismissed && _arrastrando) {
      // El arrastre de la portada se quedó corto: vuelve abajo y no se apila.
      setState(() {
        _pila.remove(PaginaHoy.hoy);
        _sube = null;
        _arrastrando = false;
      });
    }
    _derivar();
  }

  // ---------------------------------------------------------------------------
  // Pila
  // ---------------------------------------------------------------------------

  void _abrir(PaginaHoy p) {
    if (_pila.isNotEmpty && _pila.last == p) return;
    if (p == PaginaHoy.hoy) _datos.cargar();
    setState(() {
      _pila.remove(p);
      _pila.add(p);
      _sube = p;
      _baja = null;
      _arrastrando = false;
    });
    _mov.forward(from: 0);
  }

  void _volver() {
    if (_pila.isEmpty) return;
    setState(() {
      _baja = _pila.removeLast();
      _sube = null;
    });
    _mov.forward(from: 0);
  }

  void _alDaily() {
    if (_pila.isEmpty) return;
    setState(() {
      _baja = _pila.last;
      _pila.clear();
      _sube = null;
    });
    _mov.forward(from: 0);
  }

  void _irA(Seccion s) {
    final p = paginaDe(s);
    p == null ? _alDaily() : _abrir(p);
  }

  // Arrastrar la barra hacia arriba sube la portada de hoy siguiendo al dedo.
  void _empiezaArrastre() {
    if (_pila.isNotEmpty || _mov.isAnimating) return;
    _datos.cargar();
    setState(() {
      _pila.add(PaginaHoy.hoy);
      _sube = PaginaHoy.hoy;
      _arrastrando = true;
    });
    _mov.value = 0;
  }

  void _arrastre(double dy, double alto) {
    if (!_arrastrando) return;
    _mov.value = (_mov.value - dy / (alto * 0.8)).clamp(0.0, 1.0);
  }

  void _sueltaArrastre(double velocidad) {
    if (!_arrastrando) return;
    if (velocidad < -400 || (_mov.value > 0.35 && velocidad < 400)) {
      HapticFeedback.lightImpact();
      _mov.forward();
    } else {
      _mov.reverse();
    }
  }

  // ---------------------------------------------------------------------------
  // Paleta
  // ---------------------------------------------------------------------------

  void _paleta() {
    _datos.cargar();
    abrirPaleta(context, entradas: _entradasPaleta(), sugeridas: _sugeridas());
  }

  List<EntradaPaleta> _sugeridas() {
    final daily = context.read<DailyProvider>().status;
    return [
      if (daily != DailyStatus.completed)
        EntradaPaleta(
          id: 'hoy.daily',
          titulo: 'Abrir el sobre de hoy',
          subtitulo: 'Cinco preguntas, una vez al día',
          icono: Icons.mark_email_unread_rounded,
          grupo: GrupoPaleta.paraHoy,
          claves: const ['daily', 'sobre'],
          accion: _alDaily,
        ),
      if (_datos.avisoResumenes case final a?)
        EntradaPaleta(
          id: 'hoy.resumenes',
          titulo: a.titulo,
          subtitulo: a.detalle,
          icono: Icons.text_snippet_rounded,
          grupo: GrupoPaleta.paraHoy,
          accion: () => abrirPantalla(context, const ResumenesScreen()),
        ),
      if (_datos.flashcardsHoy > 0)
        EntradaPaleta(
          id: 'hoy.flashcards',
          titulo: '${_datos.flashcardsHoy} flashcards para hoy',
          icono: Icons.style_rounded,
          grupo: GrupoPaleta.paraHoy,
          accion: () => abrirPantalla(context, const FlashcardsScreen()),
        ),
    ];
  }

  List<EntradaPaleta> _entradasPaleta() {
    final nav = Navigator.of(context, rootNavigator: true);
    final versus = context.read<AccionesVersus>();
    final hecho = context.read<DailyProvider>().status == DailyStatus.completed;
    return [
      EntradaPaleta(id: 'seccion.hoy', titulo: 'Hoy', subtitulo: 'La portada de lo que toca hoy', icono: Icons.newspaper_rounded, grupo: GrupoPaleta.secciones, claves: const ['portada', 'agenda', 'pendiente'], accion: () => _abrir(PaginaHoy.hoy)),
      EntradaPaleta(id: 'seccion.daily', titulo: 'Daily', subtitulo: 'El sobre de hoy', icono: Icons.mark_email_unread_rounded, grupo: GrupoPaleta.secciones, claves: const ['sobre', 'quiz'], accion: _alDaily),
      EntradaPaleta(id: 'seccion.studio', titulo: 'Studio', subtitulo: 'Todas las herramientas de estudio', icono: Icons.style_rounded, grupo: GrupoPaleta.secciones, claves: const ['estudio', 'herramientas'], accion: () => _abrir(PaginaHoy.studio)),
      EntradaPaleta(id: 'seccion.versus', titulo: 'Versus', subtitulo: 'Compite en directo', icono: Icons.bolt_rounded, grupo: GrupoPaleta.secciones, claves: const ['multijugador', 'sala', 'kahoot'], accion: () => _abrir(PaginaHoy.versus)),
      EntradaPaleta(id: 'seccion.panel', titulo: 'Panel', subtitulo: 'Tus estadísticas', icono: Icons.insights_rounded, grupo: GrupoPaleta.secciones, claves: const ['estadisticas', 'datos', 'mas fallada', 'puntos debiles', 'mapa de calor'], accion: () => _abrir(PaginaHoy.datos)),
      EntradaPaleta(id: 'seccion.perfil', titulo: 'Perfil', subtitulo: 'Tu carné, tu nivel y tus ajustes', icono: Icons.person_rounded, grupo: GrupoPaleta.secciones, claves: const ['carne', 'nivel', 'cuenta', 'tu'], accion: () => _abrir(PaginaHoy.tu)),
      for (final h in todasLasHerramientas)
        EntradaPaleta(
          id: 'herramienta.${h.id}',
          titulo: h.titulo,
          subtitulo: h.subtitulo,
          icono: h.icono,
          grupo: GrupoPaleta.herramientas,
          claves: h.claves,
          accion: () => abrirHerramienta(context, h),
        ),
      EntradaPaleta(id: 'accion.amedida', titulo: 'Simulacro a tu medida', subtitulo: 'Una sesión con lo que peor llevas', icono: Icons.psychology_alt_rounded, grupo: GrupoPaleta.acciones, claves: const ['punto debil', 'recomendado'], accion: () => abrirSimulacroAMedida(context)),
      EntradaPaleta(id: 'accion.crear_sala', titulo: 'Crear sala de Versus', icono: Icons.add_rounded, grupo: GrupoPaleta.acciones, claves: const ['versus', 'sala', 'partida'], accion: () => versus.crear(nav)),
      EntradaPaleta(id: 'accion.unirse', titulo: 'Unirse a una sala con código', icono: Icons.login_rounded, grupo: GrupoPaleta.acciones, claves: const ['versus', 'codigo', 'pin'], accion: () => _abrir(PaginaHoy.versus)),
      EntradaPaleta(id: 'accion.escanear', titulo: 'Escanear el QR de una sala', icono: Icons.qr_code_scanner_rounded, grupo: GrupoPaleta.acciones, claves: const ['versus', 'qr', 'camara'], accion: () => versus.escanear(nav)),
      if (hecho)
        EntradaPaleta(id: 'accion.resultados', titulo: 'Resultados del daily de hoy', icono: Icons.fact_check_rounded, grupo: GrupoPaleta.acciones, claves: const ['historias', 'ranking', 'daily'], accion: () => abrirPantalla(context, const ResultsScreen())),
      EntradaPaleta(id: 'accion.premium', titulo: 'Premium', subtitulo: 'Próximamente', icono: Icons.workspace_premium_rounded, grupo: GrupoPaleta.acciones, claves: const ['pro', 'suscripcion'], accion: () => abrirPantalla(context, const EscaparatePremium())),
      EntradaPaleta(id: 'accion.cerrar_sesion', titulo: 'Cerrar sesión', icono: Icons.logout_rounded, grupo: GrupoPaleta.acciones, claves: const ['salir', 'logout'], accion: () => confirmarCerrarSesion(context)),
      for (final e in entradasAjustes(context, escuchar: false))
        EntradaPaleta(
          id: 'ajuste.${e.id}',
          titulo: e.titulo,
          subtitulo: e.subtitulo,
          icono: e.icono,
          grupo: GrupoPaleta.ajustes,
          claves: e.claves,
          accion: e.alTocar,
        ),
    ];
  }

  // ---------------------------------------------------------------------------
  // Pintura
  // ---------------------------------------------------------------------------

  Widget _pagina(PaginaHoy p) => _paginas[p] ??= switch (p) {
        PaginaHoy.hoy => const PortadaDeHoy(),
        PaginaHoy.studio => const CapituloStudio(),
        PaginaHoy.versus => const CapituloVersus(),
        PaginaHoy.datos => const CapituloDatos(),
        PaginaHoy.tu => const CapituloTu(),
      };

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final tema = _temaDe(base);
    final daily = QuizScreen(
      key: const ValueKey('quiz'),
      // La barra va pegada al borde de abajo, por debajo de la leyenda de siglas, y las páginas solo
      // suben desde ella: ningún gesto de la C nace en la zona del sobre.
      onPackStateChanged: (_) {},
      isVisible: _dailyVisible,
      justOnboarded: widget.justOnboarded,
    );
    for (final p in _pila) {
      _pagina(p);
    }
    final montadas = _paginas.keys.toList();

    return ControlHoy(
      abrir: _abrir,
      volver: _volver,
      alDaily: _alDaily,
      paleta: _paleta,
      datos: _datos,
      temaBase: base,
      child: LayoutBuilder(builder: (context, c) {
        final alto = c.maxHeight;
        final barra = _Barra(
          entrada: _entrada,
          justOnboarded: widget.justOnboarded,
          enDaily: _pila.isEmpty,
          onHoy: () => _abrir(PaginaHoy.hoy),
          onDaily: _alDaily,
          onBuscar: _paleta,
          onPerfil: () => _abrir(PaginaHoy.tu),
          onEmpiezaArrastre: _empiezaArrastre,
          onArrastre: (dy) => _arrastre(dy, alto),
          onSuelta: _sueltaArrastre,
        );
        return AnimatedBuilder(
          animation: _mov,
          builder: (context, _) {
            final e = Curves.easeOutCubic.transform(_mov.value);
            final top = _pila.isEmpty ? null : _pila.last;
            // Debajo de la que se mueve: la anterior de la pila (o el daily).
            PaginaHoy? debajo;
            double yDebajo = 0;
            double velo = 0;
            if (_sube != null) {
              debajo = _pila.length >= 2 ? _pila[_pila.length - 2] : null;
              yDebajo = -28 * e;
              velo = 0.10 * e;
            } else if (_baja != null) {
              debajo = top;
              yDebajo = -28 * (1 - e);
              velo = 0.10 * (1 - e);
            }
            final hayMovimiento = _sube != null || _baja != null;

            final capas = <({int z, Widget w})>[];
            // El daily, siempre montado.
            final dailyDebajo = hayMovimiento && debajo == null;
            capas.add((
              z: 0,
              w: _Capa(
                key: const ValueKey('c.capa.daily'),
                vista: _pila.isEmpty || dailyDebajo || (_sube != null && _pila.length == 1),
                interactiva: _pila.isEmpty && !hayMovimiento,
                y: dailyDebajo ? yDebajo : 0,
                velo: dailyDebajo ? velo : 0,
                sombra: false,
                child: daily,
              ),
            ));
            for (final p in montadas) {
              final enPila = _pila.indexOf(p);
              final esTop = p == top;
              final esDebajo = p == debajo;
              double y = 0;
              var vista = false;
              var z = 1 + (enPila < 0 ? 0 : enPila);
              if (p == _sube) {
                y = (1 - e) * alto;
                vista = true;
                z = 100;
              } else if (p == _baja) {
                y = e * alto;
                vista = true;
                z = 100;
              } else if (esDebajo) {
                y = yDebajo;
                vista = true;
              } else if (esTop && !hayMovimiento) {
                vista = true;
              }
              capas.add((
                z: z,
                w: _Capa(
                  key: ValueKey('c.capa.${p.name}'),
                  vista: vista,
                  interactiva: esTop && !hayMovimiento,
                  y: y,
                  velo: esDebajo ? velo : 0,
                  sombra: true,
                  child: Theme(data: tema, child: _pagina(p)),
                ),
              ));
            }
            capas.sort((a, b) => a.z.compareTo(b.z));
            return Stack(children: [
              for (final c in capas) c.w,
              Positioned(left: 0, right: 0, bottom: 0, child: Theme(data: tema, child: barra)),
            ]);
          },
        );
      }),
    );
  }
}

class _Capa extends StatelessWidget {
  const _Capa({
    super.key,
    required this.vista,
    required this.interactiva,
    required this.y,
    required this.velo,
    required this.sombra,
    required this.child,
  });

  final bool vista;
  final bool interactiva;
  final double y;
  final double velo;
  final bool sombra;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !interactiva,
        child: TickerMode(
          enabled: vista,
          child: Offstage(
            offstage: !vista,
            child: Transform.translate(
              offset: Offset(0, y),
              child: DecoratedBox(
                // El canto de la página que sube: una sombra corta, como papel sobre papel.
                decoration: BoxDecoration(
                  boxShadow: sombra && y > 1
                      ? [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 14, offset: const Offset(0, -4))]
                      : const [],
                ),
                child: Stack(children: [
                  Positioned.fill(child: child),
                  Positioned.fill(
                    child: IgnorePointer(child: ColoredBox(color: Colors.black.withValues(alpha: velo.clamp(0.0, 1.0)))),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La barra de la C: HOY (o volver al daily), el buscador y tu avatar con el nivel y los avisos. Es
/// el elemento principal de navegación: tocar busca, deslizar sube la portada de hoy, mantener
/// pulsado cambia de variante.
class _Barra extends StatelessWidget {
  const _Barra({
    required this.entrada,
    required this.justOnboarded,
    required this.enDaily,
    required this.onHoy,
    required this.onDaily,
    required this.onBuscar,
    required this.onPerfil,
    required this.onEmpiezaArrastre,
    required this.onArrastre,
    required this.onSuelta,
  });

  final Animation<double> entrada;
  final bool justOnboarded;
  final bool enDaily;
  final VoidCallback onHoy;
  final VoidCallback onDaily;
  final VoidCallback onBuscar;
  final VoidCallback onPerfil;
  final VoidCallback onEmpiezaArrastre;
  final ValueChanged<double> onArrastre;
  final ValueChanged<double> onSuelta;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final hoy = DateTime.now();
    final curva = CurvedAnimation(parent: entrada, curve: justOnboarded ? Curves.easeOutBack : Curves.easeOutCubic);
    final avatarId = context.select<AuthProvider, int>((a) => a.profile?.avatarId ?? 1);

    final barra = Container(
      height: 58,
      decoration: BoxDecoration(
        color: kPapel,
        border: Border.all(color: kTinta, width: 1.5),
        boxShadow: const [BoxShadow(color: kTinta, offset: Offset(0, 3))],
      ),
      child: Row(children: [
        // HOY / volver al daily.
        GestureDetector(
          key: ValueKey(enDaily ? 'c.hoy' : 'c.daily'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            enDaily ? onHoy() : onDaily();
          },
          child: SizedBox(
            width: 62,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: enDaily
                  ? Column(key: const ValueKey('hoy'), mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('${hoy.day}', style: const TextStyle(color: kRojo, fontSize: 20, fontWeight: FontWeight.w900, height: 1)),
                      const Text('HOY', style: TextStyle(color: kTinta, fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 1.6)),
                    ])
                  : const Column(key: ValueKey('daily'), mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.mark_email_unread_rounded, color: kTinta, size: 22),
                      Text('DAILY', style: TextStyle(color: kTinta, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
                    ]),
            ),
          ),
        ),
        Container(width: 1.5, color: kTinta),
        Expanded(
          child: GestureDetector(
            key: const ValueKey('c.buscar'),
            behavior: HitTestBehavior.opaque,
            onTap: onBuscar,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                Icon(Icons.search_rounded, color: kTinta, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text('Buscar o ir a…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: kTintaSuave, fontSize: 15.5, fontWeight: FontWeight.w500)),
                ),
              ]),
            ),
          ),
        ),
        GestureDetector(
          key: const ValueKey('c.avatar'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onPerfil();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 12, 0),
            child: GloboAvisos(
              child: AnilloNivel(
                lado: 40,
                child: ClipOval(child: SizedBox(width: 40, height: 40, child: imagenAvatar(avatarId))),
              ),
            ),
          ),
        ),
      ]),
    );

    return TutorialAncla(
      nombre: anclaNavPestanas,
      child: GestureDetector(
        key: const ValueKey('c.barra'),
        behavior: HitTestBehavior.translucent,
        onLongPress: () {
          HapticFeedback.heavyImpact();
          abrirSelectorVariantes(context);
        },
        onVerticalDragStart: (_) => onEmpiezaArrastre(),
        onVerticalDragUpdate: (d) => onArrastre(d.delta.dy),
        onVerticalDragEnd: (d) => onSuelta(d.primaryVelocity ?? 0),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 6, 12, pad.bottom + 10),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: AnimatedBuilder(
                animation: curva,
                child: barra,
                builder: (context, child) {
                  final v = curva.value;
                  return Opacity(
                    opacity: entrada.value.clamp(0.0, 1.0),
                    child: Transform.translate(offset: Offset(0, (1 - v) * (justOnboarded ? 140 : 80)), child: child),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
