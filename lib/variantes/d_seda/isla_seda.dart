import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/models/tutoriales.dart';
import '../../core/providers/auth_provider.dart';
import '../../features/profile/screens/avisos_screen.dart' show GloboAvisos;
import '../../features/progress/widgets/anillo_nivel.dart';
import '../../features/tutorial/tutorial_ancla.dart';
import 'tema_seda.dart';

/// Un icono de la isla.
class ItemIsla {
  const ItemIsla({required this.clave, required this.nombre, required this.icono, required this.activo, this.perfil = false});

  final String clave;
  final String nombre;
  final IconData icono;
  final IconData activo;

  /// Lleva el aro del nivel y el globo de avisos.
  final bool perfil;
}

/// Un atajo de la pulsación larga.
class AtajoSeda {
  const AtajoSeda({required this.id, required this.titulo, required this.icono, required this.accion});

  final String id;
  final String titulo;
  final IconData icono;

  /// Recibe el rectángulo de su fila en el menú: lo que abra puede crecer desde ahí.
  final void Function(Rect? desde) accion;
}

/// La isla de la variante D: una barra flotante de cristal claro con una lente que viaja como un
/// líquido.
///
/// - La lente sigue a la página (también mientras se desliza la pantalla) con DOS muelles, uno por
///   borde: el de delante es más rígido que el de detrás, así que al viajar se estira y al llegar se
///   recoge. Es física de verdad (integrada en cada fotograma), no una curva.
/// - Deslizar el dedo por la isla mueve la lente bajo el dedo, agranda lo que pasa por debajo, da un
///   toque háptico en cada sección y enseña su nombre; al soltar, lleva allí.
/// - La pulsación larga despliega los atajos de ese icono, que se eligen arrastrando y soltando.
/// - Al leer (scroll hacia abajo) se recoge en una píldora con el icono activo.
///
/// Solo se repinta mientras algo se mueve: la física se para sola cuando la lente se posa.
class IslaSeda extends StatefulWidget {
  const IslaSeda({
    super.key,
    required this.items,
    required this.pagina,
    required this.recogida,
    required this.menu,
    required this.alIr,
    required this.alDesplegar,
    required this.atajos,
    this.justOnboarded = false,
  });

  final List<ItemIsla> items;

  /// La posición continua de las páginas (0…n-1).
  final ValueListenable<double> pagina;
  final ValueListenable<bool> recogida;

  /// El icono cuyos atajos están abiertos (null = ninguno). Lo lee el armazón para el atrás.
  final ValueNotifier<int?> menu;
  final ValueChanged<int> alIr;
  final VoidCallback alDesplegar;
  final List<AtajoSeda> Function(int indice) atajos;
  final bool justOnboarded;

  @override
  State<IslaSeda> createState() => _IslaSedaState();
}

class _IslaSedaState extends State<IslaSeda> with TickerProviderStateMixin {
  // ---------------------------------------------------------------- la lente
  static const double _anchoLente = 0.8; // en unidades de hueco
  double _izq = 0, _der = 0, _vIzq = 0, _vDer = 0, _objetivo = 0;
  late final Ticker _fisica = createTicker(_paso);
  Duration _ultimo = Duration.zero;
  final ValueNotifier<int> _repinta = ValueNotifier(0);

  /// Mientras la lente va hacia un destino pedido (toque o arrastre), la página la sigue a ella, no
  /// al revés.
  int? _destino;

  // ------------------------------------------------------------- el arrastre
  bool _arrastrando = false;
  int _sobre = 0;
  late final AnimationController _lupa = AnimationController.unbounded(vsync: this, value: 0);

