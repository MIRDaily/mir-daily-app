import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/daily_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../tema_seda.dart';
import 'electros/sobre_electros_seda.dart';
import 'pruebas/sobre_pruebas_seda.dart';
import 'semana_sobres.dart';

// La pantalla del daily de la D, con tres sobres en vertical: el daily en medio (el de siempre,
// intacto), Electros arriba y Pruebas complementarias abajo. Se pasa de uno a otro deslizando
// arriba y abajo, como la tira de secciones (continua y con el mismo muelle); a la derecha, un riel
// discreto dice dónde estás y, mientras arrastras, cómo se llama cada uno (en reposo, los nombres
// se van: taparían el sobre).
//
// Solo en la D: lo monta su armazón alrededor del sobre. El sobre del daily no sabe nada de esto.
//
// Gestos: arriba y abajo es de los sobres; a los lados, de las secciones. Los gestos de cada sobre
// conviven así:
//  - el daily: rasgar es horizontal, así que no hay duda. APRETAR es dejar el dedo quieto: si en el
//    sobre el dedo se queda quieto un momento (140 ms), es un apretón y los sobres ya no se mueven
//    aunque luego se escurra; si arranca a moverse enseguida, es un deslizamiento. RETORCER es
//    circular: con ese estilo, un arrastre que nace en el sobre es siempre del sobre;
//  - Pruebas: la esquina de la etiqueta se agarra al tocarla (ArrastreInmediato), y solo ella;
//  - Electros: la tira se traza en horizontal.

enum SobreSeda { electros, daily, pruebas }

extension on SobreSeda {
  String get nombre => switch (this) {
        SobreSeda.electros => 'Electros',
        SobreSeda.daily => 'Daily',
        SobreSeda.pruebas => 'Pruebas',
      };

  IconData get icono => switch (this) {
        SobreSeda.electros => Icons.monitor_heart_outlined,
        SobreSeda.daily => Icons.mail_outline_rounded,
        SobreSeda.pruebas => Icons.science_outlined,
      };
}

class CarruselSobresSeda extends StatefulWidget {
  const CarruselSobresSeda({super.key, required this.visible, required this.tema, required this.daily, this.alCambiar});

  /// Si la sección del daily está a la vista (la tira de secciones).
  final bool visible;

  /// El tema de la D, para los dos sobres nuevos (el daily lleva el suyo).
  final ThemeData tema;

  /// El sobre del daily; [visible] dice si se ve (para que pare su juego cuando no).
  final Widget Function(bool visible) daily;

  /// Al cambiar de sobre.
  final ValueChanged<SobreSeda>? alCambiar;

  /// Lo que se guarda al haber enseñado, una vez, que hay más sobres.
  static const String clavePista = 'seda.sobres.pista';

  @override
  State<CarruselSobresSeda> createState() => CarruselSobresSedaState();
}

class CarruselSobresSedaState extends State<CarruselSobresSeda> {
  static final int _iDaily = SobreSeda.daily.index;

  late final PageController _paginas = PageController(initialPage: _iDaily)..addListener(_alMover);
  final ValueNotifier<double> _pagina = ValueNotifier(_iDaily.toDouble());
  final SemanaPruebas _semana = SemanaPruebas()..cargar();

  SobreSeda _actual = SobreSeda.daily;
  bool _dailyAsoma = true;

  /// Mientras el dedo que acaba de tocar es del sobre del daily (retorcer, o apretar).
  bool _bloqueado = false;
  bool _tocando = false;

  /// Con «apretar»: si el dedo sigue quieto al acabar, es un apretón (ver arriba).
  Timer? _apreton;
  Offset? _dondeToco;

  /// Los nombres del riel: se ven mientras el dedo arrastra (y en la pista de la primera vez).
  final ValueNotifier<bool> _rotulos = ValueNotifier(false);
  Timer? _ocultar;
  Timer? _pista;
  final Map<int, Widget> _sobres = {};

  SobreSeda get actual => _actual;

  /// En el daily y quieto (para el «atrás» y la raíz del armazón).
  bool get enDaily => _actual == SobreSeda.daily && (_pagina.value - _iDaily).abs() < 0.01;

  @override
  void initState() {
    super.initState();
    _programarPista();
  }

  @override
  void dispose() {
    _apreton?.cancel();
    _ocultar?.cancel();
    _pista?.cancel();
    _paginas.dispose();
    _pagina.dispose();
    _rotulos.dispose();
    _semana.dispose();
    super.dispose();
  }

  void irA(SobreSeda s) {
    if (!_paginas.hasClients) return;
    _paginas.animateToPage(s.index, duration: const Duration(milliseconds: 420), curve: kCurvaSeda);
  }

