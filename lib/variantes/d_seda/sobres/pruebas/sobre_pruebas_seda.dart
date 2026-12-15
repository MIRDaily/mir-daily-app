import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../comun/destinos.dart' show rectDe;
import '../../graficas_tablero.dart' show kAciertoTablero, kFalloTablero;
import '../../ruta_seda.dart';
import '../../tema_seda.dart';
import '../piezas_sobres.dart';
import '../semana_sobres.dart';
import 'flujo_pruebas_seda.dart';
import 'modelo_pruebas.dart';
import 'muestra_pruebas.dart';
import 'resultados_pruebas_seda.dart';

// El sobre semanal de Pruebas complementarias: un sobre de laboratorio cerrado con una etiqueta.
// Se abre DESPEGANDO la etiqueta por su esquina: se agarra la esquina (que se levanta un poco de vez
// en cuando, para que se vea que se puede) y la etiqueta se dobla sobre sí misma siguiendo el dedo,
// enseñando su revés. Si se suelta antes de la mitad, vuelve a pegarse con un muelle; pasada la
// mitad, sale volando, la solapa se abre y los informes salen del sobre (flujo_pruebas_seda.dart).
//
// Hecho el de esta semana, en su lugar: el sello, lo que sacaste y cuánto falta para el siguiente.

const List<Color> _papel = [Color(0xFFFFFBF8), Color(0xFFF7ECE5)];
const Color _dentro = Color(0xFFE9D7CC);
const Color _pliegue = Color(0xFF6B3A2E);

class PaginaPruebasSeda extends StatefulWidget {
  const PaginaPruebasSeda({super.key, required this.semana});

  final SemanaPruebas semana;

  @override
  State<PaginaPruebasSeda> createState() => _PaginaPruebasSedaState();
}

class _PaginaPruebasSedaState extends State<PaginaPruebasSeda> with SingleTickerProviderStateMixin {
  /// La solapa que se abre y los informes que asoman.
  late final AnimationController _abrir = AnimationController(vsync: this, duration: const Duration(milliseconds: 1050));

  final GlobalKey _sobre = GlobalKey();

  /// Cada vuelta del flujo sin terminar estrena etiqueta (pegada otra vez).
  int _intento = 0;
  bool _abriendo = false;
  bool _enRuta = false;

