import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/audio/background_music.dart';
import '../../daily/barra_tramos_seda.dart';
import '../../daily/quiz_daily_seda.dart' show OpcionSeda;
import '../../tema_seda.dart';
import '../semana_sobres.dart';
import 'modelo_pruebas.dart';
import 'resultados_pruebas_seda.dart';
import 'vista_prueba.dart';

// Lo que sigue al sobre de Pruebas, en UNA ruta y tres actos, como el daily renovado:
//
//  1. Los informes salen de la boca del sobre y se abren en mano, cada uno con su prueba. Al
//     empezar, vuelan arriba y se estiran en los cinco tramos del progreso.
//  2. El quiz: el caso, la prueba (el informe o la curva) y la pregunta. Como el daily: hay que
//     elegir para seguir y la corrección llega al final.
//  3. Los resultados, con el repaso de cada prueba.
//
// MAQUETA: la corrección es local y lo hecho se guarda en el móvil (SemanaPruebas). Salir antes de
// acabar no gasta el sobre de la semana.

class RutaPruebasSeda extends PageRoute<void> {
  RutaPruebasSeda({required this.preguntas, required this.semana, this.boca});

  final List<PreguntaPrueba> preguntas;
  final SemanaPruebas semana;

  /// La boca del sobre en pantalla: de ahí salen los informes.
  final Rect? boca;

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 320);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      FlujoPruebasSeda(preguntas: preguntas, semana: semana, boca: boca);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut), child: child);
}

enum _Acto { informes, quiz, resultados }

class FlujoPruebasSeda extends StatefulWidget {
  const FlujoPruebasSeda({super.key, required this.preguntas, required this.semana, this.boca});

  final List<PreguntaPrueba> preguntas;
  final SemanaPruebas semana;
  final Rect? boca;

  @override
  State<FlujoPruebasSeda> createState() => _FlujoPruebasSedaState();
}

class _FlujoPruebasSedaState extends State<FlujoPruebasSeda> {
  _Acto _acto = _Acto.informes;
  List<int> _elegidas = const [];

  Future<void> _quiereSalir() async {
    if (_acto == _Acto.resultados) {
      Navigator.of(context).pop();
      return;
    }
    if (await _confirmarSalida(context) && mounted) Navigator.of(context).pop();
  }

  void _terminar(List<int> elegidas) {
    widget.semana.guardar(ids: [for (final p in widget.preguntas) p.id], elegidas: elegidas);
    setState(() {
      _elegidas = elegidas;
      _acto = _Acto.resultados;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Widget acto = switch (_acto) {
      _Acto.informes => ActoInformes(
          key: const ValueKey('pruebas.acto.informes'),
          preguntas: widget.preguntas,
          boca: widget.boca,
          alEmpezar: () => setState(() => _acto = _Acto.quiz),
        ),
      _Acto.quiz => QuizPruebasSeda(
          key: const ValueKey('pruebas.acto.quiz'),
          preguntas: widget.preguntas,
          alSalir: _quiereSalir,
          alTerminar: _terminar,
        ),
      _Acto.resultados => ResultadosPruebasSeda(
          key: const ValueKey('pruebas.acto.resultados'),
          preguntas: widget.preguntas,
          elegidas: _elegidas,
          desdeElQuiz: true,
        ),
    };
    return PopScope(
      canPop: _acto == _Acto.resultados,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho) _quiereSalir();
      },
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedSwitcher(
          duration: Duration(milliseconds: _acto == _Acto.resultados ? 420 : 0),
          switchInCurve: Curves.easeOut,
          child: acto,
        ),
      ),
    );
  }
}

