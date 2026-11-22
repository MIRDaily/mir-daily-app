import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/tutoriales.dart';
import '../../features/profile/screens/avisos_screen.dart' show GloboAvisos;
import '../../features/progress/widgets/anillo_nivel.dart';
import '../../features/quiz/screens/quiz_screen.dart';
import '../../features/tutorial/tutorial_ancla.dart';
import '../comun/destinos.dart';
import '../comun/secciones.dart';
import '../comun/selector_variantes.dart';
import 'portadas_orbita.dart';
import 'tema_orbita.dart';

/// Variante B · Órbita.
///
/// Un solo botón —el orbe, abajo en el centro— lo abre todo:
///  - tocarlo despliega las cinco secciones en arco y hunde lo de detrás en cristal oscuro;
///  - arrastrar desde él y soltar sobre una sección lleva allí, sin pasos intermedios;
///  - quedarse un instante sobre Studio abre un segundo arco con las ocho herramientas: cualquier
///    herramienta queda a un solo gesto desde cualquier sitio (también desde el daily).
///
/// Las secciones viven en profundidad: la que se va retrocede y la nueva llega hacia ti. El daily es
/// de papel y lo de alrededor es de noche; el orbe, oscuro sobre el papel, es el puente.
class ArmazonOrbita extends StatefulWidget {
  const ArmazonOrbita({super.key, required this.puerto, this.justOnboarded = false});

  final PuertoVariante puerto;
  final bool justOnboarded;

  @override
  State<ArmazonOrbita> createState() => _ArmazonOrbitaState();
}

/// Las secciones en el arco, de izquierda a derecha (el daily, arriba del todo).
const List<Seccion> _arco = [Seccion.studio, Seccion.versus, Seccion.daily, Seccion.panel, Seccion.perfil];

String _corto(Herramienta h) => switch (h.id) {
      'mapas' => 'Mapas',
      'minijuegos' => 'Juegos',
      _ => h.titulo,
    };

class _ArmazonOrbitaState extends State<ArmazonOrbita> with TickerProviderStateMixin {
  Seccion _seccion = Seccion.daily;
  Seccion? _anterior;
  final Set<Seccion> _montadas = {Seccion.daily};
  final Map<Seccion, Widget> _portadas = {};

