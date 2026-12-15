import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../tema_seda.dart';

// El progreso del quiz del daily renovado: cinco tramos a lo ancho, arriba del todo, que se sienten
// avanzar. Todo lo pinta un solo pintor y lo mueve un solo reloj, con un muelle por tramo: es
// interrumpible (si se pasa rápido, cada tramo sale de donde esté) y no reconstruye nada de la
// pantalla en cada fotograma.
//
//  - Mientras lees, el tramo de ahora se va llenando despacio con el tiempo, sin llegar nunca al
//    final (no es una cuenta atrás: no hay límite); lo recorre un brillo y su punta late.
//  - Al elegir una respuesta, da un salto y se tiñe del coral de lo principal.
//  - Al pasar, se completa con un muelle mientras un cometa de luz lo cruza; cuando el relleno toca
//    el final, se infla, destella en blanco y suelta chispas por ahí mismo. Un instante después, el
//    siguiente se enciende con un halo y un tic.
//  - Al terminar, una ola de luz cruza los cinco y, mientras se corrige, laten uno detrás de otro.

/// Dónde van los tramos: a lo ancho, arriba. La usan las cartas (que vuelan hasta aquí y se estiran
/// en tramos) y la barra del quiz, así que coinciden al píxel.
abstract final class GeometriaTramos {
  static const double margen = 16;
  static const double alto = 6;
  static const double hueco = 5;

  /// Centro vertical de los tramos, desde el borde de arriba de la zona segura.
  static const double centro = 20;

  static List<Rect> rects({required double anchoPantalla, required double margenSuperior, required int n}) {
    final ancho = (anchoPantalla - 2 * margen - (n - 1) * hueco) / n;
    final y = margenSuperior + centro - alto / 2;
    return [for (var k = 0; k < n; k++) Rect.fromLTWH(margen + k * (ancho + hueco), y, ancho, alto)];
  }
}

/// Los tramos del quiz. [actual] es la pregunta que se ve; [respondidas], cuántas van contestadas;
/// [elegida], si la de ahora ya tiene respuesta marcada; [enviando], si se está corrigiendo.
class BarraTramos extends StatefulWidget {
  const BarraTramos({
    super.key,
    required this.total,
    required this.actual,
    required this.respondidas,
    required this.elegida,
    required this.enviando,
  });

  final int total;
  final int actual;
  final int respondidas;
  final bool elegida;
  final bool enviando;

  /// Alto de la zona que pinta: más que el tramo, para que quepan el salto y las chispas.
  static const double altoZona = 40;

  @override
  State<BarraTramos> createState() => BarraTramosState();
}

class _Chispa {
  _Chispa(this.p, this.v, this.r, this.color);

  Offset p;
  Offset v;
  final double r;
  final Color color;
  double vida = 1;
}

@visibleForTesting
class BarraTramosState extends State<BarraTramos> with SingleTickerProviderStateMixin {
  late final Ticker _reloj = createTicker(_tic);
  final _repintar = ValueNotifier<int>(0);
  final _azar = math.Random(3);

  // Por tramo: lo lleno que está y a qué velocidad va (el muelle), cuánto se infla, el cometa que lo
  // cruza al completarse (-1: ninguno) y el destello al encenderse.
  late List<double> _lleno;
  late List<double> _vel;
  late List<double> _inflado;
  late List<double> _cometa;
  late List<double> _destello;

  /// El destello blanco en el final del tramo al completarse, y si aún faltan sus chispas (salen
  /// cuando el relleno toca el final, no antes).
  late List<double> _llegada;
  late List<bool> _chispasPendientes;

  final List<_Chispa> _chispas = [];

  /// Tiempo total (para lo que late) y en la pregunta de ahora (para lo que se llena solo).
  double _t = 0;
  double _tPregunta = 0;
  Duration? _ultimo;

  /// El siguiente tramo se enciende un instante después de completarse el anterior; hasta entonces,
  /// espera vacío y sin punta (primero se ve completarse uno y luego arrancar el otro).
  double? _encenderEn;
  bool _actualEncendido = true;

  /// La ola de luz final (0..1; null si no ha empezado).
  double? _ola;

  Size _tam = Size.zero;
  bool _quieto = false;

  /// Solo para los tests: lo lleno que está cada tramo.
  @visibleForTesting
  List<double> get rellenos => List.unmodifiable(_lleno);