  /// La cuenta atrás y el cambio de semana con la app abierta.
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    _reloj = Timer.periodic(const Duration(seconds: 30), (_) => widget.semana.revisar());
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _abrir.dispose();
    super.dispose();
  }

  Future<void> _alDespegar() async {
    if (_abriendo) return;
    setState(() => _abriendo = true);
    if (MediaQuery.disableAnimationsOf(context)) {
      _abrir.value = 1;
    } else {
      try {
        await _abrir.forward().orCancel;
      } on TickerCanceled {
        return;
      }
    }
    // Fuera del fotograma: una ruta que arranca a mitad de uno toma esa marca de tiempo y salta.
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    final semana = widget.semana;
    final boca = _boca();
    setState(() => _enRuta = true);
    await Navigator.of(context, rootNavigator: true).push(
      RutaPruebasSeda(preguntas: preguntasDeLaSemana(semana.semanaActual), semana: semana, boca: boca),
    );
    if (!mounted) return;
    _abrir.value = 0;
    setState(() {
      _abriendo = false;
      _enRuta = false;
      _intento++;
    });
  }

  /// La boca del sobre en pantalla: de ahí salen los informes.
  Rect? _boca() {
    final caja = _sobre.currentContext?.findRenderObject();
    if (caja is! RenderBox || !caja.hasSize || !caja.attached) return null;
    final s = caja.size;
    return caja.localToGlobal(Offset(s.width * 0.12, s.height * 0.04)) & Size(s.width * 0.76, s.height * 0.3);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: kFondoSeda,
      child: ListenableBuilder(
        listenable: widget.semana,
        builder: (context, _) {
          final s = widget.semana;
          if (!s.cargado) return const SizedBox.expand();
          final hecho = s.hecho && !_abriendo;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            switchInCurve: Curves.easeOut,
            child: hecho
                ? _HechoPruebas(key: const ValueKey('pruebas.hecho'), semana: s)
                : KeyedSubtree(key: const ValueKey('pruebas.cerrado'), child: _cerrado(context)),
          );
        },
      ),
    );
  }

  Widget _cerrado(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final tam = tamanoSobre(MediaQuery.sizeOf(context).width);
    final ahora = relojSeda();
    return Padding(
      // Arriba, la pastilla de variantes; abajo, la isla.
      padding: EdgeInsets.fromLTRB(24, pad.top + 52, 24, pad.bottom + 112),
      child: AnimatedBuilder(
        animation: _abrir,
        builder: (context, sobre) {
          // Al abrirse, lo de alrededor se aparta: solo queda el sobre.
          final aparte = Curves.easeOut.transform((_abrir.value / 0.4).clamp(0.0, 1.0));
          return Column(children: [
            const Spacer(flex: 3),
            Opacity(
              opacity: 1 - aparte,
              child: CabeceraSobre(titulo: 'Pruebas complementarias', pastillas: [
                PastillaSobre(icono: Icons.event_outlined, texto: 'Semana ${numeroSemana(ahora)}'),
                const PastillaSobre(icono: Icons.layers_outlined, texto: '$preguntasPorSobre preguntas'),
                PastillaSobre(icono: Icons.hourglass_bottom_rounded, texto: quedaSemana(ahora), coral: true),
              ]),
            ),
            const Spacer(flex: 2),
            sobre!,
            const SizedBox(height: 26),
            Opacity(
              opacity: 1 - aparte,
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.touch_app_outlined, size: 17, color: kGrisSeda),
                SizedBox(width: 6),
                Text('Despega la etiqueta por la esquina', style: TextStyle(color: kGrisSeda, fontSize: 14)),
              ]),
            ),
            const Spacer(flex: 4),
          ]);
        },
        child: _SobreLaboratorio(
          key: _sobre,
          tam: tam,
          abrir: _abrir,
          intento: _intento,
          enRuta: _enRuta,
          alDespegar: _alDespegar,
        ),
      ),
    );
  }
}

// =============================================================================
// El sobre
// =============================================================================

class _SobreLaboratorio extends StatefulWidget {
  const _SobreLaboratorio({
    super.key,
    required this.tam,
    required this.abrir,
    required this.intento,
    required this.enRuta,
    required this.alDespegar,
  });

  final Size tam;
  final Animation<double> abrir;
  final int intento;
  final bool enRuta;
  final VoidCallback alDespegar;

  @override
  State<_SobreLaboratorio> createState() => _SobreLaboratorioState();
}

