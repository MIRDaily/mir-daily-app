import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../tema_seda.dart';
import '../piezas_sobres.dart';

// El sobre semanal de Electros. MAQUETA BLOQUEADA: las preguntas MIR con electro aún no están
// marcadas en la BD, así que el sobre se ve, se toca y responde, pero no se abre.
//
// Es de papel de electrocardiograma (la rejilla milimetrada, en coral) y lo cierra un sello con un
// candado. Su gesto: pasar el dedo a lo largo de la tira de ritmo de abajo, que se va trazando
// detrás del dedo latido a latido (cada QRS, un tic, y el sello late con él). Al soltar, la tira se
// apaga, el sello se sacude y dice que aún no se puede abrir. En reposo, un punto recorre la tira
// de vez en cuando, como en un monitor, para que se vea por dónde se toca.

const List<Color> _papel = [Color(0xFFFFF7F4), Color(0xFFFBEBE6)];
const Color _dentro = Color(0xFFEBD5CD);
const Color _pliegue = Color(0xFF6B3A2E);
const Color _tinta = Color(0xFF3B2A26);

/// La tira de ritmo, en proporción al sobre: de dónde a dónde va y a qué altura.
const double _tiraDesde = 0.1;
const double _tiraHasta = 0.92;
const double _tiraAltura = 0.8;

class PaginaElectrosSeda extends StatefulWidget {
  const PaginaElectrosSeda({super.key});

  @override
  State<PaginaElectrosSeda> createState() => _PaginaElectrosSedaState();
}

class _PaginaElectrosSedaState extends State<PaginaElectrosSeda> with TickerProviderStateMixin {
  /// El barrido del monitor en reposo.
  late final AnimationController _barrido = AnimationController(vsync: this, duration: const Duration(milliseconds: 3800));