  late final AnimationController _paso = AnimationController(vsync: this, duration: const Duration(milliseconds: 440));
  late final AnimationController _anillo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    reverseDuration: const Duration(milliseconds: 220),
  );
  late final AnimationController _herramientasCtrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  late final AnimationController _entrada = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.justOnboarded ? 1500 : 700),
  );

  bool _abierto = false;
  bool _herramientas = false;
  bool _arrastrando = false;

  /// Lo que hay bajo el dedo al arrastrar: el índice en el arco de secciones o en el de herramientas.
  int? _sobre;
  Timer? _esperaStudio;

  bool _dailyVisible = true;
  final GlobalKey _raiz = GlobalKey();

  // El tema de la noche se calcula una vez por tema base: si se rehiciera en cada `build`, cada
  // apertura del anillo redibujaría todas las portadas que leen el tema.
  ThemeData? _base;
  ThemeData? _tema;

  ThemeData _temaNoche(ThemeData base) {
    if (!identical(base, _base)) {
      _base = base;
      _tema = temaOrbita(base);
    }
    return _tema!;
  }

  @override
  void initState() {
    super.initState();
    widget.puerto.enganchar(this, irA: _irA, atras: _atras);
    _paso.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => _anterior = null);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(Duration(milliseconds: widget.justOnboarded ? 340 : 120), () {
        if (mounted) _entrada.forward();
      });
    });
  }

  @override
  void dispose() {
    widget.puerto.soltar(this);
    _esperaStudio?.cancel();
    _paso.dispose();
    _anillo.dispose();
    _herramientasCtrl.dispose();
    _entrada.dispose();
    super.dispose();
  }

  void _actualizarDerivados() {
    final visible = _seccion == Seccion.daily && !_abierto;
    widget.puerto.ponerEnRaiz(this, _seccion == Seccion.daily && !_abierto);
    if (visible != _dailyVisible) _dailyVisible = visible;
  }

  // ---------------------------------------------------------------------------
  // Navegación
  // ---------------------------------------------------------------------------

  void _irA(Seccion s) {
    _cerrarAnillo();
    if (s == _seccion) return;
    HapticFeedback.selectionClick();
    setState(() {
      _anterior = _seccion;
      _seccion = s;
      _montadas.add(s);
      _actualizarDerivados();
    });
    _paso.forward(from: 0);
  }

  void _atras() {
    if (_abierto) {
      _cerrarAnillo();
    } else if (_seccion != Seccion.daily) {
      _irA(Seccion.daily);
    }
  }

  void _abrirAnillo({required bool arrastrando}) {
    HapticFeedback.lightImpact();
    setState(() {
      _abierto = true;
      _arrastrando = arrastrando;
      _herramientas = false;
      _sobre = null;
      _actualizarDerivados();
    });
    _herramientasCtrl.value = 0;
    _anillo.forward();
  }

  void _cerrarAnillo() {
    _esperaStudio?.cancel();
    if (!_abierto) return;
    setState(() {
      _abierto = false;
      _arrastrando = false;
      _sobre = null;
      _actualizarDerivados();
    });
    _anillo.reverse();
  }

  void _verHerramientas(bool si) {
    if (si == _herramientas) return;
    if (si) HapticFeedback.mediumImpact();
    setState(() {
      _herramientas = si;
      _sobre = null;
    });
    si ? _herramientasCtrl.forward() : _herramientasCtrl.reverse();
  }

  void _abrirHerramientaDesdeAnillo(Herramienta h, Rect? desde) {
    _cerrarAnillo();
    abrirHerramienta(context, h, desde: desde);
  }

  // ---------------------------------------------------------------------------
  // Geometría del arco
  // ---------------------------------------------------------------------------

  Offset _centroOrbe(Size s, EdgeInsets pad) => Offset(s.width / 2, s.height - pad.bottom - 22 - 41);

  double _radio(Size s) => math.min(math.min(s.width / 2 - 44, 150), s.height * 0.32);

  Offset _posSeccion(int i, Size s, EdgeInsets pad, double t) {
    final ang = math.pi - i * math.pi / 4;
    final r = _radio(s) * t;
    final c = _centroOrbe(s, pad);
    return c + Offset(math.cos(ang) * r, -math.sin(ang) * r);
  }

  /// El arco de herramientas va en dos filas: cinco fuera y tres dentro, para que no se pisen ni
  /// las etiquetas en un móvil de 360.
  static const List<int> _fuera = [0, 1, 2, 5, 6]; // Mazos, Flashcards, Simulacros, Resúmenes, Biblioteca
  static const List<int> _dentro = [3, 4, 7]; // Electros, Mapas, Juegos

  double _radioHerramientas(Size s) => math.min(math.min(s.width / 2 - 34, 176), s.height * 0.4);

  Offset _posHerramienta(int i, Size s, EdgeInsets pad, double t) {
    final c = _centroOrbe(s, pad);
    final r = _radioHerramientas(s);
    final double ang;
    final double radio;
    final fuera = _fuera.indexOf(i);
    if (fuera >= 0) {
      ang = math.pi * (165 - fuera * 37.5) / 180;
      radio = r;
    } else {
      ang = math.pi * (135 - _dentro.indexOf(i) * 45) / 180;
      radio = r * 0.58;
    }
    return c + Offset(math.cos(ang) * radio * t, -math.sin(ang) * radio * t);
  }

  int? _objetivo(Offset local, Size s, EdgeInsets pad) {
    if (_herramientas) {
      if ((local - _centroOrbe(s, pad)).distance < 46) return -1; // de vuelta a las secciones
      for (var i = 0; i < herramientasStudio.length; i++) {
        if ((local - _posHerramienta(i, s, pad, 1)).distance < 34) return i;
      }
      return null;
    }
    for (var i = 0; i < _arco.length; i++) {
      if ((local - _posSeccion(i, s, pad, 1)).distance < 40) return i;
    }
    return null;
  }

  void _alArrastrar(Offset global, Size s, EdgeInsets pad) {
    final box = _raiz.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(global);
    final o = _objetivo(local, s, pad);
    if (_herramientas && o == -1) {
      _verHerramientas(false);
      return;
    }
    if (o == _sobre) return;
    if (o != null) HapticFeedback.selectionClick();
    setState(() => _sobre = o);
    _esperaStudio?.cancel();
    if (!_herramientas && o != null && _arco[o] == Seccion.studio) {
      _esperaStudio = Timer(const Duration(milliseconds: 380), () {
        if (mounted && _arrastrando && _sobre == o) _verHerramientas(true);
      });
    }
  }

  void _alSoltar(Size s, EdgeInsets pad) {
    _esperaStudio?.cancel();
    final o = _sobre;
    if (o == null || o < 0) {
      _cerrarAnillo();
      return;
    }
    if (_herramientas) {
      final h = herramientasStudio[o];
      final c = _posHerramienta(o, s, pad, 1);
      _abrirHerramientaDesdeAnillo(h, Rect.fromCircle(center: c, radius: 26));
    } else {
      _irA(_arco[o]);
    }
  }

  // ---------------------------------------------------------------------------
  // Pintura
  // ---------------------------------------------------------------------------

  Widget _portada(Seccion s) => _portadas[s] ??= switch (s) {
        Seccion.studio => const PortadaStudioOrbita(),
        Seccion.versus => const PortadaVersusOrbita(),
        Seccion.panel => const PortadaPanelOrbita(),
        Seccion.perfil => const PortadaPerfilOrbita(),
        Seccion.daily => const SizedBox.shrink(),
      };

  @override
  Widget build(BuildContext context) {
    final daily = QuizScreen(
      key: const ValueKey('quiz'),
      // El orbe está en el borde de abajo, lejos de la zona del sobre, y el anillo solo se abre desde
      // él: ningún gesto de la órbita puede quitarle el arrastre al sobre.
      onPackStateChanged: (_) {},
      isVisible: _dailyVisible,
      justOnboarded: widget.justOnboarded,
    );
    final temaClaro = Theme.of(context);
    final tema = _temaNoche(temaClaro);
    // La sección actual, encima: la que llega se pinta sobre la que se va.
    final orden = [..._montadas.where((s) => s != _seccion), _seccion];

    return LayoutBuilder(
      key: _raiz,
      builder: (context, c) {
        final size = c.biggest;
        final pad = MediaQuery.paddingOf(context);
        return Stack(children: [
          const Positioned.fill(child: FondoNoche()),
          // Las secciones, con estructura fija (posición, visibilidad, opacidad, escala): cambiar de
          // forma desmontaría la portada, o el sobre.
          for (final s in orden)
            _CapaProfundidad(
              key: ValueKey('b.capa.${s.name}'),
              paso: _paso,
              esActual: s == _seccion,
              esAnterior: s == _anterior,
              interactiva: s == _seccion && !_abierto,
              child: s == Seccion.daily
                  ? daily
                  : Theme(
                      data: tema,
                      child: _ProveedorTemaClaro(tema: temaClaro, child: _portada(s)),
                    ),
            ),
          // El anillo.
          Positioned.fill(
            child: AnimatedBuilder(
              animation: Listenable.merge([_anillo, _herramientasCtrl]),
              builder: (context, _) => _pintarAnillo(size, pad),
            ),
          ),
          // El orbe, encima de todo.
          Positioned(
            left: _centroOrbe(size, pad).dx - 41,
            top: _centroOrbe(size, pad).dy - 41,
            width: 82,
            height: 82,
            child: _orbe(size, pad),
          ),
        ]);
      },
    );
  }

  Widget _orbe(Size size, EdgeInsets pad) {
    final curva = CurvedAnimation(parent: _entrada, curve: widget.justOnboarded ? Curves.easeOutBack : Curves.easeOutCubic);
    final nucleo = AnimatedBuilder(
      animation: _anillo,
      builder: (context, _) {
        final t = _anillo.value;
        return Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              center: Alignment(-0.3, -0.4),
              colors: [Color(0xFF3B4686), kNocheMedia, kNoche],
              stops: [0, 0.6, 1],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.28 + 0.3 * t), width: 1.5),
            boxShadow: [
              BoxShadow(color: kLuz.withValues(alpha: 0.35 + 0.3 * t), blurRadius: 22 + 10 * t, spreadRadius: -2),
              BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 6)),
            ],
          ),
          child: Transform.rotate(
            angle: t * math.pi / 4,
            child: Icon(t > 0.5 ? Icons.add_rounded : _seccion.icono, color: Colors.white, size: 30),
          ),
        );
      },
    );

    return TutorialAncla(
      nombre: anclaNavPestanas,
      child: Semantics(
        button: true,
        label: 'Navegación: ${_seccion.titulo}. Toca para ver las secciones',
        child: GestureDetector(
          key: const ValueKey('b.orbe'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _abierto ? _cerrarAnillo() : _abrirAnillo(arrastrando: false),
          onLongPress: () {
            HapticFeedback.heavyImpact();
            _cerrarAnillo();
            abrirSelectorVariantes(context);
          },
          onPanStart: (_) => _abrirAnillo(arrastrando: true),
          onPanUpdate: (d) => _alArrastrar(d.globalPosition, size, pad),
          onPanEnd: (_) => _alSoltar(size, pad),
          onPanCancel: _cerrarAnillo,
          child: AnimatedBuilder(
            animation: curva,
            child: GloboAvisos(child: AnilloNivel(lado: 82, child: nucleo)),
            builder: (context, child) {
              final v = curva.value;
              return Opacity(
                opacity: _entrada.value.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, (1 - v) * (widget.justOnboarded ? 160 : 90)),
                  child: Transform.scale(scale: widget.justOnboarded ? 0.6 + 0.4 * v : 1, child: child),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _pintarAnillo(Size size, EdgeInsets pad) {
    final t = Curves.easeOut.transform(_anillo.value);
    if (_anillo.isDismissed) return const SizedBox.shrink();
    final h = Curves.easeOutCubic.transform(_herramientasCtrl.value);
    final centro = _centroOrbe(size, pad);

    final hijos = <Widget>[
      // El papel (o la noche) se hunde detrás: desenfoque y velo. Tocar fuera cierra.
      Positioned.fill(
        child: GestureDetector(
          key: const ValueKey('b.velo'),
          behavior: HitTestBehavior.opaque,
          onTap: _cerrarAnillo,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 14 * t, sigmaY: 14 * t),
            child: ColoredBox(color: kNoche.withValues(alpha: 0.86 * t)),
          ),
        ),
      ),
      // Un halo que sale del orbe.
      Positioned(
        left: centro.dx - 220,
        top: centro.dy - 220,
        width: 440,
        height: 440,
        child: IgnorePointer(
          child: Opacity(
            opacity: t,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [kLuz.withValues(alpha: 0.22), kLuz.withValues(alpha: 0)]),
              ),
            ),
          ),
        ),
      ),
    ];

    // Las secciones.
    for (var i = 0; i < _arco.length; i++) {
      final s = _arco[i];
      final aparicion = Curves.easeOutBack.transform(((t * 1.25) - i * 0.06).clamp(0.0, 1.0));
      final pos = _posSeccion(i, size, pad, aparicion * (1 - 0.35 * h));
      hijos.add(Positioned(
        left: pos.dx - 36,
        top: pos.dy - 30,
        width: 72,
        child: IgnorePointer(
          ignoring: h > 0.01 || t < 0.9,
          child: Opacity(
            opacity: (aparicion * (1 - h)).clamp(0.0, 1.0),
            child: _Satelite(
              key: ValueKey('b.sat.${s.name}'),
              icono: s.icono,
              etiqueta: s.titulo,
              color: colorOrbita(i),
              encendido: !_herramientas && _sobre == i,
              actual: s == _seccion,
              onTap: () => s == Seccion.studio ? _verHerramientas(true) : _irA(s),
            ),
          ),
        ),
      ));
    }

    // Las herramientas (segundo arco).
    if (h > 0) {
      for (var i = 0; i < herramientasStudio.length; i++) {
        final her = herramientasStudio[i];
        final ap = Curves.easeOutBack.transform(((h * 1.3) - i * 0.04).clamp(0.0, 1.0));
        final pos = _posHerramienta(i, size, pad, ap);
        hijos.add(Positioned(
          left: pos.dx - 34,
          top: pos.dy - 26,
          width: 68,
          child: IgnorePointer(
            ignoring: h < 0.9,
            child: Opacity(
              opacity: ap.clamp(0.0, 1.0),
              child: Builder(
                builder: (ctx) => _Satelite(
                  key: ValueKey('b.her.${her.id}'),
                  icono: her.icono,
                  etiqueta: _corto(her),
                  color: her.color,
                  pequeno: true,
                  encendido: _herramientas && _sobre == i,
                  onTap: () => _abrirHerramientaDesdeAnillo(her, rectDe(ctx)),
                ),
              ),
            ),
          ),
        ));
      }
      // Ir a la portada de Studio, o volver a las secciones.
      hijos.add(Positioned(
        left: 0,
        right: 0,
        top: math.max(pad.top + 18, centro.dy - _radioHerramientas(size) - 110),
        child: Opacity(
          opacity: h,
          child: IgnorePointer(
            ignoring: h < 0.9,
            child: Center(
              child: Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
                _Chip(
                  key: const ValueKey('b.abrir.studio'),
                  texto: 'Abrir Studio',
                  icono: Icons.style_rounded,
                  onTap: () => _irA(Seccion.studio),
                ),
                _Chip(
                  key: const ValueKey('b.volver.secciones'),
                  texto: 'Secciones',
                  icono: Icons.arrow_back_rounded,
                  onTap: () => _verHerramientas(false),
                ),
              ]),
            ),
          ),
        ),
      ));
    }

    // Qué hacer, encima del arco.
    final pista = _arrastrando
        ? (_herramientas
            ? (_sobre != null && _sobre! >= 0 ? 'Suelta para abrir ${herramientasStudio[_sobre!].titulo}' : 'Vuelve al centro para las secciones')
            : (_sobre != null ? 'Suelta para ir a ${_arco[_sobre!].titulo}' : 'Arrastra hasta una sección · espera en Studio'))
        : (_herramientas ? 'Elige una herramienta' : 'Toca una sección');
    hijos.add(Positioned(
      left: 24,
      right: 24,
      top: centro.dy + 42,
      child: IgnorePointer(
        child: Opacity(
          opacity: t * 0.9,
          child: Text(pista,
              textAlign: TextAlign.center,
              style: const TextStyle(color: kTextoNocheSuave, fontSize: 12, fontWeight: FontWeight.w500, letterSpacing: 0.3)),
        ),
      ),
    ));

    return Stack(clipBehavior: Clip.none, children: hijos);
  }
}