class _SobreLaboratorioState extends State<_SobreLaboratorio> with SingleTickerProviderStateMixin {
  /// La vida del sobre en reposo: flota un poco y la esquina de la etiqueta se levanta de vez en
  /// cuando. Con la página sin verse, quieta (TickerMode).
  late final AnimationController _vida = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_vida.isAnimating && !MediaQuery.disableAnimationsOf(context)) _vida.repeat();
  }

  @override
  void dispose() {
    _vida.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.tam.width;
    final h = widget.tam.height;
    final etiqueta = Size(w * 0.5, w * 0.5 * 0.46);
    // La etiqueta, sobre la punta de la solapa.
    final centroEtiqueta = Offset(w / 2, h * puntaSolapa - etiqueta.height * 0.12);
    // La letra de la app, también para lo que se pinta a mano.
    final letra = DefaultTextStyle.of(context).style.fontFamily;

    return AnimatedBuilder(
      animation: Listenable.merge([_vida, widget.abrir]),
      builder: (context, _) {
        final a = widget.abrir.value;
        final solapa = Curves.easeInOutCubic.transform((a / 0.62).clamp(0.0, 1.0));
        final asoman = Curves.easeOutCubic.transform(((a - 0.45) / 0.55).clamp(0.0, 1.0));
        final flota = math.sin(_vida.value * 2 * math.pi) * 2.0 * (1 - a);
        final laSolapa = Positioned.fill(
          key: const ValueKey('solapa'),
          child: Transform(
            alignment: Alignment.topCenter,
            transform: giroSolapa(solapa),
            child: CustomPaint(
              painter: PintorSolapa(papel: _papel, dentro: _dentro, sombraPliegue: _pliegue, vuelta: solapa),
            ),
          ),
        );
        // Pasada la vertical, la solapa queda por detrás: lo que sale del sobre se ve delante.
        final solapaDetras = solapa > 0.5;
        return Transform.translate(
          offset: Offset(0, flota),
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(clipBehavior: Clip.none, children: [
              if (solapaDetras) laSolapa,
              // La sombra, cálida y blanda.
              // (Todo con llave: la solapa y los informes entran y salen de la lista, y sin llaves
              // Flutter emparejaría por posición y volvería a crear la etiqueta, ya despegada.)
              Positioned.fill(
                key: const ValueKey('sombra'),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(color: _pliegue.withValues(alpha: 0.14), blurRadius: 26, offset: const Offset(0, 14)),
                      BoxShadow(color: _pliegue.withValues(alpha: 0.08), blurRadius: 4, offset: const Offset(0, 2)),
                    ],
                  ),
                ),
              ),
              // El fondo de dentro, que se ve al abrir.
              Positioned.fill(
                key: const ValueKey('dentro'),
                child: DecoratedBox(decoration: BoxDecoration(color: _dentro, borderRadius: BorderRadius.circular(12))),
              ),
              // Los informes, que asoman por la boca (cuando sale el flujo, son suyos).
              if (!widget.enRuta && asoman > 0)
                for (var i = 0; i < 3; i++)
                  Positioned(
                    key: ValueKey('hoja.$i'),
                    left: w * 0.13 + i * 7,
                    width: w * 0.74 - i * 14,
                    top: h * 0.1 - asoman * (34 - i * 9),
                    height: h * 0.72,
                    child: const _HojaInforme(),
                  ),
              // El bolsillo, con el impreso del laboratorio.
              Positioned.fill(
                key: const ValueKey('bolsillo'),
                child: CustomPaint(
                  painter: PintorBolsillo(
                    papel: _papel,
                    sombraPliegue: _pliegue,
                    encima: (canvas, size) => _pintarImpreso(canvas, size, letra),
                  ),
                ),
              ),
              // La solapa, que gira sobre su borde de arriba.
              if (!solapaDetras) laSolapa,
              // La etiqueta, encima de todo (sale volando antes de que la solapa se mueva).
              Positioned(
                key: const ValueKey('etiqueta'),
                left: centroEtiqueta.dx - etiqueta.width / 2 - _EtiquetaDespegable.margen,
                top: centroEtiqueta.dy - etiqueta.height / 2 - _EtiquetaDespegable.margen,
                child: _EtiquetaDespegable(
                  key: ValueKey('pruebas.etiqueta.${widget.intento}'),
                  tam: etiqueta,
                  vida: _vida,
                  alDespegar: widget.alDespegar,
                ),
              ),
            ]),
          ),
        );
      },
    );
  }

  /// El impreso del pliegue de abajo: el nombre del laboratorio, en pequeño.
  static void _pintarImpreso(Canvas canvas, Size s, String? letra) {
    final y = s.height * 0.79;
    final texto = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      text: TextSpan(
        text: 'PRUEBAS COMPLEMENTARIAS',
        style: TextStyle(
          color: const Color(0xB3C0685A),
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.8,
          fontFamily: letra,
        ),
      ),
    )..layout(maxWidth: s.width);
    texto.paint(canvas, Offset((s.width - texto.width) / 2, y));
    final linea = Paint()
      ..color = kAcentoSeda.withValues(alpha: 0.55)
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(s.width * 0.36, y + texto.height + 5), Offset(s.width * 0.64, y + texto.height + 5), linea);
    final pie = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(text: 'Laboratorio MIRDaily', style: TextStyle(color: const Color(0x998C8A85), fontSize: 8.5, fontFamily: letra)),
    )..layout(maxWidth: s.width);
    pie.paint(canvas, Offset((s.width - pie.width) / 2, y + texto.height + 10));
  }
}

