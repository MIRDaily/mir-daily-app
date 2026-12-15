/* ════════════════════════════════════════════════════════════════════════
   Un mapa mental que se dibuja solo, en bucle: la carga de los mapas.

   El nodo central no se va nunca (respira, y es lo que se ve desde el primer
   fotograma). De él salen cuatro ramas de colores, una a cada lado por turno;
   en la punta de cada una salta un nodo que «escribe» su texto, y de cada nodo
   nacen sus hijos. Con el mapa entero, los nodos dan un saltito en cadena,
   como si se repasaran, y luego todo se recoge hacia el centro en orden
   inverso. Al recogerse queda solo el nodo central, igual que al principio:
   por eso el bucle no salta.

   EL BUCLE DURA 5 SEGUNDOS:

     0,10 – 1,76 s  las cuatro ramas y sus nodos, cada 0,42 s
     0,85 – 2,76 s  los seis hijos
     3,10 – 3,77 s  repaso: un saltito por nodo, en cadena
     3,95 – 4,80 s  se recoge todo hacia el centro, primero los hijos
     el centro respira con un periodo de 2,5 s (dos veces por vuelta)

   Los colores de las ramas son los de las categorías del editor de mapas
   (Definición, Tratamiento, Diagnóstico, Etiología); el nodo central va en el
   coral de Mapas. Estilo sticker: borde de tinta y sombra dura. El dibujo
   vive en una caja de 240 × 170; el pintor la escala a lo que le den.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../sticker/sticker.dart';

/// Duración de una vuelta del bucle.
const Duration kDuracionMapaDibujandose = Duration(milliseconds: 5000);
const double _vuelta = 5.0;

/// Fotograma que se enseña quieto si el sistema pide no animar: el mapa
/// entero, que se entiende sin movimiento.
const double kFotogramaQuietoMapa = 3.0;

/// El mapa dibujándose, animado en bucle. Ocupa el ancho que le den y guarda la
/// proporción del dibujo (240 × 170).
class MapaDibujandose extends StatefulWidget {
  /// Círculo de color con la rejilla de puntos del lienzo detrás del mapa.
  /// Sin él, el dibujo va sobre lo que haya debajo.
  final bool fondo;

  /// 1 = velocidad normal.
  final double velocidad;

  const MapaDibujandose({super.key, this.fondo = true, this.velocidad = 1});

  @override
  State<MapaDibujandose> createState() => _MapaDibujandoseState();
}

class _MapaDibujandoseState extends State<MapaDibujandose> with SingleTickerProviderStateMixin {
  late final AnimationController _reloj = AnimationController(vsync: this, duration: _duracion());

  Duration _duracion() => kDuracionMapaDibujandose * (1 / widget.velocidad);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(covariant MapaDibujandose old) {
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
      _reloj.value = kFotogramaQuietoMapa / _vuelta;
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
      label: 'Un mapa mental se dibuja rama a rama',
      child: AspectRatio(
        aspectRatio: 240 / 170,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _reloj,
            builder: (context, _) =>
                CustomPaint(painter: PintorMapaDibujandose(_reloj.value * _vuelta, fondo: widget.fondo)),
          ),
        ),
      ),
    );
  }
}

/// Un fotograma suelto, en el segundo [t] del bucle. Para capturas y pruebas.
class MapaDibujandoseFotograma extends StatelessWidget {
  final double t;
  final bool fondo;
  const MapaDibujandoseFotograma({super.key, required this.t, this.fondo = true});

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 240 / 170,
        child: CustomPaint(painter: PintorMapaDibujandose(t % _vuelta, fondo: fondo)),
      );
}

// ---- El mapa --------------------------------------------------------------------------------------

/// Coral de Mapas (el `acc` de «Crear con IA»).
const Color _coral = Color(0xFFE8A598);

/// Gris de las líneas de texto de los nodos.
const Color _textoGris = Color(0xFFC9D1D8);

const Offset _centro = Offset(120, 85);
const Size _tamCentro = Size(56, 26);
const Size _tamRama = Size(44, 20);
const Size _tamHijo = Size(30, 13);

/// Un nodo del mapa: dónde está, de quién cuelga y cuándo sale.
class _Nodo {
  final Offset pos;
  final Size tam;
  final Color color;

  /// Índice del padre en [_nodos]; -1 = el centro.
  final int padre;

  /// Cuándo empieza a crecer la rama que lleva a él.
  final double sale;

  /// Puesto al recogerse: 0 es el primero que se va.
  final int recoge;

  const _Nodo(this.pos, this.tam, this.color, this.padre, this.sale, this.recoge);

  bool get hijo => padre >= 0;

  /// Lo que tarda la rama en dibujarse.
  double get dibujo => hijo ? 0.28 : 0.35;

  /// Cuándo salta el nodo (la rama va por la mitad larga).
  double get salta => sale + (hijo ? 0.2 : 0.28);

  /// Cuándo empieza a encogerse al recogerse.
  double get seVa => 3.95 + recoge * 0.05;
}

const Color _azul = Color(0xFF6E9BC5); // Definición
const Color _verde = Color(0xFF8BA888); // Tratamiento
const Color _mostaza = Color(0xFFD9A441); // Diagnóstico
const Color _morado = Color(0xFF9B86BD); // Etiología

/// En orden de aparición. Las ramas alternan de lado, como cuando se dibuja a
/// mano: arriba a la derecha, abajo a la izquierda, abajo a la derecha y arriba
/// a la izquierda.
const List<_Nodo> _nodos = [
  _Nodo(Offset(170, 40), _tamRama, _azul, -1, 0.10, 9),
  _Nodo(Offset(70, 130), _tamRama, _verde, -1, 0.52, 8),
  _Nodo(Offset(170, 130), _tamRama, _mostaza, -1, 0.94, 7),
  _Nodo(Offset(70, 40), _tamRama, _morado, -1, 1.36, 6),
  _Nodo(Offset(216, 24), _tamHijo, _azul, 0, 0.85, 5),
  _Nodo(Offset(216, 56), _tamHijo, _azul, 0, 1.10, 4),
  _Nodo(Offset(24, 116), _tamHijo, _verde, 1, 1.27, 3),
  _Nodo(Offset(24, 146), _tamHijo, _verde, 1, 1.52, 2),
  _Nodo(Offset(216, 130), _tamHijo, _mostaza, 2, 1.69, 1),
  _Nodo(Offset(24, 40), _tamHijo, _morado, 3, 2.11, 0),
];

double _avance(double t, double retardo, double dur) => ((t - retardo) / dur).clamp(0.0, 1.0);

class PintorMapaDibujandose extends CustomPainter {
  /// Segundo del bucle, de 0 a 5.
  final double t;
  final bool fondo;
  const PintorMapaDibujandose(this.t, {this.fondo = true});

  static const Size base = Size(240, 170);

  Paint _relleno(Color c) => Paint()..color = c;

  Paint _tinta(double grosor) => Paint()
    ..color = kInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = grosor
    ..strokeJoin = StrokeJoin.round;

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
    if (fondo) _fondo(c);

    // Primero todas las ramas, para que pasen por debajo de los nodos.
    for (final n in _nodos) {
      _rama(c, n);
    }
    // Los hijos antes que los de la primera fila, y el centro encima de todo.
    for (final n in _nodos.reversed) {
      _nodo(c, n);
    }
    _nodoCentral(c);
  }

  void _fondo(Canvas c) {
    const centro = Offset(120, 86);
    const radio = 76.0;
    c.drawCircle(centro, radio, _relleno(tinted(_coral, 0.2)));
    // La rejilla de puntos del lienzo del editor, solo dentro del círculo.
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: centro, radius: radio)));
    final punto = _relleno(tinted(_coral, 0.55));
    for (var x = 48.0; x <= 192; x += 12) {
      for (var y = 14.0; y <= 158; y += 12) {
        c.drawCircle(Offset(x, y), 0.9, punto);
      }
    }
    c.restore();
  }

  /// Dónde sale y dónde llega la rama de [n]: del borde de su padre al suyo.
  Path _caminoRama(_Nodo n) {
    final padre = n.hijo ? _nodos[n.padre].pos : _centro;
    final anchoPadre = n.hijo ? _tamRama.width : _tamCentro.width - 16;
    final lado = n.pos.dx > padre.dx ? 1.0 : -1.0;
    final a = padre + Offset(lado * anchoPadre / 2, 0);
    final b = n.pos - Offset(lado * n.tam.width / 2, 0);
    final medio = (b.dx - a.dx) * 0.55;
    return Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(a.dx + medio, a.dy, b.dx - medio, b.dy, b.dx, b.dy);
  }

  void _rama(Canvas c, _Nodo n) {
    final crece = Curves.easeOut.transform(_avance(t, n.sale, n.dibujo));
    final recoge = Curves.easeInOut.transform(_avance(t, n.seVa + 0.12, 0.28));
    final fraccion = crece * (1 - recoge);
    if (fraccion <= 0) return;
    final pintura = Paint()
      ..color = n.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = n.hijo ? 2.0 : 2.8
      ..strokeCap = StrokeCap.round;
    for (final m in _caminoRama(n).computeMetrics()) {
      c.drawPath(m.extractPath(0, m.length * fraccion), pintura);
    }
  }

  /// Saltito del repaso, en cadena por orden de aparición.
  double _repaso(int i) => 0.08 * math.sin(math.pi * _avance(t, 3.1 + i * 0.05, 0.22));

  void _nodo(Canvas c, _Nodo n) {
    final i = _nodos.indexOf(n);
    final sale = Curves.easeOutBack.transform(_avance(t, n.salta, n.hijo ? 0.35 : 0.4));
    final seVa = Curves.easeIn.transform(_avance(t, n.seVa, 0.25));
    final escala = sale * (1 - seVa) + _repaso(i);
    if (escala <= 0.01) return;

    c.save();
    c.translate(n.pos.dx, n.pos.dy);
    c.scale(escala);
    final caja = Rect.fromCenter(center: Offset.zero, width: n.tam.width, height: n.tam.height);
    final r = RRect.fromRectAndRadius(caja, Radius.circular(n.hijo ? 4 : 5.5));
    c.drawRRect(r.shift(n.hijo ? const Offset(1.5, 2) : const Offset(2, 2.5)), _relleno(kInk));
    c.drawRRect(r, _relleno(Colors.white));

    // Franja del color de la categoría, a la izquierda.
    c.save();
    c.clipRRect(r);
    c.drawRect(Rect.fromLTWH(caja.left, caja.top, n.hijo ? 4 : 5.5, caja.height), _relleno(n.color));
    c.restore();

    // El texto se escribe de izquierda a derecha justo después del salto.
    final escrito = Curves.easeOut.transform(_avance(t, n.salta + 0.18, n.hijo ? 0.25 : 0.35));
    final x0 = caja.left + (n.hijo ? 8 : 10);
    if (n.hijo) {
      _linea(c, Offset(x0, 0), 14 * escrito, 2.8);
    } else {
      _linea(c, Offset(x0, -3.2), 24 * escrito, 3.2);
      _linea(c, Offset(x0, 3.6), 15 * _avance(escrito, 0.4, 0.6), 3.2);
    }

    c.drawRRect(r, _tinta(n.hijo ? 1.5 : 1.8));
    c.restore();
  }

  void _linea(Canvas c, Offset inicio, double largo, double grosor) {
    if (largo <= 0.3) return;
    c.drawRRect(
      RRect.fromLTRBR(inicio.dx, inicio.dy - grosor / 2, inicio.dx + largo, inicio.dy + grosor / 2,
          Radius.circular(grosor / 2)),
      _relleno(_textoGris),
    );
  }

  void _nodoCentral(Canvas c) {
    // Respira dos veces por vuelta, y da un empujón cada vez que nace una rama.
    var escala = 1 + 0.025 * math.sin(2 * math.pi * t / 2.5);
    for (var i = 0; i < 4; i++) {
      escala += 0.05 * math.sin(math.pi * _avance(t, _nodos[i].sale - 0.05, 0.2));
    }
    c.save();
    c.translate(_centro.dx, _centro.dy);
    c.scale(escala);
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: _tamCentro.width, height: _tamCentro.height),
      const Radius.circular(8),
    );
    c.drawRRect(r.shift(const Offset(2.5, 3)), _relleno(kInk));
    c.drawRRect(r, _relleno(_coral));
    final blanco = _relleno(Colors.white);
    c.drawRRect(RRect.fromLTRBR(-17, -6.2, 17, -2.2, const Radius.circular(2)), blanco);
    c.drawRRect(RRect.fromLTRBR(-11, 2.2, 11, 6.2, const Radius.circular(2)), blanco);
    c.drawRRect(r, _tinta(2));
    c.restore();
  }

  @override
  bool shouldRepaint(covariant PintorMapaDibujandose old) => old.t != t || old.fondo != fondo;
}
