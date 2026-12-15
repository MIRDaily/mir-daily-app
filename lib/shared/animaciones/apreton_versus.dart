/* ════════════════════════════════════════════════════════════════════════
   El apretón épico: dos médicos se agarran la mano en alto, brazo contra
   brazo, como en el saludo de película que todo el mundo conoce. Para Versus.

   ESTILO PLANO DE DIVULGACIÓN, no el sticker del resto de la app: sin bordes
   de tinta, fondo azul noche, formas redondas y sombreado a dos tonos (la luz
   sale del choque de manos del centro, así que cada figura tiene el lado de
   dentro iluminado y el de fuera en sombra).

   EL BUCLE DURA 4 SEGUNDOS y vuelve a la misma postura en la que empieza:

     0,00 – 0,55 s  los dos echan el brazo atrás (anticipación)
     0,55 – 0,75 s  lanzan la mano
     0,75 s         choque: onda, chispas, sacudida y fogonazo
     0,75 – 3,30 s  pulso: tiemblan, el agarre se va a un lado y al otro, los
                    bíceps se hinchan, aprietan los dientes y les cae una gota
     3,30 – 4,00 s  sueltan y vuelven atrás

   Los brazos se colocan por cinemática inversa (hombro fijo, mano donde toca),
   así el codo cae siempre donde debe aunque la mano tiemble.

   El dibujo vive en una caja de 260 × 170; el pintor la escala a lo que le den.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

const Duration kDuracionApreton = Duration(milliseconds: 4000);
const double _vuelta = 4.0;

/// Fotograma quieto si el sistema pide no animar: en pleno pulso.
const double kFotogramaQuietoApreton = 2.0;

class ApretonVersus extends StatefulWidget {
  final double velocidad;
  const ApretonVersus({super.key, this.velocidad = 1});

  @override
  State<ApretonVersus> createState() => _ApretonVersusState();
}

class _ApretonVersusState extends State<ApretonVersus> with SingleTickerProviderStateMixin {
  late final AnimationController _reloj = AnimationController(vsync: this, duration: _duracion());

  Duration _duracion() => kDuracionApreton * (1 / widget.velocidad);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _reloj.stop();
      _reloj.value = kFotogramaQuietoApreton / _vuelta;
    } else if (!_reloj.isAnimating) {
      _reloj.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant ApretonVersus old) {
    super.didUpdateWidget(old);
    if (old.velocidad != widget.velocidad) {
      _reloj.duration = _duracion();
      if (_reloj.isAnimating) _reloj.repeat();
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
      label: 'Dos médicos se dan un apretón de manos épico',
      child: AspectRatio(
        aspectRatio: 260 / 170,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _reloj,
            builder: (context, _) => CustomPaint(painter: PintorApreton(_reloj.value * _vuelta)),
          ),
        ),
      ),
    );
  }
}

/// Un fotograma suelto, en el segundo [t] del bucle. Para capturas y pruebas.
class ApretonVersusFotograma extends StatelessWidget {
  final double t;
  const ApretonVersusFotograma({super.key, required this.t});

  @override
  Widget build(BuildContext context) =>
      AspectRatio(aspectRatio: 260 / 170, child: CustomPaint(painter: PintorApreton(t % _vuelta)));
}

// ---- Paleta ------------------------------------------------------------------------------------------

const Color _cieloArriba = Color(0xFF141A48);
const Color _cieloAbajo = Color(0xFF2E2468);
const Color _loma1 = Color(0xFF232A66);
const Color _loma2 = Color(0xFF2A2163);
const Color _estrella = Color(0xFFB4BEFF);
const Color _calido = Color(0xFFFFC65C);
const Color _chispa = Color(0xFFFFE7A6);

const Color _bata = Color(0xFFF2F5FF);
const Color _bataSombra = Color(0xFFBEC6E8);
const Color _tubo = Color(0xFF283062);
const Color _campana = Color(0xFFD7DDF3);
const Color _boca = Color(0xFF3A1A2C);
const Color _pupila = Color(0xFF1B1F3B);
const Color _gota = Color(0xFF8FD3FF);

/// Lo que cambia de un médico a otro.
class _Aspecto {
  final Color equipo;
  final Color equipoSombra;
  final Color piel;
  final Color pielSombra;
  final Color pielLuz;
  final Color pelo;
  final bool barba;
  const _Aspecto({
    required this.equipo,
    required this.equipoSombra,
    required this.piel,
    required this.pielSombra,
    required this.pielLuz,
    required this.pelo,
    this.barba = false,
  });
}

const _izquierdo = _Aspecto(
  equipo: Color(0xFFFF6F61),
  equipoSombra: Color(0xFFD24E46),
  piel: Color(0xFFF7C59F),
  pielSombra: Color(0xFFDB9E78),
  pielLuz: Color(0xFFFFDDBF),
  pelo: Color(0xFF3B2A22),
);

const _derecho = _Aspecto(
  equipo: Color(0xFF2EC4B6),
  equipoSombra: Color(0xFF1E978C),
  piel: Color(0xFF9F6646),
  pielSombra: Color(0xFF7C4B31),
  pielLuz: Color(0xFFBE8661),
  pelo: Color(0xFF221815),
  barba: true,
);

// ---- Utilidades -------------------------------------------------------------------------------------

double _avance(double t, double desde, double dur) => ((t - desde) / dur).clamp(0.0, 1.0);
double _suave(double x) => x * x * (3 - 2 * x);

double _ruido(int semilla) {
  final x = math.sin(semilla * 12.9898 + 78.233) * 43758.5453;
  return x - x.floorToDouble();
}

/// Cápsula de [a] (radio [ra]) a [b] (radio [rb]).
Path _capsula(Offset a, Offset b, double ra, double rb) {
  final d = b - a;
  final largo = d.distance;
  // Unión de verdad: con piezas sueltas en un mismo Path, un sentido de giro
  // distinto deja agujeros donde se solapan.
  final extremos = Path.combine(PathOperation.union, Path()..addOval(Rect.fromCircle(center: a, radius: ra)),
      Path()..addOval(Rect.fromCircle(center: b, radius: rb)));
  if (largo <= 0.01) return extremos;
  final u = d / largo;
  final n = Offset(-u.dy, u.dx);
  final cuerpo = Path()
    ..moveTo(a.dx + n.dx * ra, a.dy + n.dy * ra)
    ..lineTo(b.dx + n.dx * rb, b.dy + n.dy * rb)
    ..lineTo(b.dx - n.dx * rb, b.dy - n.dy * rb)
    ..lineTo(a.dx - n.dx * ra, a.dy - n.dy * ra)
    ..close();
  return Path.combine(PathOperation.union, cuerpo, extremos);
}

/// Una forma a dos tonos: la sombra entera y, encima, la parte iluminada
/// recortada a la silueta y corrida hacia la luz.
void _dosTonos(Canvas c, Path forma, Color base, Color sombra, Offset haciaLaLuz) {
  c.drawPath(forma, Paint()..color = sombra);
  c.save();
  c.clipPath(forma);
  c.drawPath(forma.shift(haciaLaLuz), Paint()..color = base);
  c.restore();
}

/// Codo por cinemática inversa de dos huesos; el codo cae hacia abajo.
Offset _codo(Offset hombro, Offset mano, double l1, double l2) {
  final d = (mano - hombro).distance.clamp((l1 - l2).abs() + 0.1, l1 + l2 - 0.1);
  final cosA = ((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)).clamp(-1.0, 1.0);
  final a = math.acos(cosA);
  final theta = math.atan2(mano.dy - hombro.dy, mano.dx - hombro.dx);
  return hombro + Offset(math.cos(theta + a), math.sin(theta + a)) * l1;
}

// ---- El pintor --------------------------------------------------------------------------------------

class PintorApreton extends CustomPainter {
  /// Segundo del bucle, de 0 a 4.
  final double t;
  const PintorApreton(this.t);

  static const Size base = Size(260, 170);
  static const Offset _centro = Offset(130, 66);
  static const double _choque = 0.75;
  static const double _suelta = 3.3;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / base.width, size.height / base.height);
    canvas.save();
    canvas.translate((size.width - base.width * k) / 2, (size.height - base.height * k) / 2);
    canvas.scale(k);
    canvas.clipRect(Offset.zero & base);
    _pintar(canvas);
    canvas.restore();
  }

  // -- El guion --

  /// 0 sin tensión, 1 en pleno pulso.
  double get _tension => _suave(_avance(t, _choque, 0.3)) * (1 - _suave(_avance(t, _suelta, 0.35)));

  /// 0 echados atrás, 1 inclinados hacia el otro.
  double get _postura => _suave(_avance(t, 0.5, 0.3)) * (1 - _suave(_avance(t, _suelta, 0.6)));

  bool get _agarrados => t >= _choque && t < _suelta;

  /// Dónde está la mano izquierda (la derecha es su espejo, más 12 de ancho).
  Offset _manoIzquierda() {
    const atras = Offset(100, 98);
    const cogeImpulso = Offset(93, 103);
    const agarre = Offset(124, 66);

    Offset enPulso(double tt) {
      final f = ((tt - _choque) / (_suelta - _choque)).clamp(0.0, 1.0);
      final envolvente = math.sin(math.pi * f);
      final deriva = 5 * math.sin(2 * math.pi * f) * envolvente;
      final empuje = -2.5 * envolvente;
      final tiembla = envolvente * _avance(tt, 1.0, 0.4);
      // Rebote del choque.
      final rebote = 3 * math.sin(math.pi * _avance(tt, _choque, 0.18)) * (tt < _choque + 0.18 ? 1 : 0);
      return agarre +
          Offset(deriva + 0.8 * tiembla * math.sin(tt * 2 * math.pi * 13),
              empuje + rebote + 0.7 * tiembla * math.sin(tt * 2 * math.pi * 17 + 1));
    }

    if (t < 0.55) {
      return Offset.lerp(atras, cogeImpulso, Curves.easeOut.transform(_avance(t, 0, 0.55)))!;
    }
    if (t < _choque) {
      return Offset.lerp(cogeImpulso, agarre, Curves.easeInCubic.transform(_avance(t, 0.55, 0.2)))!;
    }
    if (t < _suelta) return enPulso(t);
    return Offset.lerp(enPulso(_suelta), atras, Curves.easeInOut.transform(_avance(t, _suelta, 0.7)))!;
  }

  void _pintar(Canvas c) {
    _fondo(c);

    // Sacudida del choque.
    final sacude = t >= _choque && t < _choque + 0.3;
    c.save();
    if (sacude) {
      final f = 1 - (t - _choque) / 0.3;
      final amp = 3 * f * f;
      c.translate(amp * math.sin(t * 120), amp * math.cos(t * 95));
    }

    final manoIzq = _manoIzquierda();
    // La derecha: agarradas, va pegada a la izquierda y se mueven juntas; sueltas, es su espejo. En el
    // choque y al soltar las dos fórmulas dan lo mismo, así que no salta.
    final manoDer = _agarrados ? manoIzq.translate(12, 0) : Offset(base.width - manoIzq.dx, manoIzq.dy);

    _doctor(c, _izquierdo, mano: manoIzq, retraso: 0);

    c.save();
    c.translate(base.width, 0);
    c.scale(-1, 1);
    _doctor(c, _derecho, mano: Offset(base.width - manoDer.dx, manoDer.dy), retraso: 0.6);
    c.restore();

    _manos(c, manoIzq, manoDer);
    _choqueEfectos(c);
    c.restore();
  }

  // -- Fondo --

  void _fondo(Canvas c) {
    final cielo = Paint()
      ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, 170), [_cieloArriba, _cieloAbajo]);
    c.drawRect(Offset.zero & base, cielo);

    // Estrellas que titilan (ciclo de 2 s, dos por vuelta).
    for (var i = 0; i < 26; i++) {
      final x = _ruido(i * 3 + 1) * 260;
      final y = _ruido(i * 5 + 2) * 120;
      final r = 0.5 + _ruido(i * 7 + 3) * 1.0;
      final fase = _ruido(i * 11 + 4);
      final brillo = 0.25 + 0.6 * math.pow(math.sin(math.pi * (t / 2 + fase)), 2);
      c.drawCircle(Offset(x, y), r, Paint()..color = _estrella.withValues(alpha: brillo.toDouble()));
    }

    // Lomas al fondo, para dar profundidad.
    c.drawCircle(const Offset(30, 210), 95, Paint()..color = _loma1);
    c.drawCircle(const Offset(232, 205), 85, Paint()..color = _loma2);

    // Resplandor del choque: siempre algo, más en el pulso y un fogonazo al chocar.
    final fogonazo = t >= _choque ? 0.7 * math.exp(-(t - _choque) * 7) : 0.0;
    final intensidad = (0.18 + 0.32 * _tension + fogonazo).clamp(0.0, 1.0);
    final radio = 62 + 14 * _tension + 30 * fogonazo;
    c.drawCircle(
        _centro,
        radio,
        Paint()
          ..shader = ui.Gradient.radial(_centro, radio, [
            _calido.withValues(alpha: intensidad),
            _calido.withValues(alpha: intensidad * 0.35),
            _calido.withValues(alpha: 0),
          ], [
            0,
            0.4,
            1
          ]));
  }

  // -- Un médico, mirando a la derecha. El de la derecha se pinta en espejo. --

  void _doctor(Canvas c, _Aspecto a, {required Offset mano, required double retraso}) {
    final inclina = -2.0 + 5.0 * _postura;
    const luz = Offset(5, -3);

    c.save();
    c.translate(inclina, 0);

    // Torso con la bata.
    final torso = Path()
      ..moveTo(8, 180)
      ..lineTo(11, 126)
      ..cubicTo(11, 107, 25, 98, 43, 98)
      ..lineTo(59, 98)
      ..cubicTo(75, 98, 87, 109, 87, 126)
      ..lineTo(90, 180)
      ..close();
    _dosTonos(c, torso, _bata, _bataSombra, const Offset(7, -3));

    // Pijama en el pico del cuello y solapas.
    c.drawPath(
        Path()
          ..moveTo(38, 98)
          ..lineTo(63, 98)
          ..lineTo(51, 119)
          ..close(),
        Paint()..color = a.equipo);
    final solapa = Paint()
      ..color = _bataSombra
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    c.drawLine(const Offset(37, 99), const Offset(51, 126), solapa);
    c.drawLine(const Offset(64, 99), const Offset(51, 126), solapa);
    c.drawLine(const Offset(51, 126), const Offset(51, 180), solapa);

    // Fonendo.
    c.drawPath(
        Path()
          ..moveTo(39, 100)
          ..cubicTo(31, 110, 31, 122, 37, 130),
        Paint()
          ..color = _tubo
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round);
    c.drawCircle(const Offset(38, 133), 4.6, Paint()..color = _campana);
    c.drawCircle(const Offset(39.2, 132), 2.6, Paint()..color = Colors.white);

    _cabeza(c, a, retraso: retraso);
    c.restore();

    _brazo(c, a, hombro: Offset(70 + inclina, 111), mano: mano, luz: luz);
  }

  void _cabeza(Canvas c, _Aspecto a, {required double retraso}) {
    final tension = _tension;
    c.save();
    // Se echa atrás al coger impulso y se inclina hacia el rival en el pulso.
    const pivote = Offset(48, 96);
    c.translate(pivote.dx, pivote.dy);
    c.rotate(-0.07 + 0.13 * _postura);
    c.translate(-pivote.dx, -pivote.dy);

    // Oreja (lado de fuera, en sombra).
    c.drawCircle(const Offset(28.5, 72), 5.5, Paint()..color = a.pielSombra);

    // Cabeza a dos tonos.
    final cabeza = Path()..addOval(Rect.fromCircle(center: const Offset(48, 68), radius: 21));
    _dosTonos(c, cabeza, a.piel, a.pielSombra, const Offset(4, -2.5));

    // Barba corta, recortada a la cara.
    if (a.barba) {
      c.save();
      c.clipPath(cabeza);
      c.drawPath(
          Path()
            ..moveTo(26, 74)
            ..quadraticBezierTo(34, 80, 52, 76)
            ..quadraticBezierTo(64, 73, 72, 70)
            ..lineTo(72, 95)
            ..lineTo(26, 95)
            ..close(),
          Paint()..color = a.pelo);
      c.restore();
    }

    // Gorro de quirófano del color del equipo, con las cintas atrás.
    final gorro = Path()
      ..moveTo(26, 66)
      ..cubicTo(25, 47, 38, 41.5, 49, 41.5)
      ..cubicTo(62, 41.5, 71, 50, 70.2, 63)
      ..quadraticBezierTo(48, 55, 26, 66)
      ..close();
    _dosTonos(c, gorro, a.equipo, a.equipoSombra, const Offset(3, -2));
    final cinta = Paint()..color = a.equipoSombra;
    c.drawPath(
        Path()
          ..moveTo(28, 60)
          ..lineTo(19, 57)
          ..lineTo(21, 64)
          ..close(),
        cinta);
    c.drawPath(
        Path()
          ..moveTo(28, 62)
          ..lineTo(20, 68)
          ..lineTo(26.5, 69)
          ..close(),
        cinta);

    // Ojos: se entornan con el esfuerzo y miran al rival.
    final cierra = 1 - 0.4 * tension;
    for (final (centro, ancho, alto, rp) in [
      (const Offset(55, 69.5), 8.0, 9.0, 2.4),
      (const Offset(65.5, 68.5), 6.0, 8.0, 2.0),
    ]) {
      final ojo = Rect.fromCenter(center: centro.translate(0, (1 - cierra) * alto * 0.3), width: ancho, height: alto * cierra);
      c.drawOval(ojo, Paint()..color = Colors.white);
      c.save();
      c.clipRect(ojo.inflate(0.01));
      c.drawCircle(centro.translate(ancho * 0.18, 0.6), rp, Paint()..color = _pupila);
      c.restore();
    }

    // Cejas: más fruncidas cuanto más aprieta.
    final ceja = Paint()
      ..color = a.pelo
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final frunce = 1.5 + 2.5 * tension;
    c.drawLine(Offset(49.5, 62.5 - frunce * 0.3), Offset(59, 62.5 + frunce * 0.5), ceja);
    c.drawLine(Offset(62, 62.5 + frunce * 0.3), Offset(68.5, 62 + frunce * 0.6), ceja..strokeWidth = 2.6);

    // Boca: media sonrisa chulesca; en el pulso, dientes apretados.
    if (tension > 0.35) {
      final boca = RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(61, 80.5), width: 13, height: 6.5), const Radius.circular(3));
      c.drawRRect(boca, Paint()..color = _boca);
      c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(61, 80.3), width: 11, height: 3.6), const Radius.circular(1.6)),
          Paint()..color = Colors.white);
      final raya = Paint()
        ..color = const Color(0xFFD3D6E6)
        ..strokeWidth = 0.7;
      c.drawLine(const Offset(55.5, 80.3), const Offset(66.5, 80.3), raya);
      for (final x in [58.0, 61.0, 64.0]) {
        c.drawLine(Offset(x, 78.6), Offset(x, 82), raya);
      }
    } else {
      c.drawPath(
          Path()
            ..moveTo(55, 79.5)
            ..quadraticBezierTo(61, 82.5, 66.5, 77.8),
          Paint()
            ..color = _boca
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.3
            ..strokeCap = StrokeCap.round);
    }

    // Gota de sudor por la sien.
    final g = _avance(t, 1.5 + retraso, 1.0);
    if (g > 0 && g < 1) {
      final alfa = math.sin(math.pi * g).clamp(0.0, 1.0);
      final p = Offset.lerp(const Offset(31, 58), const Offset(28, 80), Curves.easeIn.transform(g))!;
      final gota = Path()
        ..moveTo(p.dx, p.dy - 5.5)
        ..quadraticBezierTo(p.dx + 3.6, p.dy - 0.5, p.dx, p.dy + 2.6)
        ..quadraticBezierTo(p.dx - 3.6, p.dy - 0.5, p.dx, p.dy - 5.5)
        ..close();
      c.drawPath(gota, Paint()..color = _gota.withValues(alpha: alfa));
      c.drawCircle(p.translate(-0.9, -0.6), 0.9, Paint()..color = Colors.white.withValues(alpha: alfa));
    }

    c.restore();
  }

  void _brazo(Canvas c, _Aspecto a, {required Offset hombro, required Offset mano, required Offset luz}) {
    const l1 = 40.0;
    const l2 = 46.0;
    final codo = _codo(hombro, mano, l1, l2);
    final haciaCodo = (codo - hombro) / (codo - hombro).distance;
    final muneca = mano - (mano - codo) / (mano - codo).distance * 5;
    final tension = _tension + 0.06 * math.sin(2 * math.pi * t * 3) * _tension;
    const haciaLuz = Offset(1.4, -1.6);

    // Brazo y antebrazo en UNA sola forma: a dos tonos por separado, la sombra
    // del brazo dibujaba un aro encima del codo.
    final brazo = Path.combine(PathOperation.union, _capsula(codo, muneca, 9.6, 7.6), _capsula(hombro, codo, 11.5, 9.6));
    _dosTonos(c, brazo, a.piel, a.pielSombra, haciaLuz);

    // Bíceps: hacia arriba, el lado contrario al pliegue del codo.
    var normal = Offset(-haciaCodo.dy, haciaCodo.dx);
    if (normal.dy > 0) normal = -normal;
    final mitad = Offset.lerp(hombro, codo, 0.58)!;
    final centroBiceps = mitad + normal * (4.5 + 4.5 * tension);
    final angulo = math.atan2(haciaCodo.dy, haciaCodo.dx);
    final biceps = (Path()..addOval(Rect.fromCenter(center: Offset.zero, width: 24 + 6 * tension, height: 13 + 9 * tension)))
        .transform((Matrix4.translationValues(centroBiceps.dx, centroBiceps.dy, 0)..rotateZ(angulo)).storage);
    _dosTonos(c, biceps, a.piel, a.pielSombra, haciaLuz * 1.2);

    // Brillo y venas cuando aprieta.
    if (tension > 0.3) {
      final brillo = centroBiceps + normal * (2.5 + 2 * tension) + haciaCodo * -2;
      c.save();
      c.translate(brillo.dx, brillo.dy);
      c.rotate(angulo);
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: 8, height: 2.6),
          Paint()..color = a.pielLuz.withValues(alpha: ((tension - 0.3) / 0.7).clamp(0.0, 1.0)));
      c.restore();
    }
    if (tension > 0.5) {
      final alfa = ((tension - 0.5) * 2).clamp(0.0, 1.0);
      final vena = Path()
        ..moveTo(centroBiceps.dx - haciaCodo.dx * 6, centroBiceps.dy - haciaCodo.dy * 6)
        ..relativeLineTo(haciaCodo.dx * 4 + normal.dx * 1.5, haciaCodo.dy * 4 + normal.dy * 1.5)
        ..relativeLineTo(haciaCodo.dx * 4 - normal.dx * 2, haciaCodo.dy * 4 - normal.dy * 2)
        ..relativeLineTo(haciaCodo.dx * 4 + normal.dx * 1, haciaCodo.dy * 4 + normal.dy * 1);
      c.drawPath(
          vena,
          Paint()
            ..color = a.pielSombra.withValues(alpha: alfa)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    }

    // Manga de la bata, remangada: un tramo corto con el doblez marcado.
    final finManga = hombro + haciaCodo * 11;
    final perpendicular = Offset(-haciaCodo.dy, haciaCodo.dx);
    _dosTonos(c, _capsula(hombro - haciaCodo * 3, finManga, 12.5, 12.5), _bata, _bataSombra, luz * 0.6);
    c.drawLine(
        finManga + perpendicular * 11,
        finManga - perpendicular * 11,
        Paint()
          ..color = _bataSombra
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round);
  }

  // -- Las manos, encima de todo: puños que se agarran --

  void _manos(Canvas c, Offset izq, Offset der) {
    void puno(Offset centro, _Aspecto a, Offset haciaLuz) {
      final r = RRect.fromRectAndRadius(Rect.fromCenter(center: centro, width: 18.5, height: 16.5), const Radius.circular(7));
      _dosTonos(c, Path()..addRRect(r), a.piel, a.pielSombra, haciaLuz);
    }

    puno(izq, _izquierdo, const Offset(1.4, -1.6));
    puno(der, _derecho, const Offset(-1.4, -1.6));

    if (!_agarrados) return;
    // Dedos del de la izquierda sobre el dorso de la mano del de la derecha.
    for (var i = 0; i < 4; i++) {
      final dedo = RRect.fromRectAndRadius(Rect.fromLTWH(der.dx - 5.5, izq.dy - 6.8 + i * 3.6, 10, 3.6), const Radius.circular(1.8));
      c.drawRRect(dedo.inflate(0.5), Paint()..color = _izquierdo.pielSombra);
      c.drawRRect(dedo, Paint()..color = _izquierdo.piel);
    }
    // Pulgar del de la derecha por encima del puño del de la izquierda.
    final pulgar = _capsula(Offset(der.dx - 1, der.dy - 7.5), Offset(izq.dx - 3.5, izq.dy - 6.5), 3.3, 2.9);
    c.drawPath(_capsula(Offset(der.dx - 1, der.dy - 7.3), Offset(izq.dx - 3.5, izq.dy - 6.1), 3.6, 3.2), Paint()..color = _derecho.pielSombra);
    c.drawPath(pulgar, Paint()..color = _derecho.piel);
  }

  // -- Onda, chispas y destellos del choque --

  void _choqueEfectos(Canvas c) {
    final e = _avance(t, _choque, 0.45);
    if (e <= 0 || e >= 1) return;
    final sale = Curves.easeOutCubic.transform(e);

    c.drawCircle(
        _centro,
        8 + 46 * sale,
        Paint()
          ..color = _chispa.withValues(alpha: 1 - e)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * (1 - e) + 0.5);

    final chispa = Paint()
      ..color = _chispa.withValues(alpha: 1 - e)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 10; i++) {
      final ang = i * 2 * math.pi / 10 + _ruido(i + 40) * 0.4;
      final dir = Offset(math.cos(ang), math.sin(ang));
      final r0 = 12 + 34 * sale;
      final largo = 7 * (1 - e) + 1;
      c.drawLine(_centro + dir * r0, _centro + dir * (r0 + largo), chispa);
    }
  }

  @override
  bool shouldRepaint(covariant PintorApreton old) => old.t != t;
}
