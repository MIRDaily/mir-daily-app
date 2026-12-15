import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/data/subject_visuals.dart';
import '../../../core/models/models.dart';
import '../../../core/models/progreso_semana.dart' show numeroEs;
import '../../../core/models/reportes.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/daily_provider.dart';
import '../../../core/providers/progress_provider.dart';
import '../../../core/theme/levels.dart';
import '../../../features/decks/widgets/save_to_deck.dart';
import '../../../features/medguess/medguess_screen.dart';
import '../../../shared/report/report_button.dart';
import '../../../shared/widgets/confetti_overlay.dart';
import '../../../shared/widgets/zoomable_image.dart';
import '../../comun/ajustes.dart' show imagenAvatar;
import '../graficas_tablero.dart';
import '../portadas_seda.dart' show ApareceSeda;
import '../tema_seda.dart';

// Los resultados del daily renovado de la D: una página que se lee de arriba abajo, en vez del
// carrusel de historias. Lo mismo que enseña el de siempre (ResultsScreen), con los mismos datos y
// los mismos efectos:
//  - al entrar, se vuelve a leer el progreso (XP, nivel, racha) y se cargan los resultados, el
//    ranking, la distribución y el resumen (`DailyProvider.loadResults`);
//  - al salir, por donde sea, se da permiso para celebrar las metas (`permitirCelebracion`), para
//    que la celebración salga ya fuera, con el usuario libre;
//  - confeti con 3 aciertos o más.
//
// Orden: tu resultado (la puntuación y las cinco cartas dándose la vuelta con su acierto o fallo),
// cómo quedas frente a los demás, tu constancia, el ranking y el repaso de las cinco preguntas.

class ResultadosDailySeda extends StatefulWidget {
  const ResultadosDailySeda({super.key, this.desdeElQuiz = false});

  /// Llega justo al acabar el quiz (y no desde «Ver resultados»).
  final bool desdeElQuiz;

  @override
  State<ResultadosDailySeda> createState() => _ResultadosDailySedaState();
}

class _ResultadosDailySedaState extends State<ResultadosDailySeda> {
  late final ProgressProvider? _progreso = context.read<ProgressProvider?>();

  /// El navegador de la app: si al salir de aquí sigue montado, la app sigue viva (y su provider).
  late final BuildContext _app = Navigator.of(context, rootNavigator: true).context;
  bool _confeti = false;

  /// Ya ha vuelto la carga de los resultados (con o sin datos).
  bool _cargado = false;