/// Una hoja de informe (la que asoma por la boca y las que salen en el flujo): papel blanco con el
/// membrete coral y líneas de texto.
class _HojaInforme extends StatelessWidget {
  const _HojaInforme();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          boxShadow: [BoxShadow(color: _pliegue.withValues(alpha: 0.12), blurRadius: 6, offset: const Offset(0, -1))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(height: 4, width: 34, decoration: BoxDecoration(gradient: kDegradadoCoral, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 7),
          for (final f in const [0.9, 0.7, 0.82])
            FractionallySizedBox(
              widthFactor: f,
              child: Container(
                height: 3,
                margin: const EdgeInsets.only(bottom: 5),
                decoration: BoxDecoration(color: const Color(0xFFEDE3DE), borderRadius: BorderRadius.circular(2)),
              ),
            ),
        ]),
      );
}

// =============================================================================
// La etiqueta que se despega
// =============================================================================

class _EtiquetaDespegable extends StatefulWidget {
  const _EtiquetaDespegable({super.key, required this.tam, required this.vida, required this.alDespegar});

  /// Lo que sobra alrededor de la etiqueta: la esquina se agarra aunque el dedo caiga un poco fuera.
  static const double margen = 18;

  final Size tam;
  final Animation<double> vida;
  final VoidCallback alDespegar;

  @override
  State<_EtiquetaDespegable> createState() => _EtiquetaDespegableState();
}

class _EtiquetaDespegableState extends State<_EtiquetaDespegable> with TickerProviderStateMixin {
  /// Lo que la esquina se ha movido (ya limitado: solo hacia dentro de la etiqueta).
  Offset _e = Offset.zero;

  /// Dónde agarró el dedo, mientras arrastra.
  Offset? _agarre;

  /// La vuelta a su sitio si se suelta antes de tiempo (de 1 a 0, con muelle).
  late final AnimationController _vuelta = AnimationController.unbounded(vsync: this, value: 0);
  Offset _desdeVuelta = Offset.zero;

  /// El despegue: la etiqueta se acaba de doblar entera y sale volando.
  late final AnimationController _vuelo = AnimationController(vsync: this, duration: const Duration(milliseconds: 860));
  Offset _desdeVuelo = Offset.zero;
  Offset _direccion = Offset.zero;
  bool _despegada = false;
  bool _avisado = false;

  /// El último escalón de lo despegado que ha vibrado (cada quinto).
  int _escalon = 0;

  Size get _t => widget.tam;
  Offset get _esquina => Offset(_t.width, _t.height);
  double get _diagonal => _esquina.distance;

  /// Hacia dentro de la etiqueta, de la esquina al centro.
  Offset get _haciaDentro => -_esquina / _diagonal;

  @override
  void initState() {
    super.initState();
    _vuelo.addListener(() {
      if (!_avisado && _vuelo.value >= 0.3) {
        _avisado = true;
        widget.alDespegar();
      }
    });
  }

  @override
  void dispose() {
    _vuelta.dispose();
    _vuelo.dispose();
    super.dispose();
  }

  /// Solo se despega hacia dentro: tirar de la esquina hacia fuera no hace nada (la etiqueta está
  /// pegada) y, de lado, como mucho a 75° de la diagonal. Y nunca más allá de diagonal y media.
  Offset _limitar(Offset e) {
    final u = _haciaDentro;
    final perpendicular = Offset(-u.dy, u.dx);
    final a = e.dx * u.dx + e.dy * u.dy;
    if (a <= 0) return Offset.zero;
    final tope = a * 3.7;
    final b = (e.dx * perpendicular.dx + e.dy * perpendicular.dy).clamp(-tope, tope);
    final r = u * a + perpendicular * b;
    final largo = r.distance;
    final maximo = _diagonal * 1.5;
    return largo > maximo ? r * (maximo / largo) : r;
  }

  /// La esquina, ahora: arrastrando, volviendo, despegándose o, en reposo, asomando de vez en
  /// cuando.
  Offset get _desplazamiento {
    if (_despegada) {
      final v = Curves.easeOutCubic.transform((_vuelo.value / 0.3).clamp(0.0, 1.0));
      return Offset.lerp(_desdeVuelo, _direccion * (_diagonal * 2.2), v)!;
    }
    if (_agarre != null) return _e;
    if (_vuelta.isAnimating) return _desdeVuelta * _vuelta.value.clamp(0.0, 1.0);
    final f = widget.vida.value;
    final asoma = f < 0.06 || f > 0.3 ? 0.0 : math.sin(math.pi * (f - 0.06) / 0.24);
    return _haciaDentro * (_diagonal * 0.08 * asoma);
  }

