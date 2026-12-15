// Piezas de la corrección de un simulacro y del historial de exámenes: netas y nota, el resultado por asignatura,
// los filtros del repaso y la evolución de las netas. Las netas y la nota las calcula el servidor; lo demás sale
// de core/models/simulacro_examen.dart.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../core/models/simulacro_examen.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/sticker/sticker.dart';

const _pequeno = TextStyle(color: AppColors.textSecondary, fontSize: 12.5, height: 1.45);

BoxDecoration get _caja => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: kHairline, width: 2),
    );

/// Netas y nota, y en un examen también lo que serían sobre las 200 del MIR y el tiempo usado.
class TarjetaNetas extends StatelessWidget {
  final ResumenSimulacro resumen;

  const TarjetaNetas({super.key, required this.resumen});

  @override
  Widget build(BuildContext context) {
    final netas = resumen.netas, nota = resumen.nota, segundos = resumen.segundos;
    if (netas == null) return const SizedBox.shrink();
    final en200 = resumen.examen ? netasSobre200(netas, resumen.puntuables) : null;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kInk, width: 2),
        boxShadow: inkShadow(4),
      ),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(child: _cifra(formatoNetas(netas), 'Netas')),
                const VerticalDivider(width: 1, thickness: 2, color: kHairline),
                Expanded(child: _cifra(nota == null ? '—' : formatoNota(nota), 'Nota sobre 10')),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (en200 != null && resumen.puntuables != kPuntuablesMir)
            _dato(Icons.school_rounded, 'Equivale a ${formatoNetas(_redondea(en200))} netas sobre 200, las que puntúan en el MIR.'),
          if (segundos != null)
            _dato(
              Icons.timer_rounded,
              resumen.sinTiempo
                  ? 'Has usado las ${formatoQueda(kSegundosExamen)}.'
                  : 'Has tardado ${formatoQueda(segundos)} de ${formatoQueda(kSegundosExamen)}.',
            ),
          _dato(Icons.calculate_rounded, 'Netas = aciertos − fallos/3. Los blancos no restan.'),
        ],
      ),
    );
  }

  static double _redondea(double n) => (n * 10).round() / 10;

  Widget _cifra(String valor, String nombre) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                valor,
                style: const TextStyle(color: kInk, fontWeight: FontWeight.w900, fontSize: 36, height: 1.1),
              ),
            ),
            const SizedBox(height: 4),
            Text(nombre, textAlign: TextAlign.center, style: _pequeno.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _dato(IconData icono, String texto) => Padding(
        padding: const EdgeInsets.only(top: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icono, size: 16, color: kMuted)),
            const SizedBox(width: 9),
            Expanded(child: Text(texto, style: _pequeno)),
          ],
        ),
      );
}

/// Una fila por asignatura, de donde más netas se han perdido a donde menos: por ahí se empieza a repasar.
class TablaAsignaturas extends StatefulWidget {
  final List<ResultadoAsignatura> filas;

  const TablaAsignaturas({super.key, required this.filas});

  @override
  State<TablaAsignaturas> createState() => _TablaAsignaturasState();
}

class _TablaAsignaturasState extends State<TablaAsignaturas> {
  static const _primeras = 6;
  bool _todas = false;

  @override
  Widget build(BuildContext context) {
    final filas = _todas ? widget.filas : widget.filas.take(_primeras).toList();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: _caja,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Por asignatura',
              style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 2),
          const Text('Netas de cada una. Arriba, donde más has perdido.', style: _pequeno),
          const SizedBox(height: 14),
          for (final f in filas) _fila(f),
          if (widget.filas.length > _primeras)
            Center(
              child: TextButton(
                onPressed: () => setState(() => _todas = !_todas),
                child: Text(_todas ? 'Ver menos' : 'Ver las ${widget.filas.length}'),
              ),
            )
          else
            const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _fila(ResultadoAsignatura f) {
    return Semantics(
      label: '${f.nombre}: ${formatoNetas(f.netas)} netas de ${f.total}. ${f.aciertos} aciertos, ${f.fallos} fallos '
          'y ${f.blancos} en blanco',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    f.nombre,
                    style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 13.5),
                  ),
                ),
                const SizedBox(width: 10),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: formatoNetas(f.netas),
                      style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    TextSpan(text: ' de ${f.total}', style: _pequeno),
                  ]),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: f.rendimiento.clamp(0, 1).toDouble(),
                minHeight: 7,
                backgroundColor: kHairline,
                valueColor: const AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Qué preguntas se enseñan en el repaso. Solo salen los filtros que tienen algo.
class FiltrosRepaso extends StatelessWidget {
  final FiltroRepaso activo;
  final Map<FiltroRepaso, int> cuentas;
  final ValueChanged<FiltroRepaso> onCambio;

  const FiltrosRepaso({super.key, required this.activo, required this.cuentas, required this.onCambio});

  static String _nombre(FiltroRepaso f) => switch (f) {
        FiltroRepaso.todas => 'Todas',
        FiltroRepaso.falladas => 'Falladas',
        FiltroRepaso.enBlanco => 'En blanco',
        FiltroRepaso.marcadas => 'Marcadas',
      };