  @override
  void initState() {
    super.initState();
    // Se apuntan ya, mientras el contexto vale (en `dispose` no se puede buscar nada).
    _progreso;
    _app;
    // Fuera de la construcción: el provider avisa al refrescar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Recién acabado el quiz, una lectura que ya estuviera en vuelo pudo salir antes de cerrarlo.
      _progreso?.refresh(trasActividad: widget.desdeElQuiz);
      context.read<DailyProvider>().loadResults().whenComplete(() {
        if (mounted) setState(() => _cargado = true);
      });
    });
  }

  @override
  void dispose() {
    // Aquí acaba la actividad: la celebración de las metas sale ya fuera. En `dispose` para cubrir
    // todas las salidas, el gesto de atrás incluido (como el de siempre). En una microtarea: el
    // provider avisa a sus oyentes, y en pleno desmontaje el árbol está bloqueado.
    final progreso = _progreso;
    final app = _app;
    if (progreso != null) {
      scheduleMicrotask(() {
        // Si se ha desmontado la app entera (se cierra), el provider ya no existe: no hay nada que
        // celebrar, y llamarlo dejaría su temporizador vivo.
        if (app.mounted) progreso.permitirCelebracion();
      });
    }
    super.dispose();
  }

  void _salir() => Navigator.of(context).popUntil((r) => r.isFirst);

  @override
  Widget build(BuildContext context) {
    final daily = context.watch<DailyProvider>();
    final res = daily.results;
    final envio = daily.submitResult;
    final pad = MediaQuery.paddingOf(context);
    final cartas = _cartasDe(daily);
    final aciertos = res?.correctCount ?? envio?.correctCount ?? cartas.where((c) => c.bien == true).length;
    final total = res?.totalQuestions ?? envio?.totalQuestions ?? (cartas.isEmpty ? 5 : cartas.length);
    final puntos = res?.score ?? envio?.score;
    final tiempo = res?.totalTime ?? envio?.totalTime;
    final desglose = res?.breakdown ?? envio?.breakdown;

    final lista = ListView(
      padding: EdgeInsets.fromLTRB(18, pad.top + 64, 18, pad.bottom + 28),
      children: [
        ApareceSeda(
          orden: 0,
          child: _Resultado(
            puntos: puntos,
            aciertos: aciertos,
            total: total,
            tiempo: tiempo,
            desglose: desglose,
            cartas: cartas,
            alCelebrar: () {
              if (_confeti || aciertos < 3) return;
              VibraSeda.celebrar();
              setState(() => _confeti = true);
            },
          ),
        ),
        const SizedBox(height: 12),
        ApareceSeda(orden: 1, child: _FrenteALosDemas(daily: daily, puntos: puntos, cargado: _cargado)),
        const SizedBox(height: 12),
        const ApareceSeda(orden: 2, child: _Constancia()),
        if (daily.ranking.isNotEmpty) ...[
          const SizedBox(height: 12),
          ApareceSeda(orden: 3, child: _Ranking(ranking: daily.ranking, puntos: puntos)),
        ],
        if (res != null && res.reviewQuestions.isNotEmpty) ...[
          const RotuloSeda('Repaso'),
          for (final (i, r) in _repasoDe(daily).indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Repaso(key: ValueKey('daily.seda.repaso.$i'), pregunta: r.pregunta, numero: i + 1, asignatura: r.asignatura),
            ),
        ],
        const SizedBox(height: 18),
        BotonSeda(key: const ValueKey('daily.seda.volver'), texto: 'Volver al inicio', onTap: _salir),
        const SizedBox(height: 10),
        BotonSeda(
          key: const ValueKey('daily.seda.medguess'),
          texto: 'MedGuess de hoy',
          icono: Icons.spellcheck_rounded,
          claro: true,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MedGuessScreen())),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: kFondoSeda,
      body: Stack(children: [
        lista,
        // La barra de arriba: cerrar y el título, sobre el papel.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: Container(
            padding: EdgeInsets.only(top: pad.top + 6, bottom: 6),
            color: kFondoSeda.withValues(alpha: 0.94),
            child: Row(children: [
              IconButton(
                key: const ValueKey('daily.seda.cerrar'),
                onPressed: _salir,
                icon: const Icon(Icons.close_rounded, color: kGrisSeda, size: 26),
              ),
              const Expanded(
                child: Text('Tu daily de hoy',
                    textAlign: TextAlign.center, style: TextStyle(color: kTintaSeda, fontSize: 16, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 48),
            ]),
          ),
        ),
        Positioned.fill(child: IgnorePointer(child: ConfettiOverlay(play: _confeti))),
      ]),
    );
  }
}

/// Una de las cinco cartas del resultado: su asignatura y si se acertó (null si aún no se sabe).
typedef _CartaResultado = ({String? asignatura, bool? bien});

/// Las cartas del resultado, en el orden en que se jugaron. Recién acabado el quiz se saben ya (las
/// preguntas, barajadas, y las respuestas están en el provider); desde «Ver resultados», llegan con el
/// repaso (que el servidor da en el orden en que se contestaron). Se emparejan por id, nunca por
/// posición: el orden de las preguntas se barajó.
List<_CartaResultado> _cartasDe(DailyProvider daily) {
  final repaso = daily.results?.reviewQuestions ?? const <ReviewQuestion>[];
  final porId = {for (final r in repaso) if (r.questionId != null) r.questionId!: r};
  if (daily.questions.isNotEmpty) {
    return [
      for (final q in daily.questions)
        (
          asignatura: q.subject,
          bien: porId[q.id]?.isCorrect ??
              daily.answers.where((a) => a.questionId == q.id).map((a) => a.selectedIndex == q.correctIndex).firstOrNull,
        ),
    ];
  }
  return [for (final q in repaso) (asignatura: null, bien: q.isCorrect)];
}

