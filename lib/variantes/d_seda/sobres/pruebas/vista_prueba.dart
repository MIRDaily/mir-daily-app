import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../shared/widgets/zoomable_image.dart';
import '../../tema_seda.dart';
import 'modelo_pruebas.dart';

// Cómo se ve cada prueba dentro de la carta de la pregunta. Los informes, como un papel de
// laboratorio: el nombre a la izquierda (con su rango debajo, en pequeño) y el valor a la derecha;
// lo que se sale del rango va resaltado en coral, con una flecha que dice hacia dónde. La
// espirometría se dibuja: la curva del paciente sobre la teórica, trazándose al aparecer.

class VistaPruebaSeda extends StatelessWidget {
  const VistaPruebaSeda({super.key, required this.vista, this.icono});

  final VistaPrueba vista;
  final IconData? icono;

  @override
  Widget build(BuildContext context) => switch (vista) {
        TablaPrueba t => _Informe(tabla: t, icono: icono),
        CurvaEspirometria c => _Espirometria(patron: c.patron),
        ImagenPrueba i => ClipRRect(borderRadius: BorderRadius.circular(16), child: ZoomableImage(url: i.url)),
      };
}

/// El papel del laboratorio.
class _Informe extends StatelessWidget {
  const _Informe({required this.tabla, this.icono});

  final TablaPrueba tabla;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCFA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kLineaSeda),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 9),
          child: Row(children: [
            Icon(icono ?? Icons.science_outlined, size: 16, color: kAcentoProfundoSeda),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                tabla.titulo.toUpperCase(),
                style: const TextStyle(color: kGrisSeda, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.7),
              ),
            ),
          ]),
        ),
        // Una línea coral fina bajo la cabecera, como el membrete de un informe.
        Container(height: 1.4, margin: const EdgeInsets.symmetric(horizontal: 14), color: kAcentoSeda.withValues(alpha: 0.55)),
        for (var i = 0; i < tabla.filas.length; i++) ...[
          if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 14), color: kLineaSeda),
          _Fila(fila: tabla.filas[i]),
        ],
        const SizedBox(height: 4),
      ]),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.fila});

  final FilaPrueba fila;

  @override
  Widget build(BuildContext context) {
    final fuera = fila.marca != Marca.normal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          flex: 11,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(fila.nombre, style: const TextStyle(color: kTintaSeda, fontSize: 14, height: 1.25)),
            if (fila.rango.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(fila.rango, style: const TextStyle(color: kGrisSeda, fontSize: 11.5, height: 1.2)),
              ),
          ]),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 9,
          child: Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: fuera ? 8 : 0, vertical: fuera ? 3 : 0),
              decoration: fuera ? BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(9)) : null,
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                    text: fila.valor,
                    style: TextStyle(
                      color: fuera ? kAcentoProfundoSeda : kTintaSeda,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (fila.unidad.isNotEmpty)
                    TextSpan(text: ' ${fila.unidad}', style: const TextStyle(color: kGrisSeda, fontSize: 11.5, fontWeight: FontWeight.w500)),
                ]),
                textAlign: TextAlign.right,
              ),
            ),
          ),
        ),
        SizedBox(
          width: 18,
          child: fuera
              ? Icon(
                  fila.marca == Marca.alta ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                  size: 14,
                  color: kAcentoProfundoSeda,
                )
              : null,
        ),
      ]),
    );
  }
}

// -----------------------------------------------------------------------------------------------
// Espirometría
// -----------------------------------------------------------------------------------------------

/// Una curva flujo-volumen: espiración por encima del eje (sube de golpe al pico y baja hasta la
/// FVC) e inspiración por debajo (media luna).
class _Curva {
  const _Curva({required this.fvc, required this.pef, required this.pif, required this.caida});

  final double fvc;
  final double pef;
  final double pif;

  /// La forma de la bajada: > 1, cóncava («excavada», obstructiva); < 1, convexa.
  final double caida;

  static const teorica = _Curva(fvc: 4.5, pef: 8.0, pif: 6.4, caida: 0.95);

  static _Curva de(PatronEspirometria p) => switch (p) {
        PatronEspirometria.normal => const _Curva(fvc: 4.3, pef: 7.7, pif: 6.2, caida: 0.95),
        PatronEspirometria.obstructivo => const _Curva(fvc: 3.7, pef: 4.1, pif: 5.6, caida: 2.7),
        PatronEspirometria.restrictivo => const _Curva(fvc: 2.8, pef: 6.1, pif: 4.3, caida: 0.8),
      };

  Path camino(Offset Function(double v, double f) a) {
    final p = Path();
    const n = 90;
    final pico = fvc * 0.11;
    p.moveTo(a(0, 0).dx, a(0, 0).dy);
    // Subida al pico.
    for (var i = 1; i <= 14; i++) {
      final v = pico * i / 14;
      final o = a(v, pef * math.sin(math.pi / 2 * v / pico));
      p.lineTo(o.dx, o.dy);
    }
    // Bajada hasta la FVC.
    for (var i = 1; i <= n; i++) {
      final u = i / n;
      final o = a(pico + (fvc - pico) * u, pef * math.pow(1 - u, caida).toDouble());
      p.lineTo(o.dx, o.dy);
    }
    // Inspiración, de vuelta al principio.
    for (var i = 1; i <= n; i++) {
      final w = i / n;
      final o = a(fvc * (1 - w), -pif * math.sin(math.pi * w));
      p.lineTo(o.dx, o.dy);
    }
    return p;
  }
}

