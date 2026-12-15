/* ════════════════════════════════════════════════════════════════════════
   La baraja de un mazo mezclándose, en bucle: lo que se ve al empezar una
   sesión de estudio de un mazo (ver entrada_mazo.dart).

   Ocho cartas con el dorso del color de la portada del mazo. En cada vuelta
   la baraja se parte en dos montones, las cartas caen intercaladas al centro
   (como al hacer un «riffle») y la baraja se cuadra con un golpecito.

   LA VUELTA DURA 1,3 SEGUNDOS:

     0,00 – 0,12 s  baraja cuadrada y quieta
     0,12 – 0,30 s  se parte: la mitad de arriba a la izquierda, la de abajo a
                    la derecha
     0,30 – 0,87 s  caen las ocho, una de cada lado, cada 62,5 ms
     0,87 – 0,98 s  se cuadra (se aplasta un pelo y vuelve)
     0,98 – 1,30 s  quieta otra vez

   Cada carta toma la posición y el giro del PUESTO que ocupa en el montón,
   no de quién es: después de mezclar, la baraja queda igual que al empezar y
   el bucle no salta.

   El dibujo vive en una caja de 240 × 170; el pintor la escala a lo que le den.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../sticker/sticker.dart';

/// Los colores de la baraja: los de la portada del mazo (claro, oscuro y
/// medio, como `DeckGradient`).
class PaletaBaraja {
  final Color claro;
  final Color oscuro;
  final Color medio;
  const PaletaBaraja({required this.claro, required this.oscuro, required this.medio});

  /// Albaricoque, el de los mazos sin portada elegida.
  static const PaletaBaraja porDefecto =
      PaletaBaraja(claro: Color(0xFFFFDAB9), oscuro: Color(0xFF4E2C23), medio: Color(0xFFE2725B));
}

/// Una vuelta del bucle.
const Duration kVueltaBaraja = Duration(milliseconds: 1300);
const double _vuelta = 1.3;

/// La baraja está cuadrada y quieta desde aquí hasta el final de la vuelta…
const double kBarajaCuadradaDesde = 0.98;

/// …y desde el principio de la vuelta hasta aquí.
const double kBarajaCuadradaHasta = 0.12;

/// Si la baraja está cuadrada y quieta en el segundo [t] del bucle: es cuando
/// se puede sacar la carta de arriba.
bool barajaCuadrada(double t) {
  final v = t % _vuelta;
  return v >= kBarajaCuadradaDesde || v < kBarajaCuadradaHasta;
}

/// Fotograma que se enseña quieto si el sistema pide no animar: los dos
/// montones con cartas cayendo, que se entiende sin movimiento.
const double kFotogramaQuietoBaraja = 0.55;

/// Medidas de una carta y de la caja, en unidades del dibujo.
const double kAnchoCartaBaraja = 60;
const double kAltoCartaBaraja = 84;
const double kRadioCartaBaraja = 7;
const double kBordeCartaBaraja = 1.6;
const Offset kSombraCartaBaraja = Offset(1.8, 2.2);
const Size kCajaBaraja = Size(240, 170);

const int _cartas = 8;
const double _grueso = 1.3;

double _ruido(int semilla) {
  final x = math.sin(semilla * 12.9898 + 78.233) * 43758.5453;
  return x - x.floorToDouble();
}

double _avance(double t, double retardo, double dur) => ((t - retardo) / dur).clamp(0.0, 1.0);

/// Puesto [nivel] de la baraja cuadrada (0 = la de abajo).
Offset _enMedio(int nivel) => Offset(120 + (_ruido(nivel * 3 + 1) - 0.5) * 2.4, 98 - nivel * _grueso);
double _giroMedio(int nivel) => (_ruido(nivel * 5 + 2) - 0.5) * 0.07;

/// Puesto [nivel] de uno de los dos montones al partir.
Offset _enMonton(bool izquierda, int nivel) =>
    Offset((izquierda ? 82 : 158) + (_ruido(nivel * 7 + (izquierda ? 3 : 4)) - 0.5) * 1.6, 102 - nivel * _grueso);
double _giroMonton(bool izquierda) => izquierda ? -0.17 : 0.17;

/// En qué orden caen al centro: una de la derecha (la mitad de abajo), una de
/// la izquierda (la de arriba), y así. Cada montón suelta primero la de abajo.
const List<int> _ordenCaida = [0, 4, 1, 5, 2, 6, 3, 7];

const double _separaDesde = 0.12;
const double _separaDur = 0.18;
const double _caenDesde = 0.30;
const double _cadaCaida = 0.0625;
const double _caidaDur = 0.13;
const double _cuadraDesde = 0.87;
const double _cuadraDur = 0.11;

/// La carta de arriba de la baraja cuadrada: dónde está y cuánto gira, en
/// unidades del dibujo. Es la que se saca al empezar la sesión.
({Offset centro, double giro}) cartaDeArribaBaraja() => (centro: _enMedio(_cartas - 1), giro: _giroMedio(_cartas - 1));

/// El dorso de una carta, recto, en [r]. Todo va en proporción a la carta, así
/// que sirve igual en la baraja que en la carta que se saca y crece.
void pintarDorsoCarta(Canvas c, Rect r, PaletaBaraja p, {required double borde, required double radio}) {
  final forma = RRect.fromRectAndRadius(r, Radius.circular(radio));
  final w = r.width;
  final h = r.height;
  c.drawRRect(forma, Paint()..color = p.claro);
  c.save();
  c.clipRRect(forma);
  // Las dos bandas curvas de la portada, en pequeño.
  c.drawOval(
    Rect.fromCenter(center: Offset(r.left + w * 0.95, r.top + h * 0.98), width: w * 1.7, height: h * 1.05),
    Paint()..color = p.medio,
  );
  c.drawOval(
    Rect.fromCenter(center: Offset(r.left + w * 1.08, r.top + h * 1.12), width: w * 1.0, height: h * 0.62),
    Paint()..color = p.oscuro,
  );
  c.restore();

  // Marco interior y emblema: un círculo blanco con una cruz.
  c.drawRRect(
    RRect.fromRectAndRadius(r.deflate(w * 0.085), Radius.circular(w * 0.06)),
    Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.022,
  );
  final centro = Offset(r.left + w * 0.5, r.top + h * 0.42);
  final radioEmblema = w * 0.14;
  c.drawCircle(centro, radioEmblema, Paint()..color = Colors.white);
  c.drawCircle(
    centro,
    radioEmblema,
    Paint()
      ..color = kInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.025,
  );
  final cruz = Paint()
    ..color = p.medio.computeLuminance() > 0.45 ? p.oscuro : p.medio
    ..strokeWidth = w * 0.055
    ..strokeCap = StrokeCap.round;
  final brazo = radioEmblema * 0.5;
  c.drawLine(centro.translate(-brazo, 0), centro.translate(brazo, 0), cruz);
  c.drawLine(centro.translate(0, -brazo), centro.translate(0, brazo), cruz);

  c.drawRRect(
    forma.deflate(borde / 2),
    Paint()
      ..color = kInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = borde,
  );
}

/// La baraja mezclándose, animada en bucle. Ocupa el ancho que le den y guarda
/// la proporción del dibujo (240 × 170).
class BarajaMazo extends StatefulWidget {
  final PaletaBaraja paleta;
  final bool fondo;
  const BarajaMazo({super.key, this.paleta = PaletaBaraja.porDefecto, this.fondo = true});

  @override
  State<BarajaMazo> createState() => _BarajaMazoState();
}

class _BarajaMazoState extends State<BarajaMazo> with SingleTickerProviderStateMixin {
  late final AnimationController _reloj = AnimationController(vsync: this, duration: kVueltaBaraja);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _reloj.stop();
      _reloj.value = kFotogramaQuietoBaraja / _vuelta;
    } else if (!_reloj.isAnimating) {
      _reloj.repeat();
    }
  }

  @override
  void dispose() {
    _reloj.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Se baraja el mazo',
      child: AspectRatio(
        aspectRatio: kCajaBaraja.width / kCajaBaraja.height,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _reloj,
            builder: (context, _) => CustomPaint(
              painter: PintorBaraja(_reloj.value * _vuelta, paleta: widget.paleta, fondo: widget.fondo),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un fotograma suelto, en el segundo [t] del bucle. Para capturas y pruebas.
class BarajaMazoFotograma extends StatelessWidget {
  final double t;
  final PaletaBaraja paleta;
  const BarajaMazoFotograma({super.key, required this.t, this.paleta = PaletaBaraja.porDefecto});

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: kCajaBaraja.width / kCajaBaraja.height,
        child: CustomPaint(painter: PintorBaraja(t, paleta: paleta)),
      );
}

/// Una carta en un fotograma: dónde, cuánto gira y en qué orden se pinta.
class _Carta {
  final Offset centro;
  final double giro;
  final double orden;

  /// Las de la baraja del centro se aplastan juntas al cuadrarla.
  final bool enMedio;
  const _Carta(this.centro, this.giro, this.orden, {this.enMedio = false});
}

class PintorBaraja extends CustomPainter {
  /// Segundo del bucle.
  final double t;
  final PaletaBaraja paleta;
  final bool fondo;

  /// Sin la carta de arriba: se ha sacado y la pinta otro.
  final bool sinCartaDeArriba;

  /// Opacidad de la baraja (no del fondo).
  final double opacidad;

  PintorBaraja(
    double t, {
    this.paleta = PaletaBaraja.porDefecto,
    this.fondo = true,
    this.sinCartaDeArriba = false,
    this.opacidad = 1,
  }) : t = t % _vuelta;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / kCajaBaraja.width, size.height / kCajaBaraja.height);
    canvas.save();
    canvas.translate((size.width - kCajaBaraja.width * k) / 2, (size.height - kCajaBaraja.height * k) / 2);
    canvas.scale(k);
    if (fondo) _fondo(canvas);
    if (opacidad > 0) {
      if (opacidad < 1) canvas.saveLayer(null, Paint()..color = Colors.black.withValues(alpha: opacidad));
      _baraja(canvas);
      if (opacidad < 1) canvas.restore();
    }
    canvas.restore();
  }

  void _fondo(Canvas c) {
    c.drawCircle(const Offset(120, 88), 72, Paint()..color = tinted(paleta.medio, 0.2));
    final cruz = Paint()
      ..color = tinted(paleta.medio, 0.55)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final (o, r) in [(const Offset(34, 30), 5.0), (const Offset(210, 40), 4.0), (const Offset(206, 140), 3.0)]) {
      c.drawLine(o.translate(-r, 0), o.translate(r, 0), cruz);
      c.drawLine(o.translate(0, -r), o.translate(0, r), cruz);
    }
  }

  /// Dónde está cada carta en el segundo [t].
  List<_Carta> _cartasEn() {
    final lista = <_Carta>[];

    for (var k = 0; k < _cartas; k++) {
      final izquierda = k >= _cartas ~/ 2;
      final enSuMonton = izquierda ? k - _cartas ~/ 2 : k;

      if (t < _separaDesde) {
        lista.add(_Carta(_enMedio(k), _giroMedio(k), k.toDouble(), enMedio: true));
        continue;
      }

      final caida = _ordenCaida.indexOf(k);
      if (t >= _caenDesde) {
        final empieza = _caenDesde + caida * _cadaCaida;
        if (t >= empieza + _caidaDur) {
          // Ya en la baraja del centro, en su puesto nuevo.
          lista.add(_Carta(_enMedio(caida), _giroMedio(caida), 100 + caida.toDouble(), enMedio: true));
        } else if (t >= empieza) {
          // Cayendo: un arco corto del montón al centro.
          final f = Curves.easeInOut.transform(_avance(t, empieza, _caidaDur));
          final desde = _enMonton(izquierda, 0);
          final hasta = _enMedio(caida);
          final centro = Offset.lerp(desde, hasta, f)!.translate(0, -7 * math.sin(math.pi * f));
          final giro = _giroMonton(izquierda) + (_giroMedio(caida) - _giroMonton(izquierda)) * f;
          lista.add(_Carta(centro, giro, 200 + caida.toDouble()));
        } else {
          // Aún en su montón: baja un puesto por cada una de debajo que ya cayó.
          var caidasDelMonton = 0;
          for (var j = 0; j < caida; j++) {
            final otra = _ordenCaida[j];
            if ((otra >= _cartas ~/ 2) == izquierda && t >= _caenDesde + j * _cadaCaida) caidasDelMonton++;
          }
          final nivel = enSuMonton - caidasDelMonton;
          lista.add(_Carta(_enMonton(izquierda, nivel), _giroMonton(izquierda), (izquierda ? 50 : 0) + nivel.toDouble()));
        }
        continue;
      }

      // Partiendo: cada mitad va a su montón; la de arriba se levanta un poco.
      final f = Curves.easeInOut.transform(_avance(t, _separaDesde, _separaDur));
      final centro = Offset.lerp(_enMedio(k), _enMonton(izquierda, enSuMonton), f)!
          .translate(0, -(izquierda ? 6 : 2) * math.sin(math.pi * f));
      final giro = _giroMedio(k) + (_giroMonton(izquierda) - _giroMedio(k)) * f;
      lista.add(_Carta(centro, giro, (izquierda ? 50 : 0) + enSuMonton.toDouble()));
    }
    lista.sort((a, b) => a.orden.compareTo(b.orden));
    return lista;
  }

  void _baraja(Canvas c) {
    final cartas = _cartasEn();
    if (sinCartaDeArriba && cartas.isNotEmpty) cartas.removeLast();

    // Al cuadrarla, la baraja del centro se aplasta un pelo contra la mesa.
    final cuadra = _avance(t, _cuadraDesde, _cuadraDur);
    final aplasta = 1 - 0.06 * math.sin(math.pi * cuadra);
    const suelo = 98 + kAltoCartaBaraja / 2;

    for (final carta in cartas) {
      c.save();
      if (carta.enMedio && aplasta < 1) {
        c.translate(0, suelo);
        c.scale(1, aplasta);
        c.translate(0, -suelo);
      }
      c.translate(carta.centro.dx, carta.centro.dy);
      c.rotate(carta.giro);
      const r = Rect.fromLTWH(-kAnchoCartaBaraja / 2, -kAltoCartaBaraja / 2, kAnchoCartaBaraja, kAltoCartaBaraja);
      c.drawRRect(
        RRect.fromRectAndRadius(r.shift(kSombraCartaBaraja), const Radius.circular(kRadioCartaBaraja)),
        Paint()..color = kInk,
      );
      pintarDorsoCarta(c, r, paleta, borde: kBordeCartaBaraja, radio: kRadioCartaBaraja);
      c.restore();
    }

    // Dos rayitas a los lados del golpe al cuadrar.
    final golpe = math.sin(math.pi * cuadra);
    if (golpe > 0.05) {
      final p = Paint()
        ..color = kInk.withValues(alpha: 0.7 * golpe)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      for (final lado in [-1.0, 1.0]) {
        final x = 120 + lado * (kAnchoCartaBaraja / 2 + 7);
        c.drawLine(Offset(x, 86), Offset(x + lado * 6, 82), p);
        c.drawLine(Offset(x + lado * 1, 96), Offset(x + lado * 8, 96), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant PintorBaraja old) =>
      old.t != t ||
      old.paleta != paleta ||
      old.fondo != fondo ||
      old.sinCartaDeArriba != sinCartaDeArriba ||
      old.opacidad != opacidad;
}
