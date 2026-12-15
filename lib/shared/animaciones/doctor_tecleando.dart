/* ════════════════════════════════════════════════════════════════════════
   Un médico que escribe en el ordenador, en bucle.

   Todo dibujado con CustomPainter, sin imágenes ni Lottie: pesa cero, se ve
   nítido a cualquier tamaño y lleva el borde de tinta y la sombra dura del
   kit sticker, así que encaja con el resto de la app.

   EL BUCLE DURA 6 SEGUNDOS y todo lo que se mueve cabe un número entero de
   veces en ellos (cursor 0,5 s, vapor 2 s, respiración 3 s), así que no hay
   salto al volver a empezar:

     0,25 – 4,75 s  teclea cuatro líneas; cada pulsación alarga la línea en la
                    pantalla y enciende la tecla, y cada línea acaba en «Intro»
     4,85 s         sale el visto verde, asiente y sonríe
     5,40 s         las manos vuelven al sitio de reposo
     5,50 – 5,85 s  la pantalla se vacía y vuelta a empezar

   El dibujo vive en una caja de 240 × 170; el pintor la escala a lo que le den.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../sticker/sticker.dart';

/// Duración de una vuelta del bucle.
const Duration kDuracionDoctor = Duration(milliseconds: 6000);
const double _vuelta = 6.0;

/// Fotograma que se enseña quieto si el sistema pide no animar: la pantalla
/// llena y el visto verde, que se entiende sin movimiento.
const double kFotogramaQuietoDoctor = 5.0;

/// El médico tecleando, animado en bucle. Ocupa el ancho que le den y guarda
/// la proporción del dibujo (240 × 170).
class DoctorTecleando extends StatefulWidget {
  /// Círculo coral detrás del médico y dos cruces. Sin él, el dibujo va sobre
  /// lo que haya debajo.
  final bool fondo;

  /// 1 = velocidad normal.
  final double velocidad;

  const DoctorTecleando({super.key, this.fondo = true, this.velocidad = 1});

  @override
  State<DoctorTecleando> createState() => _DoctorTecleandoState();
}

class _DoctorTecleandoState extends State<DoctorTecleando> with SingleTickerProviderStateMixin {
  late final AnimationController _reloj = AnimationController(vsync: this, duration: _duracion());

  Duration _duracion() => kDuracionDoctor * (1 / widget.velocidad);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(covariant DoctorTecleando old) {
    super.didUpdateWidget(old);
    if (old.velocidad != widget.velocidad) {
      _reloj.duration = _duracion();
      if (_reloj.isAnimating) _reloj.repeat();
    }
  }

  /// Con las animaciones desactivadas en el sistema se queda en un fotograma
  /// que se entiende solo.
  void _ajustar() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _reloj.stop();
      _reloj.value = kFotogramaQuietoDoctor / _vuelta;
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
      label: 'Un médico escribe en el ordenador',
      child: AspectRatio(
        aspectRatio: 240 / 170,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _reloj,
            builder: (context, _) => CustomPaint(painter: PintorDoctor(_reloj.value * _vuelta, fondo: widget.fondo)),
          ),
        ),
      ),
    );
  }
}

/// Un fotograma suelto, en el segundo [t] del bucle. Para capturas y pruebas.
class DoctorTecleandoFotograma extends StatelessWidget {
  final double t;
  final bool fondo;
  const DoctorTecleandoFotograma({super.key, required this.t, this.fondo = true});

  @override
  Widget build(BuildContext context) =>
      AspectRatio(aspectRatio: 240 / 170, child: CustomPaint(painter: PintorDoctor(t % _vuelta, fondo: fondo)));
}

// ---- El guion: cuándo cae cada tecla ------------------------------------------------------------

/// Una pulsación. Las de reposo no escriben ni encienden tecla: solo devuelven
/// la mano a su sitio antes de que el bucle vuelva a empezar.
class _Pulsacion {
  final double t;
  final int mano; // 0 izquierda, 1 derecha
  final double dx; // desplazamiento lateral de la mano, en unidades del dibujo
  final int fila; // fila del teclado
  final int linea; // línea de la pantalla que alarga, o -1
  final bool intro;
  final bool reposo;
  const _Pulsacion(this.t, this.mano, this.dx, this.fila, this.linea, {this.intro = false, this.reposo = false});

  /// Cuánto tarda en subir y bajar la mano antes de dar en la tecla.
  double get ancho => reposo ? 0.32 : (intro ? 0.17 : 0.08);

  /// Cuánto sube.
  double get altura => reposo ? 1.6 : (intro ? 6.5 : 3.2);
}

/// Inicio y fin de cada línea que se escribe.
const List<(double, double)> _lineas = [(0.25, 1.25), (1.45, 2.65), (2.85, 3.75), (3.95, 4.75)];

/// Largo final de cada línea en la pantalla.
const List<double> _largos = [36, 58, 50, 44];

const double _cadencia = 0.085;

/// Ruido fijo: el mismo número para la misma semilla, para que el bucle sea
/// idéntico en cada vuelta y en cada teléfono.
double _ruido(int semilla) {
  final x = math.sin(semilla * 12.9898 + 78.233) * 43758.5453;
  return x - x.floorToDouble();
}

class _Guion {
  final List<_Pulsacion> todas;
  final List<List<_Pulsacion>> porMano;
  final List<int> teclasPorLinea;
  _Guion(this.todas, this.porMano, this.teclasPorLinea);

  static final _Guion instancia = _crear();

  static _Guion _crear() {
    final todas = <_Pulsacion>[];
    final teclasPorLinea = <int>[];
    var mano = 0;
    for (var i = 0; i < _lineas.length; i++) {
      final (ini, fin) = _lineas[i];
      final n = ((fin - ini) / _cadencia).floor();
      teclasPorLinea.add(n);
      for (var k = 0; k < n; k++) {
        final s = i * 100 + k;
        // Casi siempre alterna de mano; a veces repite, como al escribir de verdad.
        if (_ruido(s * 7 + 1) > 0.22) mano = 1 - mano;
        final t = ini + k * _cadencia + (_ruido(s * 3 + 2) - 0.5) * 0.025;
        final dx = (_ruido(s * 5 + 3) - 0.5) * 11;
        todas.add(_Pulsacion(t, mano, dx, _ruido(s * 11 + 4) < 0.5 ? 0 : 1, i));
      }
      // «Intro» con la derecha, con más recorrido.
      todas.add(_Pulsacion(fin + 0.12, 1, 13, 1, -1, intro: true));
    }
    todas.add(const _Pulsacion(5.45, 0, 0, 0, -1, reposo: true));
    todas.add(const _Pulsacion(5.55, 1, 0, 0, -1, reposo: true));
    todas.sort((a, b) => a.t.compareTo(b.t));
    final porMano = [
      [for (final p in todas) if (p.mano == 0) p],
      [for (final p in todas) if (p.mano == 1) p],
    ];
    return _Guion(todas, porMano, teclasPorLinea);
  }

  /// Altura y desplazamiento de una mano en el segundo [t].
  ({double alto, double dx}) mano(int m, double t) {
    final lista = porMano[m];
    var dx = 0.0;
    for (var j = 0; j < lista.length; j++) {
      final p = lista[j];
      if (t >= p.t) {
        dx = p.dx;
        continue;
      }
      if (t > p.t - p.ancho) {
        final f = (t - (p.t - p.ancho)) / p.ancho;
        final lateral = Curves.easeInOut.transform(f.clamp(0.0, 1.0));
        return (alto: p.altura * math.sin(math.pi * f), dx: dx + (p.dx - dx) * lateral);
      }
      break;
    }
    return (alto: 0, dx: dx);
  }

  /// Lo escrito de la línea [i] en el segundo [t], de 0 a 1.
  double escrito(int i, double t) {
    var n = 0;
    for (final p in todas) {
      if (p.t > t) break;
      if (p.linea == i) n++;
    }
    return n / teclasPorLinea[i];
  }
}

// ---- El pintor --------------------------------------------------------------------------------------

double _avance(double t, double retardo, double dur) => ((t - retardo) / dur).clamp(0.0, 1.0);

const Color _piel = Color(0xFFF4C7A1);
const Color _pielSombra = Color(0xFFDDA27C);
const Color _pelo = Color(0xFF4A3B35);
const Color _pijama = Color(0xFF8FBFB4);
const Color _metal = Color(0xFFC9D1D8);
const Color _carcasa = Color(0xFFE1E7EC);
const Color _madera = Color(0xFFF1DDC7);
const Color _maderaOscura = Color(0xFFDCC2A6);
const Color _colorSilla = Color(0xFF7D8A96);
const Color _verde = Color(0xFF8BA888);
const Color _coralOscuro = Color(0xFFD68C7F);

class PintorDoctor extends CustomPainter {
  /// Segundo del bucle, de 0 a 6.
  final double t;
  final bool fondo;
  const PintorDoctor(this.t, {this.fondo = true});

  static const Size base = Size(240, 170);

  Paint _tinta([double grosor = 1.8]) => Paint()
    ..color = kInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = grosor
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  Paint _relleno(Color c) => Paint()..color = c;

  /// Relleno + borde de tinta, con sombra dura opcional.
  void _pieza(Canvas c, RRect r, Color color, {double sombra = 0, double grosor = 1.8}) {
    if (sombra > 0) c.drawRRect(r.shift(Offset(sombra, sombra)), _relleno(kInk));
    c.drawRRect(r, _relleno(color));
    c.drawRRect(r, _tinta(grosor));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / base.width, size.height / base.height);
    canvas.save();
    canvas.translate((size.width - base.width * k) / 2, (size.height - base.height * k) / 2);
    canvas.scale(k);
    _pintar(canvas);
    canvas.restore();
  }

  void _pintar(Canvas c) {
    final g = _Guion.instancia;
    final izq = g.mano(0, t);
    final der = g.mano(1, t);

    // Asiente al salir el visto, y respira despacio (3 s, dos veces por vuelta).
    final asiente = math.sin(math.pi * _avance(t, 4.95, 0.42));
    final respira = math.sin(2 * math.pi * t / 3);
    final contento = Curves.easeOut.transform(_avance(t, 4.9, 0.25)) * (1 - _avance(t, 5.6, 0.35));

    if (fondo) _fondo(c);
    _silla(c);

    c.save();
    c.translate(0, -0.5 * respira);
    _torso(c);
    _cabeza(c, inclina: -0.05 + 0.012 * math.sin(2 * math.pi * t / 3) + 0.11 * asiente, contento: contento);
    c.restore();

    _mesa(c);
    _monitor(c, g);
    _taza(c);
    _teclado(c, g, izq.dx, der.dx);
    _brazo(c, izquierdo: true, alto: izq.alto, dx: izq.dx, respira: respira);
    _brazo(c, izquierdo: false, alto: der.alto, dx: der.dx, respira: respira);
  }

  void _fondo(Canvas c) {
    c.drawCircle(const Offset(124, 92), 74, _relleno(tinted(kAccent, 0.22)));
    final cruz = Paint()
      ..color = tinted(kAccent, 0.75)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final (o, r) in [(const Offset(32, 30), 5.0), (const Offset(214, 26), 4.0), (const Offset(222, 70), 3.0)]) {
      c.drawLine(o.translate(-r, 0), o.translate(r, 0), cruz);
      c.drawLine(o.translate(0, -r), o.translate(0, r), cruz);
    }
  }

  void _silla(Canvas c) {
    final r = RRect.fromRectAndRadius(const Rect.fromLTRB(118, 80, 174, 130), const Radius.circular(12));
    _pieza(c, r, _colorSilla);
  }

  void _torso(Canvas c) {
    final bata = Path()
      ..moveTo(119, 128)
      ..lineTo(120, 103)
      ..cubicTo(120, 94, 126, 89, 134, 88)
      ..lineTo(158, 88)
      ..cubicTo(166, 89, 172, 94, 172, 103)
      ..lineTo(173, 128)
      ..close();
    c.drawPath(bata, _relleno(Colors.white));

    // Pijama de debajo, en el pico del cuello.
    final pijama = Path()
      ..moveTo(137, 88)
      ..lineTo(155, 88)
      ..lineTo(146, 101)
      ..close();
    c.drawPath(pijama, _relleno(_pijama));
    c.drawPath(bata, _tinta());

    // Solapas y abertura de la bata.
    final solapas = Path()
      ..moveTo(137, 88)
      ..lineTo(143, 106)
      ..moveTo(155, 88)
      ..lineTo(149, 106)
      ..moveTo(146, 101)
      ..lineTo(146, 128);
    c.drawPath(solapas, _tinta(1.4));

    // Bolsillo con bolígrafo.
    c.drawLine(const Offset(159, 102), const Offset(159, 108), Paint()
      ..color = _coralOscuro
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round);
    final bolsillo = RRect.fromRectAndRadius(const Rect.fromLTRB(155, 106, 166, 115), const Radius.circular(1.5));
    c.drawRRect(bolsillo, _relleno(Colors.white));
    c.drawRRect(bolsillo, _tinta(1.3));

    // Fonendo al cuello: el tubo baja por la izquierda hasta la campana.
    final tubo = Paint()
      ..color = _coralOscuro
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    c.drawPath(
        Path()
          ..moveTo(138, 89)
          ..cubicTo(134, 94, 134, 99, 137.5, 102),
        tubo);
    c.drawPath(
        Path()
          ..moveTo(154, 89)
          ..cubicTo(157, 94, 156, 99, 152, 102),
        tubo);
    c.drawCircle(const Offset(152, 103), 1.6, _relleno(kInk));
    c.drawCircle(const Offset(138, 104.5), 3.2, _relleno(_metal));
    c.drawCircle(const Offset(138, 104.5), 3.2, _tinta(1.3));
  }

  void _cabeza(Canvas c, {required double inclina, required double contento}) {
    // Toda la cabeza va un poco más abajo que su dibujo, para que el cuello no
    // quede largo.
    c.save();
    c.translate(0, 3.5);

    // Cuello, por detrás de la cabeza; acaba justo en el escote de la bata.
    final cuello = RRect.fromRectAndRadius(const Rect.fromLTRB(141, 72, 151, 85), const Radius.circular(3));
    c.drawRRect(cuello, _relleno(_piel));
    c.drawRRect(cuello, _tinta(1.6));

    c.save();
    const pivote = Offset(146, 82);
    c.translate(pivote.dx, pivote.dy);
    c.rotate(inclina);
    c.translate(-pivote.dx, -pivote.dy);

    // Orejas.
    for (final x in [130.8, 161.2]) {
      c.drawCircle(Offset(x, 64), 3.6, _relleno(_piel));
      c.drawCircle(Offset(x, 64), 3.6, _tinta(1.6));
    }

    final cara = Rect.fromCenter(center: const Offset(146, 62), width: 31, height: 33);
    c.drawOval(cara, _relleno(_piel));
    c.drawOval(cara, _tinta());

    // Mofletes.
    final moflete = _relleno(Color.lerp(_piel, kAccent, 0.5 + 0.2 * contento)!);
    c.drawCircle(const Offset(135.8, 70.5), 2.5, moflete);
    c.drawCircle(const Offset(155.2, 70.5), 2.5, moflete);

    // Pelo, con flequillo hacia el lado.
    final pelo = Path()
      ..moveTo(131, 66)
      ..cubicTo(127, 50, 137, 42, 149, 43.5)
      ..cubicTo(161, 45, 166, 54, 161.5, 64)
      ..cubicTo(160, 57, 155, 52.5, 147, 53)
      ..cubicTo(140, 53.5, 135, 58, 133.5, 66)
      ..close();
    c.drawPath(pelo, _relleno(_pelo));
    c.drawPath(pelo, _tinta());

    // Cejas: suben un poco al salir el visto.
    final cejas = Path()
      ..moveTo(136.2, 58.6 - 1.3 * contento)
      ..lineTo(141.4, 57.9 - 1.3 * contento)
      ..moveTo(149.2, 57.9 - 1.3 * contento)
      ..lineTo(154.4, 58.6 - 1.3 * contento);
    c.drawPath(cejas, _tinta(1.4));

    // Ojos: miran a la pantalla (a la izquierda). Parpadea dos veces por vuelta.
    final parpadeo = _parpadeo(1.35) + _parpadeo(3.83);
    for (final x in [138.0, 150.0]) {
      if (parpadeo > 0.5) {
        c.drawLine(Offset(x - 1.6, 65.2), Offset(x + 1.6, 65.2), _tinta(1.4));
      } else {
        c.drawOval(Rect.fromCenter(center: Offset(x, 65.2), width: 2.6, height: 3.2), _relleno(kInk));
      }
    }

    // Gafas.
    final gafas = _tinta(1.3);
    c.drawCircle(const Offset(139.6, 64.8), 4.7, gafas);
    c.drawCircle(const Offset(151.6, 64.8), 4.7, gafas);
    c.drawLine(const Offset(144.3, 64.3), const Offset(146.9, 64.3), gafas);
    c.drawLine(const Offset(134.9, 64.2), const Offset(131.8, 63.2), gafas);
    c.drawLine(const Offset(156.3, 64.2), const Offset(160.3, 63.2), gafas);

    // Nariz.
    c.drawPath(
        Path()
          ..moveTo(145.4, 67.6)
          ..quadraticBezierTo(147.8, 69.9, 145.2, 70.8),
        Paint()
          ..color = _pielSombra
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round);

    // Boca: concentrada mientras escribe, sonrisa abierta con el visto.
    final ancho = 3.4 + 1.2 * contento;
    final boca = Path()
      ..moveTo(145 - ancho, 74.2)
      ..quadraticBezierTo(145, 76.2 + 2.6 * contento, 145 + ancho, 74.2);
    if (contento > 0.05) {
      c.drawPath(Path.from(boca)..close(), _relleno(Color.lerp(_piel, const Color(0xFF9E4A42), contento)!));
    }
    c.drawPath(boca, _tinta(1.4));

    c.restore();
    c.restore();
  }

  /// 1 mientras el ojo está cerrado alrededor del segundo [en].
  double _parpadeo(double en) => (t - en).abs() < 0.07 ? 1 : 0;

  void _mesa(Canvas c) {
    for (final x in [20.0, 212.0]) {
      final pata = RRect.fromRectAndRadius(Rect.fromLTWH(x, 130, 8, 37), const Radius.circular(2));
      c.drawRRect(pata, _relleno(_maderaOscura));
      c.drawRRect(pata, _tinta(1.6));
    }
    _pieza(c, RRect.fromRectAndRadius(const Rect.fromLTRB(8, 124, 232, 133), const Radius.circular(3)), _madera, sombra: 3);
  }

  void _monitor(Canvas c, _Guion g) {
    // Pie.
    final cuello = RRect.fromRectAndRadius(const Rect.fromLTRB(59, 94, 69, 120), const Radius.circular(2));
    c.drawRRect(cuello, _relleno(_metal));
    c.drawRRect(cuello, _tinta(1.5));
    _pieza(c, RRect.fromRectAndRadius(const Rect.fromLTRB(45, 118.5, 83, 124), const Radius.circular(2.5)), _metal, grosor: 1.5);

    // Carcasa y pantalla.
    _pieza(c, RRect.fromRectAndRadius(const Rect.fromLTRB(22, 36, 106, 97), const Radius.circular(7)), _carcasa, sombra: 3);
    final pantalla = RRect.fromRectAndRadius(const Rect.fromLTRB(28, 42, 100, 91), const Radius.circular(3.5));
    c.drawRRect(pantalla, _relleno(Colors.white));

    // Barra de la ventana con sus tres puntos.
    c.save();
    c.clipRRect(pantalla);
    c.drawRect(const Rect.fromLTRB(28, 42, 100, 49.5), _relleno(tinted(kAccent, 0.45)));
    c.restore();
    for (final (i, color) in [(0, kAccent), (1, const Color(0xFFE8C598)), (2, _verde)]) {
      c.drawCircle(Offset(33 + i * 4.6, 45.8), 1.3, _relleno(color));
    }
    c.drawRRect(pantalla, _tinta(1.2));

    // Las líneas que se van escribiendo. Al final de la vuelta se borran.
    final borra = 1 - _avance(t, 5.5, 0.35);
    double finCursor = 34;
    double yCursor = 56;
    for (var i = 0; i < _largos.length; i++) {
      final escrito = g.escrito(i, t);
      final y = 54.0 + i * 8.5;
      if (escrito <= 0) continue;
      final largo = _largos[i] * escrito;
      final color = i == 0 ? kInk : const Color(0xFFB9C3CC);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(34, y, largo, i == 0 ? 4.6 : 3.8), const Radius.circular(2)),
          _relleno(color.withValues(alpha: borra)));
      finCursor = 34 + largo + 1.5;
      yCursor = y;
    }

    // Cursor: fijo mientras escribe, parpadea en las pausas, fuera con el visto.
    final escribiendo = g.todas.any((p) => p.linea >= 0 && (t - p.t).abs() < 0.2);
    final cursorVisible = t < 4.85 && (escribiendo || (t / 0.5).floor().isEven);
    if (cursorVisible) {
      c.drawRect(Rect.fromLTWH(finCursor, yCursor - 0.6, 1.6, 5.4), _relleno(kAccent));
    }

    // Visto verde, con rebote.
    final aparece = _avance(t, 4.85, 0.4);
    final se = 1 - _avance(t, 5.5, 0.3);
    if (aparece > 0 && se > 0) {
      final e = Curves.easeOutBack.transform(aparece) * se;
      c.save();
      c.translate(91, 81);
      c.scale(e);
      c.drawCircle(Offset.zero, 7, _relleno(_verde));
      c.drawCircle(Offset.zero, 7, _tinta(1.5));
      c.drawPath(
          Path()
            ..moveTo(-3.4, 0.2)
            ..lineTo(-0.9, 2.7)
            ..lineTo(3.6, -2.4),
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
      c.restore();
    }
  }

  void _taza(Canvas c) {
    // Vapor: dos volutas que suben y se apagan, cada 2 s.
    for (final (x, desfase) in [(195.0, 0.0), (201.5, 1.0)]) {
      final p = ((t + desfase) / 2) % 1;
      final alfa = math.sin(math.pi * p) * 0.75;
      if (alfa <= 0.01) continue;
      final y = 102 - p * 9;
      c.drawPath(
          Path()
            ..moveTo(x, y)
            ..cubicTo(x + 3, y - 3, x - 3, y - 6, x, y - 9),
          Paint()
            ..color = kMuted.withValues(alpha: alfa)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.7
            ..strokeCap = StrokeCap.round);
    }

    c.drawPath(
        Path()
          ..moveTo(206, 110)
          ..cubicTo(213, 110, 213, 119.5, 206, 119.5),
        _tinta(2.4));
    _pieza(c, RRect.fromRectAndRadius(const Rect.fromLTRB(190, 106, 206, 124), const Radius.circular(3)), kAccent, sombra: 2);
    final cruz = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    c.drawLine(const Offset(195.5, 115), const Offset(200.5, 115), cruz);
    c.drawLine(const Offset(198, 112.5), const Offset(198, 117.5), cruz);
  }

  /// Centro de cada tecla, por filas.
  static final List<List<Offset>> _teclas = [
    [for (var i = 0; i < 8; i++) Offset(126.5 + i * 5.6, 116.4)],
    [for (var i = 0; i < 9; i++) Offset(122.4 + i * 5.9, 119.4)],
  ];

  static const double _reposoIzq = 135;
  static const double _reposoDer = 157;

  void _teclado(Canvas c, _Guion g, double dxIzq, double dxDer) {
    final cara = Path()
      ..moveTo(123, 114)
      ..lineTo(169, 114)
      ..lineTo(175, 121.5)
      ..lineTo(117, 121.5)
      ..close();
    c.drawPath(cara, _relleno(_carcasa));
    final canto = RRect.fromRectAndRadius(const Rect.fromLTRB(117, 121.5, 175, 124.5), const Radius.circular(1));
    c.drawRRect(canto, _relleno(_metal));

    // Tecla encendida: la que acaba de pulsar cada mano.
    final encendidas = <(int, int)>{};
    for (final p in g.todas) {
      if (p.reposo || t < p.t || t > p.t + 0.11) continue;
      final x = (p.mano == 0 ? _reposoIzq : _reposoDer) + p.dx;
      final fila = _teclas[p.fila];
      var mejor = 0;
      for (var i = 1; i < fila.length; i++) {
        if ((fila[i].dx - x).abs() < (fila[mejor].dx - x).abs()) mejor = i;
      }
      encendidas.add((p.fila, mejor));
    }
    for (var f = 0; f < _teclas.length; f++) {
      for (var i = 0; i < _teclas[f].length; i++) {
        final r = RRect.fromRectAndRadius(Rect.fromCenter(center: _teclas[f][i], width: 4.4, height: 2.2), const Radius.circular(0.8));
        c.drawRRect(r, _relleno(encendidas.contains((f, i)) ? kAccent : _metal));
      }
    }
    c.drawPath(cara, _tinta(1.5));
    c.drawRRect(canto, _tinta(1.5));
  }

  void _brazo(Canvas c, {required bool izquierdo, required double alto, required double dx, required double respira}) {
    final s = izquierdo ? -1.0 : 1.0;
    final hombro = Offset(146 + s * 21, 96 - 0.5 * respira);
    final mano = Offset((izquierdo ? _reposoIzq : _reposoDer) + dx, 116.5 - alto);
    final codo = Offset(146 + s * 29 + dx * 0.25, 112 - alto * 0.3);
    final munyeca = mano.translate(-s * 3.5, -0.5);

    final manga = Path()
      ..moveTo(hombro.dx, hombro.dy)
      ..lineTo(codo.dx, codo.dy)
      ..lineTo(munyeca.dx, munyeca.dy);
    c.drawPath(manga, _tinta(10.5));
    c.drawPath(
        manga,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round);

    final palma = RRect.fromRectAndRadius(Rect.fromCenter(center: mano, width: 10, height: 6.6), const Radius.circular(3.3));
    c.drawRRect(palma, _relleno(_piel));
    c.drawRRect(palma, _tinta(1.4));
    // Dedos.
    final dedos = Paint()
      ..color = _pielSombra
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    for (final d in [-2.0, 0.6, 3.2]) {
      c.drawLine(mano.translate(d * s * -1, 1.0), mano.translate(d * s * -1, 3.0), dedos);
    }
  }

  @override
  bool shouldRepaint(covariant PintorDoctor old) => old.t != t || old.fondo != fondo;
}