  @override
  void initState() {
    super.initState();
    final n = widget.total;
    _lleno = List.filled(n, 0);
    _vel = List.filled(n, 0);
    _inflado = List.filled(n, 0);
    _cometa = List.filled(n, -1);
    _destello = List.filled(n, 0);
    _llegada = List.filled(n, 0);
    _chispasPendientes = List.filled(n, false);
    for (var k = 0; k < math.min(widget.respondidas, n); k++) {
      _lleno[k] = 1;
    }
    // El primero se enciende nada más llegar (las cartas acaban de convertirse en tramos).
    if (widget.actual < n) _destello[widget.actual] = 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _quieto = MediaQuery.disableAnimationsOf(context);
    if (_quieto) {
      _reloj.stop();
      _asentar();
    } else if (!_reloj.isActive) {
      _ultimo = null;
      _reloj.start();
    }
  }

  @override
  void didUpdateWidget(BarraTramos oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget;
    if (widget.respondidas > old.respondidas) {
      for (var k = old.respondidas; k < math.min(widget.respondidas, widget.total); k++) {
        _completar(k);
      }
      if (widget.actual < widget.total && widget.respondidas < widget.total) {
        _encenderEn = _t + 0.3;
        _actualEncendido = _quieto;
      }
    }
    if (widget.actual != old.actual) _tPregunta = 0;
    if (widget.elegida && !old.elegida && widget.actual < widget.total) {
      _inflado[widget.actual] = math.max(_inflado[widget.actual], 0.55);
      _vel[widget.actual] += 1.6; // el salto al elegir
    }
    if (widget.enviando && !old.enviando) _ola ??= 0;
    if (_quieto) _asentar();
  }

  void _completar(int k) {
    _cometa[k] = 0;
    _inflado[k] = math.max(_inflado[k], 0.3);
    _vel[k] = math.max(_vel[k], 2.2);
    _chispasPendientes[k] = !_quieto;
  }

  /// El relleno ha tocado el final: se infla, destella y suelta las chispas desde ahí.
  void _llegar(int k) {
    _chispasPendientes[k] = false;
    _inflado[k] = 1;
    _llegada[k] = 1;
    if (_tam.isEmpty) return;
    final r = _rect(k);
    final punta = Offset(r.right - 3, r.center.dy);
    for (var i = 0; i < 18; i++) {
      // Hacia arriba y hacia delante, en abanico; unas coral y otras blancas.
      final ang = -math.pi / 2 + (_azar.nextDouble() - 0.3) * math.pi * 1.05;
      final vel = 60 + _azar.nextDouble() * 110;
      _chispas.add(_Chispa(
        punta,
        Offset(math.cos(ang) * vel, math.sin(ang) * vel),
        0.8 + _azar.nextDouble() * 1.1,
        switch (i % 3) {
          0 => kAcentoOscuroSeda,
          1 => kAcentoSeda,
          _ => const Color(0xFFFFFFFF),
        },
      ));
    }
  }

  /// Sin animaciones: cada tramo, directamente en su sitio.
  void _asentar() {
    for (var k = 0; k < widget.total; k++) {
      _lleno[k] = _objetivo(k);
      _vel[k] = 0;
      _inflado[k] = 0;
      _cometa[k] = -1;
      _destello[k] = 0;
      _llegada[k] = 0;
      _chispasPendientes[k] = false;
    }
    _chispas.clear();
    _repintar.value++;
  }

  /// A dónde tiende cada tramo.
  double _objetivo(int k) {
    if (k < widget.respondidas) return 1;
    if (k != widget.actual || widget.enviando || !_actualEncendido) return 0;
    // Se llena solo con el tiempo, cada vez más despacio, sin llegar al final.
    final porTiempo = 0.16 + 0.5 * (1 - math.exp(-_tPregunta / 45));
    return math.min(0.9, porTiempo + (widget.elegida ? 0.16 : 0));
  }