class _Espirometria extends StatelessWidget {
  const _Espirometria({required this.patron});

  final PatronEspirometria patron;

  @override
  Widget build(BuildContext context) {
    final sinAnimar = MediaQuery.disableAnimationsOf(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCFA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kLineaSeda),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(
          aspectRatio: 1.5,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: sinAnimar ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 1300),
            curve: Curves.easeInOutCubic,
            builder: (context, t, _) => CustomPaint(
              painter: _PintorEspirometria(curva: _Curva.de(patron), t: t, letra: DefaultTextStyle.of(context).style.fontFamily),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _Leyenda(texto: 'Paciente', color: kAcentoProfundoSeda),
          SizedBox(width: 18),
          _Leyenda(texto: 'Teórica', color: kGrisClaroSeda, discontinua: true),
        ]),
      ]),
    );
  }
}

class _Leyenda extends StatelessWidget {
  const _Leyenda({required this.texto, required this.color, this.discontinua = false});

  final String texto;
  final Color color;
  final bool discontinua;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 18,
          height: 2.4,
          child: discontinua
              ? Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  for (var i = 0; i < 3; i++) Container(width: 4, color: color),
                ])
              : DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        ),
        const SizedBox(width: 6),
        Text(texto, style: const TextStyle(color: kGrisSeda, fontSize: 11.5)),
      ]);
}

class _PintorEspirometria extends CustomPainter {
  _PintorEspirometria({required this.curva, required this.t, this.letra});

  final _Curva curva;
  final double t;
  final String? letra;

  static const double _vMax = 5;
  static const double _fMax = 9;
  static const double _fMin = -7;

  @override
  void paint(Canvas canvas, Size size) {
    const izq = 26.0;
    const abajo = 16.0;
    final ancho = size.width - izq;
    final alto = size.height - abajo;
    Offset a(double v, double f) => Offset(izq + v / _vMax * ancho, (_fMax - f) / (_fMax - _fMin) * alto);

    final rejilla = Paint()
      ..color = kLineaSeda
      ..strokeWidth = 1;
    final texto = TextPainter(textDirection: TextDirection.ltr);
    void rotulo(String s, Offset o, {bool derecha = false}) {
      texto.text = TextSpan(text: s, style: TextStyle(color: kGrisSeda, fontSize: 9.5, fontFamily: letra));
      texto.layout();
      texto.paint(canvas, o - Offset(derecha ? texto.width : 0, texto.height / 2));
    }

    // La rejilla: cada litro y cada 3 L/s.
    for (var v = 1; v <= _vMax; v++) {
      canvas.drawLine(a(v.toDouble(), _fMin), a(v.toDouble(), _fMax), rejilla);
      rotulo('$v', a(v.toDouble(), _fMin) + const Offset(-3, 8));
    }
    for (var f = -6; f <= 9; f += 3) {
      canvas.drawLine(a(0, f.toDouble()), a(_vMax, f.toDouble()), rejilla);
      rotulo('$f', a(0, f.toDouble()) - const Offset(6, 0), derecha: true);
    }
    // Los ejes, más marcados.
    final eje = Paint()
      ..color = kGrisClaroSeda
      ..strokeWidth = 1.2;
    canvas.drawLine(a(0, 0), a(_vMax, 0), eje);
    canvas.drawLine(a(0, _fMin), a(0, _fMax), eje);
    rotulo('L/s', a(0, _fMax) + const Offset(4, 5));
    rotulo('L', a(_vMax, 0) + const Offset(-2, -8), derecha: true);

    // La teórica, discontinua y entera desde el principio.
    final teorica = _Curva.teorica.camino(a);
    final discontinua = Paint()
      ..color = kGrisClaroSeda
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final m in teorica.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), discontinua);
      }
    }

    // La del paciente, que se traza.
    final paciente = curva.camino(a);
    for (final m in paciente.computeMetrics()) {
      final parte = m.extractPath(0, m.length * t);
      canvas.drawPath(
        parte,
        Paint()
          ..color = kAcentoSeda.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawPath(
        parte,
        Paint()
          ..color = kAcentoProfundoSeda
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      // La punta del trazo, mientras se dibuja.
      if (t > 0 && t < 1) {
        final punta = m.getTangentForOffset(m.length * t)?.position;
        if (punta != null) {
          canvas.drawCircle(punta, 4.5, Paint()..color = kAcentoProfundoSeda);
          canvas.drawCircle(punta, 9, Paint()..color = kAcentoSeda.withValues(alpha: 0.25));
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PintorEspirometria old) => old.t != t || old.curva != curva;
}