/// El repaso en el orden en que se jugó, cada pregunta con su asignatura si se sabe.
List<({ReviewQuestion pregunta, String? asignatura})> _repasoDe(DailyProvider daily) {
  final repaso = daily.results?.reviewQuestions ?? const <ReviewQuestion>[];
  if (daily.questions.isEmpty) return [for (final r in repaso) (pregunta: r, asignatura: null)];
  final porId = {for (final r in repaso) if (r.questionId != null) r.questionId!: r};
  final jugadas = [
    for (final q in daily.questions)
      if (porId[q.id] != null) (pregunta: porId[q.id]!, asignatura: q.subject),
  ];
  // Si algo no casa (ids distintos), el del servidor tal cual: mejor sin asignatura que sin repaso.
  return jugadas.length == repaso.length ? jugadas : [for (final r in repaso) (pregunta: r, asignatura: null)];
}

String _duracion(int segundos) {
  final m = segundos ~/ 60;
  final s = segundos % 60;
  if (m == 0) return '$s s';
  return s == 0 ? '$m min' : '$m min $s s';
}

/// El percentil de una puntuación tipificada (la misma aproximación que el de siempre).
double? _percentil(double? z) {
  if (z == null) return null;
  final x = z / math.sqrt2;
  final t = 1 / (1 + 0.3275911 * x.abs());
  final y = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * math.exp(-x * x);
  final erf = x >= 0 ? y : -y;
  return (0.5 * (1 + erf) * 100).clamp(0, 100).toDouble();
}

// =============================================================================
// Tu resultado
// =============================================================================

class _Resultado extends StatelessWidget {
  const _Resultado({
    required this.puntos,
    required this.aciertos,
    required this.total,
    required this.tiempo,
    required this.desglose,
    required this.cartas,
    required this.alCelebrar,
  });

  final int? puntos;
  final int aciertos;
  final int total;
  final int? tiempo;
  final ScoreBreakdown? desglose;
  final List<_CartaResultado> cartas;
  final VoidCallback alCelebrar;

  @override
  Widget build(BuildContext context) {
    final d = desglose;
    return SuperficieSeda(
      radio: 28,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Tu resultado', style: TextStyle(color: kGrisSeda, fontSize: 13.5, fontWeight: FontWeight.w500)),
        const SizedBox(height: 2),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          if (puntos == null)
            const Text('—', style: TextStyle(color: kGrisClaroSeda, fontSize: 54, fontWeight: FontWeight.w600))
          else
            CifraTablero(
              key: const ValueKey('daily.seda.puntos'),
              valor: puntos!,
              estilo: const TextStyle(color: kTintaSeda, fontSize: 54, fontWeight: FontWeight.w600, letterSpacing: -2, height: 1.05),
            ),
          const SizedBox(width: 8),
          const Text('puntos', style: TextStyle(color: kGrisSeda, fontSize: 15)),
        ]),
        const SizedBox(height: 16),
        // Las cinco cartas, dándose la vuelta una a una con su acierto o su fallo.
        _CartasResultado(cartas: cartas, alAcabar: alCelebrar),
        const SizedBox(height: 14),
        Text(
          [
            '$aciertos de $total bien',
            if (tiempo != null && tiempo! > 0) 'en ${_duracion(tiempo!)}',
          ].join(' · '),
          textAlign: TextAlign.center,
          style: const TextStyle(color: kTintaSeda, fontSize: 14.5, fontWeight: FontWeight.w500),
        ),
        if (d != null && d.total > 0) ...[
          const SizedBox(height: 16),
          // De dónde salen los puntos: lo que sabes y lo rápido que fuiste, sobre los 1300 posibles.
          _Desglose(conocimiento: d.knowledgeScore, rapidez: d.timeBonus),
        ],
      ]),
    );
  }
}

class _CartasResultado extends StatefulWidget {
  const _CartasResultado({required this.cartas, required this.alAcabar});

  final List<_CartaResultado> cartas;
  final VoidCallback alAcabar;

  @override
  State<_CartasResultado> createState() => _CartasResultadoState();
}