  @override
  Widget build(BuildContext context) {
    final visibles = [for (final f in FiltroRepaso.values) if (f == FiltroRepaso.todas || (cuentas[f] ?? 0) > 0) f];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final f in visibles)
          Semantics(
            button: true,
            selected: f == activo,
            child: GestureDetector(
              key: ValueKey('repaso-${f.name}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => onCambio(f),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                decoration: BoxDecoration(
                  color: f == activo ? AppColors.primary.withValues(alpha: 0.22) : Colors.white,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: f == activo ? AppColors.primary : kHairline, width: 1.5),
                ),
                child: Text(
                  '${_nombre(f)} ${cuentas[f] ?? 0}',
                  style: TextStyle(
                    color: f == activo ? kInk : AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// Las netas de examen en examen. Tocar un punto dice cuál es; de entrada, el último. Los valores de todos están
/// en la lista de debajo.
class EvolucionNetas extends StatefulWidget {
  /// Del más reciente al más antiguo, como los manda el servidor.
  final List<SimSession> examenes;

  const EvolucionNetas({super.key, required this.examenes});

  @override
  State<EvolucionNetas> createState() => _EvolucionNetasState();
}

class _EvolucionNetasState extends State<EvolucionNetas> {
  static const double _alto = 150;
  static const double _izquierda = 34, _derecha = 12, _arriba = 12, _abajo = 8;

  int? _elegido;

  @override
  void didUpdateWidget(EvolucionNetas old) {
    super.didUpdateWidget(old);
    if (old.examenes.length != widget.examenes.length) _elegido = null;
  }

  @override
  Widget build(BuildContext context) {
    final puntos = [for (final e in widget.examenes.reversed) if (e.netas != null) e];
    if (puntos.length < 2) return const SizedBox.shrink();
    final netas = [for (final p in puntos) p.netas!];
    final i = (_elegido ?? puntos.length - 1).clamp(0, puntos.length - 1);
    final d = puntos[i].finishedAt;
    final diferencia = i == 0 ? null : netas[i] - netas[i - 1];
    final (minimo, maximo, paso) = _escala(netas);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: _caja,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(
                text: formatoNetas(netas[i]),
                style: const TextStyle(color: kInk, fontWeight: FontWeight.w900, fontSize: 26, height: 1.1),
              ),
              const TextSpan(
                text: ' netas',
                style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600, fontSize: 14),
              ),
            ]),
          ),
          const SizedBox(height: 2),
          Text(
            [
              if (d != null) '${d.day} ${_meses[d.month - 1]}',
              if (diferencia != null)
                '${diferencia < 0 ? '−' : '+'}${formatoNetas(diferencia.abs())} respecto al anterior',
            ].join(' · '),
            style: _pequeno,
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, c) {
              double x(int k) => _izquierda + (c.maxWidth - _izquierda - _derecha) * k / (puntos.length - 1);
              return Semantics(
                label: 'Netas por examen, del más antiguo al más reciente: ${netas.map(formatoNetas).join(', ')}',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // El punto más cercano en horizontal: con el dedo no se acierta a uno de 9 px.
                  onTapDown: (t) {
                    var cerca = 0;
                    for (var k = 1; k < puntos.length; k++) {
                      if ((x(k) - t.localPosition.dx).abs() < (x(cerca) - t.localPosition.dx).abs()) cerca = k;
                    }
                    setState(() => _elegido = cerca);
                  },
                  child: CustomPaint(
                    size: Size(c.maxWidth, _alto),
                    painter: _PintorNetas(
                      netas: netas,
                      elegido: i,
                      minimo: minimo,
                      maximo: maximo,
                      paso: paso,
                      margen: const EdgeInsets.fromLTRB(_izquierda, _arriba, _derecha, _abajo),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Dos o tres líneas de referencia en números redondos que cojan todos los puntos.
  static (double, double, double) _escala(List<double> v) {
    final a = v.reduce(math.min), b = v.reduce(math.max);
    final paso = [5.0, 10.0, 20.0, 25.0, 50.0, 100.0].firstWhere((p) => (b - a) / p <= 2, orElse: () => 100);
    var minimo = (a / paso).floor() * paso, maximo = (b / paso).ceil() * paso;
    if (minimo == maximo) {
      minimo -= paso;
      maximo += paso;
    }
    return (minimo.toDouble(), maximo.toDouble(), paso);
  }
}

class _PintorNetas extends CustomPainter {
  final List<double> netas;
  final int elegido;
  final double minimo, maximo, paso;
  final EdgeInsets margen;

  _PintorNetas({
    required this.netas,
    required this.elegido,
    required this.minimo,
    required this.maximo,
    required this.paso,
    required this.margen,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final zona = margen.deflateRect(Offset.zero & size);
    double y(double v) => zona.bottom - zona.height * (v - minimo) / (maximo - minimo);
    Offset punto(int i) => Offset(zona.left + zona.width * i / (netas.length - 1), y(netas[i]));

    final rejilla = Paint()
      ..color = kHairline
      ..strokeWidth = 1;
    for (var v = minimo; v <= maximo + 0.01; v += paso) {
      canvas.drawLine(Offset(zona.left, y(v)), Offset(size.width, y(v)), rejilla);
      final t = TextPainter(
        text: TextSpan(
          text: formatoNetas(v),
          style: const TextStyle(fontFamily: 'Lexend', color: AppColors.textSecondary, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(canvas, Offset(zona.left - 10 - t.width, y(v) - t.height / 2));
      t.dispose();
    }

    final linea = Path()..moveTo(punto(0).dx, punto(0).dy);
    for (var i = 1; i < netas.length; i++) {
      linea.lineTo(punto(i).dx, punto(i).dy);
    }
    canvas.drawPath(
      linea,
      Paint()
        ..color = kInk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < netas.length; i++) {
      final r = i == elegido ? 7.0 : 4.5;
      canvas.drawCircle(punto(i), r + 2, Paint()..color = Colors.white);
      canvas.drawCircle(punto(i), r, Paint()..color = i == elegido ? AppColors.primaryDark : kInk);
    }
  }

  @override
  bool shouldRepaint(_PintorNetas old) => old.netas != netas || old.elegido != elegido;
}
