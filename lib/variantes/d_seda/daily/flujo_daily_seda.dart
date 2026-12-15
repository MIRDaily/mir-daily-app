import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/data/subject_visuals.dart';
import '../../../core/providers/daily_provider.dart';
import '../tema_seda.dart';
import 'barra_tramos_seda.dart';
import 'quiz_daily_seda.dart';
import 'resultados_daily_seda.dart';

// El daily renovado de la D, desde que se abre el sobre hasta los resultados, en UNA ruta y tres
// actos que se encadenan sin cortes:
//
//  1. Las cartas. El sobre (el de siempre, con su gesto) se va y, de su boca, salen las cinco cartas
//     boca abajo; se abren en mano y se dan la vuelta una a una enseñando su asignatura. Al tocar
//     «Empezar», se dan la vuelta otra vez, se juntan en un mazo y se BARAJAN (y con ellas el orden
//     de las preguntas): luego vuelan a lo alto y se estiran hasta convertirse en los cinco tramos
//     del progreso. Lo que toca en cada pregunta ya no se sabe hasta el final.
//  2. El quiz (quiz_daily_seda.dart): cada pregunta es una carta que se descarta al pasar.
//  3. Los resultados (resultados_daily_seda.dart).
//
// La ruta no es opaca: al principio se ve el sobre yéndose detrás, y el papel entra fundiéndose.

/// La ruta que sigue al sobre en la D. La pone `DailyAlternativoSeda`.
class RutaDailySeda extends PageRoute<void> {
  RutaDailySeda({required this.asignaturas, this.boca});

  final List<String> asignaturas;

  /// La boca del sobre en pantalla: de ahí salen las cartas.
  final Rect? boca;

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  // Entra en el acto (lo que se ve entrar son las cartas); al salir, se funde.
  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 320);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      FlujoDailySeda(asignaturas: asignaturas, boca: boca);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut), child: child);
}

enum _Acto { cartas, quiz, resultados }

/// Los tres actos del daily renovado.
class FlujoDailySeda extends StatefulWidget {
  const FlujoDailySeda({super.key, required this.asignaturas, this.boca});

  final List<String> asignaturas;
  final Rect? boca;

  @override
  State<FlujoDailySeda> createState() => _FlujoDailySedaState();
}

class _FlujoDailySedaState extends State<FlujoDailySeda> {
  _Acto _acto = _Acto.cartas;

  Future<void> _quiereSalir() async {
    if (_acto == _Acto.resultados) {
      Navigator.of(context).pop();
      return;
    }
    if (await confirmarSalidaDaily(context) && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final Widget acto = switch (_acto) {
      _Acto.cartas => ActoCartas(
          key: const ValueKey('daily.seda.acto.cartas'),
          asignaturas: widget.asignaturas,
          boca: widget.boca,
          alEmpezar: () => setState(() => _acto = _Acto.quiz),
        ),
      _Acto.quiz => QuizDailySeda(
          key: const ValueKey('daily.seda.acto.quiz'),
          alSalir: _quiereSalir,
          alTerminar: () => setState(() => _acto = _Acto.resultados),
        ),
      _Acto.resultados => const ResultadosDailySeda(key: ValueKey('daily.seda.acto.resultados'), desdeElQuiz: true),
    };
    return PopScope(
      canPop: _acto == _Acto.resultados,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho) _quiereSalir();
      },
      // Un Material transparente: sin él, los textos de las cartas (que no van en un Scaffold) salen
      // con el estilo de emergencia de Flutter, subrayados y sin la letra de la app.
      child: Material(
        type: MaterialType.transparency,
        // De las cartas al quiz no hay fundido: las cartas ya son la barra del quiz cuando cambia. Del
        // quiz a los resultados, sí.
        child: AnimatedSwitcher(
          duration: Duration(milliseconds: _acto == _Acto.resultados ? 420 : 0),
          switchInCurve: Curves.easeOut,
          child: acto,
        ),
      ),
    );
  }
}