class _CartasResultadoState extends State<_CartasResultado> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  int _vistas = 0;
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      final n = widget.cartas.length;
      var vistas = 0;
      for (var i = 0; i < n; i++) {
        if (_vuelta(i) >= 0.5) vistas++;
      }
      if (vistas > _vistas) VibraSeda.tic();
      _vistas = vistas;
    });
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.alAcabar();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _c.value = 1;
        widget.alAcabar();
      } else {
        _espera = Timer(const Duration(milliseconds: 350), () {
          if (mounted) _c.forward();
        });
      }
    });
  }

  double _vuelta(int i) {
    final n = math.max(1, widget.cartas.length);
    final a = (i / n) * 0.6;
    return Curves.easeInOutCubic.transform(((_c.value - a) / 0.4).clamp(0.0, 1.0));
  }

  @override
  void dispose() {
    _espera?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cartas = widget.cartas;
    if (cartas.isEmpty) return const SizedBox(height: 74);
    return SizedBox(
      height: 74,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (i, c) in cartas.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..rotateY(math.pi * (1 - _vuelta(i))),
              child: _vuelta(i) >= 0.5
                  ? _CaraResultado(carta: c, numero: i + 1)
                  : Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: const _DorsoMini()),
            ),
          ],
        ]),
      ),
    );
  }
}

class _DorsoMini extends StatelessWidget {
  const _DorsoMini();

  @override
  Widget build(BuildContext context) => Container(
        width: 50,
        height: 70,
        decoration: BoxDecoration(
          gradient: kDegradadoCoral,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.2),
        ),
      );
}

/// La cara de una carta del resultado: la sigla y, encima, si se acertó. Con icono, no solo color.
class _CaraResultado extends StatelessWidget {
  const _CaraResultado({required this.carta, required this.numero});

  final _CartaResultado carta;
  final int numero;

  @override
  Widget build(BuildContext context) {
    final bien = carta.bien;
    final color = bien == null ? kGrisClaroSeda : (bien ? kAciertoTablero : kFalloTablero);
    final suave = bien == null ? kFondoSeda : (bien ? kAciertoSuaveTablero : kFalloSuaveTablero);
    final sigla = carta.asignatura == null ? '$numero' : subjectVisual(carta.asignatura!).sigla;
    return Container(
      key: ValueKey('daily.seda.carta.$numero'),
      width: 50,
      height: 70,
      decoration: BoxDecoration(
        color: suave,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color, width: 1.4),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(bien == null ? Icons.remove_rounded : (bien ? Icons.check_rounded : Icons.close_rounded), color: color, size: 22),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Text(sigla, style: const TextStyle(color: kTintaSeda, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ),
        ),
      ]),
    );
  }
}

/// Los puntos, partidos en lo que sabes y lo rápido que fuiste, sobre los 1300 posibles.
class _Desglose extends StatelessWidget {
  const _Desglose({required this.conocimiento, required this.rapidez});

  final int conocimiento;
  final int rapidez;

  @override
  Widget build(BuildContext context) {
    const maximo = 1300;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 8,
        child: DecoratedBox(
          decoration: BoxDecoration(color: kNadaTablero, borderRadius: BorderRadius.circular(4)),
          child: LayoutBuilder(builder: (context, c) {
            final util = c.maxWidth;
            return TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: duracionTablero(context, 1000),
              curve: kCurvaSeda,
              builder: (context, t, _) => Row(children: [
                Container(
                  width: util * (conocimiento / maximo).clamp(0.0, 1.0) * t,
                  decoration: BoxDecoration(color: kAcentoProfundoSeda, borderRadius: BorderRadius.circular(4)),
                ),
                if (rapidez > 0) ...[
                  const SizedBox(width: 2),
                  Container(
                    width: math.max(0, util * (rapidez / maximo).clamp(0.0, 1.0) * t - 2),
                    decoration: BoxDecoration(color: kEntrasteTablero, borderRadius: BorderRadius.circular(4)),
                  ),
                ],
              ]),
            );
          }),
        ),
      ),
      const SizedBox(height: 10),
      LeyendaReparto(partes: [
        (color: kAcentoProfundoSeda, nombre: 'Conocimiento', cifra: numeroEs(conocimiento)),
        (color: kEntrasteTablero, nombre: 'Rapidez', cifra: '+${numeroEs(rapidez)}'),
        (color: kNadaTablero, nombre: 'Máximo', cifra: numeroEs(maximo)),
      ]),
    ]);
  }
}

