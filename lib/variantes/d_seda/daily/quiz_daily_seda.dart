import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/audio/background_music.dart';
import '../../../core/models/models.dart';
import '../../../core/models/reportes.dart';
import '../../../core/providers/daily_provider.dart';
import '../../../features/decks/widgets/save_to_deck.dart';
import '../../../shared/report/report_button.dart';
import '../../../shared/widgets/zoomable_image.dart';
import '../tema_seda.dart';
import 'barra_tramos_seda.dart';

// El quiz del daily renovado de la D. Las reglas son las del de siempre (DailyQuizScreen), al pie de
// la letra:
//  - cinco preguntas SIN corrección al momento (se ve todo en los resultados);
//  - hay que elegir para seguir (el daily no admite blancos);
//  - el tiempo de cada pregunta va de que aparece a que se pasa, entre 1 s y 1 h, y puntúa;
//  - se puede guardar en un mazo y reportar mientras se lee;
//  - la música de fondo calla mientras se responde;
//  - al acabar se envía igual (`DailyProvider.submit`) y, si falla, se ofrece reintentar.
//
// Lo que cambia es la forma: cada pregunta es una carta. Arriba, cinco tramos (las cartas del mazo,
// que han volado hasta aquí y se han estirado) marcan por dónde vas y se sienten avanzar (ver
// barra_tramos_seda.dart); al pasar, la carta se descarta hacia la izquierda y la siguiente entra
// desde el mazo.
//
// Las cartas se barajaron: aquí NO se dice qué asignatura toca (ni en la pregunta ni en las marcas).
// Se ve al principio, al repartirlas, y al final, en los resultados.

class QuizDailySeda extends StatefulWidget {
  const QuizDailySeda({super.key, required this.alSalir, required this.alTerminar});

  final VoidCallback alSalir;
  final VoidCallback alTerminar;

  @override
  State<QuizDailySeda> createState() => _QuizDailySedaState();
}

class _QuizDailySedaState extends State<QuizDailySeda> with SilencesBackgroundMusic {
  int? _elegida;
  late DateTime _inicio;
  Timer? _reloj;
  int _segundos = 0;