/// «¿Abandonar el daily?», con las mismas palabras que el de siempre.
Future<bool> confirmarSalidaDaily(BuildContext context) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (dialogo) => AlertDialog(
      backgroundColor: kSuperficieSeda,
      surfaceTintColor: kSuperficieSeda,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      title: const Text('¿Abandonar el daily?', style: TextStyle(color: kTintaSeda, fontWeight: FontWeight.w600)),
      content: const Text(
        'Si sales ahora perderás el progreso de este sobre y no podrás volver a abrirlo hoy desde aquí.',
        style: TextStyle(color: kGrisSeda, height: 1.45),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogo, false),
          style: TextButton.styleFrom(foregroundColor: kTintaSeda),
          child: const Text('Seguir jugando', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogo, true),
          style: TextButton.styleFrom(foregroundColor: const Color(0xFFC9503F)),
          child: const Text('Salir'),
        ),
      ],
    ),
  );
  return r ?? false;
}

// =============================================================================
// Acto 1: las cartas
// =============================================================================

/// Las cartas: salen de la boca del sobre boca abajo, se abren en mano y se dan la vuelta una a una.
/// Al empezar, se vuelven boca abajo, se juntan, se barajan y vuelan arriba, donde se estiran en los
/// tramos del progreso. Un toque
/// mientras se reparten o giran lo adelanta.
class ActoCartas extends StatefulWidget {
  const ActoCartas({super.key, required this.asignaturas, required this.alEmpezar, this.boca});

  final List<String> asignaturas;
  final Rect? boca;
  final VoidCallback alEmpezar;

  @override
  State<ActoCartas> createState() => _ActoCartasState();
}

class _ActoCartasState extends State<ActoCartas> with TickerProviderStateMixin {
  /// Salir del sobre y abrirse en mano.
  late final AnimationController _reparto = AnimationController(vsync: this, duration: const Duration(milliseconds: 1150));

  /// Darse la vuelta, una a una.
  late final AnimationController _giro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  /// Volverse boca abajo, juntarse, barajarse (dos pasadas) y cuadrarse.
  late final AnimationController _baraja = AnimationController(vsync: this, duration: const Duration(milliseconds: 1750));

  /// Volar arriba y estirarse en los tramos.
  late final AnimationController _salida = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  bool _empezado = false;

  // Lo que ya ha vibrado, para no repetir: cada carta al posarse, al girarse y al llegar a su marca;
  // y cada pasada del barajado.
  final Set<int> _posadas = {};
  final Set<int> _giradas = {};
  final Set<int> _llegadas = {};
  final Set<int> _pasadas = {};
  bool _cuadrado = false;

  List<String> get _asignaturas => widget.asignaturas.isEmpty ? const ['General'] : widget.asignaturas;
  int get _n => _asignaturas.length;