// =============================================================================
// Frente a los demás
// =============================================================================

class _FrenteALosDemas extends StatelessWidget {
  const _FrenteALosDemas({required this.daily, required this.puntos, required this.cargado});

  final DailyProvider daily;
  final int? puntos;
  final bool cargado;

  @override
  Widget build(BuildContext context) {
    final dist = daily.scoreDistribution;
    final res = daily.results;
    final perc = dist?.percentile ?? _percentil(res?.zScore);
    final media = dist?.mean ?? res?.mean;
    final resumen = daily.statsSummary;
    final hayAlgo = perc != null || (dist?.hasData ?? false) || media != null;
    return _Tarjeta(
      titulo: 'Frente a los demás',
      detalle: dist == null || dist.totalUsers == 0 ? 'Cómo ha ido el daily de hoy' : '${numeroEs(dist.totalUsers)} han hecho el de hoy',
      child: !hayAlgo
          ? (cargado
              ? const Text('Aún no hay datos de los demás. Vuelve en un rato.',
                  style: TextStyle(color: kTextoSecundarioTablero, fontSize: 13.5, height: 1.4))
              : const _Cargando(alto: 120))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (perc != null)
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  const Text('Mejor que el ', style: TextStyle(color: kTintaSeda, fontSize: 17, fontWeight: FontWeight.w500)),
                  CifraTablero(
                    valor: perc.round(),
                    estilo: const TextStyle(color: kAcentoProfundoSeda, fontSize: 30, fontWeight: FontWeight.w600, letterSpacing: -1),
                  ),
                  const Text(' %', style: TextStyle(color: kAcentoProfundoSeda, fontSize: 17, fontWeight: FontWeight.w600)),
                ]),
              if (dist != null && dist.hasData) ...[
                const SizedBox(height: 14),
                _Histograma(puntuaciones: dist.scores, tuya: dist.userScore ?? puntos),
              ],
              const SizedBox(height: 12),
              Wrap(spacing: 14, runSpacing: 4, children: [
                if (media != null) _Dato(nombre: 'Media de hoy', valor: numeroEs(media.round())),
                if (dist?.median != null) _Dato(nombre: 'Mediana', valor: numeroEs(dist!.median!.round())),
                if (resumen?.avgPercentage != null && !(resumen!.insufficientData))
                  _Dato(nombre: 'Tu acierto en 30 días', valor: '${numeroEs(resumen.avgPercentage!.round())} %'),
              ]),
            ]),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.nombre, required this.valor});

  final String nombre;
  final String valor;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          TextSpan(text: '$nombre ', style: const TextStyle(color: kTextoSecundarioTablero)),
          TextSpan(text: valor, style: const TextStyle(color: kTintaSeda, fontWeight: FontWeight.w600)),
        ]),
        style: const TextStyle(fontSize: 12.5),
      );
}

/// Cómo se reparten las puntuaciones de hoy: barras de un gris cálido y la tuya en coral, con «Tú»
/// encima. Una sola escala, sin números en cada barra.
class _Histograma extends StatelessWidget {
  const _Histograma({required this.puntuaciones, required this.tuya});

  final List<int> puntuaciones;
  final int? tuya;