  @override
  void initState() {
    super.initState();
    _empezarPregunta();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<DailyProvider>().startQuiz();
    });
  }

  void _empezarPregunta() {
    _inicio = DateTime.now();
    _segundos = 0;
    _reloj?.cancel();
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _segundos = DateTime.now().difference(_inicio).inSeconds);
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  Future<void> _seguir() async {
    // En el daily es obligatorio elegir: no se avanza sin marcar.
    if (_elegida == null) return;
    final daily = context.read<DailyProvider>();
    // Si ya están todas apuntadas (un envío anterior falló), solo se reenvía: volver a apuntar la
    // última la mandaría dos veces.
    if (daily.answers.length < daily.questions.length) {
      final tiempo = DateTime.now().difference(_inicio).inSeconds.clamp(1, 3600);
      final eraLaUltima = daily.answerCurrent(selectedIndex: _elegida, timeSpent: tiempo);
      if (!eraLaUltima) {
        VibraSeda.toque(); // la carta se descarta
        setState(() => _elegida = null);
        _empezarPregunta();
        return;
      }
    }
    _reloj?.cancel();
    VibraSeda.golpe(); // la última: se entrega
    final ok = await daily.submit();
    if (!mounted) return;
    if (ok) {
      VibraSeda.bien();
      widget.alTerminar();
      return;
    }
    VibraSeda.mal();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(daily.error ?? 'Error al enviar respuestas'),
        backgroundColor: const Color(0xFFC9503F),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(label: 'Reintentar', textColor: Colors.white, onPressed: _reenviar),
      ),
    );
  }

  /// El envío falló: se reintenta sin volver a contestar (la última ya está apuntada).
  Future<void> _reenviar() async {
    final daily = context.read<DailyProvider>();
    final ok = await daily.submit();
    if (!mounted) return;
    if (ok) {
      VibraSeda.bien();
      widget.alTerminar();
    } else {
      VibraSeda.mal();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(daily.error ?? 'Error al enviar respuestas'),
          backgroundColor: const Color(0xFFC9503F),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(label: 'Reintentar', textColor: Colors.white, onPressed: _reenviar),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final daily = context.watch<DailyProvider>();
    final pregunta = daily.currentQuestion;
    final total = daily.questions.length;
    final indice = daily.currentIndex;
    final enviando = daily.status == DailyStatus.submitting;
    // Tras responder la última, `currentIndex` no avanza: cuenta como respondida mientras se envía.
    final respondidas = daily.answers.length;
    final pad = MediaQuery.paddingOf(context);
    final esLaUltima = indice >= total - 1;

    return Scaffold(
      backgroundColor: kFondoSeda,
      body: Stack(children: [
        // Los tramos, arriba del todo: justo donde acaban de estirarse las cartas.
        Positioned(
          left: 0,
          right: 0,
          top: pad.top + GeometriaTramos.centro - BarraTramos.altoZona / 2,
          child: BarraTramos(
            key: const ValueKey('daily.seda.tramos'),
            total: total,
            actual: indice,
            respondidas: respondidas,
            elegida: _elegida != null,
            enviando: enviando,
          ),
        ),
        // Debajo: salir, por dónde vas y el reloj.
        Positioned(
          left: 4,
          right: 16,
          top: pad.top + 38,
          child: Row(children: [
            IconButton(
              key: const ValueKey('daily.seda.salir'),
              onPressed: enviando ? null : widget.alSalir,
              icon: const Icon(Icons.close_rounded, color: kGrisSeda, size: 26),
            ),
            Expanded(child: RotuloPregunta(numero: indice + 1, total: total, enviando: enviando)),
            _Reloj(segundos: _segundos, apagado: enviando),
          ]),
        ),
        Positioned.fill(
          top: pad.top + 92,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: enviando || pregunta == null
                  ? const _Corrigiendo()
                  : Column(children: [
                      Expanded(
                        child: _Mazo(
                          clave: pregunta.id,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              _CartaPregunta(pregunta: pregunta, numero: indice + 1, total: total),
                              const SizedBox(height: 16),
                              for (var i = 0; i < pregunta.options.length; i++)
                                OpcionSeda(
                                  key: ValueKey('daily.seda.opcion.$i'),
                                  orden: i,
                                  letra: String.fromCharCode(65 + i),
                                  texto: pregunta.options[i],
                                  elegida: _elegida == i,
                                  alTocar: () {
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
                            key: const ValueKey('daily.seda.siguiente'),
                            texto: esLaUltima ? 'Terminar' : 'Siguiente',
                            icono: esLaUltima ? Icons.check_rounded : Icons.arrow_forward_rounded,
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

/// El reloj de la pregunta: discreto, con los números alineados.
class _Reloj extends StatelessWidget {
  const _Reloj({required this.segundos, required this.apagado});

  final int segundos;
  final bool apagado;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: apagado ? 0 : 1,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
          decoration: BoxDecoration(color: kSuperficieSeda, borderRadius: BorderRadius.circular(99), boxShadow: sombraSeda(0.6)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.timer_outlined, size: 15, color: kGrisSeda),
            const SizedBox(width: 4),
            Text(
              '${segundos ~/ 60}:${(segundos % 60).toString().padLeft(2, '0')}',
              style: const TextStyle(
                color: kTintaSeda,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ]),
        ),
      );
}

/// El mazo: la pregunta que se va se descarta hacia la izquierda, girando un poco; la nueva entra
/// desde la derecha, como si saliera del mazo.
class _Mazo extends StatelessWidget {
  const _Mazo({required this.clave, required this.child});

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
        final entra = hijo.key == ValueKey('daily.seda.pregunta.$clave');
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
      child: KeyedSubtree(key: ValueKey('daily.seda.pregunta.$clave'), child: child),
    );
  }
}

/// La carta de la pregunta: el año arriba (con guardar y reportar) y el enunciado. Por dónde vas lo
/// dicen los tramos y el rótulo de arriba.
/// Sin la asignatura: las cartas se barajaron y no se dice cuál toca.
class _CartaPregunta extends StatelessWidget {
  const _CartaPregunta({required this.pregunta, required this.numero, required this.total});

  final DailyQuestion pregunta;
  final int numero;
  final int total;

  @override
  Widget build(BuildContext context) {
    return SuperficieSeda(
      radio: 26,
      padding: const EdgeInsets.fromLTRB(20, 12, 10, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(
              pregunta.year != null ? 'MIR ${pregunta.year}' : 'Pregunta $numero',
              style: const TextStyle(color: kGrisSeda, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          // Guardar y reportar, también antes de responder (no destripan nada).
          ReportButton(
            questionId: int.tryParse(pregunta.id),
            contexto: const ContextoReporte(origin: OrigenReporte.daily, answered: false),
            optionCount: pregunta.options.length,
            subtitle: pregunta.year != null ? 'MIR ${pregunta.year}' : null,
            color: kGrisSeda,
            size: 20,
          ),
          SaveToDeckButton(questionId: pregunta.id, size: 20, color: kGrisSeda),
        ]),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Text(
            pregunta.statement,
            style: const TextStyle(color: kTintaSeda, fontSize: 16.5, height: 1.5, fontWeight: FontWeight.w400),
          ),
        ),
        if (pregunta.hasImage && pregunta.imageUrl != null) ...[
          const SizedBox(height: 14),
          Padding(padding: const EdgeInsets.only(right: 10), child: ZoomableImage(url: pregunta.imageUrl!)),
        ],
      ]),
    );
  }
}

/// Una opción: su letra en un círculo y el texto. Elegida, se tiñe de coral. Entra una detrás de
/// otra al llegar la carta. (También la usa el quiz del sobre de Pruebas.)
class OpcionSeda extends StatelessWidget {
  const OpcionSeda({
    super.key,
    required this.orden,
    required this.letra,
    required this.texto,
    required this.elegida,
    required this.alTocar,
  });

  final int orden;
  final String letra;
  final String texto;
  final bool elegida;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final caja = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: kCurvaSeda,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: BoxDecoration(
        color: elegida ? kAcentoSuaveSeda : kSuperficieSeda,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: elegida ? kAcentoOscuroSeda : kLineaSeda, width: elegida ? 1.6 : 1),
        boxShadow: elegida
            ? [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.18), blurRadius: 14, offset: const Offset(0, 5))]
            : sombraSeda(0.5),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: kCurvaSeda,
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            // Coral profundo y no el degradado: sobre el claro, la letra blanca no se leía.
            color: elegida ? kAcentoProfundoSeda : kFondoSeda,
            border: Border.all(color: elegida ? kAcentoProfundoSeda : kLineaSeda),
          ),
          child: Text(letra,
              style: TextStyle(color: elegida ? Colors.white : kGrisSeda, fontSize: 13.5, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(texto, style: const TextStyle(color: kTintaSeda, fontSize: 15, height: 1.4)),
          ),
        ),
      ]),
    );
    final entrada = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: entrada ? 0 : 520),
      curve: Interval(math.min(0.5, 0.08 + orden * 0.09), 1, curve: kCurvaSeda),
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child),
      ),
      child: Pulsable(escala: 0.98, haptica: false, onTap: alTocar, child: caja),
    );
  }
}