Future<bool> _confirmarSalida(BuildContext context) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (dialogo) => AlertDialog(
      backgroundColor: kSuperficieSeda,
      surfaceTintColor: kSuperficieSeda,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      title: const Text('¿Dejar las pruebas?', style: TextStyle(color: kTintaSeda, fontWeight: FontWeight.w600)),
      content: const Text(
        'No se guarda nada: el sobre se vuelve a cerrar y puedes abrirlo otra vez esta semana.',
        style: TextStyle(color: kGrisSeda, height: 1.45),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogo, false),
          style: TextButton.styleFrom(foregroundColor: kTintaSeda),
          child: const Text('Seguir', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
        TextButton(
          key: const ValueKey('pruebas.salir.confirmar'),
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
// Acto 1: los informes
// =============================================================================

class ActoInformes extends StatefulWidget {
  const ActoInformes({super.key, required this.preguntas, required this.alEmpezar, this.boca});

  final List<PreguntaPrueba> preguntas;
  final Rect? boca;
  final VoidCallback alEmpezar;

  @override
  State<ActoInformes> createState() => _ActoInformesState();
}

class _ActoInformesState extends State<ActoInformes> with TickerProviderStateMixin {
  /// Salir del sobre y abrirse en mano, uno detrás de otro.
  late final AnimationController _reparto = AnimationController(vsync: this, duration: const Duration(milliseconds: 1250));

  /// Volar arriba y estirarse en los tramos.
  late final AnimationController _salida = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  bool _empezado = false;
  final Set<int> _posados = {};
  final Set<int> _llegados = {};

  int get _n => widget.preguntas.length;

  @override
  void initState() {
    super.initState();
    _reparto.addListener(() {
      for (var i = 0; i < _n; i++) {
        if (_repartoDe(i) >= 0.9 && _posados.add(i)) VibraSeda.toque();
      }
    });
    _salida.addListener(() {
      for (var i = 0; i < _n; i++) {
        if (_salidaDe(i) >= 0.96 && _llegados.add(i)) VibraSeda.tic();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _reparto.value = 1;
      } else {
        _reparto.forward();
      }
    });
  }

  @override
  void dispose() {
    _reparto.dispose();
    _salida.dispose();
    super.dispose();
  }

  double _repartoDe(int i) => ((_reparto.value - (i / _n) * 0.4) / 0.6).clamp(0.0, 1.0);

  double _salidaDe(int i) => ((_salida.value - (i / _n) * 0.28) / 0.72).clamp(0.0, 1.0);

  void _adelantar() {
    if (_empezado || _reparto.isCompleted) return;
    _reparto.value = 1;
  }

  Future<void> _empezar() async {
    if (_empezado) return;
    _adelantar();
    VibraSeda.golpe();
    setState(() => _empezado = true);
    if (!MediaQuery.disableAnimationsOf(context)) {
      try {
        await _salida.forward().orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (mounted) widget.alEmpezar();
  }

  @override
  Widget build(BuildContext context) {
    final tam = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final n = _n;
    final ancho = ((tam.width - 40) / (1 + (n - 1) * 0.64)).clamp(74.0, 106.0);
    final alto = ancho * 1.3;
    final paso = ancho * 0.64;
    final centro = Offset(tam.width / 2, tam.height * 0.46);
    final medio = (n - 1) / 2;
    final boca = widget.boca;
    final origen = boca?.center ?? Offset(tam.width / 2, tam.height * 0.55);
    final escalaInicial = boca == null ? 0.7 : (boca.width / ancho).clamp(0.6, 2.6);
    final tramos = GeometriaTramos.rects(anchoPantalla: tam.width, margenSuperior: pad.top, n: n);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _adelantar,
      child: AnimatedBuilder(
        animation: Listenable.merge([_reparto, _salida]),
        builder: (context, _) {
          final fondo = Curves.easeOut.transform((_reparto.value / 0.3).clamp(0.0, 1.0));
          final listo = _reparto.isCompleted && !_empezado;
          final textos = Curves.easeOut.transform(((_reparto.value - 0.35) / 0.5).clamp(0.0, 1.0)) * (1 - _salida.value * 2).clamp(0.0, 1.0);
          // De los lados al centro: el del medio, encima.
          final orden = List<int>.generate(n, (i) => i)..sort((a, b) => (b - medio).abs().compareTo((a - medio).abs()));
          return Stack(children: [
            Positioned.fill(child: ColoredBox(color: kFondoSeda.withValues(alpha: fondo))),
            Positioned(
              left: 24,
              right: 24,
              top: pad.top + 74,
              child: Opacity(
                opacity: textos,
                child: const Column(children: [
                  Text('Tus pruebas de la semana',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: kTintaSeda, fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: -0.8)),
                  SizedBox(height: 4),
                  Text('Cinco informes para leer con calma',
                      textAlign: TextAlign.center, style: TextStyle(color: kGrisSeda, fontSize: 15)),
                ]),
              ),
            ),
            for (final i in orden)
              _informe(
                i: i,
                origen: origen,
                escalaInicial: escalaInicial,
                mano: centro + Offset((i - medio) * paso, math.pow(i - medio, 2) * 7.0),
                giro: (i - medio) * 0.11,
                ancho: ancho,
                alto: alto,
                tramo: tramos[i],
              ),
            // Qué prueba es cada número.
            Positioned(
              left: 24,
              right: 24,
              top: centro.dy + alto / 2 + math.pow(medio, 2) * 7 + 30,
              child: IgnorePointer(
                child: Opacity(
                  opacity: textos,
                  child: Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 8, children: [
                    for (var i = 0; i < n; i++)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('${i + 1}', style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 12.5, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 5),
                        Text(widget.preguntas[i].tipo, style: const TextStyle(color: kTintaSeda, fontSize: 13)),
                      ]),
                  ]),
                ),
              ),
            ),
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
                      key: const ValueKey('pruebas.empezar'),
                      texto: 'Empezar',
                      icono: Icons.play_arrow_rounded,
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

  Widget _informe({
    required int i,
    required Offset origen,
    required double escalaInicial,
    required Offset mano,
    required double giro,
    required double ancho,
    required double alto,
    required Rect tramo,
  }) {
    final crudo = _repartoDe(i);
    final t = const _Muelle().transform(crudo);
    // Del sobre a la mano: sube recto un poco (sale de la boca) y luego se abre en abanico.
    final sube = Curves.easeOut.transform((crudo / 0.35).clamp(0.0, 1.0));
    final salidaBoca = origen - Offset(0, 46 * sube);
    final c = Offset.lerp(salidaBoca, mano, t)!;
    final g = ui.lerpDouble(0, giro, t)!;
    final escala = ui.lerpDouble(escalaInicial, 1, t)!;

    final salida = _salidaDe(i);
    if (salida > 0) {
      return _vueloATramo(desde: c, giro: g, ancho: ancho * escala, alto: alto * escala, tramo: tramo, s: salida, i: i);
    }
    return Positioned(
      left: c.dx - ancho / 2,
      top: c.dy - alto / 2,
      width: ancho,
      height: alto,
      child: IgnorePointer(
        child: Opacity(
          opacity: crudo > 0 ? 1 : 0,
          child: Transform.rotate(
            angle: g,
            child: Transform.scale(
              scale: escala,
              child: _CaraInforme(numero: i + 1, pregunta: widget.preguntas[i]),
            ),
          ),
        ),
      ),
    );
  }

  /// El vuelo de un informe a su tramo: el papel se estrecha en una barra y se apaga en el color
  /// de la pista, que es lo que pinta la barra del quiz al empezar.
  Widget _vueloATramo({
    required Offset desde,
    required double giro,
    required double ancho,
    required double alto,
    required Rect tramo,
    required double s,
    required int i,
  }) {
    final x = ui.lerpDouble(desde.dx, tramo.center.dx, Curves.easeOutCubic.transform(s))!;
    final y = ui.lerpDouble(desde.dy, tramo.center.dy, Curves.easeInOutCubic.transform(s))!;
    final w = ui.lerpDouble(ancho, tramo.width, Curves.easeInOutCubic.transform(s))!;
    final h = ui.lerpDouble(alto, tramo.height, Curves.easeOutCubic.transform(s))!;
    final radio = ui.lerpDouble(8, tramo.height / 2, Curves.easeOut.transform(s))!.clamp(0.0, h / 2);
    final apagado = Curves.easeIn.transform(((s - 0.3) / 0.6).clamp(0.0, 1.0));
    final cara = 1 - Curves.easeOut.transform((s / 0.35).clamp(0.0, 1.0));
    return Positioned(
      left: x - w / 2,
      top: y - h / 2,
      width: w,
      height: h,
      child: IgnorePointer(
        child: Transform.rotate(
          angle: ui.lerpDouble(giro, 0, Curves.easeOut.transform(s))!,
          child: Stack(fit: StackFit.expand, children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: Color.lerp(Colors.white, kAcentoSeda, Curves.easeIn.transform((s / 0.5).clamp(0.0, 1.0))),
                borderRadius: BorderRadius.circular(radio),
                boxShadow: [
                  BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.25 * (1 - apagado)), blurRadius: 12 * (1 - s), offset: Offset(0, 5 * (1 - s))),
                ],
              ),
            ),
            Opacity(
              opacity: apagado,
              child: DecoratedBox(decoration: BoxDecoration(color: const Color(0xFFEFE4E0), borderRadius: BorderRadius.circular(radio))),
            ),
            if (cara > 0.01)
              Opacity(
                opacity: cara,
                child: FittedBox(
                  fit: BoxFit.fill,
                  child: SizedBox(width: ancho, height: alto, child: _CaraInforme(numero: i + 1, pregunta: widget.preguntas[i])),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Un informe en mano: papel blanco, el membrete coral, el número, el icono de la prueba y unas
/// líneas de texto. El nombre va en la leyenda de debajo (en la mano se solapan).
class _CaraInforme extends StatelessWidget {
  const _CaraInforme({required this.numero, required this.pregunta});

  final int numero;
  final PreguntaPrueba pregunta;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(9, 8, 9, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: kLineaSeda),
          boxShadow: [BoxShadow(color: const Color(0xFF5A3027).withValues(alpha: 0.14), blurRadius: 16, offset: const Offset(0, 7))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 22, height: 3.5, decoration: BoxDecoration(gradient: kDegradadoCoral, borderRadius: BorderRadius.circular(2))),
            const Spacer(),
            Text('$numero', style: const TextStyle(color: kGrisSeda, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ]),
          const Spacer(),
          Center(
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: kAcentoSuaveSeda, shape: BoxShape.circle),
              child: Icon(pregunta.icono, color: kAcentoProfundoSeda, size: 22),
            ),
          ),
          const Spacer(),
          for (final f in const [0.95, 0.7, 0.85])
            FractionallySizedBox(
              widthFactor: f,
              child: Container(
                height: 3,
                margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(color: const Color(0xFFEDE3DE), borderRadius: BorderRadius.circular(2)),
              ),
            ),
        ]),
      );
}

/// Un muelle subamortiguado como curva: se pasa un pelo y se posa.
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

// =============================================================================
// Acto 2: el quiz
// =============================================================================

class QuizPruebasSeda extends StatefulWidget {
  const QuizPruebasSeda({super.key, required this.preguntas, required this.alSalir, required this.alTerminar});

  final List<PreguntaPrueba> preguntas;
  final VoidCallback alSalir;
  final ValueChanged<List<int>> alTerminar;

  @override
  State<QuizPruebasSeda> createState() => _QuizPruebasSedaState();
}

class _QuizPruebasSedaState extends State<QuizPruebasSeda> with SilencesBackgroundMusic {
  int _indice = 0;
  int? _elegida;
  final List<int> _elegidas = [];
  bool _entregando = false;

  /// La ola de los tramos al entregar, antes de los resultados.
  Timer? _entrega;

  @override
  void dispose() {
    _entrega?.cancel();
    super.dispose();
  }

  void _seguir() {
    final elegida = _elegida;
    if (elegida == null || _entregando) return;
    _elegidas.add(elegida);
    if (_indice < widget.preguntas.length - 1) {
      VibraSeda.toque();
      setState(() {
        _indice++;
        _elegida = null;
      });
      return;
    }
    VibraSeda.golpe();
    setState(() => _entregando = true);
    final hechas = List<int>.unmodifiable(_elegidas);
    _entrega = Timer(Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 900), () {
      if (!mounted) return;
      VibraSeda.bien();
      widget.alTerminar(hechas);
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.preguntas.length;
    final p = widget.preguntas[_indice];
    final pad = MediaQuery.paddingOf(context);
    final esLaUltima = _indice >= total - 1;

    return Scaffold(
      backgroundColor: kFondoSeda,
      body: Stack(children: [
        Positioned(
          left: 0,
          right: 0,
          top: pad.top + GeometriaTramos.centro - BarraTramos.altoZona / 2,
          child: BarraTramos(
            key: const ValueKey('pruebas.tramos'),
            total: total,
            actual: _indice,
            respondidas: _elegidas.length,
            elegida: _elegida != null,
            enviando: _entregando,
          ),
        ),
        Positioned(
          left: 4,
          right: 16,
          top: pad.top + 38,
          child: Row(children: [
            IconButton(
              key: const ValueKey('pruebas.salir'),
              onPressed: _entregando ? null : widget.alSalir,
              icon: const Icon(Icons.close_rounded, color: kGrisSeda, size: 26),
            ),
            Expanded(child: RotuloPregunta(numero: _indice + 1, total: total, enviando: _entregando)),
            // La prueba que toca: aquí sí se dice (es lo que hay que leer).
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child: Container(
                key: ValueKey(p.id),
                padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
                decoration: BoxDecoration(color: kSuperficieSeda, borderRadius: BorderRadius.circular(99), boxShadow: sombraSeda(0.6)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(p.icono, size: 15, color: kAcentoProfundoSeda),
                  const SizedBox(width: 5),
                  Text(p.tipo, style: const TextStyle(color: kTintaSeda, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ]),
        ),
        Positioned.fill(
          top: pad.top + 92,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(children: [
                Expanded(
                  child: _MazoPruebas(
                    clave: p.id,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _CartaCaso(pregunta: p),
                        const SizedBox(height: 16),
                        for (var i = 0; i < p.opciones.length; i++)
                          OpcionSeda(
                            key: ValueKey('pruebas.opcion.$i'),
                            orden: i,
                            letra: String.fromCharCode(65 + i),
                            texto: p.opciones[i],
                            elegida: _elegida == i,
                            alTocar: () {
                              if (_entregando) return;
                              if (_elegida != i) VibraSeda.tic();
                              setState(() => _elegida = i);
                            },
                          ),
                      ]),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(18, 6, 18, pad.bottom + 16),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: _elegida == null ? 1 : 0,
                      child: const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text('Elige una respuesta para seguir.', style: TextStyle(color: kGrisSeda, fontSize: 12.5)),
                      ),
                    ),
                    BotonSeda(
                      key: const ValueKey('pruebas.siguiente'),
                      texto: esLaUltima ? 'Terminar' : 'Siguiente',
                      icono: esLaUltima ? Icons.check_rounded : Icons.arrow_forward_rounded,
                      ocupado: _entregando,
                      onTap: _elegida == null ? null : _seguir,
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// La carta de la pregunta: el caso, la prueba y lo que se pregunta.
class _CartaCaso extends StatelessWidget {
  const _CartaCaso({required this.pregunta});

  final PreguntaPrueba pregunta;

  @override
  Widget build(BuildContext context) => SuperficieSeda(
        radio: 26,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(pregunta.caso, style: const TextStyle(color: kTintaSeda, fontSize: 16, height: 1.5)),
          for (final v in pregunta.vistas) ...[
            const SizedBox(height: 14),
            VistaPruebaSeda(vista: v, icono: pregunta.icono),
          ],
          const SizedBox(height: 16),
          Text(pregunta.pregunta, style: const TextStyle(color: kTintaSeda, fontSize: 16.5, height: 1.4, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// El paso de pregunta: la que se va se descarta hacia la izquierda; la nueva entra por la derecha.
class _MazoPruebas extends StatelessWidget {
  const _MazoPruebas({required this.clave, required this.child});

  final String clave;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 480),
      reverseDuration: const Duration(milliseconds: 360),
      switchInCurve: kCurvaSeda,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
      transitionBuilder: (hijo, animacion) {
        final entra = hijo.key == ValueKey('pruebas.pregunta.$clave');
        return AnimatedBuilder(
          animation: animacion,
          child: hijo,
          builder: (context, child) {
            final v = animacion.value;
            final ancho = MediaQuery.sizeOf(context).width;
            final dx = entra ? (1 - v) * ancho * 0.55 : -(1 - v) * ancho * 0.7;
            final giro = entra ? (1 - v) * 0.08 : -(1 - v) * 0.12;
            return Opacity(
              opacity: v.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(dx, entra ? 0 : (1 - v) * 30),
                child: Transform.rotate(angle: giro, child: child),
              ),
            );
          },
        );
      },
      child: KeyedSubtree(key: ValueKey('pruebas.pregunta.$clave'), child: child),
    );
  }
}
