import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../graficas_tablero.dart'
    show kAciertoSuaveTablero, kAciertoTablero, kFalloSuaveTablero, kFalloTablero, kTextoSecundarioTablero;
import '../../tema_seda.dart';
import 'modelo_pruebas.dart';
import 'vista_prueba.dart';

// Los resultados del sobre de Pruebas: cuántas bien (en un anillo que se llena), las cinco en
// pequeño y el repaso, pregunta a pregunta, con la prueba otra vez y la clave de cada una. Se llega
// al acabar el quiz y desde «Ver resultados» del sobre ya hecho.

class ResultadosPruebasSeda extends StatelessWidget {
  const ResultadosPruebasSeda({super.key, required this.preguntas, required this.elegidas, this.desdeElQuiz = false});

  final List<PreguntaPrueba> preguntas;
  final List<int> elegidas;

  /// Llega justo al acabar el quiz (y no desde «Ver resultados»).
  final bool desdeElQuiz;

  bool _bien(int i) => i < elegidas.length && elegidas[i] == preguntas[i].correcta;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final aciertos = [for (var i = 0; i < preguntas.length; i++) _bien(i)].where((b) => b).length;

    return Scaffold(
      backgroundColor: kFondoSeda,
      body: Stack(children: [
        ListView(
          key: const ValueKey('pruebas.resultados.lista'),
          padding: EdgeInsets.fromLTRB(18, pad.top + 64, 18, pad.bottom + 28),
          children: [
            _Marcador(aciertos: aciertos, total: preguntas.length),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < preguntas.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _Bolita(icono: preguntas[i].icono, bien: _bien(i)),
                ),
            ]),
            const SizedBox(height: 26),
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 10),
              child: Text('Repaso', style: TextStyle(color: kTintaSeda, fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -0.4)),
            ),
            for (var i = 0; i < preguntas.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _Repaso(
                  key: ValueKey('pruebas.repaso.$i'),
                  numero: i + 1,
                  pregunta: preguntas[i],
                  elegida: i < elegidas.length ? elegidas[i] : null,
                  // Abierta de entrada, la primera que se falló: es la que interesa.
                  abierta: !_bien(i) && [for (var k = 0; k < i; k++) _bien(k)].every((b) => b),
                ),
              ),
            const SizedBox(height: 8),
            const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.info_outline_rounded, size: 15, color: kGrisSeda),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Preguntas de ejemplo: no cuentan para tus estadísticas.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kGrisSeda, fontSize: 12.5),
                ),
              ),
            ]),
            if (desdeElQuiz) ...[
              const SizedBox(height: 18),
              BotonSeda(
                key: const ValueKey('pruebas.listo'),
                texto: 'Listo',
                icono: Icons.check_rounded,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ],
        ),
        Positioned(
          left: 4,
          top: pad.top + 6,
          child: IconButton(
            key: const ValueKey('pruebas.resultados.cerrar'),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: kGrisSeda, size: 26),
          ),
        ),
      ]),
    );
  }
}

/// El anillo con cuántas bien, que se llena al llegar, y una frase según cómo ha ido.
class _Marcador extends StatelessWidget {
  const _Marcador({required this.aciertos, required this.total});

  final int aciertos;
  final int total;

  String get _frase => switch (total == 0 ? 0.0 : aciertos / total) {
        1.0 => 'Impecable',
        >= 0.8 => 'Muy bien leído',
        >= 0.6 => 'Bien',
        _ => 'Para repasar',
      };

  @override
  Widget build(BuildContext context) {
    final sinAnimar = MediaQuery.disableAnimationsOf(context);
    return SuperficieSeda(
      radio: 28,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
      child: Column(children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: sinAnimar ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 1100),
          curve: kCurvaSeda,
          builder: (context, t, _) => SizedBox(
            width: 128,
            height: 128,
            child: CustomPaint(
              painter: _Anillo(fraccion: total == 0 ? 0 : aciertos / total * t),
              child: Center(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: '$aciertos',
                      style: const TextStyle(color: kTintaSeda, fontSize: 40, fontWeight: FontWeight.w600, letterSpacing: -1.5),
                    ),
                    TextSpan(text: ' / $total', style: const TextStyle(color: kGrisSeda, fontSize: 17, fontWeight: FontWeight.w500)),
                  ]),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(_frase, style: const TextStyle(color: kTintaSeda, fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.5)),
        const SizedBox(height: 3),
        const Text('Pruebas complementarias de la semana', style: TextStyle(color: kGrisSeda, fontSize: 13.5)),
      ]),
    );
  }
}