/// Mientras se corrige: las cinco cartas se barajan en el centro.
class _Corrigiendo extends StatefulWidget {
  const _Corrigiendo();

  @override
  State<_Corrigiendo> createState() => _CorrigiendoState();
}

class _CorrigiendoState extends State<_Corrigiendo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 150,
            height: 110,
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => Stack(alignment: Alignment.center, children: [
                for (var i = 0; i < 5; i++)
                  Builder(builder: (context) {
                    // Cada carta sube y gira un poco, a destiempo: un barajado.
                    final f = (_c.value + i / 5) % 1.0;
                    final s = math.sin(f * math.pi * 2);
                    return Transform.translate(
                      offset: Offset((i - 2) * 16.0, -10 * s.abs()),
                      child: Transform.rotate(
                        angle: (i - 2) * 0.12 + 0.08 * s,
                        child: Container(
                          width: 46,
                          height: 64,
                          decoration: BoxDecoration(
                            gradient: kDegradadoCoral,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.2),
                            boxShadow: [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 4))],
                          ),
                        ),
                      ),
                    );
                  }),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Corrigiendo tu daily', style: TextStyle(color: kTintaSeda, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          const Text('Un momento.', style: TextStyle(color: kGrisSeda, fontSize: 13.5)),
        ]),
      );
}