  void _tic(Duration ahora) {
    final dt = _ultimo == null ? 0.0 : ((ahora - _ultimo!).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _ultimo = ahora;
    _t += dt;
    _tPregunta += dt;

    for (var k = 0; k < widget.total; k++) {
      // Un muelle por tramo: más vivo al completarse, más suave al llenarse solo.
      final completo = k < widget.respondidas;
      final rigidez = completo ? 210.0 : 90.0;
      final amortiguacion = 2 * math.sqrt(rigidez) * (completo ? 0.62 : 0.9);
      final a = rigidez * (_objetivo(k) - _lleno[k]) - amortiguacion * _vel[k];
      _vel[k] += a * dt;
      _lleno[k] += _vel[k] * dt;
      if (_chispasPendientes[k] && _lleno[k] >= 0.93) _llegar(k);
      _inflado[k] = math.max(0, _inflado[k] - dt * 2.6);
      _destello[k] = math.max(0, _destello[k] - dt * 1.8);
      _llegada[k] = math.max(0, _llegada[k] - dt * 4.5);
      if (_cometa[k] >= 0) {
        _cometa[k] += dt * 1.9;
        if (_cometa[k] > 1.3) _cometa[k] = -1;
      }
    }

    final encender = _encenderEn;
    if (encender != null && _t >= encender) {
      _encenderEn = null;
      _actualEncendido = true;
      if (widget.actual < widget.total && !widget.enviando) {
        _destello[widget.actual] = 1;
        _vel[widget.actual] += 0.9; // arranca con un empujón
        VibraSeda.tic();
      }
    }
    if (_ola != null && _ola! < 1.6) _ola = _ola! + dt * 1.1;

    for (final c in _chispas) {
      c.v = Offset(c.v.dx * (1 - dt * 2.6), c.v.dy * (1 - dt * 2.6) + 190 * dt);
      c.p += c.v * dt;
      c.vida -= dt * 2.1;
    }
    _chispas.removeWhere((c) => c.vida <= 0);

    _repintar.value++;
  }

  Rect _rect(int k) {
    final n = widget.total;
    final ancho = (_tam.width - 2 * GeometriaTramos.margen - (n - 1) * GeometriaTramos.hueco) / n;
    return Rect.fromLTWH(
      GeometriaTramos.margen + k * (ancho + GeometriaTramos.hueco),
      _tam.height / 2 - GeometriaTramos.alto / 2,
      ancho,
      GeometriaTramos.alto,
    );
  }

  @override
  void dispose() {
    _reloj.dispose();
    _repintar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: BarraTramos.altoZona,
        child: LayoutBuilder(builder: (context, c) {
          _tam = Size(c.maxWidth, BarraTramos.altoZona);
          return RepaintBoundary(
            child: CustomPaint(
              size: _tam,
              painter: _PintorTramos(this),
              isComplex: false,
              willChange: true,
            ),
          );
        }),
      );
}

class _PintorTramos extends CustomPainter {
  _PintorTramos(this.s) : super(repaint: s._repintar);

  final BarraTramosState s;

  static const _llenoClaro = [Color(0xFFF3C6BA), Color(0xFFE9A797)];
  static const _llenoVivo = [Color(0xFFEBAA9C), Color(0xFFD9867A)];

  @override
  void paint(Canvas canvas, Size size) {
    s._tam = size;
    final n = s.widget.total;
    final w = s.widget;
    final ola = s._ola;

    for (var k = 0; k < n; k++) {
      final base = s._rect(k);
      // El alto: se infla al completarse y al encenderse; mientras se corrige, late en ola.
      var alto = GeometriaTramos.alto * (1 + 0.75 * _suave(s._inflado[k]) + 0.3 * s._destello[k]);
      if (w.enviando) alto += 2.5 * math.max(0, math.sin(s._t * 5.5 - k * 0.8));
      final r = Rect.fromCenter(center: base.center, width: base.width, height: alto);
      final rr = RRect.fromRectAndRadius(r, Radius.circular(alto / 2));

      // El destello al encenderse: un halo coral que se apaga.
      if (s._destello[k] > 0.01) {
        canvas.drawRRect(
          rr.inflate(5 * s._destello[k]),
          Paint()
            ..color = kAcentoSeda.withValues(alpha: 0.45 * s._destello[k])
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }

      // La pista.
      canvas.drawRRect(rr, Paint()..color = const Color(0xFFEFE4E0));

      final f = s._lleno[k].clamp(0.0, 1.0);
      final actual = k == w.actual && k >= w.respondidas && !w.enviando && s._actualEncendido;
      if (f > 0.002) {
        canvas.save();
        canvas.clipRRect(rr);
        final anchoLleno = r.width * f;
        final relleno = Rect.fromLTWH(r.left, r.top, anchoLleno, r.height);
        final colores = (actual && !w.elegida) ? _llenoClaro : _llenoVivo;
        canvas.drawRRect(
          RRect.fromRectAndRadius(relleno, Radius.circular(alto / 2)),
          Paint()..shader = ui.Gradient.linear(r.centerLeft, r.centerRight, colores),
        );

        // El brillo que recorre lo lleno del tramo de ahora, cada poco.
        if (actual) {
          final fase = (s._t * 0.45) % 1.0;
          final x = r.left - 30 + (anchoLleno + 60) * Curves.easeInOutSine.transform(fase);
          _banda(canvas, r, x, 26, 0.5);
        }
        // El cometa al completarse: una luz blanca que lo cruza de lado a lado.
        final cometa = s._cometa[k];
        if (cometa >= 0) {
          final x = r.left + (r.width + 40) * Curves.easeOutCubic.transform(cometa.clamp(0.0, 1.0)) - 20;
          _banda(canvas, r, x, 46, 0.85 * (1 - (cometa - 0.6).clamp(0.0, 0.7) / 0.7));
        }
        // La ola final, de un extremo al otro de los cinco.
        if (ola != null && ola <= 1.6) {
          final total = s._tam.width;
          final x = -60 + (total + 120) * Curves.easeInOutCubic.transform((ola / 1.2).clamp(0.0, 1.0));
          _banda(canvas, r, x, 70, 0.75);
        }
        canvas.restore();

        // El destello blanco de la llegada, en el final del tramo.
        if (s._llegada[k] > 0.01) {
          final a = s._llegada[k];
          canvas.drawCircle(
            Offset(r.right - 3, r.center.dy),
            4 + 7 * (1 - a),
            Paint()
              ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.9 * a)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
          );
        }

        // La punta del tramo de ahora: un punto que late.
        if (actual) {
          final latido = 0.5 + 0.5 * math.sin(s._t * 4.2);
          final punta = Offset(r.left + anchoLleno, r.center.dy);
          canvas.drawCircle(
            punta,
            5 + 2 * latido,
            Paint()
              ..color = (w.elegida ? kAcentoOscuroSeda : kAcentoSeda).withValues(alpha: 0.35 + 0.2 * latido)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
          );
          canvas.drawCircle(punta, 2.6, Paint()..color = const Color(0xFFFFFFFF));
        }
      }
    }

    // Las chispas, encima de todo.
    for (final c in s._chispas) {
      final a = c.vida.clamp(0.0, 1.0);
      canvas.drawCircle(c.p, c.r * (0.6 + 0.4 * a), Paint()..color = c.color.withValues(alpha: a));
    }
  }