  // ------------------------------------------------------- recogida / entrada
  late final AnimationController _abierta = AnimationController.unbounded(vsync: this, value: 1);
  late final AnimationController _entrada = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.justOnboarded ? 1300 : 650),
  );

  // ---------------------------------------------------------------- atajos
  late final AnimationController _menuCtrl = AnimationController.unbounded(vsync: this, value: 0);
  int? _atajoSobre;
  List<AtajoSeda> _atajosAbiertos = const [];
  Rect? _rectMenuVisible;

  // ------------------------------------------------------ la foto del perfil
  /// La foto de Perfil, hecha una vez por avatar: la isla se repinta en cada fotograma del arrastre y
  /// así la imagen no se vuelve a montar.
  int? _avatarId;
  int? _fotoDe;
  Widget? _foto;

  Widget _fotoPerfil() {
    final id = _avatarId;
    if (id == null) return const SizedBox.shrink();
    if (_fotoDe != id || _foto == null) {
      _fotoDe = id;
      _foto = Image.network(
        AppConfig.avatarUrl(id),
        key: ValueKey('d.isla.foto.$id'),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (context, error, stack) => const ColoredBox(
          color: kAcentoSuaveSeda,
          child: Center(child: Icon(Icons.person_rounded, size: 16, color: kAcentoProfundoSeda)),
        ),
      );
    }
    return _foto!;
  }

  /// La foto en su círculo, con el aro del nivel alrededor (y su número) y el globo de avisos. Bajo
  /// la lente lleva un filo blanco, para que se despegue del coral.
  Widget _iconoPerfil(double cerca, {double lado = 34}) {
    final foto = lado * 0.74;
    return GloboAvisos(
      child: SizedBox(
        width: lado,
        height: lado,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          Container(
            width: foto,
            height: foto,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: kAcentoSuaveSeda,
              border: Border.all(color: Colors.white.withValues(alpha: 0.4 + 0.6 * cerca), width: 1.4),
            ),
            child: ClipOval(child: _fotoPerfil()),
          ),
          // El aro y el número del nivel, encima (el aro queda por fuera de la foto).
          AnilloNivel(lado: lado, child: const SizedBox.shrink()),
        ]),
      ),
    );
  }

  static const SpringDescription _muelleSuave = SpringDescription(mass: 1, stiffness: 320, damping: 26);
  static const SpringDescription _muelleVivo = SpringDescription(mass: 1, stiffness: 520, damping: 24);

  @override
  void initState() {
    super.initState();
    final p = widget.pagina.value;
    _objetivo = p;
    _izq = p - _anchoLente / 2;
    _der = p + _anchoLente / 2;
    _sobre = p.round();
    widget.pagina.addListener(_alMoverPagina);
    widget.recogida.addListener(_alRecoger);
    widget.menu.addListener(_alCambiarMenu);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(Duration(milliseconds: widget.justOnboarded ? 340 : 120), () {
        if (mounted) _entrada.forward();
      });
    });
  }

  @override
  void dispose() {
    widget.pagina.removeListener(_alMoverPagina);
    widget.recogida.removeListener(_alRecoger);
    widget.menu.removeListener(_alCambiarMenu);
    _fisica.dispose();
    _lupa.dispose();
    _abierta.dispose();
    _entrada.dispose();
    _menuCtrl.dispose();
    _repinta.dispose();
    super.dispose();
  }

  // --------------------------------------------------------------- física

  void _apuntar(double x) {
    _objetivo = x.clamp(-0.18, widget.items.length - 0.82);
    if (!_fisica.isActive) {
      _ultimo = Duration.zero;
      _fisica.start();
    }
  }

  void _paso(Duration t) {
    var dt = (t - _ultimo).inMicroseconds / 1e6;
    _ultimo = t;
    if (dt <= 0 || dt > 0.05) dt = 1 / 120;
    final centro = (_izq + _der) / 2;
    final dir = (_objetivo - centro).sign;
    // El borde que va delante tira; el de detrás llega después: la lente se estira y se recoge.
    const delante = 760.0, detras = 250.0, quieto = 420.0;
    final kIzq = dir < 0 ? delante : (dir > 0 ? detras : quieto);
    final kDer = dir > 0 ? delante : (dir < 0 ? detras : quieto);
    final tIzq = _objetivo - _anchoLente / 2;
    final tDer = _objetivo + _anchoLente / 2;
    // Dos subpasos: estable aunque el fotograma llegue tarde.
    for (var i = 0; i < 2; i++) {
      final h = dt / 2;
      final aIzq = kIzq * (tIzq - _izq) - 2 * math.sqrt(kIzq) * 0.8 * _vIzq;
      final aDer = kDer * (tDer - _der) - 2 * math.sqrt(kDer) * 0.8 * _vDer;
      _vIzq += aIzq * h;
      _vDer += aDer * h;
      _izq += _vIzq * h;
      _der += _vDer * h;
    }
    // Nunca más estrecha que un pellizco de sí misma.
    if (_der - _izq < _anchoLente * 0.7) {
      final c = (_izq + _der) / 2;
      _izq = c - _anchoLente * 0.35;
      _der = c + _anchoLente * 0.35;
    }
    _repinta.value++;
    final quieta = (_vIzq.abs() + _vDer.abs()) < 0.002 && (tIzq - _izq).abs() < 0.0005 && (tDer - _der).abs() < 0.0005;
    if (quieta) {
      _izq = tIzq;
      _der = tDer;
      _vIzq = 0;
      _vDer = 0;
      _fisica.stop();
    }
  }

  void _alMoverPagina() {
    final p = widget.pagina.value;
    final d = _destino;
    if (d != null) {
      if ((p - d).abs() < 0.02) _destino = null;
      return;
    }
    if (_arrastrando) return;
    _apuntar(p);
    final r = p.round();
    if (r != _sobre) _sobre = r;
  }

  void _ir(int i) {
    _destino = i;
    _apuntar(i.toDouble());
    widget.alIr(i);
  }

  // ------------------------------------------------------------ recogida

  void _alRecoger() {
    final objetivo = widget.recogida.value ? 0.0 : 1.0;
    _abierta.animateWith(SpringSimulation(_muelleSuave, _abierta.value, objetivo, 0));
  }

  // -------------------------------------------------------------- arrastre

  double _hueco(double ancho) => ancho / widget.items.length;

  void _empiezaArrastre(DragStartDetails d, double ancho) {
    if (_abierta.value < 0.5) return;
    _arrastrando = true;
    HapticFeedback.lightImpact();
    _lupa.animateWith(SpringSimulation(_muelleVivo, _lupa.value, 1, 0));
    _sigueDedo(d.localPosition.dx, ancho);
  }

  void _sigueDedo(double x, double ancho) {
    if (!_arrastrando) return;
    final pos = x / _hueco(ancho) - 0.5;
    _apuntar(pos);
    final s = pos.round().clamp(0, widget.items.length - 1);
    if (s != _sobre) {
      HapticFeedback.selectionClick();
      setState(() => _sobre = s);
    }
  }

  void _sueltaArrastre() {
    if (!_arrastrando) return;
    _arrastrando = false;
    _lupa.animateWith(SpringSimulation(_muelleVivo, _lupa.value, 0, 0));
    HapticFeedback.mediumImpact();
    setState(() {});
    _ir(_sobre);
  }

  void _toque(TapUpDetails d, double ancho) {
    if (_abierta.value < 0.5) {
      HapticFeedback.selectionClick();
      widget.alDesplegar();
      return;
    }
    final i = (d.localPosition.dx / _hueco(ancho)).floor().clamp(0, widget.items.length - 1);
    HapticFeedback.selectionClick();
    setState(() => _sobre = i);
    _ir(i);
  }

  // ---------------------------------------------------------------- atajos

  void _alCambiarMenu() {
    final i = widget.menu.value;
    if (i == null) {
      _menuCtrl.animateWith(SpringSimulation(_muelleVivo, _menuCtrl.value, 0, 0));
      setState(() => _atajoSobre = null);
    } else {
      setState(() => _atajosAbiertos = widget.atajos(i));
      _menuCtrl.value = 0;
      _menuCtrl.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 420, damping: 22), 0, 1, 0));
    }
  }

  void _abreAtajos(LongPressStartDetails d, double ancho) {
    if (_abierta.value < 0.5) return;
    final i = (d.localPosition.dx / _hueco(ancho)).floor().clamp(0, widget.items.length - 1);
    final atajos = widget.atajos(i);
    if (atajos.isEmpty) {
      HapticFeedback.lightImpact();
      return;
    }
    HapticFeedback.mediumImpact();
    widget.menu.value = i;
  }

  void _cierraAtajos() => widget.menu.value = null;

  void _ejecuta(AtajoSeda a) {
    HapticFeedback.selectionClick();
    final k = _atajosAbiertos.indexOf(a);
    final menu = _rectMenuVisible;
    final fila = (menu == null || k < 0) ? null : Rect.fromLTWH(menu.left + 6, menu.top + 6 + k * _altoAtajo, menu.width - 12, _altoAtajo);
    _cierraAtajos();
    // Tras cerrar: lo que abra (una herramienta, una hoja) se abre sobre la app, no sobre el menú, y
    // crece desde la fila que se ha elegido.
    WidgetsBinding.instance.addPostFrameCallback((_) => a.accion(fila));
  }

  static const double _altoAtajo = 50;
  static const double _anchoMenu = 264;

  Rect _rectMenu(Size pantalla, Rect barra, int i, int n) {
    final alto = n * _altoAtajo + 12;
    final cx = barra.left + (i + 0.5) * barra.width / widget.items.length;
    final ancho = math.min(_anchoMenu, pantalla.width - 32);
    final left = (cx - ancho / 2).clamp(16.0, pantalla.width - 16 - ancho);
    return Rect.fromLTWH(left, barra.top - 14 - alto, ancho, alto);
  }

  void _arrastraEnAtajos(Offset global, Rect menu) {
    if (widget.menu.value == null) return;
    int? s;
    if (menu.inflate(12).contains(global)) {
      s = ((global.dy - menu.top - 6) / _altoAtajo).floor().clamp(0, _atajosAbiertos.length - 1);
    }
    if (s != _atajoSobre) {
      if (s != null) HapticFeedback.selectionClick();
      setState(() => _atajoSobre = s);
    }
  }

  void _sueltaEnAtajos() {
    final s = _atajoSobre;
    if (widget.menu.value == null || s == null) return; // sin arrastrar: el menú se queda abierto
    _ejecuta(_atajosAbiertos[s]);
  }

  // ---------------------------------------------------------------- pintura

  @override
  Widget build(BuildContext context) {
    try {
      _avatarId = context.select<AuthProvider, int?>((a) => a.profile?.avatarId);
    } on ProviderNotFoundException {
      _avatarId = null;
    }
    return LayoutBuilder(builder: (context, c) {
      final pantalla = c.biggest;
      final pad = MediaQuery.paddingOf(context);
      final ancho = math.min(pantalla.width - 32, 400.0);
      const alto = 64.0;
      final barra = Rect.fromLTWH((pantalla.width - ancho) / 2, pantalla.height - pad.bottom - 14 - alto, ancho, alto);

      return Stack(clipBehavior: Clip.none, children: [
        // Velo y menú de atajos.
        AnimatedBuilder(
          animation: _menuCtrl,
          builder: (context, _) {
            final t = _menuCtrl.value.clamp(0.0, 1.2);
            if (t <= 0.001 && widget.menu.value == null) return const SizedBox.shrink();
            final i = widget.menu.value ?? 0;
            final rect = _rectMenu(pantalla, barra, i, _atajosAbiertos.length);
            _rectMenuVisible = rect;
            final cx = barra.left + (i + 0.5) * barra.width / widget.items.length;
            return Stack(children: [
              Positioned.fill(
                child: GestureDetector(
                  key: const ValueKey('d.velo'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _cierraAtajos,
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 8 * t.clamp(0.0, 1.0), sigmaY: 8 * t.clamp(0.0, 1.0)),
                    child: ColoredBox(color: Colors.black.withValues(alpha: 0.18 * t.clamp(0.0, 1.0))),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: rect,
                child: Opacity(
                  opacity: t.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: 0.86 + 0.14 * t,
                    // Nace del icono que se ha mantenido pulsado.
                    alignment: Alignment(((cx - rect.left) / rect.width) * 2 - 1, 1.2),
                    child: _menu(),
                  ),
                ),
              ),
            ]);
          },
        ),
        // El rótulo flotante mientras se arrastra.
        AnimatedBuilder(
          animation: Listenable.merge([_lupa, _repinta]),
          builder: (context, _) {
            final l = _lupa.value.clamp(0.0, 1.0);
            if (l <= 0.01) return const SizedBox.shrink();
            final cx = barra.left + ((_izq + _der) / 2 + 0.5) * barra.width / widget.items.length;
            return Positioned(
              left: cx - 70,
              width: 140,
              top: barra.top - 44,
              child: IgnorePointer(
                child: Opacity(
                  opacity: l,
                  child: Transform.translate(
                    offset: Offset(0, 8 * (1 - l)),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: kAcentoProfundoSeda, borderRadius: BorderRadius.circular(99)),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 160),
                          transitionBuilder: (c, a) => FadeTransition(
                            opacity: a,
                            child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: c),
                          ),
                          child: Text(
                            widget.items[_sobre].nombre,
                            key: ValueKey(_sobre),
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        // La isla.
        Positioned(
          left: barra.left,
          top: barra.top,
          height: alto,
          width: ancho,
          child: _barra(ancho, alto, pantalla, barra),
        ),
      ]);
    });
  }

  Widget _menu() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: kSuperficieSeda.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 40, offset: const Offset(0, 16)),
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 1)),
        ],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (var k = 0; k < _atajosAbiertos.length; k++)
          GestureDetector(
            key: ValueKey('d.rapida.${_atajosAbiertos[k].id}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _ejecuta(_atajosAbiertos[k]),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 110),
              height: _altoAtajo,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: _atajoSobre == k ? kAcentoSuaveSeda : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(children: [
                Icon(_atajosAbiertos[k].icono, size: 20, color: kAcentoOscuroSeda),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(_atajosAbiertos[k].titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kTintaSeda, fontSize: 15, fontWeight: FontWeight.w500)),
                ),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _barra(double ancho, double alto, Size pantalla, Rect barraRect) {
    final n = widget.items.length;
    final hueco = ancho / n;
    final entrada = CurvedAnimation(parent: _entrada, curve: widget.justOnboarded ? Curves.easeOutBack : kCurvaSeda);

    final cuerpo = AnimatedBuilder(
      animation: Listenable.merge([_repinta, _lupa, _abierta]),
      builder: (context, _) {
        final e = _abierta.value; // 1 = abierta, 0 = recogida
        final ea = e.clamp(0.0, 1.0);
        final anchoVisible = alto + (ancho - alto) * e;
        final lupa = _lupa.value;
        final centro = (_izq + _der) / 2;
        final activo = widget.pagina.value.round().clamp(0, n - 1);

        // La lente: un poco más grande mientras se arrastra (la lupa).
        final altoLente = alto - 16 + 6 * lupa;
        final lente = Positioned(
          left: (_izq + 0.5) * hueco - 2 * lupa,
          width: (_der - _izq) * hueco + 4 * lupa,
          top: (alto - altoLente) / 2,
          height: altoLente,
          child: DecoratedBox(
            // La lente es coral: lo que se toca de la isla lleva el color de la marca.
            decoration: BoxDecoration(
              gradient: kDegradadoCoral,
              borderRadius: BorderRadius.circular(altoLente / 2),
              border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1),
              boxShadow: [
                BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.38 + 0.12 * lupa), blurRadius: 14 + 8 * lupa, offset: Offset(0, 4 + 2 * lupa)),
              ],
            ),
          ),
        );

        final iconos = [
          for (var i = 0; i < n; i++)
            SizedBox(
              key: ValueKey('d.tab.${widget.items[i].clave}'),
              width: hueco,
              height: alto,
              child: Center(child: _icono(i, centro, lupa)),
            ),
        ];

        // Recogida: una píldora con el icono activo.
        final recogidaIcono = Opacity(
          opacity: (1 - ea * 1.6).clamp(0.0, 1.0),
          child: Center(
            child: widget.items[activo].perfil && _avatarId != null
                ? _iconoPerfil(1)
                : Icon(widget.items[activo].activo, color: kAcentoOscuroSeda, size: 24),
          ),
        );

        return SizedBox(
          width: ancho,
          height: alto,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: anchoVisible,
              height: alto,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(alto / 2),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 30, offset: const Offset(0, 12)),
                  BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 3, offset: const Offset(0, 1)),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(alto / 2),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFAF8).withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(alto / 2),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1),
                    ),
                    child: Stack(clipBehavior: Clip.hardEdge, children: [
                      // El contenido abierto se dibuja a tamaño completo y se recorta al encoger.
                      Positioned(
                        left: 0,
                        top: 0,
                        width: ancho,
                        height: alto,
                        child: Opacity(
                          opacity: ((ea - 0.25) / 0.75).clamp(0.0, 1.0),
                          child: Stack(children: [lente, Row(children: iconos)]),
                        ),
                      ),
                      Positioned.fill(child: recogidaIcono),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    return TutorialAncla(
      nombre: anclaNavPestanas,
      child: RepaintBoundary(
        child: GestureDetector(
          key: const ValueKey('d.isla'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _toque(d, ancho),
          onHorizontalDragStart: (d) => _empiezaArrastre(d, ancho),
          onHorizontalDragUpdate: (d) => _sigueDedo(d.localPosition.dx, ancho),
          onHorizontalDragEnd: (_) => _sueltaArrastre(),
          onHorizontalDragCancel: _sueltaArrastre,
          onLongPressStart: (d) => _abreAtajos(d, ancho),
          onLongPressMoveUpdate: (d) => _arrastraEnAtajos(
            d.globalPosition,
            _rectMenu(pantalla, barraRect, widget.menu.value ?? 0, _atajosAbiertos.length),
          ),
          onLongPressEnd: (_) => _sueltaEnAtajos(),
          child: AnimatedBuilder(
            animation: entrada,
            child: cuerpo,
            builder: (context, child) {
              final v = entrada.value;
              return Opacity(
                opacity: _entrada.value.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, (1 - v) * (widget.justOnboarded ? 120 : 60)),
                  child: Transform.scale(scale: 0.92 + 0.08 * v, child: child),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _icono(int i, double centro, double lupa) {
    final item = widget.items[i];
    final cerca = (1 - (i - centro).abs() / 0.9).clamp(0.0, 1.0);
    final escala = 1 + (0.06 + 0.24 * lupa) * cerca;
    final color = Color.lerp(kGrisSeda, Colors.white, cerca)!;
    final icono = Icon(cerca > 0.5 ? item.activo : item.icono, color: color, size: 24);
    // Perfil: la foto de la cuenta en vez del icono (mientras no hay sesión, el icono de siempre).
    final Widget dentro;
    if (item.perfil) {
      dentro = _avatarId == null ? GloboAvisos(child: AnilloNivel(lado: 30, child: icono)) : _iconoPerfil(cerca);
    } else {
      dentro = icono;
    }
    return Transform.scale(scale: escala, child: Semantics(label: item.nombre, button: true, child: dentro));
  }
}