class _Anillo extends CustomPainter {
  _Anillo({required this.fraccion});

  final double fraccion;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2 - 6;
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = kLineaSeda
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9,
    );
    if (fraccion <= 0) return;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * fraccion,
      false,
      Paint()
        ..shader = const SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: 3 * math.pi / 2,
          colors: [Color(0xFFEBAA9C), Color(0xFFC0685A)],
          transform: GradientRotation(-math.pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 9,
    );
  }

  @override
  bool shouldRepaint(_Anillo old) => old.fraccion != fraccion;
}

class _Bolita extends StatelessWidget {
  const _Bolita({required this.icono, required this.bien});

  final IconData icono;
  final bool bien;

  @override
  Widget build(BuildContext context) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: bien ? kAciertoSuaveTablero : kFalloSuaveTablero,
          shape: BoxShape.circle,
          border: Border.all(color: bien ? kAciertoTablero : kFalloTablero, width: 1.4),
        ),
        child: Icon(icono, size: 17, color: bien ? kAciertoTablero : kFalloTablero),
      );
}

/// Una pregunta en el repaso. Cerrada: la prueba, cómo fue y la respuesta buena. Abierta: el caso,
/// la prueba, las opciones marcadas y la clave.
class _Repaso extends StatefulWidget {
  const _Repaso({super.key, required this.numero, required this.pregunta, required this.elegida, required this.abierta});

  final int numero;
  final PreguntaPrueba pregunta;
  final int? elegida;
  final bool abierta;

  @override
  State<_Repaso> createState() => _RepasoState();
}

class _RepasoState extends State<_Repaso> {
  late bool _abierta = widget.abierta;

  @override
  Widget build(BuildContext context) {
    final p = widget.pregunta;
    final bien = widget.elegida == p.correcta;
    final color = bien ? kAciertoTablero : kFalloTablero;
    return SuperficieSeda(
      radio: 22,
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Pulsable(
          escala: 0.985,
          haptica: false,
          onTap: () {
            VibraSeda.tic();
            setState(() => _abierta = !_abierta);
          },
          child: Container(
            color: Colors.transparent,
            padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: bien ? kAciertoSuaveTablero : kFalloSuaveTablero, shape: BoxShape.circle),
                child: Icon(bien ? Icons.check_rounded : Icons.close_rounded, size: 19, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${widget.numero} · ${p.tipo}', style: const TextStyle(color: kTintaSeda, fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    p.opciones[p.correcta],
                    style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 13, height: 1.3),
                  ),
                ]),
              ),
              AnimatedRotation(
                turns: _abierta ? 0.5 : 0,
                duration: const Duration(milliseconds: 260),
                curve: kCurvaSeda,
                child: const Icon(Icons.expand_more_rounded, color: kGrisSeda),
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
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(height: 1, color: kLineaSeda, margin: const EdgeInsets.only(bottom: 12)),
                    Text(p.caso, style: const TextStyle(color: kTintaSeda, fontSize: 14.5, height: 1.5)),
                    for (final v in p.vistas) ...[
                      const SizedBox(height: 12),
                      VistaPruebaSeda(vista: v, icono: p.icono),
                    ],
                    const SizedBox(height: 12),
                    Text(p.pregunta, style: const TextStyle(color: kTintaSeda, fontSize: 15, fontWeight: FontWeight.w600, height: 1.4)),
                    const SizedBox(height: 10),
                    for (var i = 0; i < p.opciones.length; i++)
                      _OpcionRepaso(
                        letra: String.fromCharCode(65 + i),
                        texto: p.opciones[i],
                        buena: i == p.correcta,
                        tuya: i == widget.elegida,
                      ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
                      decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(16)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Row(children: [
                          Icon(Icons.key_rounded, size: 15, color: kAcentoProfundoSeda),
                          SizedBox(width: 6),
                          Text('La clave', style: TextStyle(color: kAcentoProfundoSeda, fontSize: 13, fontWeight: FontWeight.w700)),
                        ]),
                        const SizedBox(height: 5),
                        Text(p.clave, style: const TextStyle(color: kTintaSeda, fontSize: 14, height: 1.5)),
                      ]),
                    ),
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