  /// Una banda de luz blanca, vertical y difuminada, centrada en [x].
  void _banda(Canvas canvas, Rect r, double x, double ancho, double fuerza) {
    if (fuerza <= 0) return;
    final banda = Rect.fromLTWH(x - ancho / 2, r.top, ancho, r.height);
    canvas.drawRect(
      banda,
      Paint()
        ..shader = ui.Gradient.linear(
          banda.centerLeft,
          banda.centerRight,
          [
            const Color(0x00FFFFFF),
            Color.fromRGBO(255, 255, 255, 0.85 * fuerza),
            const Color(0x00FFFFFF),
          ],
          const [0, 0.5, 1],
        ),
    );
  }

  double _suave(double v) => Curves.easeOutCubic.transform(v.clamp(0.0, 1.0));

  @override
  bool shouldRepaint(_PintorTramos old) => false;
}

/// «Pregunta 2 de 5». Al cambiar, solo rueda el número: sale hacia arriba y entra el nuevo desde
/// abajo; lo demás no se mueve. Mientras se corrige, «Corrigiendo».
class RotuloPregunta extends StatelessWidget {
  const RotuloPregunta({super.key, required this.numero, required this.total, required this.enviando});

  final int numero;
  final int total;
  final bool enviando;

  static const TextStyle _estilo = TextStyle(color: kTintaSeda, fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        layoutBuilder: (actual, previos) => Stack(alignment: Alignment.centerLeft, children: [...previos, ?actual]),
        child: enviando
            ? const Text('Corrigiendo', key: ValueKey('enviando'), style: _estilo)
            : Row(key: const ValueKey('pregunta'), mainAxisSize: MainAxisSize.min, children: [
                const Text('Pregunta ', style: _estilo),
                ClipRect(child: _Rueda(numero: numero)),
                Text(' de $total', style: _estilo.copyWith(color: kGrisSeda, fontWeight: FontWeight.w500)),
              ]),
      );
}

/// El número que rueda: el viejo sube y se va, el nuevo llega desde abajo con un muelle.
class _Rueda extends StatelessWidget {
  const _Rueda({required this.numero});

  final int numero;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 460),
        reverseDuration: const Duration(milliseconds: 260),
        switchInCurve: kCurvaSeda,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (actual, previos) => Stack(alignment: Alignment.center, children: [...previos, ?actual]),
        transitionBuilder: (hijo, a) {
          final entra = hijo.key == ValueKey(numero);
          return SlideTransition(
            position: Tween(begin: Offset(0, entra ? 1.0 : -1.0), end: Offset.zero).animate(a),
            child: FadeTransition(opacity: a, child: hijo),
          );
        },
        child: Text('$numero', key: ValueKey(numero), style: RotuloPregunta._estilo.copyWith(color: kAcentoProfundoSeda)),
      );
}
