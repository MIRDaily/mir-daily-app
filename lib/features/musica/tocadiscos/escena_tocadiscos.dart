import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../catalogo_musica.dart';
import '../portadas.dart';
import 'aspecto_tocadiscos.dart';
import 'mallas.dart';
import 'motor3d.dart';

/// Medidas del tocadiscos, en unidades del mundo (~1 dm).
abstract final class G {
  static const double plintoHW = 2.3, plintoHD = 1.78, plintoAlto = 0.55, plintoRadio = 0.36;
  static const double platoX = -0.55, platoZ = 0.0, platoR = 1.45, platoArriba = 0.72;
  static const double discoR = 1.38, discoArriba = 0.755, etiquetaR = 0.5;
  static const double pivX = 1.62, pivZ = -1.1, brazoY = 0.9, brazoL = 2.25;
  static const double reposoZ = pivZ + 1.82;

  /// Surco de entrada, último surco y el surco cerrado de los ruidos en bucle.
  static const double rFuera = 1.3, rDentro = 0.63, rBucle = 0.98;

  static const double pilotoX = -1.98, pilotoZ = 1.08;

  /// Ángulo del brazo (0 = en su reposo) para que la aguja caiga a [r] del eje.
  static double yawPara(double r) {
    double dist(double f) {
      final sx = pivX + brazoL * math.sin(f) - platoX;
      final sz = pivZ + brazoL * math.cos(f) - platoZ;
      return math.sqrt(sx * sx + sz * sz);
    }

    // Entre 0 y el ángulo que apunta al eje la distancia solo decrece.
    var lo = math.atan2(platoX - pivX, platoZ - pivZ), hi = 0.0;
    for (var i = 0; i < 22; i++) {
      final mid = (lo + hi) / 2;
      if (dist(mid) > r) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    return (lo + hi) / 2;
  }
}

/// Las piezas del tocadiscos con sus materiales.
class ModeloTocadiscos {
  ModeloTocadiscos([this.aspecto = Aspecto.pegatina]) {
    final a = aspecto;
    const ya = G.plintoAlto;
    plinto = Pieza(
      extruir(Perimetro.rectRedondeado(G.plintoHW, G.plintoHD, G.plintoRadio, segEsquina: 7), 0, ya),
      [a.plinto, a.plintoTapa, a.plintoTapa, a.plinto],
    );
    fijas = [
      Pieza(
        cilindro(G.platoR, ya, G.platoArriba, cx: G.platoX, cz: G.platoZ, segmentos: 56),
        [a.plato, a.plato, a.platoTapa, a.plato],
      ),
      Pieza(cilindro(0.36, ya, ya + 0.1, cx: G.pivX, cz: G.pivZ, segmentos: 36),
          [a.boton, a.boton, a.boton]),
      Pieza(cilindro(0.11, ya + 0.1, G.brazoY - 0.06, cx: G.pivX, cz: G.pivZ, segmentos: 20), [a.metal]),
      Pieza(cilindro(0.06, ya, G.brazoY - 0.08, cx: G.pivX, cz: G.reposoZ, segmentos: 14), [a.metal]),
      Pieza(caja(0.1, 0.05, G.brazoY - 0.1, G.brazoY - 0.05, cx: G.pivX, cz: G.reposoZ, radio: 0.02),
          [a.boton]),
      // Marcha/paro y velocidades.
      Pieza(caja(0.3, 0.15, ya, ya + 0.07, cx: -1.78, cz: 1.38, radio: 0.06), [a.boton]),
      Pieza(caja(0.11, 0.06, ya, ya + 0.05, cx: -1.3, cz: 1.53, radio: 0.03), [a.botonAcento]),
      Pieza(caja(0.11, 0.06, ya, ya + 0.05, cx: -1.02, cz: 1.53, radio: 0.03), [a.boton]),
      Pieza(cilindro(0.05, ya, ya + 0.03, cx: G.pilotoX, cz: G.pilotoZ, segmentos: 12), [a.piloto]),
      // Control de tono: carril y cursor.
      Pieza(caja(0.05, 0.5, ya, ya + 0.015, cx: 2.06, cz: -0.1, radio: 0.04), [a.vinilo]),
      Pieza(caja(0.11, 0.07, ya, ya + 0.09, cx: 2.06, cz: -0.18, radio: 0.03), [a.botonAcento]),
    ];
    eje = Pieza(cilindro(0.045, G.discoArriba - 0.02, G.discoArriba + 0.08, cx: G.platoX, cz: G.platoZ, segmentos: 12),
        [a.metal]);
    disco = Pieza(cilindro(G.discoR, G.platoArriba, G.discoArriba, segmentos: 56), [a.vinilo]);

    // El brazo, en su propio sistema: origen en el pivote, a lo largo de +Z.
    final tumbar = M4.rotX(math.pi / 2);
    const l = G.brazoL;
    contrapeso = Pieza(cilindro(0.17, -0.98, -0.62, segmentos: 28), [a.contrapeso], local: tumbar);
    tuboTrasero = Pieza(cilindro(0.045, -0.62, 0, segmentos: 12), [a.metal], local: tumbar);
    anillo = Pieza(cilindro(0.16, -0.07, 0.07, segmentos: 24), [a.metal]);
    tuboDelantero = Pieza(cilindro(0.045, 0, l - 0.36, segmentos: 12), [a.metal], local: tumbar);
    final cabeza = M4.traslacion(0, 0, l - 0.13) * M4.rotY(-0.42);
    capsula = Pieza(caja(0.075, 0.11, -0.13, -0.035, radio: 0.02), [a.capsula],
        local: M4.traslacion(0, 0, l - 0.1) * M4.rotY(-0.42));
    portacapsulas = Pieza(caja(0.13, 0.21, -0.035, 0.03, radio: 0.04), [a.portacapsulas], local: cabeza);

    huella = Perimetro.rectRedondeado(G.plintoHW, G.plintoHD, G.plintoRadio, segEsquina: 7);
  }