  /// Cuánto de la etiqueta está despegado (de 0 a 1), por su área.
  double _fraccion(Offset e) {
    if (e == Offset.zero) return 0;
    final pegada = _Pliegue(_t, e).pegada();
    final total = _t.width * _t.height;
    return (1 - _area(pegada) / total).clamp(0.0, 1.0);
  }

  bool _enLaEsquina(Offset local) =>
      (local - (_esquina + const Offset(_EtiquetaDespegable.margen, _EtiquetaDespegable.margen))).distance < 50;

  void _empezar(DragStartDetails d) {
    if (_despegada) return;
    _vuelta.stop();
    _agarre = d.localPosition;
    // Al tocarla, la esquina ya se levanta un poco: se nota que se ha agarrado.
    _e = _limitar(_haciaDentro * 7);
    _escalon = 0;
    VibraSeda.tic();
    setState(() {});
  }

  void _mover(DragUpdateDetails d) {
    final agarre = _agarre;
    if (agarre == null || _despegada) return;
    _e = _limitar(d.localPosition - agarre + _haciaDentro * 7);
    final f = _fraccion(_e);
    final escalon = (f * 5).floor();
    if (escalon > _escalon) VibraSeda.tic();
    _escalon = escalon;
    setState(() {});
    if (f >= 0.85) _despegar();
  }

  void _soltar(DragEndDetails _) {
    if (_despegada) return;
    if (_fraccion(_e) >= 0.5) {
      _despegar();
    } else {
      _volver();
    }
  }

