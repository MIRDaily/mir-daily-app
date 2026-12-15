/* ════════════════════════════════════════════════════════════════════════
   La hoja de respuestas del MIR rellenándose, en bucle: la carga del
   simulacro.

   Una pila de hojas de examen y un lápiz que marca una burbuja por fila. Al
   acabar la quinta, la hoja sale volando como si se entregara y la pila sube
   un puesto: arriba queda otra hoja en blanco, igual que la del principio, y
   por eso el bucle no salta.

   EL BUCLE DURA 4 SEGUNDOS:

     0,10 – 3,20 s  cinco filas: el lápiz viaja 0,28 s y raya 0,34 s en cada una
     3,20 – 3,95 s  el lápiz se levanta y vuelve a la primera fila
     3,30 – 3,80 s  la hoja rellena sale volando hacia la derecha
     3,40 – 3,90 s  la pila sube un puesto y asoma una hoja nueva por debajo

   Desde el primer fotograma se entiende qué es (una hoja y un lápiz), que es
   lo que cuenta en una carga que a veces dura medio segundo.

   LA SALIDA (parámetro `salida`, de 0 a 1) prepara el paso a la primera
   pregunta: con el bucle parado en un segundo cualquiera, el lápiz se va
   volando, la pila y el círculo se apagan y la hoja de arriba se endereza y
   se alza un poco, centrada ([rectHojaAlzada]). Ahí la recoge `MorphHoja`
   (morph_hoja.dart), que la convierte en la pantalla de la pregunta. Solo
   vale con el bucle antes de [kHojaSalidaHasta], cuando la hoja de arriba aún
   no se está entregando. La usa `EntradaSimulacro`.

   Todo con CustomPainter, con el borde de tinta y la sombra dura del kit
   sticker. El dibujo vive en una caja de 240 × 170; el pintor la escala a lo
   que le den.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../sticker/sticker.dart';

/// Duración de una vuelta del bucle.
const Duration kDuracionHojaSimulacro = Duration(milliseconds: 4000);
const double _vuelta = 4.0;

/// Fotograma que se enseña quieto si el sistema pide no animar: tres filas
/// marcadas y el lápiz rayando la cuarta.
const double kFotogramaQuietoHojaSimulacro = 2.42;

/// La salida solo puede empezar con el bucle antes de este segundo: después,
/// la hoja de arriba se está entregando y la pila sube.
const double kHojaSalidaHasta = 3.25;

/// Segundo del bucle en que el lápiz acaba de marcar la primera burbuja.
const double kHojaPrimeraMarca = 0.72;

/// Verde salvia de «Exámenes», el del titular del creador de simulacros.
const Color kAcentoSimulacro = Color(0xFF6E8E6B);

/// La hoja de respuestas rellenándose, animada en bucle. Ocupa el ancho que le
/// den y guarda la proporción del dibujo (240 × 170).
class HojaSimulacro extends StatefulWidget {
  /// Círculo de color detrás de la pila y unas cruces. Sin él, el dibujo va
  /// sobre lo que haya debajo.
  final bool fondo;

  /// Color del círculo de fondo y de la cabecera de las hojas.
  final Color acento;

  /// 1 = velocidad normal.
  final double velocidad;

  const HojaSimulacro({super.key, this.fondo = true, this.acento = kAcentoSimulacro, this.velocidad = 1});

  @override
  State<HojaSimulacro> createState() => _HojaSimulacroState();
}

class _HojaSimulacroState extends State<HojaSimulacro> with SingleTickerProviderStateMixin {
  late final AnimationController _reloj = AnimationController(vsync: this, duration: _duracion());

  Duration _duracion() => kDuracionHojaSimulacro * (1 / widget.velocidad);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(covariant HojaSimulacro old) {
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
      _reloj.value = kFotogramaQuietoHojaSimulacro / _vuelta;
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
      label: 'Un lápiz rellena una hoja de respuestas del MIR',
      child: AspectRatio(
        aspectRatio: 240 / 170,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _reloj,
            builder: (context, _) => CustomPaint(
              painter: PintorHojaSimulacro(_reloj.value * _vuelta, fondo: widget.fondo, acento: widget.acento),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un fotograma suelto, en el segundo [t] del bucle. Para capturas y pruebas.
class HojaSimulacroFotograma extends StatelessWidget {
  final double t;
  final bool fondo;

  /// De 0 a 1: cuánto va de la salida, con el bucle parado en [t].
  final double salida;
  const HojaSimulacroFotograma({super.key, required this.t, this.fondo = true, this.salida = 0});

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 240 / 170,
        child: CustomPaint(painter: PintorHojaSimulacro(t % _vuelta, fondo: fondo, salida: salida)),
      );
}

// ---- El guion -------------------------------------------------------------------------------------

const int _filas = 5;

/// Columna marcada en cada fila (0 = A … 3 = D). Fija, para que cada vuelta
/// sea igual, y desordenada, para que no parezca un patrón.
const List<int> _marcadas = [1, 3, 0, 2, 1];

const double _inicio = 0.10;
const double _viaje = 0.28;
const double _raya = 0.34;
const double _paso = _viaje + _raya;
const double _vuelveDesde = _inicio + _filas * _paso;
const double _vuelveDur = 0.75;
const double _vuelaDesde = 3.30;
const double _vuelaDur = 0.50;
const double _subeDesde = 3.40;
const double _subeDur = 0.50;

/// Altura a la que espera el lápiz sobre la primera fila.
const double _alturaEspera = 6;

double _avance(double t, double retardo, double dur) => ((t - retardo) / dur).clamp(0.0, 1.0);

// ---- La hoja ----------------------------------------------------------------------------------------

const double _ancho = 104;
const double _alto = 136;
const double _cabecera = 21;
const double _rx = 5.5;
const double _ry = 4.0;

double _yFila(int i) => 57 + i * 17.0;
double _xColumna(int j) => 44 + j * 16.0;

/// Dónde está una hoja: su centro en el lienzo, cuánto gira y a qué tamaño.
class _Pose {
  final Offset centro;
  final double giro;
  final double escala;
  const _Pose(this.centro, this.giro, [this.escala = 1]);

  static _Pose lerp(_Pose a, _Pose b, double f) => _Pose(
        Offset.lerp(a.centro, b.centro, f)!,
        a.giro + (b.giro - a.giro) * f,
        a.escala + (b.escala - a.escala) * f,
      );

  /// Un punto de la hoja (en sus coordenadas, de 0 a 104 × 0 a 136) en el lienzo.
  Offset aLienzo(Offset local) {
    final p = (local - const Offset(_ancho / 2, _alto / 2)) * escala;
    final c = math.cos(giro);
    final s = math.sin(giro);
    return centro + Offset(p.dx * c - p.dy * s, p.dx * s + p.dy * c);
  }

  void aplicar(Canvas c) {
    c.translate(centro.dx, centro.dy);
    c.rotate(giro);
    c.scale(escala);
    c.translate(-_ancho / 2, -_alto / 2);
  }
}

/// Los puestos de la pila, de arriba abajo. El cuarto queda escondido y solo
/// asoma cuando la pila sube.
const List<_Pose> _pila = [
  _Pose(Offset(106, 86), -0.06),
  _Pose(Offset(111, 89), 0.0),
  _Pose(Offset(116, 92), 0.055),
  _Pose(Offset(120, 95), 0.1),
];

/// Adónde va la hoja entregada: fuera del dibujo por la derecha.
const _Pose _entregada = _Pose(Offset(350, 58), 0.5);

/// Dónde acaba la hoja de arriba en la salida: derecha, centrada y un poco
/// más grande, como si se levantara de la mesa.
const _Pose _alzada = _Pose(Offset(120, 86), 0, 1.06);

/// Medidas de la hoja, en sus unidades (las de [PintorHojaSimulacro.pintarCara]).
const double kAnchoHoja = _ancho;
const double kAltoHoja = _alto;
const double kRadioHoja = 5;
const double kBordeHoja = 2;
const Offset kSombraHoja = Offset(2.5, 3);

/// Dónde queda la hoja alzada (fin de la salida) dentro de una caja de
/// [caja] en la que se pinta el dibujo entero.
Rect rectHojaAlzada(Size caja) {
  final k = math.min(caja.width / PintorHojaSimulacro.base.width, caja.height / PintorHojaSimulacro.base.height);
  final origen = Offset(
    (caja.width - PintorHojaSimulacro.base.width * k) / 2,
    (caja.height - PintorHojaSimulacro.base.height * k) / 2,
  );
  final r = Rect.fromCenter(
    center: _alzada.centro,
    width: _ancho * _alzada.escala,
    height: _alto * _alzada.escala,
  );
  return Rect.fromLTRB(origen.dx + r.left * k, origen.dy + r.top * k, origen.dx + r.right * k, origen.dy + r.bottom * k);
}

/// La punta del lápiz dentro de la burbuja con la raya al [s] (de 0 a 1):
/// zigzag de lado a lado mientras baja.
Offset _puntaRaya(double s) {
  const pasadas = 3.5;
  final f = (s * pasadas) % 1;
  final tri = 1 - 4 * (f - 0.5).abs();
  return Offset(4.2 * tri, -3 + 6 * s);
}

// ---- Colores ----------------------------------------------------------------------------------------

const Color _grafito = Color(0xFF3B4252);
const Color _madera = Color(0xFFF6D7A7);
const Color _amarillo = Color(0xFFF7C548);
const Color _amarilloSombra = Color(0xFFE2A632);
const Color _metal = Color(0xFFC9D1D8);
const Color _goma = Color(0xFFF2A0AE);

// ---- El pintor --------------------------------------------------------------------------------------

class PintorHojaSimulacro extends CustomPainter {
  /// Segundo del bucle, de 0 a 4.
  final double t;
  final bool fondo;
  final Color acento;

  /// De 0 a 1: cuánto va de la salida (0 = sin salida, el bucle normal).
  final double salida;
  const PintorHojaSimulacro(this.t, {this.fondo = true, this.acento = kAcentoSimulacro, this.salida = 0});

  static const Size base = Size(240, 170);

  Paint _tinta([double grosor = 1.8]) => Paint()
    ..color = kInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = grosor
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  Paint _relleno(Color c) => Paint()..color = c;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / base.width, size.height / base.height);
    canvas.save();
    canvas.translate((size.width - base.width * k) / 2, (size.height - base.height * k) / 2);
    canvas.scale(k);
    _pintar(canvas);
    canvas.restore();
  }

  /// Pinta lo que [pintar] dibuje con la opacidad [alfa] (nada si es 0).
  void _conAlfa(Canvas c, double alfa, void Function() pintar) {
    if (alfa <= 0) return;
    if (alfa >= 1) return pintar();
    c.saveLayer(null, Paint()..color = Colors.black.withValues(alpha: alfa));
    pintar();
    c.restore();
  }

  void _pintar(Canvas c) {
    // En la salida, el fondo y la pila se apagan enseguida: solo queda la hoja.
    final queda = salida == 0 ? 1.0 : 1 - Curves.easeOut.transform((salida * 1.8).clamp(0.0, 1.0));
    if (fondo) _conAlfa(c, queda, () => _fondo(c));

    // La pila, de abajo arriba. Al subir, cada hoja pasa al puesto de encima y
    // por debajo asoma una nueva.
    final sube = Curves.easeInOut.transform(_avance(t, _subeDesde, _subeDur));
    _conAlfa(c, queda, () {
      for (var k = _pila.length - 1; k >= 1; k--) {
        if (k == _pila.length - 1 && sube == 0) continue;
        final pose = _Pose.lerp(_pila[k], _pila[k - 1], sube);
        if (k == _pila.length - 1) {
          _conAlfa(c, sube, () => _hoja(c, pose, null));
        } else {
          _hoja(c, pose, null);
        }
      }
    });

    // La hoja de arriba: se rellena y, al acabar, se entrega. En la salida,
    // se endereza y se alza.
    if (t < _vuelaDesde) {
      final alza = Curves.easeOutCubic.transform(salida);
      _hoja(c, _Pose.lerp(_pila[0], _alzada, alza), _marcasArriba);
    } else {
      final f = Curves.easeInCubic.transform(_avance(t, _vuelaDesde, _vuelaDur));
      if (f < 1) {
        final pose = _Pose.lerp(_pila[0], _entregada, f);
        _estela(c, pose, f);
        _hoja(c, pose, const [1, 1, 1, 1, 1]);
      }
    }

    // En la salida, el lápiz se va volando hacia arriba a la derecha.
    final l = _lapiz();
    final huye = Curves.easeIn.transform((salida / 0.8).clamp(0.0, 1.0));
    _pintarLapiz(c, l.punta + const Offset(170, -150) * huye, l.alto + 24 * huye, l.inclina - 0.35 * huye);
  }

  void _fondo(Canvas c) {
    c.drawCircle(const Offset(120, 88), 74, _relleno(tinted(acento, 0.22)));
    final cruz = Paint()
      ..color = tinted(acento, 0.6)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final (o, r) in [(const Offset(30, 34), 5.0), (const Offset(212, 132), 4.0), (const Offset(40, 140), 3.0)]) {
      c.drawLine(o.translate(-r, 0), o.translate(r, 0), cruz);
      c.drawLine(o.translate(0, -r), o.translate(0, r), cruz);
    }
  }

  /// Cuánto lleva rayada la burbuja de la fila [i], de 0 a 1.
  double _rayado(int i) => _avance(t, _inicio + i * _paso + _viaje, _raya);

  /// Una hoja en [pose]. [marcas] dice cuánto está rayada cada fila; null, en
  /// blanco.
  static final RRect _papel =
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, _ancho, _alto), const Radius.circular(kRadioHoja));

  /// Cuánto lleva rayada cada fila de la hoja de arriba.
  List<double> get _marcasArriba => [for (var i = 0; i < _filas; i++) _rayado(i)];

  void _hoja(Canvas c, _Pose pose, List<double>? marcas) {
    c.save();
    pose.aplicar(c);
    c.drawRRect(_papel.shift(kSombraHoja), _relleno(kInk));
    c.drawRRect(_papel, _relleno(Colors.white));
    _cara(c, marcas);
    c.drawRRect(_papel, _tinta(kBordeHoja));
    c.restore();
  }

  /// La cara de la hoja de arriba en el segundo [t] (cabecera, filas y marcas),
  /// sin papel, borde ni sombra, con [escala] píxeles por unidad de hoja y
  /// el origen en su esquina de arriba a la izquierda. Es lo que `MorphHoja`
  /// funde con la pregunta.
  void pintarCara(Canvas c, double escala) {
    c.save();
    c.scale(escala);
    _cara(c, _marcasArriba);
    c.restore();
  }

  void _cara(Canvas c, List<double>? marcas) {
    final papel = _papel;

    // Cabecera de color con «MIR» y un código de barras.
    c.save();
    c.clipRRect(papel);
    c.drawRect(const Rect.fromLTWH(0, 0, _ancho, _cabecera), _relleno(tinted(acento, 0.55)));
    c.restore();
    c.drawLine(const Offset(0, _cabecera), const Offset(_ancho, _cabecera), _tinta(1.6));
    _texto(c, 'MIR', const Offset(23, _cabecera / 2 + 0.5), 11.5, kInk);
    var x = 56.0;
    for (var i = 0; x < 95; i++) {
      final ancho = (i * 7 + 3) % 5 < 2 ? 1.8 : 0.9;
      c.drawRect(Rect.fromLTWH(x, 6, ancho, 9.5), _relleno(kInk));
      x += ancho + ((i * 5 + 1) % 3 == 0 ? 1.8 : 1.2);
    }

    // Recuadro del nombre.
    c.drawRRect(
      RRect.fromLTRBR(8, 27, 96, 35, const Radius.circular(2.5)),
      _relleno(tinted(kMuted, 0.16)),
    );

    // Letras de las columnas.
    for (var j = 0; j < 4; j++) {
      _texto(c, 'ABCD'[j], Offset(_xColumna(j), 43), 6.5, kMuted);
    }

    // Filas: marca de lectura óptica al margen, número y cuatro burbujas.
    final burbuja = Paint()
      ..color = kMuted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 0; i < _filas; i++) {
      final y = _yFila(i);
      c.drawRect(Rect.fromLTWH(4.5, y - 1.8, 5.5, 3.6), _relleno(kInk));
      _texto(c, '${i + 1}', Offset(24, y), 7.5, kInk);
      for (var j = 0; j < 4; j++) {
        c.drawOval(Rect.fromCenter(center: Offset(_xColumna(j), y), width: _rx * 2, height: _ry * 2), burbuja);
      }
      final m = marcas?[i] ?? 0;
      if (m > 0) _marca(c, Offset(_xColumna(_marcadas[i]), _yFila(i)), m);
    }
  }

  /// El grafito de una burbuja, rayada hasta [m] (de 0 a 1).
  void _marca(Canvas c, Offset centro, double m) {
    final ovalo = Rect.fromCenter(center: centro, width: _rx * 2 + 1.2, height: _ry * 2 + 1.2);
    c.save();
    c.clipPath(Path()..addOval(ovalo));
    // Al final de la raya la burbuja se cierra en un relleno liso.
    final liso = ((m - 0.6) / 0.4).clamp(0.0, 1.0);
    if (liso > 0) c.drawOval(ovalo, _relleno(_grafito.withValues(alpha: 0.92 * liso)));
    const pasos = 48;
    final trazo = Path()..moveTo(centro.dx + _puntaRaya(0).dx, centro.dy + _puntaRaya(0).dy);
    for (var k = 1; k <= pasos; k++) {
      final s = math.min(k / pasos, m);
      final p = centro + _puntaRaya(s);
      trazo.lineTo(p.dx, p.dy);
      if (s >= m) break;
    }
    c.drawPath(
      trazo,
      Paint()
        ..color = _grafito
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    c.restore();
  }

  /// Tres rayas de velocidad detrás de la hoja que se entrega.
  void _estela(Canvas c, _Pose pose, double f) {
    final fuerza = math.sin(math.pi * f.clamp(0.0, 1.0));
    if (fuerza <= 0.05) return;
    final p = Paint()
      ..color = kInk.withValues(alpha: 0.55 * fuerza)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (final (dy, largo) in [(-30.0, 22.0), (0.0, 30.0), (28.0, 18.0)]) {
      final a = pose.centro + Offset(-_ancho / 2 - 10, dy);
      c.drawLine(a, a - Offset(largo * fuerza, 0), p);
    }
  }

  // ---- El lápiz ----

  /// Dónde está la punta del lápiz (sobre el papel), a qué altura va y cuánto
  /// se inclina de más. Al rayar, el lápiz gira un poco en contra de la punta,
  /// como cuando se sujeta: la goma se mueve menos que la mina.
  ({Offset punta, double alto, double inclina}) _lapiz() {
    final hoja = _pila[0];
    Offset enBurbuja(int i, double s) =>
        hoja.aLienzo(Offset(_xColumna(_marcadas[i]), _yFila(i)) + _puntaRaya(s));
    double inclinaEn(double s) => -0.012 * _puntaRaya(s).dx;
    final espera = enBurbuja(0, 0);

    if (t < _inicio) return (punta: espera, alto: _alturaEspera, inclina: 0);
    for (var i = 0; i < _filas; i++) {
      final v0 = _inicio + i * _paso;
      final r0 = v0 + _viaje;
      final r1 = r0 + _raya;
      if (t < r0) {
        final f = Curves.easeInOut.transform(_avance(t, v0, _viaje));
        final desde = i == 0 ? espera : enBurbuja(i - 1, 1);
        final alto = i == 0 ? _alturaEspera * (1 - f) : 9 * math.sin(math.pi * f);
        final inclinaDesde = i == 0 ? 0.0 : inclinaEn(1);
        return (
          punta: Offset.lerp(desde, enBurbuja(i, 0), f)!,
          alto: alto,
          inclina: inclinaDesde + (inclinaEn(0) - inclinaDesde) * f,
        );
      }
      if (t < r1) {
        final s = _avance(t, r0, _raya);
        return (punta: enBurbuja(i, s), alto: 0, inclina: inclinaEn(s));
      }
    }

    // Se levanta y vuelve a esperar sobre la primera fila de la hoja nueva.
    final f = Curves.easeInOut.transform(_avance(t, _vuelveDesde, _vuelveDur));
    return (
      punta: Offset.lerp(enBurbuja(_filas - 1, 1), espera, f)!,
      alto: _alturaEspera * f + 16 * math.sin(math.pi * f),
      inclina: inclinaEn(1) * (1 - f),
    );
  }

  /// Ángulo del lápiz: la punta abajo a la izquierda y la goma arriba a la derecha.
  static const double _giroLapiz = -0.85;

  /// La silueta del lápiz con la punta en el origen y el cuerpo hacia +x.
  static final Path _silueta = Path.combine(
    PathOperation.union,
    Path.combine(
      PathOperation.union,
      Path()
        ..moveTo(0, 0)
        ..lineTo(14, -4.6)
        ..lineTo(14, 4.6)
        ..close(),
      Path()..addRect(const Rect.fromLTRB(13.5, -4.6, 57, 4.6)),
    ),
    Path.combine(
      PathOperation.union,
      Path()..addRect(const Rect.fromLTRB(57, -4.9, 64, 4.9)),
      Path()
        ..addRRect(RRect.fromLTRBAndCorners(63.5, -4.6, 71, 4.6,
            topRight: const Radius.circular(3), bottomRight: const Radius.circular(3))),
    ),
  );

  /// El cuerpo pintado, con el borde ondulado donde empieza la madera.
  static final Path _cuerpo = Path()
    ..moveTo(57, -4.6)
    ..lineTo(14, -4.6)
    ..quadraticBezierTo(10.5, -3.07, 14, -1.53)
    ..quadraticBezierTo(10.5, 0, 14, 1.53)
    ..quadraticBezierTo(10.5, 3.07, 14, 4.6)
    ..lineTo(57, 4.6)
    ..close();

  /// El lápiz se dibuja algo más grande que la hoja: es el que actúa.
  static const double _escalaLapiz = 1.15;

  void _pintarLapiz(Canvas c, Offset punta, double alto, double inclina) {
    // La sombra se queda en el papel; el lápiz sube hacia arriba y un poco a
    // la derecha. Lo que se separan es lo que dice que está en el aire.
    final sombra = punta + Offset(2 + 0.35 * alto, 2.5 + 0.15 * alto);
    c.save();
    c.translate(sombra.dx, sombra.dy);
    c.rotate(_giroLapiz + inclina);
    c.scale(_escalaLapiz);
    c.drawPath(_silueta, _relleno(kInk.withValues(alpha: 0.16 * (1 - alto / 40).clamp(0.3, 1.0))));
    c.restore();

    final dibujo = punta + Offset(0.3 * alto, -0.9 * alto);
    c.save();
    c.translate(dibujo.dx, dibujo.dy);
    c.rotate(_giroLapiz + inclina);
    c.scale(_escalaLapiz);

    // Madera afilada y mina.
    c.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(14, -4.6)
        ..lineTo(14, 4.6)
        ..close(),
      _relleno(_madera),
    );
    c.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(5, -1.65)
        ..lineTo(5, 1.65)
        ..close(),
      _relleno(_grafito),
    );

    // Cuerpo amarillo con una cara en sombra y un brillo.
    c.drawPath(_cuerpo, _relleno(_amarillo));
    c.save();
    c.clipPath(_cuerpo);
    c.drawRect(const Rect.fromLTRB(8, 1.5, 57, 5), _relleno(_amarilloSombra));
    c.restore();
    c.drawLine(
      const Offset(18, -2.7),
      const Offset(54, -2.7),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.6)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );

    // Virola y goma.
    c.drawRect(const Rect.fromLTRB(57, -4.9, 64, 4.9), _relleno(_metal));
    c.drawRRect(
      RRect.fromLTRBAndCorners(64, -4.6, 71, 4.6,
          topRight: const Radius.circular(3), bottomRight: const Radius.circular(3)),
      _relleno(_goma),
    );

    // Tinta: la silueta y las líneas de dentro.
    final fina = _tinta(1.1);
    c.drawPath(
      Path()
        ..moveTo(14, -4.6)
        ..quadraticBezierTo(10.5, -3.07, 14, -1.53)
        ..quadraticBezierTo(10.5, 0, 14, 1.53)
        ..quadraticBezierTo(10.5, 3.07, 14, 4.6),
      fina,
    );
    c.drawLine(const Offset(57, -4.9), const Offset(57, 4.9), fina);
    c.drawLine(const Offset(59.4, -4.9), const Offset(59.4, 4.9), fina);
    c.drawLine(const Offset(61.7, -4.9), const Offset(61.7, 4.9), fina);
    c.drawLine(const Offset(64, -4.9), const Offset(64, 4.9), fina);
    c.drawPath(_silueta, _tinta(1.7));
    c.restore();
  }

  // ---- Texto ----

  static final Map<String, TextPainter> _textos = {};

  /// Un texto corto centrado en [centro]. Se maqueta una vez y se reutiliza en
  /// cada fotograma.
  void _texto(Canvas c, String s, Offset centro, double tam, Color color) {
    final tp = _textos.putIfAbsent(
      '$s|$tam|${color.toARGB32()}',
      () => TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontFamily: 'Lexend',
            fontSize: tam,
            fontWeight: FontWeight.w700,
            color: color,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    tp.paint(c, centro - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant PintorHojaSimulacro old) =>
      old.t != t || old.fondo != fondo || old.acento != acento || old.salida != salida;
}