  final Aspecto aspecto;
  late final Pieza plinto;
  late final List<Pieza> fijas;
  late final Pieza eje, disco;
  late final Pieza contrapeso, tuboTrasero, anillo, tuboDelantero, capsula, portacapsulas;
  late final Perimetro huella;
}

/// Lo que se mueve: el giro del plato, el brazo y el cambio de disco.
///
/// Avanza solo mientras hay algo en marcha; parado no gasta ni un fotograma.
class EstadoTocadiscos extends ChangeNotifier {
  EstadoTocadiscos(this.disco);

  AlbumMusica disco;
  AlbumMusica? _siguiente;

  bool sonando = false;
  bool bucle = false;
  bool reducido = false;

  double giro = 0, omega = 0;
  double yaw = 0, _yawV = 0;
  double alto = 0.25, _altoV = 0;

  /// 0 quieto, 1 sale el disco viejo, 2 cae el nuevo.
  int _fase = 0;
  double _t = 0;
  double subida = 0, alfa = 1;

  /// Para saber dónde cae un toque (lo rellena el pintor).
  Path? siluetaDisco;
  Offset? brazoA, brazoB;

  static const double _rpm33 = 33.333 * 2 * math.pi / 60;

  void ponerDisco(AlbumMusica a) {
    if (a.id == (_siguiente ?? disco).id && _fase == 0) return;
    if (a.id == disco.id && _fase == 1) {
      // Se arrepiente antes de que salga: se queda el que estaba.
      _siguiente = null;
      _fase = 2;
      _t = 0.7;
      return;
    }
    _siguiente = a;
    if (_fase != 1) {
      _fase = 1;
      _t = 0;
    }
  }