  void _volver() {
    _agarre = null;
    if (_e == Offset.zero) {
      setState(() {});
      return;
    }
    _desdeVuelta = _e;
    _e = Offset.zero;
    _vuelta.value = 1;
    _vuelta
        .animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 420, damping: 24), 1, 0, 0))
        .whenComplete(() {
      if (mounted && !_despegada) VibraSeda.tic(); // vuelve a pegarse
    });
    setState(() {});
  }

  void _despegar() {
    if (_despegada) return;
    _despegada = true;
    _agarre = null;
    _desdeVuelo = _e;
    _direccion = _e.distance > 1 ? _e / _e.distance : _haciaDentro;
    VibraSeda.golpe();
    if (MediaQuery.disableAnimationsOf(context)) {
      _vuelo.value = 1;
    } else {
      _vuelo.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    const m = _EtiquetaDespegable.margen;
    return SizedBox(
      width: _t.width + 2 * m,
      height: _t.height + 2 * m,
      child: Transform.rotate(
        angle: -0.045,
        child: RawGestureDetector(
          behavior: HitTestBehavior.translucent,
          gestures: {
            ArrastreInmediato: GestureRecognizerFactoryWithHandlers<ArrastreInmediato>(
              () => ArrastreInmediato(debugOwner: this, zona: _enLaEsquina),
              (r) => r
                ..onStart = _empezar
                ..onUpdate = _mover
                ..onEnd = _soltar
                ..onCancel = _volver,
            ),
          },
          child: AnimatedBuilder(
            animation: Listenable.merge([widget.vida, _vuelta, _vuelo]),
            builder: (context, _) {
              final e = _desplazamiento;
              final pliegue = _Pliegue(_t, e);
              final vuela = _despegada ? ((_vuelo.value - 0.3) / 0.7).clamp(0.0, 1.0) : 0.0;
              return Stack(clipBehavior: Clip.none, children: [
                // Lo que sigue pegado.
                if (!(_despegada && _vuelo.value >= 0.3))
                  Positioned(
                    left: m,
                    top: m,
                    width: _t.width,
                    height: _t.height,
                    child: ClipPath(
                      clipper: _RecortePegada(pliegue),
                      child: const _CaraEtiqueta(),
                    ),
                  ),
                // Lo despegado: el revés, doblado sobre el pliegue (y, al final, volando).
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _PintorReves(
                        pliegue: pliegue,
                        origen: const Offset(m, m),
                        vuela: vuela,
                        direccion: _direccion,
                      ),
                    ),
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

/// El pliegue de la etiqueta cuando su esquina de abajo a la derecha se ha movido [e]: la línea de
/// doblez es la mediatriz entre la esquina y donde está ahora; lo que queda del lado de la esquina
/// se despega y se refleja al otro lado de la línea.
class _Pliegue {
  _Pliegue(this.tam, this.e);

  final Size tam;
  final Offset e;

  Offset get _esquina => Offset(tam.width, tam.height);
  bool get quieto => e.distance < 0.01;

  Path get _etiqueta => Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & tam, const Radius.circular(6)));

  /// Un medio plano enorme: el lado de la línea hacia el que apunta [hacia].
  Path _medioPlano({required bool delLadoDeLaEsquina}) {
    final punto = _esquina + e / 2;
    final normal = -e / e.distance; // de donde está hacia la esquina
    final n = delLadoDeLaEsquina ? normal : -normal;
    final linea = Offset(-n.dy, n.dx);
    const grande = 4000.0;
    return Path()
      ..moveTo((punto + linea * grande).dx, (punto + linea * grande).dy)
      ..lineTo((punto - linea * grande).dx, (punto - linea * grande).dy)
      ..lineTo((punto - linea * grande + n * grande).dx, (punto - linea * grande + n * grande).dy)
      ..lineTo((punto + linea * grande + n * grande).dx, (punto + linea * grande + n * grande).dy)
      ..close();
  }

  Path pegada() => quieto ? _etiqueta : Path.combine(PathOperation.intersect, _etiqueta, _medioPlano(delLadoDeLaEsquina: false));

  /// Lo despegado, ya reflejado sobre la línea del pliegue (vacío si no hay nada despegado).
  Path reves() {
    if (quieto) return Path();
    final despegada = Path.combine(PathOperation.intersect, _etiqueta, _medioPlano(delLadoDeLaEsquina: true));
    final n = e / e.distance;
    final punto = _esquina + e / 2;
    final k = 2 * (punto.dx * n.dx + punto.dy * n.dy);
    final reflejo = Matrix4(
      1 - 2 * n.dx * n.dx, -2 * n.dx * n.dy, 0, 0, //
      -2 * n.dx * n.dy, 1 - 2 * n.dy * n.dy, 0, 0, //
      0, 0, 1, 0, //
      k * n.dx, k * n.dy, 0, 1,
    );
    return despegada.transform(reflejo.storage);
  }

  /// Donde queda la esquina (el punto más lejano del revés, para el degradado).
  Offset get punta => _esquina + e;

  /// Un punto de la línea del pliegue.
  Offset get enLaLinea => _esquina + e / 2;
}

double _area(Path p) {
  // Por sus contornos: suficiente para saber cuánto queda pegado.
  var total = 0.0;
  for (final m in p.computeMetrics()) {
    const pasos = 48;
    Offset? anterior;
    Offset? primero;
    for (var i = 0; i <= pasos; i++) {
      final punto = m.getTangentForOffset(m.length * i / pasos)?.position;
      if (punto == null) continue;
      primero ??= punto;
      if (anterior != null) total += anterior.dx * punto.dy - punto.dx * anterior.dy;
      anterior = punto;
    }
    if (anterior != null && primero != null) total += anterior.dx * primero.dy - primero.dx * anterior.dy;
  }
  return total.abs() / 2;
}

class _RecortePegada extends CustomClipper<Path> {
  _RecortePegada(this.pliegue);

  final _Pliegue pliegue;

  @override
  Path getClip(Size size) => pliegue.pegada();

  @override
  bool shouldReclip(_RecortePegada old) => old.pliegue.e != pliegue.e;
}

/// El revés de lo despegado: blanco del papel protector, con su sombra sobre lo de debajo y un
/// brillo en el doblez. Al final, la etiqueta entera vuela: sube, gira y cae mientras se apaga.
class _PintorReves extends CustomPainter {
  _PintorReves({required this.pliegue, required this.origen, required this.vuela, required this.direccion});

  final _Pliegue pliegue;
  final Offset origen;
  final double vuela;
  final Offset direccion;

  @override
  void paint(Canvas canvas, Size size) {
    if (pliegue.quieto) return;
    final reves = pliegue.reves().shift(origen);
    final bounds = reves.getBounds();
    if (bounds.isEmpty) return;

    canvas.save();
    if (vuela > 0) {
      final centro = bounds.center;
      final lado = direccion.dx <= 0 ? -1.0 : 1.0;
      final traslado = direccion * (230 * vuela) + Offset(0, 420 * vuela * vuela - 150 * vuela);
      canvas.translate(centro.dx + traslado.dx, centro.dy + traslado.dy);
      canvas.rotate(lado * 1.3 * vuela);
      canvas.translate(-centro.dx, -centro.dy);
      canvas.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: (1 - vuela * vuela).clamp(0.0, 1.0)));
    }
    canvas.drawShadow(reves, const Color(0xFF3A1E16), 4, true);
    final desde = pliegue.enLaLinea + origen;
    final hasta = pliegue.punta + origen;
    canvas.drawPath(
      reves,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFF1E9E4)],
        ).createShader(Rect.fromPoints(desde, hasta == desde ? desde + const Offset(1, 1) : hasta)),
    );
    // Un borde fino, para que el revés no se funda con el papel del sobre.
    canvas.drawPath(
      reves,
      Paint()
        ..color = const Color(0xFFD9C9C1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    if (vuela > 0) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PintorReves old) => old.pliegue.e != pliegue.e || old.vuela != vuela;
}

/// La cara de la etiqueta: banda coral, «PRUEBAS», la semana, un código de barras y el pie.
class _CaraEtiqueta extends StatelessWidget {
  const _CaraEtiqueta();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFEADCD5)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            width: 9,
            decoration: const BoxDecoration(
              gradient: kDegradadoCoral,
              borderRadius: BorderRadius.horizontal(left: Radius.circular(6)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 9, 5),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Text(
                    'PRUEBAS',
                    style: TextStyle(color: kAcentoProfundoSeda, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.3),
                  ),
                  const Spacer(),
                  Text(
                    'S${numeroSemana(relojSeda())}',
                    style: const TextStyle(color: kGrisSeda, fontSize: 9.5, fontWeight: FontWeight.w700),
                  ),
                ]),
                const SizedBox(height: 4),
                const Expanded(child: CustomPaint(painter: _CodigoDeBarras())),
                const SizedBox(height: 3),
                const FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('$preguntasPorSobre informes · MIRDaily', style: TextStyle(color: kGrisSeda, fontSize: 8.5)),
                ),
              ]),
            ),
          ),
        ]),
      );
}

