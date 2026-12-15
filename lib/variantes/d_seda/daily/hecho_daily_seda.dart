import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/data/subject_visuals.dart';
import '../../../core/models/progreso_semana.dart' show numeroEs;
import '../../../core/providers/daily_provider.dart';
import '../../../features/medguess/medguess_screen.dart';
import '../../comun/destinos.dart' show rectDe;
import '../ruta_seda.dart';
import '../tema_seda.dart';
import 'resultados_daily_seda.dart';

// El daily ya hecho, en la D renovada: en vez de «¡Daily completado!», un sello que se dibuja, lo
// que sacaste (si se sabe en esta sesión), la cuenta atrás hasta el sobre de mañana y los dos sitios
// a los que ir: tus resultados y el MedGuess del día.

class HechoDailySeda extends StatefulWidget {
  const HechoDailySeda({super.key});

  @override
  State<HechoDailySeda> createState() => _HechoDailySedaState();
}

class _HechoDailySedaState extends State<HechoDailySeda> with SingleTickerProviderStateMixin {
  late final AnimationController _sello = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  Timer? _minuto;
  Timer? _posado;

  @override
  void initState() {
    super.initState();
    // La cuenta atrás cambia cada minuto.
    _minuto = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Construido sin verse (la tira precarga): ya dibujado. A la vista, se dibuja.
    if (_sello.isAnimating || _sello.isCompleted) return;
    if (!TickerMode.valuesOf(context).enabled || MediaQuery.disableAnimationsOf(context)) {
      _sello.value = 1;
    } else {
      _sello.forward();
      // Un toque cuando el sello se posa.
      _posado = Timer(const Duration(milliseconds: 380), VibraSeda.toque);
    }
  }

  @override
  void dispose() {
    _minuto?.cancel();
    _posado?.cancel();
    _sello.dispose();
    super.dispose();
  }

  /// Hasta la medianoche: el sobre nuevo sale con el día.
  String _cuentaAtras() {
    final ahora = relojSeda();
    final manana = DateTime(ahora.year, ahora.month, ahora.day + 1);
    final falta = manana.difference(ahora);
    final h = falta.inHours;
    final m = falta.inMinutes % 60;
    if (h == 0) return 'Nuevo sobre en $m min';
    return 'Nuevo sobre en $h h $m min';
  }

  @override
  Widget build(BuildContext context) {
    final daily = context.watch<DailyProvider>();
    final envio = daily.submitResult;
    final asignaturas = [for (final q in daily.questions) q.subject ?? 'General'];
    final pad = MediaQuery.paddingOf(context);

    return ColoredBox(
      color: kFondoSeda,
      child: Padding(
        // Arriba, la pastilla de variantes; abajo, la isla.
        padding: EdgeInsets.fromLTRB(28, pad.top + 40, 28, pad.bottom + 120),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedBuilder(animation: _sello, builder: (context, _) => _Sello(t: _sello.value)),
              const SizedBox(height: 22),
              const Text('Daily hecho',
                  style: TextStyle(color: kTintaSeda, fontSize: 30, fontWeight: FontWeight.w600, letterSpacing: -1)),
              const SizedBox(height: 6),
              if (envio != null) ...[
                Text(
                  '${numeroEs(envio.score)} puntos · ${envio.correctCount} de ${envio.totalQuestions} bien',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kTintaSeda, fontSize: 15.5, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
              ],
              Text(_cuentaAtras(),
                  key: const ValueKey('daily.seda.cuenta_atras'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kGrisSeda, fontSize: 14.5, fontFeatures: [FontFeature.tabularFigures()])),
              if (asignaturas.isNotEmpty) ...[
                const SizedBox(height: 18),
                // Las cartas de hoy, en pequeño.
                Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                  for (final a in asignaturas)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(99)),
                      child: Text(subjectVisual(a).sigla,
                          style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                ]),
              ],
              const SizedBox(height: 30),
              Builder(
                builder: (ctx) => BotonSeda(
                  key: const ValueKey('daily.seda.ver_resultados'),
                  texto: 'Ver resultados',
                  icono: Icons.fact_check_outlined,
                  onTap: () => abrirEnSeda(ctx, const ResultadosDailySeda(), desde: rectDe(ctx), radio: 18),
                ),
              ),
              const SizedBox(height: 10),
              Builder(
                builder: (ctx) => BotonSeda(
                  key: const ValueKey('daily.seda.hecho.medguess'),
                  texto: 'MedGuess de hoy',
                  icono: Icons.spellcheck_rounded,
                  claro: true,
                  onTap: () => abrirEnSeda(ctx, const MedGuessScreen(), desde: rectDe(ctx), radio: 18),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// El sello: un círculo coral que se infla con un muelle y una marca que se dibuja de un trazo.
class _Sello extends StatelessWidget {
  const _Sello({required this.t});

  final double t;

  @override
  Widget build(BuildContext context) {
    final crece = Curves.elasticOut.transform((t / 0.75).clamp(0.0, 1.0));
    final trazo = Curves.easeOutCubic.transform(((t - 0.35) / 0.55).clamp(0.0, 1.0));
    return SizedBox(
      width: 112,
      height: 112,
      child: Stack(alignment: Alignment.center, children: [
        // Un halo que se abre detrás.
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
            child: CustomPaint(painter: _Marca(trazo)),
          ),
        ),
      ]),
    );
  }
}

class _Marca extends CustomPainter {
  _Marca(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final s = size.shortestSide;
    final camino = Path()
      ..moveTo(s * 0.28, s * 0.52)
      ..lineTo(s * 0.44, s * 0.67)
      ..lineTo(s * 0.73, s * 0.37);
    final metrica = camino.computeMetrics().first;
    final parte = metrica.extractPath(0, metrica.length * math.min(1, t));
    canvas.drawPath(
      parte,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Marca old) => old.t != t;
}