  /// Avanza [dt] segundos. Devuelve si queda algo en marcha.
  bool avanzar(double dt, double progreso) {
    final quiereAguja = sonando && _fase == 0;
    final rObjetivo = bucle ? G.rBucle : G.rFuera - (G.rFuera - G.rDentro) * progreso.clamp(0.0, 1.0);
    final yawSurco = G.yawPara(rObjetivo);

    double yawObj, altoObj;
    if (quiereAguja) {
      final llegado = (yaw - yawSurco).abs() < 0.025;
      altoObj = llegado ? 0 : 1;
      // Primero se levanta, luego viaja: no se arrastra la aguja por el disco.
      yawObj = (!llegado && alto < 0.8) ? yaw : yawSurco;
    } else {
      altoObj = yaw.abs() < 0.02 ? 0.25 : 1;
      yawObj = alto > 0.8 ? 0 : yaw;
    }

    final wYaw = reducido ? 11.0 : 6.0, wAlto = reducido ? 16.0 : 10.0;
    _yawV += (wYaw * wYaw * (yawObj - yaw) - 2 * wYaw * _yawV) * dt;
    yaw += _yawV * dt;
    _altoV += (wAlto * wAlto * (altoObj - alto) - 2 * wAlto * _altoV) * dt;
    alto += _altoV * dt;

    final omegaObj = (sonando && _fase == 0) ? _rpm33 : 0.0;
    final tau = omegaObj > omega ? 0.5 : 1.0;
    omega += (omegaObj - omega) * (1 - math.exp(-dt / tau));
    if (omega < 0.004 && omegaObj == 0) omega = 0;
    giro = (giro + omega * dt) % (2 * math.pi);

    if (_fase == 1) {
      // Que salga cuando el brazo ya no está encima.
      if (yaw.abs() < 0.14 || _t > 0) {
        _t += dt / 0.32;
        subida = _t * _t * 1.5;
        alfa = (1 - _t).clamp(0.0, 1.0);
        if (_t >= 1) {
          disco = _siguiente ?? disco;
          _siguiente = null;
          _fase = 2;
          _t = 0;
        }
      }
    } else if (_fase == 2) {
      _t += dt / (reducido ? 0.3 : 0.55);
      final t = _t.clamp(0.0, 1.0);
      if (reducido) {
        subida = (1 - t) * 0.6;
      } else if (t < 0.72) {
        final c = t / 0.72;
        subida = (1 - c * c) * 1.6;
      } else {
        // Un botecito al posarse.
        subida = 0.07 * math.sin(math.pi * (t - 0.72) / 0.28);
      }
      alfa = (t * 2.5).clamp(0.0, 1.0);
      if (_t >= 1) {
        _fase = 0;
        subida = 0;
        alfa = 1;
      }
    }

    return omega > 0 ||
        (yaw - yawObj).abs() > 0.0005 ||
        _yawV.abs() > 0.0005 ||
        (alto - altoObj).abs() > 0.002 ||
        _altoV.abs() > 0.002 ||
        _fase != 0;
  }

  void avisar() => notifyListeners();

  /// La matriz del brazo en el mundo.
  M4 get matrizBrazo =>
      M4.traslacion(G.pivX, G.brazoY, G.pivZ) * M4.rotY(yaw) * M4.rotX(0.012 - 0.082 * alto);
}

/// Deja pasar como mucho un pintado cada [intervalo].
///
/// El reloj de un `Ticker` vuelve a cero cada vez que se arranca: si el tiempo
/// va hacia atrás, se trata como una vuelta nueva y se pinta. (Sin eso, tras
/// parar y volver a poner la aguja, la escena se quedaba congelada.)
class LimitadorPintado {
  LimitadorPintado([this.intervalo = const Duration(milliseconds: 15)]);

  final Duration intervalo;
  Duration? _ultimo;

  void reiniciar() => _ultimo = null;

  bool toca(Duration t) {
    final u = _ultimo;
    if (u != null && t >= u && t - u < intervalo) return false;
    _ultimo = t;
    return true;
  }
}

/// La cámara, con su inercia al soltar el dedo.
class OrbitaCamara extends ChangeNotifier {
  static const double azInicial = -0.36, elInicial = 0.76;
  // Más allá, el brazo se sale del encuadre por el lado del contrapeso.
  static const double azMin = -0.72, azMax = 0.62, elMin = 0.45, elMax = 1.1;

  final Camara cam = Camara(azimut: azInicial, elevacion: elInicial);
  double _azV = 0, _elV = 0;
  bool arrastrando = false;
  bool _volviendo = false;