  /// La tira trazada que se apaga al soltar.
  late final AnimationController _apagado = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  /// El sello que se sacude (no se abre) y el que late con cada QRS.
  late final AnimationController _sacudida = AnimationController(vsync: this, duration: const Duration(milliseconds: 560));
  late final AnimationController _latido = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));

  /// Hasta dónde se ha trazado (en proporción a la tira) y si el dedo está encima.
  double _hasta = 0;
  bool _trazando = false;
  int _latidos = 0;

  /// Tras intentarlo, el aviso de que aún no se abre; luego vuelve la pista.
  bool _avisado = false;
  Timer? _aviso;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_barrido.isAnimating && !MediaQuery.disableAnimationsOf(context)) _barrido.repeat();
  }

  @override
  void dispose() {
    _aviso?.cancel();
    _barrido.dispose();
    _apagado.dispose();
    _sacudida.dispose();
    _latido.dispose();
    super.dispose();
  }

  double _proporcion(double x, double ancho) {
    final desde = ancho * _tiraDesde;
    final hasta = ancho * _tiraHasta;
    return ((x - desde) / (hasta - desde)).clamp(0.0, 1.0);
  }

  void _empezar(DragStartDetails d, double ancho) {
    _apagado.value = 0;
    _hasta = _proporcion(d.localPosition.dx, ancho);
    _latidos = _qrsHasta(_hasta);
    _trazando = true;
    VibraSeda.tic();
    setState(() {});
  }

  void _mover(DragUpdateDetails d, double ancho) {
    if (!_trazando) return;
    _hasta = math.max(_hasta, _proporcion(d.localPosition.dx, ancho));
    final latidos = _qrsHasta(_hasta);
    if (latidos > _latidos) {
      VibraSeda.tic();
      _latido.forward(from: 0);
    }
    _latidos = latidos;
    setState(() {});
    if (_hasta >= 0.995) _soltar();
  }

  void _soltar() {
    if (!_trazando) return;
    _trazando = false;
    final entera = _hasta >= 0.98;
    entera ? VibraSeda.golpe() : VibraSeda.toque();
    _sacudida.forward(from: 0);
    _apagado.forward(from: 0).whenComplete(() {
      if (mounted && !_trazando) setState(() => _hasta = 0);
    });
    _aviso?.cancel();
    setState(() => _avisado = true);
    _aviso = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) setState(() => _avisado = false);
    });
  }

  void _tocarSello() {
    VibraSeda.toque();
    _sacudida.forward(from: 0);
    _aviso?.cancel();
    setState(() => _avisado = true);
    _aviso = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) setState(() => _avisado = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final tam = tamanoSobre(MediaQuery.sizeOf(context).width);
    return ColoredBox(
      color: kFondoSeda,
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, pad.top + 52, 24, pad.bottom + 112),
        child: Column(children: [
          const Spacer(flex: 3),
          const CabeceraSobre(titulo: 'Electros', pastillas: [
            PastillaSobre(icono: Icons.monitor_heart_outlined, texto: 'Preguntas MIR con ECG'),
            PastillaSobre(icono: Icons.lock_outline_rounded, texto: 'Muy pronto', coral: true),
          ]),
          const Spacer(flex: 2),
          _sobre(tam),
          const SizedBox(height: 26),
          SizedBox(
            height: 44,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: _avisado
                  ? const Text(
                      'Aún no se abre: estamos preparando\nlas preguntas con electro.',
                      key: ValueKey('electros.aviso'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: kAcentoProfundoSeda, fontSize: 14, height: 1.4, fontWeight: FontWeight.w500),
                    )
                  : const Row(key: ValueKey('electros.pista'), mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.swipe_right_alt_rounded, size: 18, color: kGrisSeda),
                      SizedBox(width: 6),
                      Text('Pasa el dedo por la tira', style: TextStyle(color: kGrisSeda, fontSize: 14)),
                    ]),
            ),
          ),
          const Spacer(flex: 4),
        ]),
      ),
    );
  }

  Widget _sobre(Size tam) {
    final w = tam.width;
    final h = tam.height;
    const radioSello = 25.0;
    return GestureDetector(
      key: const ValueKey('electros.sobre'),
      behavior: HitTestBehavior.opaque,
      // Solo en horizontal: arriba y abajo siguen siendo de los sobres; y, por estar dentro, gana a
      // las secciones de los lados.
      onHorizontalDragStart: (d) => _empezar(d, w),
      onHorizontalDragUpdate: (d) => _mover(d, w),
      onHorizontalDragEnd: (_) => _soltar(),
      onHorizontalDragCancel: _soltar,
      child: SizedBox(
        width: w,
        height: h,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: _dentro,
                boxShadow: [
                  BoxShadow(color: _pliegue.withValues(alpha: 0.14), blurRadius: 26, offset: const Offset(0, 14)),
                  BoxShadow(color: _pliegue.withValues(alpha: 0.08), blurRadius: 4, offset: const Offset(0, 2)),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: PintorBolsillo(
                papel: _papel,
                sombraPliegue: _pliegue,
                encima: (canvas, size) => _pintarPapelDeElectro(canvas, size, DefaultTextStyle.of(context).style.fontFamily),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: PintorSolapa(papel: _papel, dentro: _dentro, sombraPliegue: _pliegue, vuelta: 0, encima: _rejilla),
            ),
          ),
          // La tira: lo trazado por el dedo, o el barrido del monitor en reposo.
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: Listenable.merge([_barrido, _apagado]),
                builder: (context, _) => CustomPaint(
                  painter: _PintorTira(
                    hasta: _hasta,
                    trazando: _trazando,
                    apagado: _apagado.value,
                    barrido: _trazando || _hasta > 0 ? null : _barrido.value,
                  ),
                ),
              ),
            ),
          ),
          // El sello con el candado, en la punta de la solapa.
          Positioned(
            left: w / 2 - radioSello,
            top: h * puntaSolapa - radioSello * 1.1,
            child: GestureDetector(
              key: const ValueKey('electros.sello'),
              onTap: _tocarSello,
              child: AnimatedBuilder(
                animation: Listenable.merge([_sacudida, _latido]),
                builder: (context, hijo) {
                  final s = _sacudida.value;
                  final giro = math.sin(s * math.pi * 6) * 0.22 * (1 - s);
                  final late = 1 + 0.12 * math.sin(math.pi * _latido.value);
                  return Transform.rotate(angle: giro, child: Transform.scale(scale: late, child: hijo));
                },
                child: const _Sello(radio: radioSello),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  /// Cuántos QRS quedan antes de [hasta].
  static int _qrsHasta(double hasta) {
    var n = 0;
    for (final r in _picosR) {
      if (r <= hasta) n++;
    }
    return n;
  }
}

/// La rejilla del papel de electro: un milímetro fino y cada cinco, más marcado.
void _rejilla(Canvas canvas, Size s) {
  const mm = 6.0;
  final fina = Paint()
    ..color = kAcentoSeda.withValues(alpha: 0.16)
    ..strokeWidth = 0.6;
  final gruesa = Paint()
    ..color = kAcentoOscuroSeda.withValues(alpha: 0.3)
    ..strokeWidth = 1;
  for (var i = 0; i * mm <= s.width; i++) {
    canvas.drawLine(Offset(i * mm, 0), Offset(i * mm, s.height), i % 5 == 0 ? gruesa : fina);
  }
  for (var i = 0; i * mm <= s.height; i++) {
    canvas.drawLine(Offset(0, i * mm), Offset(s.width, i * mm), i % 5 == 0 ? gruesa : fina);
  }
}

/// El bolsillo: la rejilla, la derivación al principio de la tira y la calibración al final.
void _pintarPapelDeElectro(Canvas canvas, Size s, String? letra) {
  _rejilla(canvas, s);
  final y = s.height * _tiraAltura;
  final rotulo = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(text: 'II', style: TextStyle(color: _tinta, fontSize: 10, fontWeight: FontWeight.w700, fontFamily: letra)),
  )..layout();
  rotulo.paint(canvas, Offset(s.width * 0.035, y - 22));
  final calibracion = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(text: '25 mm/s · 10 mm/mV', style: TextStyle(color: const Color(0x993B2A26), fontSize: 8, fontFamily: letra)),
  )..layout();
  calibracion.paint(canvas, Offset(s.width * 0.96 - calibracion.width, s.height - calibracion.height - 6));
  // La línea de base, punteada, por donde irá el trazo.
  final base = Paint()
    ..color = _tinta.withValues(alpha: 0.18)
    ..strokeWidth = 1;
  for (var x = s.width * _tiraDesde; x < s.width * _tiraHasta; x += 6) {
    canvas.drawLine(Offset(x, y), Offset(x + 3, y), base);
  }
}