  void _alMover() {
    final p = _paginas.page ?? _iDaily.toDouble();
    _pagina.value = p;
    if (_tocando) _verRotulos(durante: const Duration(milliseconds: 450));
    final actual = SobreSeda.values[p.round().clamp(0, SobreSeda.values.length - 1)];
    final asoma = (p - _iDaily).abs() < 0.999;
    if (actual == _actual && asoma == _dailyAsoma) return;
    final cambia = actual != _actual;
    setState(() {
      _actual = actual;
      _dailyAsoma = asoma;
    });
    if (cambia) {
      VibraSeda.tic();
      widget.alCambiar?.call(actual);
    }
  }

  void _verRotulos({required Duration durante}) {
    _rotulos.value = true;
    _ocultar?.cancel();
    _ocultar = Timer(durante, () => _rotulos.value = false);
  }

  /// La primera vez que se ve el daily en la D, los sobres se asoman: la página sube un poco,
  /// enseña el borde del de abajo y vuelve. Una vez y nunca más.
  void _programarPista() {
    _pista = Timer(const Duration(milliseconds: 1800), () async {
      if (!mounted || !widget.visible || _tocando || _actual != SobreSeda.daily) return;
      if (MediaQuery.disableAnimationsOf(context) || !_paginas.hasClients) return;
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(CarruselSobresSeda.clavePista) ?? false) return;
      await prefs.setBool(CarruselSobresSeda.clavePista, true);
      if (!mounted || _tocando || !_paginas.hasClients) return;
      final alto = _paginas.position.viewportDimension;
      _verRotulos(durante: const Duration(milliseconds: 2600));
      try {
        await _paginas.animateTo(alto * (_iDaily + 0.14), duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic);
        if (!mounted || _tocando) return;
        await _paginas.animateTo(alto * _iDaily, duration: const Duration(milliseconds: 700), curve: kCurvaSeda);
      } catch (_) {
        // Interrumpido por el dedo: se queda donde lo deje.
      }
    });
  }

  /// Si un toque en [local] cae en el sobre del daily, con el sobre a la vista, y con qué gesto se
  /// abre (null si no cae, o no está). La zona es la misma que usa el armazón.
  PackOpeningStyle? _gestoDelDaily(Offset local, Size tam) {
    if (_actual != SobreSeda.daily) return null;
    final daily = context.read<DailyProvider>().status;
    final sobreALaVista = daily == DailyStatus.ready || daily == DailyStatus.playing || daily == DailyStatus.submitting;
    if (!sobreALaVista) return null;
    final zona = Rect.fromCenter(center: Offset(tam.width / 2, tam.height / 2 - 30), width: 300, height: 400);
    if (!zona.contains(local)) return null;
    return context.read<SettingsProvider>().packOpeningStyle;
  }

  void _alTocar(PointerDownEvent e, Size tam) {
    _tocando = true;
    _apreton?.cancel();
    final gesto = _gestoDelDaily(e.localPosition, tam);
    if (gesto == PackOpeningStyle.twist) {
      if (!_bloqueado) setState(() => _bloqueado = true);
      return;
    }
    if (gesto == PackOpeningStyle.burst) {
      _dondeToco = e.position;
      _apreton = Timer(const Duration(milliseconds: 140), () {
        if (mounted && _tocando && !_bloqueado) setState(() => _bloqueado = true);
      });
    }
  }

  void _alMoverDedo(PointerMoveEvent e) {
    final donde = _dondeToco;
    // Se ha movido antes de que contara como apretón: es un deslizamiento.
    if (donde != null && (_apreton?.isActive ?? false) && (e.position - donde).distance > 8) _apreton!.cancel();
  }

  Widget _sobre(SobreSeda s) => _sobres[s.index] ??= switch (s) {
        SobreSeda.electros => const PaginaElectrosSeda(key: ValueKey('sobres.electros')),
        SobreSeda.pruebas => PaginaPruebasSeda(key: const ValueKey('sobres.pruebas'), semana: _semana),
        SobreSeda.daily => const SizedBox.shrink(),
      };

  @override
  Widget build(BuildContext context) {
    final tam = MediaQuery.sizeOf(context);
    final paginas = [
      for (final s in SobreSeda.values)
        _CapaSobre(
          key: ValueKey('sobres.pagina.${s.name}'),
          indice: s.index,
          pagina: _pagina,
          child: s == SobreSeda.daily
              ? widget.daily(widget.visible && _dailyAsoma)
              : _Viva(child: Theme(data: widget.tema, child: _sobre(s))),
        ),
    ];

    return Stack(children: [
      Positioned.fill(
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (e) => _alTocar(e, tam),
          onPointerMove: _alMoverDedo,
          onPointerUp: (_) => _soltar(),
          onPointerCancel: (_) => _soltar(),
          // Este deslizamiento no es el de una lista: que no recoja la isla.
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) => n.depth == 0,
            child: PageView(
              key: const ValueKey('sobres.paginas'),
              controller: _paginas,
              scrollDirection: Axis.vertical,
              physics: _bloqueado ? const NeverScrollableScrollPhysics() : const _FisicaSobres(parent: BouncingScrollPhysics()),
              allowImplicitScrolling: true,
              children: paginas,
            ),
          ),
        ),
      ),
      Positioned(
        right: 0,
        top: 0,
        bottom: 0,
        child: Center(
          child: _Riel(pagina: _pagina, rotulos: _rotulos, alTocar: irA),
        ),
      ),
    ]);
  }

  void _soltar() {
    _tocando = false;
    _apreton?.cancel();
    _dondeToco = null;
    if (_bloqueado) setState(() => _bloqueado = false);
  }
}