  void arrastrar(Offset d) {
    _volviendo = false;
    cam.azimut = (cam.azimut - d.dx * 0.009).clamp(azMin, azMax);
    cam.elevacion = (cam.elevacion + d.dy * 0.007).clamp(elMin, elMax);
    notifyListeners();
  }

  void soltar(Velocity v, {required bool reducido}) {
    arrastrando = false;
    if (reducido) return;
    _azV = -v.pixelsPerSecond.dx * 0.009;
    _elV = v.pixelsPerSecond.dy * 0.007;
  }

  void volver() {
    _volviendo = true;
    _azV = _elV = 0;
  }

  bool avanzar(double dt) {
    if (_volviendo) {
      cam.azimut += (azInicial - cam.azimut) * (1 - math.exp(-dt * 7));
      cam.elevacion += (elInicial - cam.elevacion) * (1 - math.exp(-dt * 7));
      notifyListeners();
      if ((cam.azimut - azInicial).abs() < 0.0008 && (cam.elevacion - elInicial).abs() < 0.0008) {
        _volviendo = false;
      }
      return _volviendo;
    }
    if (_azV.abs() < 0.002 && _elV.abs() < 0.002) return false;
    cam.azimut = (cam.azimut + _azV * dt).clamp(azMin, azMax);
    cam.elevacion = (cam.elevacion + _elV * dt).clamp(elMin, elMax);
    final f = math.exp(-dt * 5);
    _azV *= f;
    _elV *= f;
    if (cam.azimut == azMin || cam.azimut == azMax) _azV = 0;
    if (cam.elevacion == elMin || cam.elevacion == elMax) _elV = 0;
    notifyListeners();
    return true;
  }
}

/// El tocadiscos en 3D. Se arrastra para girarlo, doble toque lo endereza y
/// un toque en el disco o en el brazo pone o quita la aguja.
class EscenaTocadiscos extends StatefulWidget {
  const EscenaTocadiscos({
    super.key,
    required this.disco,
    required this.sonando,
    required this.progreso,
    this.onTocarDisco,
  });

  final AlbumMusica disco;
  final bool sonando;
  final ValueListenable<double> progreso;
  final VoidCallback? onTocarDisco;

  @override
  State<EscenaTocadiscos> createState() => _EscenaTocadiscosState();
}

class _EscenaTocadiscosState extends State<EscenaTocadiscos> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final OrbitaCamara _orbita = OrbitaCamara();
  late final EstadoTocadiscos _estado = EstadoTocadiscos(widget.disco);
  final ModeloTocadiscos _modelo = ModeloTocadiscos();
  late final _Calcas _calcas = _Calcas(_modelo.aspecto);
  final Map<String, ui.Picture> _etiquetas = {};

  Duration? _ultimo;
  final LimitadorPintado _limitador = LimitadorPintado();