  @override
  Widget build(BuildContext context) {
    const cubos = 13; // de 100 en 100 hasta los 1300
    final cuentas = List<int>.filled(cubos, 0);
    for (final p in puntuaciones) {
      cuentas[(p ~/ 100).clamp(0, cubos - 1)]++;
    }
    final maximo = cuentas.reduce(math.max);
    final cuboTuyo = tuya == null ? null : (tuya! ~/ 100).clamp(0, cubos - 1);
    return SizedBox(
      height: 96,
      child: Column(children: [
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < cubos; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  if (i == cuboTuyo)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 3),
                      child: Text('Tú', style: TextStyle(color: kTintaSeda, fontSize: 10.5, fontWeight: FontWeight.w600)),
                    ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: maximo == 0 ? 0 : cuentas[i] / maximo),
                    duration: duracionTablero(context, 900),
                    curve: Interval(i / cubos * 0.4, 1, curve: kCurvaSeda),
                    builder: (context, v, _) => Container(
                      height: math.max(cuentas[i] > 0 ? 3.0 : 0.0, 58 * v),
                      decoration: BoxDecoration(
                        color: i == cuboTuyo ? kAcentoProfundoSeda : const Color(0xFFE3D9D5),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                  ),
                ]),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 4),
        const Divider(height: 1, thickness: 1, color: kLineaSeda),
        const SizedBox(height: 4),
        const Row(children: [
          Text('0', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 10.5)),
          Spacer(),
          Text('650', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 10.5)),
          Spacer(),
          Text('1300', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 10.5)),
        ]),
      ]),
    );
  }
}

// =============================================================================
// Tu constancia
// =============================================================================

class _Constancia extends StatelessWidget {
  const _Constancia();

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<ProgressProvider?>();
    final snap = prov?.data;
    final p = snap?.progress;
    if (p == null) {
      return _Tarjeta(
        titulo: 'Tu constancia',
        detalle: 'XP, nivel y racha',
        child: prov?.error != null
            ? Text(prov!.error!, style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 13.5, height: 1.4))
            : const _Cargando(alto: 110),
      );
    }
    final rango = rankForLevel(p.level);
    final fraccion = p.xpForNext <= 0 ? 1.0 : (p.xpIntoLevel / p.xpForNext).clamp(0.0, 1.0);
    final retos = snap!.dailyReales.length;
    return _Tarjeta(
      titulo: 'Tu constancia',
      detalle: 'El XP mide que vuelvas cada día, no los aciertos',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: _Cifra(
              nombre: 'Hoy',
              child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                const Text('+', style: TextStyle(color: kTintaSeda, fontSize: 24, fontWeight: FontWeight.w600)),
                CifraTablero(valor: p.xpTodayTotal, estilo: const TextStyle(color: kTintaSeda, fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: -0.8)),
                const Text(' XP', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 13)),
              ]),
            ),
          ),
          Expanded(
            child: _Cifra(
              nombre: 'Racha',
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                const Icon(Icons.local_fire_department_rounded, color: kAcentoOscuroSeda, size: 22),
                const SizedBox(width: 2),
                CifraTablero(valor: p.currentStreak, estilo: const TextStyle(color: kTintaSeda, fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: -0.8)),
                Text(p.currentStreak == 1 ? ' día' : ' días', style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 13)),
              ]),
            ),
          ),
          if (retos > 0)
            Expanded(
              child: _Cifra(
                nombre: 'Desafíos',
                child: Text('${snap.dailyHechos} de $retos',
                    style: const TextStyle(color: kTintaSeda, fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.5)),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text('Nivel ${p.level}', style: const TextStyle(color: kTintaSeda, fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(width: 6),
          Expanded(child: Text(rango.name, maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5))),
          Text('${numeroEs(p.xpIntoLevel)} / ${numeroEs(p.xpForNext)} XP',
              style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12, fontFeatures: [FontFeature.tabularFigures()])),
        ]),
        const SizedBox(height: 8),
        SizedBox(
          height: 8,
          child: DecoratedBox(
            decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(4)),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fraccion),
              duration: duracionTablero(context, 1000),
              curve: kCurvaSeda,
              builder: (context, v, _) => Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: v,
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: kDegradadoCoral, borderRadius: BorderRadius.circular(4)),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Cifra extends StatelessWidget {
  const _Cifra({required this.nombre, required this.child});

  final String nombre;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(nombre, style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5, fontWeight: FontWeight.w500)),
        const SizedBox(height: 2),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child),
      ]);
}

// =============================================================================
// Ranking
// =============================================================================

class _Ranking extends StatelessWidget {
  const _Ranking({required this.ranking, required this.puntos});

  final List<RankingEntry> ranking;
  final int? puntos;