  @override
  void initState() {
    super.initState();
    _reparto.addListener(_vibrarReparto);
    _giro.addListener(_vibrarGiro);
    _baraja.addListener(_vibrarBaraja);
    _salida.addListener(_vibrarSalida);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _reparto.value = 1;
        _giro.value = 1;
        return;
      }
      try {
        await _reparto.forward().orCancel;
        if (mounted) await _giro.forward().orCancel;
      } on TickerCanceled {
        // Adelantado o desmontado.
      }
    });
  }

  // ---------------------------------------------------------------- tiempos de cada carta

  /// Avance del reparto de la carta [i] (sale una detrás de otra).
  double _repartoDe(int i) => ((_reparto.value - (i / _n) * 0.35) / 0.65).clamp(0.0, 1.0);

  /// Avance del giro de la carta [i] (0 boca abajo, 1 boca arriba).
  double _vuelta(int i) {
    final a = (i / _n) * 0.62;
    final abierta = Curves.easeInOutCubic.transform(((_giro.value - a) / 0.38).clamp(0.0, 1.0));
    // Al barajar, todas se vuelven boca abajo a la vez.
    final cerrar = Curves.easeInOutCubic.transform((_baraja.value / 0.16).clamp(0.0, 1.0));
    return abierta * (1 - cerrar);
  }

  /// De la mano al mazo (0 en la mano, 1 juntas en el centro).
  double get _recoger => Curves.easeInOutCubic.transform(((_baraja.value - 0.06) / 0.2).clamp(0.0, 1.0));

  /// Las dos pasadas del barajado: cuánto se abre el mazo en cada momento (0 cerrado, 1 abierto) y
  /// en qué pasada va.
  ({double apertura, int pasada}) get _riffle {
    const inicio = 0.28;
    const largo = 0.27;
    final b = _baraja.value;
    for (var k = 0; k < 2; k++) {
      final f = (b - inicio - k * largo) / largo;
      if (f >= 0 && f <= 1) return (apertura: math.sin(f * math.pi), pasada: k);
    }
    return (apertura: 0, pasada: b < inicio ? -1 : 2);
  }

  /// Avance del vuelo de la carta [i] a su tramo, sin curva (cada parte del vuelo pone la suya).
  double _salidaDe(int i) {
    final a = (i / _n) * 0.28;
    return ((_salida.value - a) / 0.72).clamp(0.0, 1.0);
  }

  // ---------------------------------------------------------------- vibración

  void _vibrarReparto() {
    for (var i = 0; i < _n; i++) {
      if (_repartoDe(i) >= 0.9 && _posadas.add(i)) VibraSeda.toque();
    }
  }

  void _vibrarGiro() {
    for (var i = 0; i < _n; i++) {
      if (_vuelta(i) >= 0.5 && _giradas.add(i)) VibraSeda.tic();
    }
  }

  void _vibrarBaraja() {
    final r = _riffle;
    // En el punto más abierto de cada pasada, las mitades se cruzan: un tic.
    if (r.pasada >= 0 && r.pasada < 2 && r.apertura > 0.97 && _pasadas.add(r.pasada)) VibraSeda.tic();
    if (_baraja.value >= 0.97 && !_cuadrado) {
      _cuadrado = true;
      VibraSeda.golpe(); // el mazo, cuadrado
    }
  }

  void _vibrarSalida() {
    for (var i = 0; i < _n; i++) {
      if (_salidaDe(i) >= 0.96 && _llegadas.add(i)) VibraSeda.tic();
    }
  }

  // ---------------------------------------------------------------- gestos

  void _adelantar() {
    if (_empezado) return;
    if (!_reparto.isCompleted) _reparto.value = 1;
    if (!_giro.isCompleted) {
      _giro.value = 1;
      setState(() {});
    }
  }

  Future<void> _empezar() async {
    if (_empezado) return;
    _adelantar();
    VibraSeda.golpe();
    // El orden de las preguntas se baraja con las cartas: desde aquí, ya no se sabe cuál toca.
    context.read<DailyProvider>().barajar(azarSeda);
    setState(() => _empezado = true);
    if (!MediaQuery.disableAnimationsOf(context)) {
      try {
        await _baraja.forward().orCancel;
        if (mounted) await _salida.forward().orCancel;
      } on TickerCanceled {
        // Desmontado.
      }
    }
    if (mounted) widget.alEmpezar();
  }

  @override
  void dispose() {
    _reparto.dispose();
    _giro.dispose();
    _baraja.dispose();
    _salida.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- pintura

  @override
  Widget build(BuildContext context) {
    final tam = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final n = _n;

    // La mano: un abanico centrado, con la carta del medio un poco más alta.
    final anchoCarta = ((tam.width - 40) / (1 + (n - 1) * 0.66)).clamp(78.0, 112.0);
    final altoCarta = anchoCarta * 1.38;
    final paso = anchoCarta * 0.66;
    final centro = Offset(tam.width / 2, tam.height * 0.47);
    final medio = (n - 1) / 2;
    final mano = [
      for (var i = 0; i < n; i++)
        (centro: centro + Offset((i - medio) * paso, math.pow(i - medio, 2) * 7.0), giro: (i - medio) * 0.12),
    ];
    final boca = widget.boca;
    final origen = boca?.center ?? Offset(tam.width / 2, tam.height * 0.5);
    final tramos = GeometriaTramos.rects(anchoPantalla: tam.width, margenSuperior: pad.top, n: n);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _adelantar,
      child: AnimatedBuilder(
        animation: Listenable.merge([_reparto, _giro, _baraja, _salida]),
        builder: (context, _) {
          final fondo = Curves.easeOut.transform((_reparto.value / 0.35).clamp(0.0, 1.0));
          final listo = _giro.isCompleted && !_empezado;
          final revelado = Curves.easeOut.transform(((_giro.value - 0.15) / 0.5).clamp(0.0, 1.0));
          final textos = revelado * (1 - _recoger);
          final rotuloBaraja = (_recoger * (1 - _salida.value * 2).clamp(0.0, 1.0));
          return Stack(children: [
            // El papel entra fundiéndose sobre el sobre que se va.
            Positioned.fill(child: ColoredBox(color: kFondoSeda.withValues(alpha: fondo))),
            // Un halo coral detrás de la mano.
            Positioned(
              left: centro.dx - 190,
              top: centro.dy - 190,
              width: 380,
              height: 380,
              child: IgnorePointer(
                child: Opacity(
                  opacity: fondo * (1 - _salida.value),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [Color(0x33E8A598), Color(0x00E8A598)]),
                    ),
                  ),
                ),
              ),
            ),
            // Título y subtítulo, arriba, mientras se ven las asignaturas.
            Positioned(
              left: 24,
              right: 24,
              top: pad.top + 74,
              child: Opacity(
                opacity: textos,
                child: Transform.translate(
                  offset: Offset(0, 10 * (1 - revelado)),
                  child: Column(children: [
                    const Text('Tu sobre de hoy',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: kTintaSeda, fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: -0.8)),
                    const SizedBox(height: 4),
                    Text(n == 1 ? '1 pregunta' : '$n preguntas, en cualquier orden',
                        textAlign: TextAlign.center, style: const TextStyle(color: kGrisSeda, fontSize: 15)),
                  ]),
                ),
              ),
            ),
            // Las cartas.
            for (final i in _ordenDePintado())
              _cartaEn(
                i: i,
                origen: origen,
                mano: mano[i],
                mazo: centro + Offset(0, -i * 1.4),
                medio: medio,
                tramo: tramos[i],
                ancho: anchoCarta,
                alto: altoCarta,
                anchoBoca: boca?.width,
              ),
            // La leyenda de las siglas, bajo la mano, cuando ya se ven las caras.
            Positioned(
              left: 24,
              right: 24,
              // Por debajo de las cartas de los extremos, que bajan con el arco y se ladean.
              top: centro.dy + altoCarta / 2 + math.pow(medio, 2) * 7 + 30,
              child: IgnorePointer(
                child: Opacity(
                  opacity: Curves.easeOut.transform(((_giro.value - 0.55) / 0.45).clamp(0.0, 1.0)) * (1 - _recoger),
                  child: _Leyenda(asignaturas: _asignaturas),
                ),
              ),
            ),
            // Mientras se barajan, lo dice (y por qué).
            Positioned(
              left: 24,
              right: 24,
              top: centro.dy + altoCarta / 2 + 26,
              child: IgnorePointer(
                child: Opacity(
                  opacity: rotuloBaraja,
                  child: const Column(children: [
                    Text('Barajando', textAlign: TextAlign.center, style: TextStyle(color: kTintaSeda, fontSize: 17, fontWeight: FontWeight.w600)),
                    SizedBox(height: 3),
                    Text('No sabrás qué asignatura toca hasta el final.',
                        textAlign: TextAlign.center, style: TextStyle(color: kGrisSeda, fontSize: 13.5)),
                  ]),
                ),
              ),
            ),
            // «Empezar», cuando todas están boca arriba.
            Positioned(
              left: 24,
              right: 24,
              bottom: pad.bottom + 34,
              child: IgnorePointer(
                ignoring: !listo,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 260),
                  opacity: listo ? 1 : 0,
                  child: AnimatedSlide(
                    duration: const Duration(milliseconds: 420),
                    curve: kCurvaSeda,
                    offset: listo ? Offset.zero : const Offset(0, 0.4),
                    child: BotonSeda(
                      key: const ValueKey('daily.seda.empezar'),
                      texto: 'Barajar y empezar',
                      icono: Icons.shuffle_rounded,
                      onTap: _empezar,
                    ),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }

  /// En la mano, de los lados al centro (la del medio, encima). En el mazo, por su sitio en él, que
  /// cambia con cada pasada del barajado (las mitades se intercalan).
  List<int> _ordenDePintado() {
    final n = _n;
    if (_recoger < 0.5) {
      final medio = (n - 1) / 2;
      return List<int>.generate(n, (i) => i)..sort((a, b) => (b - medio).abs().compareTo((a - medio).abs()));
    }
    final pasada = _riffle.pasada;
    final base = List<int>.generate(n, (i) => i);
    if (pasada < 0) return base;
    // Tras cada pasada, el mazo queda intercalado de otra manera.
    final pares = [for (final i in base) if (i.isEven) i];
    final impares = [for (final i in base) if (i.isOdd) i];
    return switch (pasada) {
      0 => [...impares, ...pares],
      _ => [...pares.reversed, ...impares.reversed],
    };
  }

  Widget _cartaEn({
    required int i,
    required Offset origen,
    required ({Offset centro, double giro}) mano,
    required Offset mazo,
    required double medio,
    required Rect tramo,
    required double ancho,
    required double alto,
    double? anchoBoca,
  }) {
    final crudo = _repartoDe(i);
    final t = const _Muelle().transform(crudo);

    // 1 · Del sobre a la mano, del tamaño de la boca (si se sabe) al de la carta.
    final escalaInicial = anchoBoca == null ? 0.6 : (anchoBoca / ancho).clamp(0.5, 1.2);
    var c = Offset.lerp(origen, mano.centro, t)!;
    var giro = ui.lerpDouble(0, mano.giro, t)!;
    var escala = ui.lerpDouble(escalaInicial, 1, t)!;

    // 2 · De la mano al mazo, y el barajado: dos pasadas en las que el mazo se abre en dos mitades
    // (pares a un lado, impares al otro) y se vuelve a cerrar intercalado.
    final r = _recoger;
    if (r > 0) {
      c = Offset.lerp(c, mazo, r)!;
      giro = ui.lerpDouble(giro, (i - medio) * 0.015, r)!;
      final rf = _riffle;
      if (rf.apertura > 0) {
        final lado = (rf.pasada == 0 ? i.isEven : i.isOdd) ? -1.0 : 1.0;
        c += Offset(lado * 64 * rf.apertura, -8 * rf.apertura);
        giro += lado * 0.18 * rf.apertura;
      }
    }

    // 3 · Al mazo cuadrado le sigue el vuelo: cada carta sube a su tramo y se estira hasta serlo.
    final salida = _salidaDe(i);
    if (salida > 0) return _vueloATramo(i: i, desde: c, giro: giro, ancho: ancho * escala, alto: alto * escala, tramo: tramo, s: salida);
    final vuelta = _vuelta(i);

    return Positioned(
      left: c.dx - ancho / 2,
      top: c.dy - alto / 2,
      width: ancho,
      height: alto,
      child: IgnorePointer(
        child: Opacity(
          opacity: crudo > 0 ? 1 : 0,
          child: Transform.rotate(
            angle: giro,
            child: Transform.scale(
              scale: escala,
              // La carta, que se da la vuelta sobre su eje vertical.
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(math.pi * (1 - vuelta)),
                child: vuelta >= 0.5
                    ? _CaraCarta(numero: i + 1, asignatura: _asignaturas[i])
                    : Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: const _DorsoCarta()),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// El vuelo de una carta a su tramo. El camino se curva (avanza deprisa a lo ancho y sube después),
  /// el alto se encoge antes que el ancho (la carta se estira) y el coral del dorso se apaga hasta el
  /// color de la pista del tramo. Al acabar, es el tramo vacío que pinta la barra del quiz.
  Widget _vueloATramo({
    required int i,
    required Offset desde,
    required double giro,
    required double ancho,
    required double alto,
    required Rect tramo,
    required double s,
  }) {
    final x = ui.lerpDouble(desde.dx, tramo.center.dx, Curves.easeOutCubic.transform(s))!;
    final y = ui.lerpDouble(desde.dy, tramo.center.dy, Curves.easeInOutCubic.transform(s))!;
    final w = ui.lerpDouble(ancho, tramo.width, Curves.easeInOutCubic.transform(s))!;
    final h = ui.lerpDouble(alto, tramo.height, Curves.easeOutCubic.transform(s))!;
    final radio = ui.lerpDouble(16, tramo.height / 2, Curves.easeOut.transform(s))!.clamp(0.0, h / 2);
    final apagado = Curves.easeIn.transform(((s - 0.3) / 0.6).clamp(0.0, 1.0));
    final dorso = 1 - Curves.easeOut.transform((s / 0.35).clamp(0.0, 1.0));
    return Positioned(
      left: x - w / 2,
      top: y - h / 2,
      width: w,
      height: h,
      child: IgnorePointer(
        child: Transform.rotate(
          angle: ui.lerpDouble(giro, 0, Curves.easeOut.transform(s))!,
          child: Stack(fit: StackFit.expand, children: [
            // El cuerpo: coral que se apaga en el color de la pista.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: kDegradadoCoral,
                borderRadius: BorderRadius.circular(radio),
                boxShadow: [
                  BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.3 * (1 - apagado)), blurRadius: 14 * (1 - s), offset: Offset(0, 6 * (1 - s))),
                ],
              ),
            ),
            Opacity(
              opacity: apagado,
              child: DecoratedBox(
                decoration: BoxDecoration(color: const Color(0xFFEFE4E0), borderRadius: BorderRadius.circular(radio)),
              ),
            ),
            // El dibujo del dorso, que se aplasta y se va enseguida.
            if (dorso > 0.01)
              Opacity(
                opacity: dorso,
                child: FittedBox(
                  fit: BoxFit.fill,
                  child: SizedBox(width: ancho, height: alto, child: const _DorsoCarta()),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// «CD Cardiología · DG Digestivo…»: qué es cada sigla, sin repetir las que coinciden.
class _Leyenda extends StatelessWidget {
  const _Leyenda({required this.asignaturas});

  final List<String> asignaturas;

  @override
  Widget build(BuildContext context) {
    final vistas = <String>{};
    final unicas = [for (final a in asignaturas) if (vistas.add(subjectVisual(a).sigla)) a];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 8,
      children: [
        for (final a in unicas)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(subjectVisual(a).sigla, style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(width: 5),
            Text(a, style: const TextStyle(color: kTintaSeda, fontSize: 13)),
          ]),
      ],
    );
  }
}

/// Un muelle subamortiguado como curva: se pasa un 3 % y se posa.
class _Muelle extends Curve {
  const _Muelle();

  @override
  double transformInternal(double t) {
    const w = 10.5;
    const z = 0.55;
    final wd = w * math.sqrt(1 - z * z);
    return 1 - math.exp(-z * w * t) * (math.cos(wd * t) + (z * w / wd) * math.sin(wd * t));
  }
}

/// El dorso: coral de la marca, con un marco fino y el sello en el centro.
class _DorsoCarta extends StatelessWidget {
  const _DorsoCarta();

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          gradient: kDegradadoCoral,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Stack(fit: StackFit.expand, children: [
          // Un marco fino por dentro, como el de una baraja.
          Padding(
            padding: const EdgeInsets.all(7),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.2),
              ),
            ),
          ),
          const Center(child: Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 26)),
        ]),
      );
}

/// La cara: el número de la carta y la sigla grande con su icono. En la mano las cartas se solapan
/// y el nombre quedaba tapado por la vecina: los nombres van en la leyenda de debajo.
class _CaraCarta extends StatelessWidget {
  const _CaraCarta({required this.numero, required this.asignatura});

  final int numero;
  final String asignatura;

  @override
  Widget build(BuildContext context) {
    final v = subjectVisual(asignatura);
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 8, 9, 10),
      decoration: BoxDecoration(
        color: kSuperficieSeda,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kLineaSeda),
        boxShadow: [BoxShadow(color: const Color(0xFF5A3027).withValues(alpha: 0.14), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$numero', style: const TextStyle(color: kGrisSeda, fontSize: 12, fontWeight: FontWeight.w600)),
        const Spacer(),
        Center(child: Icon(v.icon, color: kAcentoOscuroSeda, size: 24)),
        const SizedBox(height: 4),
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(v.sigla, style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
          ),
        ),
        const Spacer(),
        const SizedBox(height: 12),
      ]),
    );
  }
}