/// Deja el tema claro de la app a mano dentro de la noche, para las «ventanas» de papel.
class _ProveedorTemaClaro extends InheritedWidget {
  const _ProveedorTemaClaro({required this.tema, required super.child});

  final ThemeData tema;

  @override
  bool updateShouldNotify(_ProveedorTemaClaro old) => old.tema != tema;
}

ThemeData temaClaroDe(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<_ProveedorTemaClaro>()?.tema ?? Theme.of(context);

/// Una sección en profundidad: la actual llega desde cerca (se encoge hasta su sitio y aparece), la
/// anterior se aleja (se encoge y se apaga). Las demás, montadas pero sin pintar ni animar.
class _CapaProfundidad extends StatelessWidget {
  const _CapaProfundidad({
    super.key,
    required this.paso,
    required this.esActual,
    required this.esAnterior,
    required this.interactiva,
    required this.child,
  });

  final Animation<double> paso;
  final bool esActual;
  final bool esAnterior;
  final bool interactiva;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final vista = esActual || esAnterior;
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !interactiva,
        child: TickerMode(
          enabled: vista,
          child: Offstage(
            offstage: !vista,
            child: AnimatedBuilder(
              animation: paso,
              child: child,
              builder: (context, child) {
                final v = paso.isAnimating || (esAnterior && !paso.isCompleted) ? paso.value : 1.0;
                double escala = 1;
                double opacidad = 1;
                if (esActual && paso.isAnimating) {
                  final e = Curves.easeOutCubic.transform(v);
                  escala = 1.12 - 0.12 * e;
                  opacidad = const Interval(0.25, 1, curve: Curves.easeOut).transform(v);
                } else if (esAnterior) {
                  final e = Curves.easeInOutCubic.transform(v);
                  escala = 1 - 0.14 * e;
                  opacidad = 1 - const Interval(0, 0.6, curve: Curves.easeIn).transform(v);
                }
                return Opacity(
                  opacity: opacidad,
                  child: Transform.scale(scale: escala, child: child),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Satelite extends StatelessWidget {
  const _Satelite({
    super.key,
    required this.icono,
    required this.etiqueta,
    required this.color,
    required this.onTap,
    this.encendido = false,
    this.actual = false,
    this.pequeno = false,
  });

  final IconData icono;
  final String etiqueta;
  final Color color;
  final VoidCallback onTap;
  final bool encendido;
  final bool actual;
  final bool pequeno;

  @override
  Widget build(BuildContext context) {
    final lado = pequeno ? 50.0 : 58.0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedScale(
          scale: encendido ? 1.18 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: Container(
            width: lado,
            height: lado,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white.withValues(alpha: encendido ? 0.3 : 0.16), Colors.white.withValues(alpha: 0.05)],
              ),
              border: Border.all(color: (encendido || actual) ? color : Colors.white24, width: encendido ? 2 : 1.2),
              boxShadow: [BoxShadow(color: color.withValues(alpha: encendido ? 0.7 : 0.25), blurRadius: encendido ? 26 : 14, spreadRadius: -2)],
            ),
            child: Icon(icono, color: encendido ? Colors.white : color, size: pequeno ? 22 : 26),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          etiqueta,
          maxLines: 1,
          overflow: TextOverflow.visible,
          softWrap: false,
          style: TextStyle(
            color: encendido ? Colors.white : kTextoNoche.withValues(alpha: 0.82),
            fontSize: pequeno ? 10 : 11,
            fontWeight: actual || encendido ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.texto, required this.icono, required this.onTap});

  final String texto;
  final IconData icono;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: Colors.white.withValues(alpha: 0.1),
            border: Border.all(color: Colors.white24),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icono, size: 16, color: kTextoNoche),
            const SizedBox(width: 6),
            Text(texto, style: const TextStyle(color: kTextoNoche, fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}