  @override
  Widget build(BuildContext context) {
    final yo = context.watch<AuthProvider>().profile?.id;
    final orden = [...ranking]..sort((a, b) => a.position.compareTo(b.position));
    final mios = orden.where((e) => e.userId != null && e.userId == yo).toList();
    final top = orden.take(10).toList();
    final fuera = mios.isNotEmpty && !top.contains(mios.first) ? mios.first : null;
    return _Tarjeta(
      titulo: 'Ranking de hoy',
      detalle: mios.isEmpty ? null : 'Vas el ${mios.first.position}.º',
      child: Column(children: [
        for (final (i, e) in top.indexed) _FilaRanking(entrada: e, tuya: e.userId != null && e.userId == yo, orden: i),
        if (fuera != null) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Icon(Icons.more_vert_rounded, size: 18, color: kGrisClaroSeda),
          ),
          _FilaRanking(entrada: fuera, tuya: true, orden: 10),
        ],
      ]),
    );
  }
}

class _FilaRanking extends StatelessWidget {
  const _FilaRanking({required this.entrada, required this.tuya, required this.orden});

  final RankingEntry entrada;
  final bool tuya;
  final int orden;

  @override
  Widget build(BuildContext context) {
    final medalla = switch (entrada.position) {
      1 => const Color(0xFFD9A93B),
      2 => const Color(0xFFA9B0B8),
      3 => const Color(0xFFC98B5E),
      _ => null,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(8, 7, 12, 7),
      decoration: BoxDecoration(
        color: tuya ? kAcentoSuaveSeda : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: tuya ? Border.all(color: kAcentoSeda) : null,
      ),
      child: Row(children: [
        SizedBox(
          width: 28,
          child: medalla == null
              ? Text('${entrada.position}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 13, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]))
              : Icon(Icons.workspace_premium_rounded, color: medalla, size: 22),
        ),
        const SizedBox(width: 8),
        ClipOval(child: SizedBox(width: 30, height: 30, child: imagenAvatar(entrada.avatarId))),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            tuya ? 'Tú' : entrada.displayName,
            maxLines: 1,
            overflow: TextOverflow.fade,
            softWrap: false,
            style: TextStyle(color: kTintaSeda, fontSize: 14, fontWeight: tuya ? FontWeight.w600 : FontWeight.w500),
          ),
        ),
        Text(numeroEs(entrada.score),
            style: const TextStyle(color: kTintaSeda, fontSize: 14, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
      ]),
    );
  }
}

// =============================================================================
// Repaso
// =============================================================================

/// Una pregunta del repaso: cerrada, su número, su asignatura, el principio del enunciado y si la
/// acertaste; abierta, el enunciado entero, las opciones con la buena y la tuya, y la explicación.
class _Repaso extends StatefulWidget {
  const _Repaso({super.key, required this.pregunta, required this.numero, this.asignatura});

  final ReviewQuestion pregunta;
  final int numero;
  final String? asignatura;

  @override
  State<_Repaso> createState() => _RepasoState();
}

class _RepasoState extends State<_Repaso> {
  bool _abierta = false;