/// Cuántos latidos caben en la tira.
const int _latidosEnTira = 4;

/// Dónde cae cada QRS (en proporción a la tira).
final List<double> _picosR = [for (var k = 0; k < _latidosEnTira; k++) (k + 0.355) / _latidosEnTira];

/// Un latido sinusal con gaussianas (P, Q, R, S y T), para [t] de 0 a 1 dentro del latido.
double _latidoSinusal(double t) {
  double g(double mu, double sigma, double a) => a * math.exp(-((t - mu) * (t - mu)) / (2 * sigma * sigma));
  return g(0.18, 0.025, 0.12) + g(0.33, 0.008, -0.12) + g(0.355, 0.010, 1.0) + g(0.38, 0.009, -0.28) + g(0.62, 0.045, 0.28);
}

class _PintorTira extends CustomPainter {
  _PintorTira({required this.hasta, required this.trazando, required this.apagado, required this.barrido});

  final double hasta;
  final bool trazando;
  final double apagado;

  /// En reposo, la fase del barrido (null si se está trazando o apagando).
  final double? barrido;

  @override
  void paint(Canvas canvas, Size size) {
    final x0 = size.width * _tiraDesde;
    final x1 = size.width * _tiraHasta;
    final base = size.height * _tiraAltura;
    final alto = size.height * 0.2;
    Offset punto(double p) {
      final latido = (p * _latidosEnTira) % 1.0;
      return Offset(x0 + (x1 - x0) * p, base - _latidoSinusal(latido) * alto);
    }

    Path camino(double desde, double hasta) {
      final c = Path();
      const pasos = 360;
      final a = (desde * pasos).floor();
      final b = (hasta * pasos).ceil();
      for (var i = a; i <= b; i++) {
        final o = punto((i / pasos).clamp(desde, hasta));
        i == a ? c.moveTo(o.dx, o.dy) : c.lineTo(o.dx, o.dy);
      }
      return c;
    }

    final barrido = this.barrido;
    if (barrido != null) {
      // El punto del monitor recorre la tira en el primer 70 % del ciclo; luego, pausa.
      if (barrido > 0.7) return;
      final p = barrido / 0.7;
      const cola = 0.16;
      final desde = math.max(0.0, p - cola);
      final metrica = camino(desde, p).computeMetrics();
      for (final m in metrica) {
        // La cola, más tenue cuanto más atrás.
        const trozos = 12;
        for (var k = 0; k < trozos; k++) {
          final a = m.length * k / trozos;
          final b = m.length * (k + 1) / trozos;
          canvas.drawPath(
            m.extractPath(a, b),
            Paint()
              ..color = kAcentoProfundoSeda.withValues(alpha: 0.5 * (k + 1) / trozos)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.8
              ..strokeCap = StrokeCap.round,
          );
        }
      }
      final cabeza = punto(p);
      canvas.drawCircle(cabeza, 6, Paint()..color = kAcentoSeda.withValues(alpha: 0.3));
      canvas.drawCircle(cabeza, 2.6, Paint()..color = kAcentoProfundoSeda);
      return;
    }

    if (hasta <= 0) return;
    final opacidad = (1 - apagado).clamp(0.0, 1.0);
    final trazo = camino(0, hasta);
    canvas.drawPath(
      trazo,
      Paint()
        ..color = kAcentoSeda.withValues(alpha: 0.4 * opacidad)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      trazo,
      Paint()
        ..color = _tinta.withValues(alpha: 0.9 * opacidad)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    if (trazando) {
      final cabeza = punto(hasta);
      canvas.drawCircle(cabeza, 8, Paint()..color = kAcentoSeda.withValues(alpha: 0.35));
      canvas.drawCircle(cabeza, 3.4, Paint()..color = kAcentoProfundoSeda);
    }
  }

  @override
  bool shouldRepaint(_PintorTira old) =>
      old.hasta != hasta || old.trazando != trazando || old.apagado != apagado || old.barrido != barrido;
}

/// El sello: coral, con un aro por dentro y el candado.
class _Sello extends StatelessWidget {
  const _Sello({required this.radio});

  final double radio;

  @override
  Widget build(BuildContext context) => Container(
        width: radio * 2,
        height: radio * 2,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: kDegradadoCoral,
          boxShadow: [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.45), blurRadius: 12, offset: const Offset(0, 5))],
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.2),
            ),
            child: const Icon(Icons.lock_rounded, color: Colors.white, size: 20),
          ),
        ),
      );
}