  @override
  void initState() {
    super.initState();
    _estado
      ..sonando = widget.sonando
      ..bucle = widget.disco.bucle;
    // Si ya suena al abrir, el brazo empieza en el disco y el plato en marcha:
    // la pantalla no tiene que «arrancar» cada vez que se entra.
    if (widget.sonando) {
      _estado
        ..yaw = G.yawPara(widget.disco.bucle
            ? G.rBucle
            : G.rFuera - (G.rFuera - G.rDentro) * widget.progreso.value.clamp(0.0, 1.0))
        ..alto = 0
        ..omega = 33.333 * 2 * math.pi / 60;
    }
    _despertar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _estado.reducido = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(EscenaTocadiscos old) {
    super.didUpdateWidget(old);
    _estado
      ..sonando = widget.sonando
      ..bucle = widget.disco.bucle;
    if (old.disco.id != widget.disco.id) _estado.ponerDisco(widget.disco);
    _despertar();
  }

  void _despertar() {
    if (_ticker.isActive) return;
    _ultimo = null;
    _limitador.reiniciar();
    _ticker.start();
  }

  void _tick(Duration t) {
    final dt = _ultimo == null ? 1 / 60 : ((t - _ultimo!).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _ultimo = t;
    final sigue = _estado.avanzar(dt, widget.progreso.value);
    final orbita = _orbita.avanzar(dt);
    // Como mucho 60 pintadas por segundo, también en pantallas de 120 Hz:
    // el disco a 33 rpm no gana nada con más y la batería sí lo nota.
    if (_limitador.toca(t) || !sigue) _estado.avisar();
    if (!sigue && !orbita) _ticker.stop();
  }

  void _toque(TapUpDetails d) {
    final p = d.localPosition;
    final enDisco = _estado.siluetaDisco?.contains(p) ?? false;
    var enBrazo = false;
    final a = _estado.brazoA, b = _estado.brazoB;
    if (a != null && b != null) {
      final ab = b - a;
      final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / ab.distanceSquared).clamp(0.0, 1.0);
      enBrazo = (a + ab * t - p).distance < 22;
    }
    if (enDisco || enBrazo) {
      HapticFeedback.selectionClick();
      widget.onTocarDisco?.call();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _orbita.dispose();
    _estado.dispose();
    _calcas.dispose();
    for (final p in _etiquetas.values) {
      p.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducido = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'Tocadiscos con ${widget.disco.titulo}. '
          '${widget.sonando ? 'Sonando' : 'Parado'}. Toca el disco para '
          '${widget.sonando ? 'parar' : 'ponerlo'}.',
      button: true,
      onTap: widget.onTocarDisco,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: _toque,
        onPanStart: (_) => _orbita.arrastrando = true,
        onPanUpdate: (d) => _orbita.arrastrar(d.delta),
        onPanEnd: (d) {
          _orbita.soltar(d.velocity, reducido: reducido);
          _despertar();
        },
        dragStartBehavior: DragStartBehavior.down,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _PintorFijo(_modelo, _orbita, _calcas),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _PintorMovil(_modelo, _orbita, _estado, _calcas, _etiquetas),
              ),
            ),
            // Enderezar la vista: solo aparece si se ha girado.
            Positioned(
              right: 4,
              bottom: 4,
              child: ListenableBuilder(
                listenable: _orbita,
                builder: (context, _) {
                  final girada = (_orbita.cam.azimut - OrbitaCamara.azInicial).abs() > 0.06 ||
                      (_orbita.cam.elevacion - OrbitaCamara.elInicial).abs() > 0.06;
                  final a = _modelo.aspecto;
                  return IgnorePointer(
                    ignoring: !girada,
                    child: AnimatedOpacity(
                      opacity: girada ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Tooltip(
                        message: 'Enderezar',
                        child: InkResponse(
                          radius: 24,
                          onTap: () {
                            _orbita.volver();
                            _despertar();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Icon(Icons.threesixty_rounded, size: 22, color: a.textoSuave),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lo que se pinta en 2D sobre superficies: la marca y los surcos. Se graba
/// una vez.
class _Calcas {
  _Calcas(this.aspecto)
      : tapa = _grabarTapa(aspecto),
        surcos = _gradienteSurcos(aspecto);

  final Aspecto aspecto;
  final ui.Picture tapa;
  final ui.Gradient surcos;

  void dispose() => tapa.dispose();

  /// En centésimas de unidad: así los trazos y el texto no trabajan con
  /// coordenadas diminutas.
  static ui.Picture _grabarTapa(Aspecto a) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final colorMarca = a.texto;
    final marca = TextPainter(
      text: TextSpan(
        text: 'MIRDaily',
        style: TextStyle(
          fontFamily: 'Lexend',
          fontSize: 17,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: colorMarca,
        ),
        children: [
          TextSpan(
            text: '   33 · 45',
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: colorMarca.withValues(alpha: 0.7)),
          ),
        ],
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Al frente, delante del plato: el plato es alto y tapa lo que queda
    // detrás de él según desde dónde se mire.
    marca.paint(c, const Offset(12, 150));
    return rec.endRecording();
  }

  static ui.Gradient _gradienteSurcos(Aspecto a) {
    final (c1, c2) = a.surcos;
    // Pocos y anchos: es un dibujo, no una foto.
    const anillos = 9;
    const r = G.discoR * 100;
    final colores = <Color>[Colors.transparent, Colors.transparent];
    final paradas = <double>[0, (G.etiquetaR * 100 + 3) / r];
    // Separaciones entre pistas: anillos un poco más claros.
    const pistas = [0.28, 0.52, 0.74];
    for (var i = 0; i <= anillos; i++) {
      final f = i / anillos;
      final radio = G.etiquetaR * 100 + 5 + f * (r - G.etiquetaR * 100 - 9);
      var c = i.isEven ? c1 : c2;
      if (pistas.any((p) => (f - p).abs() < 0.5 / anillos)) {
        c = Color.lerp(c2, Colors.white, 0.16)!;
      }
      colores.add(c);
      paradas.add(radio / r);
    }
    colores.add(c1);
    paradas.add(1);
    return ui.Gradient.radial(Offset.zero, r, colores, paradas);
  }
}

double _escalaTrazo(Size s) => (s.width / 360).clamp(0.8, 1.7);

Contorno _contorno(Aspecto a, Size s) {
  final c = a.contorno;
  return Contorno(c.color, c.grosor * _escalaTrazo(s), soloSilueta: c.soloSilueta);
}

M4 _plano(double x, double y, double z) => M4.planoHorizontal(x, y, z) * M4.escala(0.01, 0.01, 1);

/// Lo que solo cambia al mover la cámara: sombra, plinto, plato y mandos.
class _PintorFijo extends CustomPainter {
  _PintorFijo(this.modelo, this.orbita, this.calcas) : super(repaint: orbita);

  final ModeloTocadiscos modelo;
  final OrbitaCamara orbita;
  final _Calcas calcas;
  final Proyector _proyector = Proyector();

  @override
  void paint(Canvas canvas, Size size) {
    final cam = orbita.cam..preparar(size);
    final a = modelo.aspecto;
    final k = _escalaTrazo(size);
    final contorno = _contorno(a, size);
    final yo = M4.identidad();

    _sombra(canvas, cam, a, k);
    _proyector.dibujar(canvas, modelo.plinto, yo, cam, a.sombreador, contorno: contorno);
    sobrePlano(canvas, cam, _plano(0, G.plintoAlto + 0.001, 0), (c) => c.drawPicture(calcas.tapa));

    final orden = [...modelo.fijas]
      ..sort((p, q) => Proyector.profundidad(q, yo, cam).compareTo(Proyector.profundidad(p, yo, cam)));
    for (final p in orden) {
      _proyector.dibujar(canvas, p, yo, cam, a.sombreador, contorno: contorno);
    }
  }

  void _sombra(Canvas canvas, Camara cam, Aspecto a, double k) {
    final h = modelo.huella;
    // La sombra dura del kit: la huella desplazada, sin desenfoque.
    canvas.drawPath(
      Proyector.contornoEnSuelo(cam, h.xz, 0, desplazar: Offset(6 * k, 7 * k)),
      Paint()..color = a.contorno.color,
    );
  }

  @override
  bool shouldRepaint(_PintorFijo old) => old.modelo != modelo || old.calcas != calcas;
}

/// Lo que se mueve: el disco con su etiqueta, el brazo y el piloto.
class _PintorMovil extends CustomPainter {
  _PintorMovil(this.modelo, this.orbita, this.estado, this.calcas, this.etiquetas)
      : super(repaint: Listenable.merge([orbita, estado]));

  final ModeloTocadiscos modelo;
  final OrbitaCamara orbita;
  final EstadoTocadiscos estado;
  final _Calcas calcas;
  final Map<String, ui.Picture> etiquetas;
  final Proyector _proyector = Proyector();

  @override
  void paint(Canvas canvas, Size size) {
    final cam = orbita.cam..preparar(size);
    final a = modelo.aspecto;
    final contorno = _contorno(a, size);
    final yo = M4.identidad();
    final e = estado;

    // El eje queda debajo del disco mientras este vuela por encima.
    final ejeDebajo = e.subida > 0.06;
    if (ejeDebajo) _proyector.dibujar(canvas, modelo.eje, yo, cam, a.sombreador, contorno: contorno);

    final mundoDisco = M4.traslacion(G.platoX, e.subida, G.platoZ);
    final capa = e.alfa < 0.999;
    if (capa) {
      canvas.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: e.alfa));
    }
    _proyector.dibujar(canvas, modelo.disco, mundoDisco, cam, a.sombreador, contorno: contorno);
    sobrePlano(canvas, cam, _plano(G.platoX, G.discoArriba + 0.0015 + e.subida, G.platoZ), (c) {
      c.drawCircle(Offset.zero, G.discoR * 100 - 0.5, Paint()..shader = calcas.surcos);
      _brillo(c);
      c.save();
      c.rotate(e.giro);
      final etiqueta = etiquetas[e.disco.id] ??= grabarEtiqueta(e.disco);
      c.scale(G.etiquetaR);
      c.drawPicture(etiqueta);
      c.restore();
    });
    if (capa) canvas.restore();

    if (!ejeDebajo) _proyector.dibujar(canvas, modelo.eje, yo, cam, a.sombreador, contorno: contorno);

    final brazo = e.matrizBrazo;
    for (final p in [
      modelo.contrapeso,
      modelo.tuboTrasero,
      modelo.anillo,
      modelo.tuboDelantero,
      modelo.capsula,
      modelo.portacapsulas,
    ]) {
      _proyector.dibujar(canvas, p, brazo, cam, a.sombreador, contorno: contorno);
    }

    _piloto(canvas, cam, a, size);
    _apuntarImpactos(cam, brazo);
  }

  /// El reflejo del vinilo. No gira con el disco: es la luz de la habitación.
  void _brillo(Canvas c) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.85);
    c.drawArc(Rect.fromCircle(center: Offset.zero, radius: 114), math.pi + 0.3, 0.62, false, p..strokeWidth = 6);
    c.drawArc(Rect.fromCircle(center: Offset.zero, radius: 96), math.pi + 0.42, 0.32, false, p..strokeWidth = 4);
    c.drawArc(Rect.fromCircle(center: Offset.zero, radius: 114), 0.3, 0.3, false, p..strokeWidth = 4);
  }

  void _piloto(Canvas canvas, Camara cam, Aspecto a, Size size) {
    final luz = (estado.omega / (33.333 * 2 * math.pi / 60)).clamp(0.0, 1.0);
    if (luz < 0.05) return;
    final s = [0.0, 0.0];
    cam.proyectar(G.pilotoX, G.plintoAlto + 0.03, G.pilotoZ, s);
    final c = Offset(s[0], s[1]);
    final r = 9 * _escalaTrazo(size);
    canvas.drawCircle(
      c,
      r * 2.2,
      Paint()
        ..shader = ui.Gradient.radial(c, r * 2.2, [
          a.pilotoLuz.withValues(alpha: 0.55 * luz),
          a.pilotoLuz.withValues(alpha: 0),
        ]),
    );
    canvas.drawCircle(c, r * 0.32, Paint()..color = Color.lerp(a.pilotoLuz, Colors.white, 0.5 * luz)!);
  }

  void _apuntarImpactos(Camara cam, M4 brazo) {
    final borde = [
      for (var i = 0; i < 24; i++) ...[
        G.platoX + G.discoR * math.cos(i * math.pi / 12),
        G.platoZ + G.discoR * math.sin(i * math.pi / 12),
      ],
    ];
    estado.siluetaDisco = Proyector.contornoEnSuelo(cam, borde, G.discoArriba);
    final m = brazo.m, s = [0.0, 0.0];
    cam.proyectar(m[12], m[13], m[14], s);
    estado.brazoA = Offset(s[0], s[1]);
    const l = G.brazoL;
    cam.proyectar(m[8] * l + m[12], m[9] * l + m[13], m[10] * l + m[14], s);
    estado.brazoB = Offset(s[0], s[1]);
  }

  @override
  bool shouldRepaint(_PintorMovil old) =>
      old.modelo != modelo || old.calcas != calcas || old.estado != estado;
}