  @override
  Widget build(BuildContext context) {
    final q = widget.pregunta;
    final bien = q.isCorrect;
    final blanco = q.selectedIndex < 0;
    final color = bien ? kAciertoTablero : kFalloTablero;
    final v = widget.asignatura == null ? null : subjectVisual(widget.asignatura!);
    return SuperficieSeda(
      radio: 22,
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Pulsable(
          escala: 0.985,
          onTap: () => setState(() => _abierta = !_abierta),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: bien ? kAciertoSuaveTablero : kFalloSuaveTablero, shape: BoxShape.circle),
                child: Icon(bien ? Icons.check_rounded : Icons.close_rounded, color: color, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    [
                      'Pregunta ${widget.numero}',
                      if (v != null) v.sigla,
                      bien ? 'Bien' : (blanco ? 'En blanco' : 'Fallada'),
                    ].join(' · '),
                    style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 3),
                  AnimatedCrossFade(
                    duration: const Duration(milliseconds: 260),
                    sizeCurve: kCurvaSeda,
                    crossFadeState: _abierta ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                    firstChild: Text(q.statement, maxLines: 2, overflow: TextOverflow.fade, style: const TextStyle(color: kTintaSeda, fontSize: 14, height: 1.4)),
                    secondChild: Text(q.statement, style: const TextStyle(color: kTintaSeda, fontSize: 14.5, height: 1.5)),
                  ),
                ]),
              ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: _abierta ? 0.5 : 0,
                duration: const Duration(milliseconds: 260),
                curve: kCurvaSeda,
                child: const Icon(Icons.keyboard_arrow_down_rounded, color: kGrisClaroSeda),
              ),
            ]),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 320),
          curve: kCurvaSeda,
          alignment: Alignment.topCenter,
          child: !_abierta
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (q.hasImage && q.imageUrl != null) ...[ZoomableImage(url: q.imageUrl!), const SizedBox(height: 10)],
                    for (final (i, o) in q.options.indexed)
                      _OpcionRepaso(letra: String.fromCharCode(65 + i), texto: o, buena: i == q.correctIndex, tuya: i == q.selectedIndex),
                    if (q.explanation != null && q.explanation!.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Text('Por qué', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(q.explanation!, style: const TextStyle(color: kTintaSeda, fontSize: 14, height: 1.5)),
                    ],
                    const SizedBox(height: 6),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      ReportButton(
                        questionId: int.tryParse(q.questionId ?? ''),
                        contexto: ContextoReporte(
                          origin: OrigenReporte.dailyReview,
                          answered: true,
                          userAnswer: respuestaUnoBased(q.selectedIndex),
                          isCorrect: q.isCorrect,
                        ),
                        optionCount: q.options.length,
                        color: kGrisSeda,
                        size: 22,
                      ),
                      SaveToDeckButton(questionId: q.questionId, size: 22, color: kGrisSeda),
                    ]),
                  ]),
                ),
        ),
      ]),
    );
  }
}

class _OpcionRepaso extends StatelessWidget {
  const _OpcionRepaso({required this.letra, required this.texto, required this.buena, required this.tuya});

  final String letra;
  final String texto;
  final bool buena;
  final bool tuya;

  @override
  Widget build(BuildContext context) {
    final mal = tuya && !buena;
    final borde = buena ? kAciertoTablero : (mal ? kFalloTablero : kLineaSeda);
    final fondo = buena ? kAciertoSuaveTablero : (mal ? kFalloSuaveTablero : kSuperficieSeda);
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(14), border: Border.all(color: borde, width: buena || mal ? 1.4 : 1)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(letra, style: const TextStyle(color: kTintaSeda, fontSize: 13.5, fontWeight: FontWeight.w600)),
        const SizedBox(width: 9),
        Expanded(child: Text(texto, style: const TextStyle(color: kTintaSeda, fontSize: 13.5, height: 1.35))),
        if (buena || tuya) ...[
          const SizedBox(width: 6),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (buena) const Icon(Icons.check_circle_rounded, size: 17, color: kAciertoTablero),
            if (mal) const Icon(Icons.cancel_rounded, size: 17, color: kFalloTablero),
            if (tuya) const Text('Tú', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 10.5, fontWeight: FontWeight.w600)),
          ]),
        ],
      ]),
    );
  }
}

// =============================================================================
// Piezas
// =============================================================================

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.titulo, required this.child, this.detalle});

  final String titulo;
  final String? detalle;
  final Widget child;

  @override
  Widget build(BuildContext context) => SuperficieSeda(
        radio: 24,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(titulo, style: const TextStyle(color: kTintaSeda, fontSize: 15.5, fontWeight: FontWeight.w600)),
          if (detalle != null) ...[
            const SizedBox(height: 2),
            Text(detalle!, style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5)),
          ],
          const SizedBox(height: 14),
          child,
        ]),
      );
}

/// El sitio de lo que llega con la red: del mismo alto, con un indicador pequeño.
class _Cargando extends StatelessWidget {
  const _Cargando({required this.alto});

  final double alto;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: alto,
        child: const Center(
          child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: kAcentoSeda)),
        ),
      );
}