/// Un sobre de la tira: el que se va se encoge y se apaga un poco; el que llega, al revés. Y lo que
/// no se ve (ni un trozo) tiene las animaciones paradas.
class _CapaSobre extends StatelessWidget {
  const _CapaSobre({super.key, required this.indice, required this.pagina, required this.child});

  final int indice;
  final ValueListenable<double> pagina;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
        valueListenable: pagina,
        child: child,
        builder: (context, p, hijo) {
          final d = (p - indice).abs().clamp(0.0, 1.0);
          return TickerMode(
            enabled: d < 0.999,
            child: d < 0.001
                ? hijo!
                : Opacity(
                    opacity: 1 - 0.35 * d,
                    child: Transform.scale(scale: 1 - 0.06 * d, child: hijo),
                  ),
          );
        },
      );
}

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

/// El riel de la derecha: una marca por sobre; la del que se ve, una píldora coral que se estira con
/// el dedo. Al moverse, a su izquierda, el nombre de cada uno. Tocar una marca lleva a su sobre.
class _Riel extends StatelessWidget {
  const _Riel({required this.pagina, required this.rotulos, required this.alTocar});

  final ValueListenable<double> pagina;
  final ValueListenable<bool> rotulos;
  final ValueChanged<SobreSeda> alTocar;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: pagina,
      builder: (context, p, _) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final s in SobreSeda.values)
          _Marca(
            sobre: s,
            cerca: 1 - (p - s.index).abs().clamp(0.0, 1.0),
            rotulos: rotulos,
            alTocar: () => alTocar(s),
          ),
      ]),
    );
  }
}

class _Marca extends StatelessWidget {
  const _Marca({required this.sobre, required this.cerca, required this.rotulos, required this.alTocar});

  final SobreSeda sobre;

  /// 1 si es el que se ve; 0 si está a uno o más de distancia.
  final double cerca;
  final ValueListenable<bool> rotulos;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final activa = cerca > 0.5;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      // El nombre no se toca: invisible, no debe quedarse los toques de esa franja.
      IgnorePointer(
        child: ValueListenableBuilder<bool>(
          valueListenable: rotulos,
          builder: (context, ver, hijo) => AnimatedOpacity(
            duration: Duration(milliseconds: ver ? 160 : 420),
            opacity: ver ? 1 : 0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 360),
              curve: kCurvaSeda,
              offset: ver ? Offset.zero : const Offset(0.15, 0),
              child: hijo,
            ),
          ),
          child: Container(
            margin: const EdgeInsets.only(right: 2),
            padding: const EdgeInsets.fromLTRB(8, 4, 9, 4),
            decoration: BoxDecoration(
              color: kSuperficieSeda.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(99),
              boxShadow: sombraSeda(0.7),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(sobre.icono, size: 13, color: activa ? kAcentoProfundoSeda : kGrisSeda),
              const SizedBox(width: 4),
              Text(
                sobre.nombre,
                style: TextStyle(
                  color: activa ? kTintaSeda : kGrisSeda,
                  fontSize: 12,
                  fontWeight: activa ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ]),
          ),
        ),
      ),
      Semantics(
        button: true,
        label: 'Sobre ${sobre.nombre}',
        selected: activa,
        child: GestureDetector(
          key: ValueKey('sobres.riel.${sobre.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: alTocar,
          child: Padding(
            // Estrecha y pegada al borde: no debe quitarle toques a lo que haya al lado (los
            // botones a lo ancho de la pantalla del daily hecho acaban a 28 px del borde).
            padding: const EdgeInsets.fromLTRB(6, 7, 8, 7),
            child: Container(
              width: 6,
              height: 6 + 18 * cerca,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                color: Color.lerp(kGrisClaroSeda.withValues(alpha: 0.7), kAcentoOscuroSeda, cerca),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _FisicaSobres extends PageScrollPhysics {
  const _FisicaSobres({super.parent});

  @override
  _FisicaSobres applyTo(ScrollPhysics? ancestor) => _FisicaSobres(parent: buildParent(ancestor));

  // El de la tira de secciones: asienta rápido y sin rebote de goma.
  @override
  SpringDescription get spring => const SpringDescription(mass: 0.6, stiffness: 240, damping: 24);
}