class _CodigoDeBarras extends CustomPainter {
  const _CodigoDeBarras();

  static const List<int> _barras = [2, 1, 1, 3, 1, 2, 2, 1, 3, 1, 1, 2, 1, 1, 3, 2, 1, 2, 1, 3, 1, 1, 2, 1, 2, 3, 1, 1, 2, 1];

  @override
  void paint(Canvas canvas, Size size) {
    final total = _barras.fold<int>(0, (a, b) => a + b) * 1.0;
    final paso = size.width / total;
    final tinta = Paint()..color = const Color(0xFF3A3532);
    var x = 0.0;
    for (var i = 0; i < _barras.length; i++) {
      final ancho = _barras[i] * paso;
      if (i.isEven) canvas.drawRect(Rect.fromLTWH(x, 0, ancho * 0.92, size.height), tinta);
      x += ancho;
    }
  }

  @override
  bool shouldRepaint(_CodigoDeBarras old) => false;
}

// =============================================================================
// Hecho esta semana
// =============================================================================

class _HechoPruebas extends StatefulWidget {
  const _HechoPruebas({super.key, required this.semana});

  final SemanaPruebas semana;

  @override
  State<_HechoPruebas> createState() => _HechoPruebasState();
}

class _HechoPruebasState extends State<_HechoPruebas> with SingleTickerProviderStateMixin {
  late final AnimationController _sello = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  Timer? _posado;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sello.isAnimating || _sello.isCompleted) return;
    if (!TickerMode.valuesOf(context).enabled || MediaQuery.disableAnimationsOf(context)) {
      _sello.value = 1;
    } else {
      _sello.forward();
      _posado = Timer(const Duration(milliseconds: 380), VibraSeda.toque);
    }
  }

  @override
  void dispose() {
    _posado?.cancel();
    _sello.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.semana;
    final preguntas = ordenarComoSeHicieron(preguntasDeLaSemana(s.semanaActual), s.ids);
    final elegidas = s.elegidas;
    final bien = [for (var i = 0; i < preguntas.length; i++) i < elegidas.length && elegidas[i] == preguntas[i].correcta];
    final aciertos = bien.where((b) => b).length;
    final pad = MediaQuery.paddingOf(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(28, pad.top + 40, 28, pad.bottom + 120),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
              'PRUEBAS COMPLEMENTARIAS',
              style: TextStyle(color: kAcentoProfundoSeda, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.6),
            ),
            const SizedBox(height: 18),
            AnimatedBuilder(animation: _sello, builder: (context, _) => _SelloPruebas(t: _sello.value)),
            const SizedBox(height: 20),
            const Text('Pruebas hechas', style: TextStyle(color: kTintaSeda, fontSize: 30, fontWeight: FontWeight.w600, letterSpacing: -1)),
            const SizedBox(height: 6),
            Text(
              '$aciertos de ${preguntas.length} bien',
              style: const TextStyle(color: kTintaSeda, fontSize: 15.5, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 4),
            Text(
              cuentaAtrasSemanal(relojSeda()),
              key: const ValueKey('pruebas.cuenta_atras'),
              style: const TextStyle(color: kGrisSeda, fontSize: 14.5, fontFeatures: [FontFeature.tabularFigures()]),
            ),
            const SizedBox(height: 18),
            // Las cinco de la semana, en pequeño: cada una con su prueba y cómo fue.
            Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
              for (var i = 0; i < preguntas.length; i++)
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: kSuperficieSeda,
                    shape: BoxShape.circle,
                    border: Border.all(color: bien[i] ? kAciertoTablero : kFalloTablero, width: 1.6),
                  ),
                  child: Icon(preguntas[i].icono, size: 16, color: bien[i] ? kAciertoTablero : kFalloTablero),
                ),
            ]),
            const SizedBox(height: 28),
            Builder(
              builder: (ctx) => BotonSeda(
                key: const ValueKey('pruebas.ver_resultados'),
                texto: 'Ver resultados',
                icono: Icons.fact_check_outlined,
                onTap: () => abrirEnSeda(
                  ctx,
                  ResultadosPruebasSeda(preguntas: preguntas, elegidas: elegidas),
                  desde: rectDe(ctx),
                  radio: 18,
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Las preguntas en el orden en que se contestaron (el de [ids]); si falta alguna, las de la semana.
List<PreguntaPrueba> ordenarComoSeHicieron(List<PreguntaPrueba> deLaSemana, List<String> ids) {
  final porId = {for (final p in deLaSemana) p.id: p};
  final ordenadas = [for (final id in ids) ?porId[id]];
  return ordenadas.length == deLaSemana.length ? ordenadas : deLaSemana;
}

/// El sello: un círculo coral que se infla con un muelle y, dentro, un matraz que se dibuja.
class _SelloPruebas extends StatelessWidget {
  const _SelloPruebas({required this.t});

  final double t;

  @override
  Widget build(BuildContext context) {
    final crece = Curves.elasticOut.transform((t / 0.75).clamp(0.0, 1.0));
    final icono = Curves.easeOutCubic.transform(((t - 0.35) / 0.5).clamp(0.0, 1.0));
    return SizedBox(
      width: 112,
      height: 112,
      child: Stack(alignment: Alignment.center, children: [
        Opacity(
          opacity: (1 - t) * 0.6,
          child: Transform.scale(
            scale: 0.8 + 0.6 * t,
            child: Container(decoration: const BoxDecoration(shape: BoxShape.circle, color: kAcentoSuaveSeda)),
          ),
        ),
        Transform.scale(
          scale: 0.4 + 0.6 * crece,
          child: Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: kDegradadoCoral,
              boxShadow: [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 12))],
            ),
            child: Opacity(
              opacity: icono,
              child: Transform.scale(
                scale: 0.6 + 0.4 * icono,
                child: const Icon(Icons.science_rounded, color: Colors.white, size: 42),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
