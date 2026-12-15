/* ════════════════════════════════════════════════════════════════════════
   La salida del modo clásico: «preparados… listos… ¡ya!».

   Ocupa los 3 segundos de cuenta atrás que el servidor deja antes de la
   PRIMERA pregunta, igual que el cara a cara de los otros modos, así que no
   alarga la partida ni un milisegundo. El clásico premia acertar rápido, y por
   eso es una carrera: cada jugador es un médico en su calle de la pista, con su
   nombre y su avatar, y en el «¡ya!» salen todos disparados hacia la pregunta.

   ESTILO PLANO DE DIVULGACIÓN, el mismo del apretón de la pestaña: sin bordes
   de tinta, estadio de noche, formas redondas y sombreado a dos tonos con la
   luz arriba a la derecha (los focos). Va dentro de una tarjeta sticker para
   que no choque con el resto de la sala, que es beige.

   EL GUION (segundos hasta la primera pregunta = 3 − t):

     0,00 – 0,20  la tarjeta aparece; los médicos dan saltitos junto a los tacos
     0,28         «PREPARADOS»: se agachan, rodilla al suelo y manos en la línea
     1,30         «LISTOS»: suben la cadera y se quedan temblando; la cámara se
                  acerca y el público se calla
     2,28         «¡YA!»: fogonazo, sacudida y salen; cada uno con su reacción
     2,70 – 2,96  todo se funde al beige de la pregunta, que entra en el 3,00

   Si el evento llega tarde (red lenta, volver de segundo plano), la animación
   no empieza desde cero: arranca por donde va la cuenta de verdad.

   Todo va pintado, sin imágenes: no pesa en el APK. Solo los avatares, que
   ya están en caché porque son los mismos de la sala.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/services/haptics_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/sticker/sticker.dart';
import '../models/versus_models.dart';
import 'versus_avatar.dart';

part 'versus_ceremonia.dart';

/// Lo que dura el guion: los 3 s de cuenta atrás antes de la primera pregunta.
const double kDuracionSalida = 3.0;

// Momentos del guion, en segundos.
const double _tPreparados = 0.28;
const double _agacharIni = 0.34;
const double _agacharDur = 0.50;
const double _tListos = 1.30;
const double _subirDur = 0.32;
const double _tYa = 2.28;
const double _fundidoIni = 2.70;
const double _fundidoDur = 0.26;

/// Más calles no caben con el médico a un tamaño que se lea.
const int _maxCalles = 8;

/// Lo que rodea al estadio: la etiqueta de arriba y la tarjeta. Recibe las
/// preguntas de la partida, cuánto ha entrado ya la escena (de 0 a 1, en los
/// primeros 0,2 s) y la escena, que llena la caja que se le dé. Cada diseño
/// de la app pone el suyo; por defecto, [marcoPegatinaSalida].
typedef MarcoSalida = Widget Function(BuildContext context, int total, double entrada, Widget escena);

class VersusSalida extends StatefulWidget {
  final List<VersusPlayer> players;
  final String? meId;

  /// Preguntas de la partida, para la etiqueta de arriba.
  final int total;

  /// Milisegundos que faltaban para la primera pregunta al montarse.
  final int restanteMs;

  final MarcoSalida marco;

  const VersusSalida({
    super.key,
    required this.players,
    required this.meId,
    required this.total,
    required this.restanteMs,
    this.marco = marcoPegatinaSalida,
  });

  @override
  State<VersusSalida> createState() => _VersusSalidaState();
}

class _VersusSalidaState extends State<VersusSalida> with SingleTickerProviderStateMixin {
  late final Ticker _reloj = createTicker(_tic);

  /// Punto del guion en el que se entra. Negativo si la cuenta es más larga de
  /// lo previsto: entonces se espera en el primer fotograma.
  late final double _t0 = kDuracionSalida - widget.restanteMs / 1000;
  late double _t = _t0;

  @override
  void initState() {
    super.initState();
    _reloj.start();
  }

  void _tic(Duration pasado) {
    final antes = _t;
    final ahora = _t0 + pasado.inMicroseconds / 1e6;
    // Un toque en la mano con cada voz, pero solo si se la ve llegar: quien
    // entra tarde no recibe las que ya pasaron.
    if (_cruza(antes, ahora, _tPreparados) || _cruza(antes, ahora, _tListos)) HapticsService.light();
    if (_cruza(antes, ahora, _tYa)) HapticsService.medium();
    setState(() => _t = ahora);
    if (ahora > kDuracionSalida + 0.5) _reloj.stop();
  }

  static bool _cruza(double antes, double ahora, double marca) => antes < marca && ahora >= marca;

  @override
  void dispose() {
    _reloj.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return VersusSalidaFotograma(
      t: _t,
      players: widget.players,
      meId: widget.meId,
      total: widget.total,
      quieto: MediaQuery.disableAnimationsOf(context),
      marco: widget.marco,
    );
  }
}

/// La tarjeta pegatina de la app de siempre, con la X de salir a la derecha.
Widget marcoPegatinaSalida(BuildContext context, int total, double entrada, Widget escena) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
    child: Column(
      children: [
        // Deja libre la esquina de la X para salir de la partida.
        SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.only(left: 4, right: 48),
            child: Row(
              children: [
                const Icon(Icons.bolt_rounded, size: 18, color: AppColors.primaryDark),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'CLÁSICO · $total ${total == 1 ? 'PREGUNTA' : 'PREGUNTAS'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: kInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Transform.scale(
            scale: 0.96 + 0.04 * entrada,
            child: StickerCard(
              padding: EdgeInsets.zero,
              background: kCieloSalida,
              child: ClipRRect(borderRadius: const BorderRadius.all(Radius.circular(22)), child: escena),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Un fotograma suelto de la salida, en el segundo [t] del guion. Lo usa la
/// salida de verdad en cada tic, y sirve tal cual para capturas y pruebas.
class VersusSalidaFotograma extends StatelessWidget {
  final double t;
  final List<VersusPlayer> players;
  final String? meId;
  final int total;

  /// Sin movimiento (ajuste de accesibilidad): las posturas cambian a saltos,
  /// con cada voz, y no hay sacudida, fogonazo ni zoom.
  final bool quieto;

  final MarcoSalida marco;

  const VersusSalidaFotograma({
    super.key,
    required this.t,
    required this.players,
    required this.meId,
    required this.total,
    this.quieto = false,
    this.marco = marcoPegatinaSalida,
  });

  /// Los que salen en la pista. Con más de [_maxCalles] se queda fuera algún
  /// rival, nunca uno mismo.
  List<VersusPlayer> _corredores() {
    if (players.length <= _maxCalles) return players;
    final yo = players.where((p) => p.id == meId).toList();
    final resto = players.where((p) => p.id != meId).take(_maxCalles - yo.length);
    return [...yo, ...resto];
  }

  @override
  Widget build(BuildContext context) {
    final t = this.t.clamp(0.0, kDuracionSalida + 1);
    final entrada = _suave(_avance(t, 0, 0.2));
    final salida = _suave(_avance(t, _fundidoIni, _fundidoDur));
    final corredores = _corredores();

    return Semantics(
      label: 'Preparados, listos, ya: empieza la partida',
      child: Opacity(
        // Se funde a transparente, no a un color: debajo queda el fondo de la
        // pantalla de cada diseño, que es lo que se verá con la pregunta.
        opacity: (entrada * (1 - salida)).clamp(0.0, 1.0),
        child: marco(
          context,
          total,
          entrada,
          LayoutBuilder(builder: (context, caja) => _escena(caja.biggest, t, corredores)),
        ),
      ),
    );
  }

  Widget _escena(Size tam, double t, List<VersusPlayer> corredores) {
    final pista = _Pista(tam, corredores.length);
    final dibujo = quieto ? _aSaltos(t) : t;
    final aspectos = [for (var i = 0; i < corredores.length; i++) _Aspecto.de(corredores[i], i)];
    final yo = corredores.indexWhere((p) => p.id == meId);

    // Cámara: se acerca durante el «listos» y vuelve de golpe en el «¡ya!», con
    // una sacudida corta. Va por fuera del pintor para que las etiquetas de los
    // nombres se muevan con la pista.
    final tension = quieto ? 0.0 : _suave(_avance(t, _tListos, _tYa - _tListos));
    final vuelta = _suave(_avance(t, _tYa, 0.16));
    final zoom = 1 + 0.045 * tension * (1 - vuelta);
    final sacudida = quieto || t < _tYa ? 0.0 : 1 - _avance(t, _tYa, 0.26);
    final temblor = Offset(math.sin(t * 97) * 5, math.cos(t * 83) * 4) * sacudida;
    final foco = Offset(pista.inicio(pista.carriles ~/ 2), pista.yPista + (pista.yFin - pista.yPista) * 0.35);

    return Stack(
      fit: StackFit.expand,
      children: [
        Transform.translate(
          offset: temblor,
          child: Transform.scale(
            scale: zoom,
            alignment: Alignment(foco.dx / tam.width * 2 - 1, foco.dy / tam.height * 2 - 1),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ExcludeSemantics(
                  child: CustomPaint(
                    painter: _PintorSalida(t: dibujo, pista: pista, aspectos: aspectos, yo: yo, quieto: quieto),
                  ),
                ),
                for (var i = 0; i < corredores.length; i++)
                  _etiqueta(pista, i, corredores[i], aspectos[i], i == yo, t),
              ],
            ),
          ),
        ),
        ..._voz(tam, t),
      ],
    );
  }

  /// Sin movimiento: una postura fija por voz.
  static double _aSaltos(double t) {
    if (t < _tPreparados) return 0.1;
    if (t < _tListos) return 1.1;
    return 2.0;
  }

  /// Nombre y avatar en su calle, detrás de los tacos y pegados a ellos.
  Widget _etiqueta(_Pista pista, int i, VersusPlayer jugador, _Aspecto aspecto, bool esYo, double t) {
    final c = pista.carrilDe(i);
    final h = pista.alto(c);
    final aparece = _suave(_avance(t, 0.10 + 0.05 * i, 0.30));
    final alto = (h * 0.5).clamp(22.0, 38.0);
    final ancho = pista.finEtiqueta(c) - 10;
    if (ancho < 40) return const SizedBox.shrink();
    final letra = (alto * 0.40).clamp(10.0, 14.0);

    return Positioned(
      left: 10,
      width: ancho,
      top: pista.arriba(c) + (h - alto) / 2,
      child: Opacity(
        opacity: aparece,
        child: Transform.translate(
          offset: Offset(-14 * (1 - aparece), 0),
          child: Align(
            alignment: Alignment.centerRight,
            child: Container(
              height: alto,
              padding: const EdgeInsets.fromLTRB(2, 2, 10, 2),
              decoration: BoxDecoration(
                color: esYo ? Colors.white : const Color(0xCC141A48),
                borderRadius: BorderRadius.circular(alto / 2),
                border: Border.all(color: aspecto.equipo, width: 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VersusAvatar(player: jugador, size: alto - 8),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      jugador.nickname,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: esYo ? kInk : Colors.white,
                        fontSize: letra,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                  ),
                  if (esYo) ...[
                    const SizedBox(width: 6),
                    Text(
                      'TÚ',
                      style: TextStyle(
                        color: aspecto.equipoSombra,
                        fontSize: letra * 0.85,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                        height: 1.1,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// La voz del juez de salida, grande en el cielo, y la regla del modo debajo.
  List<Widget> _voz(Size tam, double t) {
    final String? texto;
    final double desde;
    if (t >= _tYa) {
      texto = '¡YA!';
      desde = _tYa;
    } else if (t >= _tListos) {
      texto = 'LISTOS';
      desde = _tListos;
    } else if (t >= _tPreparados) {
      texto = 'PREPARADOS';
      desde = _tPreparados;
    } else {
      texto = null;
      desde = 0;
    }

    final ya = texto == '¡YA!';
    final k = _avance(t, desde, 0.5);
    final escala = quieto ? 1.0 : 0.55 + 0.45 * Curves.elasticOut.transform(k);
    final regla = _suave(_avance(t, 0.35, 0.3));

    return [
      if (texto != null)
        Positioned(
          left: tam.width * 0.15,
          right: tam.width * 0.15,
          top: tam.height * 0.06,
          height: tam.height * 0.15,
          child: Opacity(
            opacity: _avance(t, desde, 0.08),
            child: Transform.scale(
              scale: escala,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  texto,
                  key: ValueKey(texto),
                  style: TextStyle(
                    color: ya ? _calido : Colors.white,
                    fontSize: ya ? 84 : 52,
                    fontWeight: FontWeight.w900,
                    letterSpacing: ya ? 2 : 3,
                    height: 1,
                    shadows: const [Shadow(color: Color(0x80060824), offset: Offset(0, 4))],
                  ),
                ),
              ),
            ),
          ),
        ),
      Positioned(
        left: tam.width * 0.15,
        right: tam.width * 0.15,
        top: tam.height * 0.215,
        child: Opacity(
          opacity: regla * 0.8,
          child: const Text(
            'Acertar rápido da más puntos',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    ];
  }
}

// ---- Paleta ------------------------------------------------------------------------------------------

/// El azul noche de arriba del estadio: el fondo de la tarjeta que lo enmarque.
const Color kCieloSalida = Color(0xFF0E1238);
const Color _cieloAbajo = Color(0xFF26215E);
const Color _estrella = Color(0xFFB4BEFF);
const Color _calido = Color(0xFFFFC65C);
const Color _foco = Color(0xFFFFF4D0);
const Color _mastil = Color(0xFF2A2F63);
const Color _grada = Color(0xFF1A1D4A);
const Color _gradaRaya = Color(0xFF22265A);
const Color _valla = Color(0xFF0F1235);
const Color _cesped = Color(0xFF1D5440);
const Color _cespedRaya = Color(0xFF22604A);
const Color _tartanLejos = Color(0xFF9A3D2B);
const Color _tartanCerca = Color(0xFFCF573C);
const Color _taco = Color(0xFF9AA3B5);
const Color _tacoRail = Color(0xFF5D6577);
const Color _polvo = Color(0xFFE9A28A);

const Color _bata = Color(0xFFF2F5FF);
const Color _bataSombra = Color(0xFFBEC6E8);
const Color _bataLejos = Color(0xFFB3BBDD);
const Color _bataLejosSombra = Color(0xFF8E97BF);
const Color _zapa = Color(0xFFEEF1F6);
const Color _zapaSombra = Color(0xFFB9C1D0);
const Color _tubo = Color(0xFF283062);
const Color _campana = Color(0xFFD7DDF3);
const Color _boca = Color(0xFF3A1A2C);
const Color _pupila = Color(0xFF1B1F3B);

const List<(Color, Color)> _equipos = [
  (Color(0xFFFF6F61), Color(0xFFD24E46)),
  (Color(0xFF2EC4B6), Color(0xFF1E978C)),
  (Color(0xFFFFB627), Color(0xFFCF8A0C)),
  (Color(0xFF9B5DE5), Color(0xFF7440B8)),
  (Color(0xFF4EA8DE), Color(0xFF2F7FB3)),
  (Color(0xFF57CC99), Color(0xFF35A274)),
  (Color(0xFFF15BB5), Color(0xFFC23D8D)),
  (Color(0xFFFF9F1C), Color(0xFFD27A06)),
];

const List<(Color, Color, Color)> _pieles = [
  (Color(0xFFF7C59F), Color(0xFFDB9E78), Color(0xFFFFDDBF)),
  (Color(0xFFE0A47A), Color(0xFFBF8159), Color(0xFFF2C29C)),
  (Color(0xFF9F6646), Color(0xFF7C4B31), Color(0xFFBE8661)),
  (Color(0xFF6B4430), Color(0xFF4F2F20), Color(0xFF8A5C43)),
  (Color(0xFFFAD7C0), Color(0xFFE0B399), Color(0xFFFFE9DA)),
];

const List<Color> _pelos = [
  Color(0xFF3B2A22),
  Color(0xFF221815),
  Color(0xFF6B4A2B),
  Color(0xFFD9A85B),
  Color(0xFF1A1A1A),
];

const List<Color> _publico = [
  Color(0xFF6C5BA8),
  Color(0xFF4F6BB0),
  Color(0xFF8A4F7D),
  Color(0xFF3F7F8C),
  Color(0xFFA0685A),
];

/// Lo que cambia de un médico a otro. El color va por orden de la sala; la
/// piel, el pelo y la coleta salen del id, así que cada jugador se ve igual en
/// todos los móviles.
class _Aspecto {
  final Color equipo;
  final Color equipoSombra;
  final Color piel;
  final Color pielSombra;
  final Color pielLuz;
  final Color pelo;
  final bool coleta;

  const _Aspecto({
    required this.equipo,
    required this.equipoSombra,
    required this.piel,
    required this.pielSombra,
    required this.pielLuz,
    required this.pelo,
    required this.coleta,
  });

  factory _Aspecto.de(VersusPlayer jugador, int orden) => _Aspecto.porId(jugador.id, orden);

  factory _Aspecto.porId(String id, int orden) {
    final h = _hash(id);
    final (equipo, sombra) = _equipos[orden % _equipos.length];
    final (piel, pielSombra, pielLuz) = _pieles[h % _pieles.length];
    return _Aspecto(
      equipo: equipo,
      equipoSombra: sombra,
      piel: piel,
      pielSombra: pielSombra,
      pielLuz: pielLuz,
      pelo: _pelos[(h ~/ 7) % _pelos.length],
      coleta: (h ~/ 41).isEven,
    );
  }
}

/// FNV-1a: estable entre ejecuciones y dispositivos, al revés que hashCode.
int _hash(String s) {
  var h = 0x811c9dc5;
  for (final u in s.codeUnits) {
    h ^= u;
    h = (h * 0x01000193) & 0x7fffffff;
  }
  return h;
}

// ---- Utilidades -------------------------------------------------------------------------------------

double _avance(double t, double desde, double dur) => ((t - desde) / dur).clamp(0.0, 1.0);
double _suave(double x) => x * x * (3 - 2 * x);

double _ruido(int semilla) {
  final x = math.sin(semilla * 12.9898 + 78.233) * 43758.5453;
  return x - x.floorToDouble();
}

/// Cápsula de [a] (radio [ra]) a [b] (radio [rb]), como una sola forma.
Path _capsula(Offset a, Offset b, double ra, double rb) {
  final d = b - a;
  final largo = d.distance;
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

/// Articulación intermedia por cinemática inversa de dos huesos. Con [lado]
/// = 1 un miembro que cuelga dobla hacia atrás (el codo); con −1, hacia
/// delante (la rodilla).
Offset _articulacion(Offset raiz, Offset punta, double l1, double l2, double lado) {
  final d = (punta - raiz).distance.clamp((l1 - l2).abs() + 0.1, l1 + l2 - 0.1);
  final cosA = ((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)).clamp(-1.0, 1.0);
  final a = math.acos(cosA);
  final theta = math.atan2(punta.dy - raiz.dy, punta.dx - raiz.dx);
  return raiz + Offset(math.cos(theta + lado * a), math.sin(theta + lado * a)) * l1;
}

// ---- La pista ---------------------------------------------------------------------------------------

/// Dónde cae cada cosa en la tarjeta. La comparten el pintor y las etiquetas,
/// para que los nombres se queden pegados a su calle.
///
/// Una calle por jugador (y una vacía al fondo si son dos, para que no salgan
/// gigantes). Las de arriba quedan más lejos: son más estrechas y su médico,
/// más pequeño. El nombre de cada uno va a la izquierda, detrás de los tacos,
/// como en los rótulos de una final: así el que corre nunca pasa por debajo.
class _Pista {
  final Size size;
  final int jugadores;
  late final int carriles = math.max(jugadores, 3);
  late final int primero = carriles - jugadores;
  late final double yGradas = size.height * 0.30;
  late final double yVallas = size.height * 0.455;
  late final double yCesped = size.height * 0.49;
  late final double yPista = size.height * 0.51;
  late final double yFin = size.height;
  final List<double> _arriba = [];
  final List<double> _alto = [];

  _Pista(this.size, this.jugadores) {
    final pesos = [for (var c = 0; c < carriles; c++) 0.74 + 0.26 * c / math.max(1, carriles - 1)];
    final suma = pesos.fold(0.0, (a, b) => a + b);
    var y = yPista;
    for (final p in pesos) {
      final h = (yFin - yPista) * p / suma;
      _arriba.add(y);
      _alto.add(h);
      y += h;
    }
  }

  int carrilDe(int jugador) => primero + jugador;
  double arriba(int c) => _arriba[c];
  double alto(int c) => _alto[c];

  /// Profundidad de 0 (la calle del fondo) a 1 (la de delante).
  double fondo(int c) => c / math.max(1, carriles - 1);

  /// Donde apoyan los pies.
  double suelo(int c) => _arriba[c] + _alto[c] * 0.66;

  /// La línea de salida, un poco inclinada por la perspectiva. Está lo bastante
  /// a la derecha para que quepa una etiqueta legible detrás de los tacos.
  double inicio(int c) => _linea + ((carriles - 1) / 2 - c) * 3.0;

  late final double _linea = math.max(size.width * 0.5, 10 + _etiquetaMin + 62 * escala(carriles - 1) + 6);
  static const double _etiquetaMin = 150;

  /// Donde acaba el hueco de la etiqueta de la calle [c]: justo antes del taco
  /// de atrás.
  double finEtiqueta(int c) => inicio(c) - 62 * escala(c) - 6;

  /// Píxeles por unidad del dibujo del médico (que mide 100 de pie). Con pocos
  /// jugadores las calles son anchas, pero el médico no crece sin límite.
  double escala(int c) => math.min(_alto[c] * 1.42, size.height * 0.19) / 100;
}

// ---- Las posturas -----------------------------------------------------------------------------------

/// Una postura del médico, de perfil y mirando a la derecha. Unidades del
/// dibujo: los pies en y = 0, la cabeza en y ≈ −100 y la línea de salida en
/// x = 0. Rodillas y codos no se guardan: salen por cinemática inversa.
class _Pose {
  final Offset cadera;

  /// Inclinación del tronco: 0 erguido, π/2 horizontal hacia delante.
  final double tronco;

  /// Cabeza respecto al tronco (positivo = hacia abajo, mirando al suelo).
  final double cabeza;
  final Offset pieCerca;
  final Offset pieLejos;
  final Offset manoCerca;
  final Offset manoLejos;

  /// 0 boca cerrada, 1 gritando.
  final double boca;

  /// 0 cara tranquila, 1 ceño fruncido.
  final double ceno;

  /// 0 parado, 1 a toda velocidad: echa atrás la bata y la coleta.
  final double viento;

  const _Pose({
    required this.cadera,
    required this.tronco,
    required this.cabeza,
    required this.pieCerca,
    required this.pieLejos,
    required this.manoCerca,
    required this.manoLejos,
    this.boca = 0,
    this.ceno = 0,
    this.viento = 0,
  });

  static _Pose mezcla(_Pose a, _Pose b, double f) {
    Offset o(Offset x, Offset y) => Offset.lerp(x, y, f)!;
    double d(double x, double y) => x + (y - x) * f;
    return _Pose(
      cadera: o(a.cadera, b.cadera),
      tronco: d(a.tronco, b.tronco),
      cabeza: d(a.cabeza, b.cabeza),
      pieCerca: o(a.pieCerca, b.pieCerca),
      pieLejos: o(a.pieLejos, b.pieLejos),
      manoCerca: o(a.manoCerca, b.manoCerca),
      manoLejos: o(a.manoLejos, b.manoLejos),
      boca: d(a.boca, b.boca),
      ceno: d(a.ceno, b.ceno),
      viento: d(a.viento, b.viento),
    );
  }

  _Pose mueve({Offset cadera = Offset.zero, Offset pieCerca = Offset.zero, Offset pieLejos = Offset.zero,
          Offset manoCerca = Offset.zero, Offset manoLejos = Offset.zero}) =>
      _Pose(
        cadera: this.cadera + cadera,
        tronco: tronco,
        cabeza: cabeza,
        pieCerca: this.pieCerca + pieCerca,
        pieLejos: this.pieLejos + pieLejos,
        manoCerca: this.manoCerca + manoCerca,
        manoLejos: this.manoLejos + manoLejos,
        boca: boca,
        ceno: ceno,
        viento: viento,
      );
}

// Medidas del cuerpo, en unidades del dibujo.
const double _muslo = 24;
const double _pierna = 24;
const double _brazo = 20;
const double _antebrazo = 20;
const double _espalda = 30;

/// De pie junto a los tacos, esperando.
const _dePie = _Pose(
  cadera: Offset(-32, -47),
  tronco: 0.06,
  cabeza: 0,
  pieCerca: Offset(-27, 0),
  pieLejos: Offset(-37, 0),
  manoCerca: Offset(-24, -47),
  manoLejos: Offset(-35, -48),
);

/// «Preparados»: rodilla de atrás al suelo, manos en la línea.
const _preparados = _Pose(
  cadera: Offset(-29, -24),
  tronco: 1.047,
  cabeza: 0.5,
  pieCerca: Offset(-28, -2),
  pieLejos: Offset(-50, -5),
  manoCerca: Offset(-2, 0),
  manoLejos: Offset(-0.5, 0),
  ceno: 0.4,
);

/// «Listos»: cadera arriba, por encima de los hombros, y el peso en las manos.
const _listos = _Pose(
  cadera: Offset(-28, -42.4),
  tronco: 1.65,
  cabeza: -0.05,
  pieCerca: Offset(-28, -2),
  pieLejos: Offset(-50, -5),
  manoCerca: Offset(-2, 0),
  manoLejos: Offset(-0.5, 0),
  ceno: 1,
);

/// Reacción al disparo de cada corredor: nadie sale a la vez que otro.
double _reaccion(int k) => 0.02 + _ruido(k * 13 + 5) * 0.07;

/// Lo que tarda cada uno en cruzar la tarjeta tras salir: alguien va delante.
double _cruce(int k) => 0.46 + _ruido(k * 17 + 9) * 0.12;

/// Postura del corredor [k] en el segundo [t], y cuánto ha avanzado ya (en
/// unidades del dibujo) desde la línea de salida.
(_Pose, double) _poseEn(double t, int k, double recorrido) {
  final dk = _ruido(k * 7 + 1) * 0.08;

  // Saltitos de espera: cada uno a su ritmo, alternando los pies.
  final fase = 2 * math.pi * (2.2 * t + _ruido(k * 3 + 2));
  final s = math.sin(fase);
  var p = _dePie.mueve(
    cadera: Offset(0, -1.6 * s.abs()),
    pieCerca: Offset(0, -3 * math.max(0, s)),
    pieLejos: Offset(0, -3 * math.max(0, -s)),
    manoCerca: Offset(0, 2 * math.sin(fase * 2)),
    manoLejos: Offset(0, 2 * math.cos(fase * 2)),
  );

  final agacha = _suave(_avance(t, _agacharIni + dk, _agacharDur));
  if (agacha > 0) {
    p = _Pose.mezcla(p, _preparados, agacha);
    // El pie de atrás se levanta para ir al taco, no se arrastra.
    p = p.mueve(pieLejos: Offset(0, -9 * math.sin(math.pi * agacha)));
    // Respiración mientras esperan agachados.
    p = p.mueve(cadera: Offset(0, 0.7 * math.sin(2 * math.pi * 1.4 * t + k) * agacha));
  }

  final sube = _suave(_avance(t, _tListos + 0.04 + dk * 0.6, _subirDur));
  if (sube > 0) {
    p = _Pose.mezcla(p, _listos, sube);
    // Tensión: un temblor fino que crece mientras dura el silencio.
    final tension = _avance(t, _tListos + 0.3, 0.6) * sube;
    p = p.mueve(cadera: Offset(math.sin(t * 61 + k) * 0.5, math.cos(t * 53 + k) * 0.5) * tension);
  }

  final tt = t - _tYa - _reaccion(k);
  if (tt <= 0) return (p, 0);

  // A correr. La zancada se acelera y el tronco se va levantando.
  final ciclos = 3.0 * tt + 2.6 * tt * tt;
  final a = 2 * math.pi * ciclos;
  final tronco = 1.0 + (0.38 - 1.0) * _suave((tt / 0.42).clamp(0.0, 1.0));
  final bote = math.sin(2 * a).abs();
  final cadera = Offset(-14, -43 - 2.2 * bote);
  final hombro = cadera + Offset(math.sin(tronco), -math.cos(tronco)) * _espalda;

  Offset pie(double fa) {
    final s = math.sin(fa);
    return Offset(cadera.dx + 4 + 19 * math.cos(fa), s > 0 ? 0 : 15 * s);
  }

  Offset mano(double fa) {
    final sw = 1.1 * math.cos(fa);
    return hombro + Offset(20 * math.sin(sw), 22 * math.cos(sw) - 4);
  }

  final carrera = _Pose(
    cadera: cadera,
    tronco: tronco,
    cabeza: -0.1,
    pieCerca: pie(a),
    pieLejos: pie(a + math.pi),
    // Cada brazo va al revés que la pierna de su lado.
    manoCerca: mano(a + math.pi),
    manoLejos: mano(a),
    boca: tt < 0.3 ? 1 : 0.4,
    ceno: 1,
    viento: (tt / 0.2).clamp(0.0, 1.0),
  );

  final arranque = _suave((tt / 0.1).clamp(0.0, 1.0));
  final avance = 0.5 * (2 * recorrido / math.pow(_cruce(k), 2)) * tt * tt;
  return (_Pose.mezcla(p, carrera, arranque), avance);
}

// ---- El pintor --------------------------------------------------------------------------------------

class _PintorSalida extends CustomPainter with _Estadio, _Medico {
  @override
  final double t;
  final _Pista pista;
  final List<_Aspecto> aspectos;
  final int yo;
  final bool quieto;

  _PintorSalida({
    required this.t,
    required this.pista,
    required this.aspectos,
    required this.yo,
    required this.quieto,
  });

  @override
  double get yGradas => pista.yGradas;
  @override
  double get yVallas => pista.yVallas;
  @override
  double get yCesped => pista.yCesped;
  @override
  double get yFocos => pista.size.height * 0.20;

  /// El público bota, se calla con el «listos» y estalla con el «¡ya!».
  @override
  double get animoPublico => t < _tListos
      ? 1.0
      : t < _tYa
          ? 0.12
          : 2.2;
  @override
  int get flashesPublico => t >= _tYa ? 16 : 7;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Se pinta de más por los bordes: la sacudida y el zoom no deben destapar
    // nada.
    final todo = Rect.fromLTRB(-24, -24, w + 24, h + 24);

    _cielo(canvas, todo, w, h);
    _focos(canvas, w, h);
    _gradas(canvas, w, h);
    _vallas(canvas, w);
    _cespedYPista(canvas, w, h);
    _salidaYa(canvas, w, h);

    for (var i = 0; i < aspectos.length; i++) {
      _corredor(canvas, i, w);
    }

    // Fogonazo del disparo.
    if (!quieto && t >= _tYa) {
      final f = _avance(t, _tYa, 0.14);
      if (f < 1) canvas.drawRect(todo, Paint()..color = Colors.white.withValues(alpha: 0.35 * (1 - f)));
    }
  }

  void _cespedYPista(Canvas c, double w, double h) {
    c.drawRect(Rect.fromLTRB(-24, pista.yCesped, w + 24, pista.yPista), Paint()..color = _cesped);
    c.drawRect(
      Rect.fromLTRB(-24, pista.yCesped + (pista.yPista - pista.yCesped) * 0.45, w + 24, pista.yPista),
      Paint()..color = _cespedRaya,
    );

    for (var cc = 0; cc < pista.carriles; cc++) {
      final arriba = pista.arriba(cc);
      final alto = pista.alto(cc);
      final miCalle = yo >= 0 && cc == pista.carrilDe(yo);
      var color = Color.lerp(_tartanLejos, _tartanCerca, pista.fondo(cc))!;
      if (miCalle) color = Color.lerp(color, const Color(0xFFF28A6C), 0.45)!;
      c.drawRect(Rect.fromLTRB(-24, arriba, w + 24, arriba + alto + (cc == pista.carriles - 1 ? 24 : 0)),
          Paint()..color = color);
    }

    // Foco sobre la calle propia.
    if (yo >= 0) {
      final cc = pista.carrilDe(yo);
      final centro = Offset(pista.inicio(cc) - pista.alto(cc) * 0.2, pista.suelo(cc));
      final radio = pista.alto(cc) * 1.8;
      c.drawOval(
        Rect.fromCenter(center: centro, width: radio * 2, height: pista.alto(cc) * 1.3),
        Paint()
          ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: centro, radius: radio)),
      );
    }

    // Líneas de calle, más gruesas cuanto más cerca.
    for (var cc = 0; cc <= pista.carriles; cc++) {
      final y = cc < pista.carriles ? pista.arriba(cc) : h - 1;
      final cerca = cc / pista.carriles;
      c.drawLine(
        Offset(-24, y),
        Offset(w + 24, y),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.85)
          ..strokeWidth = 1.0 + 1.4 * cerca,
      );
    }

    // Línea de salida.
    for (var cc = 0; cc < pista.carriles; cc++) {
      final x = pista.inicio(cc);
      final arriba = pista.arriba(cc);
      c.drawLine(
        Offset(x, arriba),
        Offset(x, arriba + pista.alto(cc)),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 2.2 + 1.8 * pista.fondo(cc),
      );
    }
  }

  /// Estallido amarillo detrás del «¡YA!».
  void _salidaYa(Canvas c, double w, double h) {
    if (quieto || t < _tYa) return;
    final f = _avance(t, _tYa, 0.55);
    if (f >= 1) return;
    final centro = Offset(w / 2, h * 0.135);
    final radio = w * (0.18 + 0.32 * Curves.easeOut.transform(f));
    final pintura = Paint()..color = _calido.withValues(alpha: 0.35 * (1 - f));
    for (var i = 0; i < 12; i++) {
      final ang = i * 2 * math.pi / 12 + f * 0.6;
      final path = Path()
        ..moveTo(centro.dx + math.cos(ang - 0.08) * radio * 0.35, centro.dy + math.sin(ang - 0.08) * radio * 0.35)
        ..lineTo(centro.dx + math.cos(ang) * radio, centro.dy + math.sin(ang) * radio)
        ..lineTo(centro.dx + math.cos(ang + 0.08) * radio * 0.35, centro.dy + math.sin(ang + 0.08) * radio * 0.35)
        ..close();
      c.drawPath(path, pintura);
    }
    c.drawCircle(
      centro,
      radio,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * (1 - f)
        ..color = _calido.withValues(alpha: 0.6 * (1 - f)),
    );
  }

  void _corredor(Canvas c, int i, double w) {
    final cc = pista.carrilDe(i);
    final esc = pista.escala(cc);
    final x0 = pista.inicio(cc);
    // Lo que tiene que correr para salir por la derecha, cuerpo incluido.
    final recorrido = (w - x0) / esc + 70;
    final (pose, avance) = _poseEn(t, i, recorrido);
    final a = aspectos[i];

    c.save();
    c.translate(x0, pista.suelo(cc));
    c.scale(esc);

    _tacos(c);
    if (avance > 0) _polvoYEstela(c, avance, pose.viento, i);

    c.translate(avance, 0);
    _cuerpo(c, pose, a, i);
    c.restore();
  }

  /// Los tacos de salida: se quedan en la línea cuando el médico se va.
  void _tacos(Canvas c) {
    c.drawLine(const Offset(-60, -0.5), const Offset(-22, -0.5), Paint()
      ..color = _tacoRail
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round);
    for (final x in [-28.0, -50.0]) {
      final taco = Path()
        ..moveTo(x - 6, 0)
        ..lineTo(x + 4, 0)
        ..lineTo(x - 4, -7)
        ..close();
      _dosTonos(c, taco, _taco, _tacoRail, const Offset(0.8, -0.8));
    }
  }

  /// Polvo en los tacos y rayas de velocidad detrás del que corre.
  void _polvoYEstela(Canvas c, double avance, double viento, int k) {
    final tt = t - _tYa - _reaccion(k);
    final f = (tt / 0.45).clamp(0.0, 1.0);
    if (f < 1) {
      for (var j = 0; j < 4; j++) {
        final r = 3 + 12 * f + j * 2;
        c.drawCircle(
          Offset(-34 + j * 7 - 10 * f, -3 - 6 * f - j * 2),
          r,
          Paint()..color = _polvo.withValues(alpha: 0.42 * (1 - f)),
        );
      }
    }
    if (quieto) return;
    final estela = Paint()
      ..color = Colors.white.withValues(alpha: 0.35 * viento)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var j = 0; j < 4; j++) {
      final y = -18.0 - j * 17;
      final largo = 30 + _ruido(k * 5 + j) * 40;
      final fin = avance - 46 - j * 6;
      if (fin < -40) continue;
      c.drawLine(Offset(fin - largo * viento, y), Offset(fin, y), estela);
    }
  }

  @override
  bool shouldRepaint(_PintorSalida old) =>
      old.t != t || old.yo != yo || old.quieto != quieto || old.pista.size != pista.size || old.aspectos != aspectos;
}

// ---- El estadio y el médico, compartidos ---------------------------------------------------------------

// La luz viene de los focos, arriba a la derecha.
const Offset _luzFocos = Offset(1.4, -1.6);

/// El estadio de fondo: cielo, focos, público con flashes y vallas. Lo pintan la salida y la ceremonia
/// del podio, cada una con su reparto de alturas y su ánimo del público.
mixin _Estadio {
  double get t;
  double get yGradas;
  double get yVallas;
  double get yCesped;
  double get yFocos;

  /// Cuánto bota el público: 0 callado, 1 normal, 2 o más a tope.
  double get animoPublico;

  /// Cuántos huecos disparan flashes de cámara.
  int get flashesPublico;

  void _cielo(Canvas c, Rect todo, double w, double h) {
    c.drawRect(
      todo,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [kCieloSalida, _cieloAbajo],
        ).createShader(Rect.fromLTWH(0, 0, w, yGradas)),
    );
    for (var i = 0; i < 18; i++) {
      final x = _ruido(i * 3 + 1) * w;
      final y = _ruido(i * 5 + 2) * yGradas * 0.9;
      final brillo = 0.35 + 0.35 * math.sin(2 * math.pi * (t * 0.8 + _ruido(i * 11 + 4)));
      c.drawCircle(Offset(x, y), 0.6 + _ruido(i * 7 + 3) * 0.9, Paint()..color = _estrella.withValues(alpha: brillo));
    }
  }

  void _focos(Canvas c, double w, double h) {
    for (final lado in [0.07, 0.93]) {
      final x = w * lado;
      final panel = Rect.fromCenter(center: Offset(x, yFocos), width: w * 0.13, height: h * 0.04);

      // Haz de luz hacia la pista: muy suave, para dar ambiente de estadio.
      final izquierdo = lado < 0.5;
      final haz = Path()
        ..moveTo(panel.left, panel.bottom)
        ..lineTo(panel.right, panel.bottom)
        ..lineTo(w * (izquierdo ? 0.78 : 0.95), h)
        ..lineTo(w * (izquierdo ? 0.05 : 0.22), h)
        ..close();
      c.drawPath(
        haz,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_foco.withValues(alpha: 0.10), _foco.withValues(alpha: 0)],
          ).createShader(Rect.fromLTRB(0, panel.bottom, w, h)),
      );

      c.drawRect(Rect.fromLTRB(x - 1.6, panel.bottom, x + 1.6, yVallas), Paint()..color = _mastil);
      c.drawCircle(
        panel.center,
        w * 0.16,
        Paint()
          ..shader = RadialGradient(colors: [_foco.withValues(alpha: 0.30), _foco.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: panel.center, radius: w * 0.16)),
      );
      c.drawRRect(RRect.fromRectAndRadius(panel, const Radius.circular(3)), Paint()..color = const Color(0xFF3A3F7A));
      for (var fila = 0; fila < 2; fila++) {
        for (var col = 0; col < 4; col++) {
          final centro = Offset(
            panel.left + panel.width * (col + 0.5) / 4,
            panel.top + panel.height * (fila + 0.5) / 2,
          );
          c.drawCircle(centro, panel.height * 0.2, Paint()..color = _foco);
        }
      }
    }
  }

  /// Público: un mosaico de cabezas que bota. Se calla con el «listos» y
  /// estalla con el «¡ya!», con flashes de cámara por todas partes.
  void _gradas(Canvas c, double w, double h) {
    final arriba = yGradas;
    final abajo = yVallas;
    final grada = Path()
      ..moveTo(-24, arriba + 10)
      ..quadraticBezierTo(w / 2, arriba - 8, w + 24, arriba + 10)
      ..lineTo(w + 24, abajo)
      ..lineTo(-24, abajo)
      ..close();
    c.drawPath(grada, Paint()..color = _grada);

    final animo = animoPublico;
    final puntos = [for (var i = 0; i < _publico.length; i++) <Offset>[]];
    const paso = 10.0;
    var fila = 0;
    for (var y = arriba + 12; y < abajo - 4; y += 9, fila++) {
      final desfase = fila.isEven ? 0.0 : paso / 2;
      for (var x = -paso + desfase; x < w + paso; x += paso) {
        final semilla = fila * 131 + (x / paso).round();
        final bota = math.max(0.0, math.sin(2 * math.pi * (1.8 * t + _ruido(semilla))));
        puntos[(_ruido(semilla + 7) * _publico.length).floor() % _publico.length]
            .add(Offset(x + (_ruido(semilla + 3) - 0.5) * 3, y - 1.6 * bota * animo));
      }
      c.drawLine(Offset(-24, y + 3.6), Offset(w + 24, y + 3.6), Paint()
        ..color = _gradaRaya
        ..strokeWidth = 1);
    }
    for (var i = 0; i < puntos.length; i++) {
      c.drawPoints(
        ui.PointMode.points,
        puntos[i],
        Paint()
          ..color = _publico[i].withValues(alpha: 0.6)
          ..strokeWidth = 6.2
          ..strokeCap = StrokeCap.round,
      );
    }

    // Flashes de cámara: cada hueco dispara uno de vez en cuando.
    final huecos = flashesPublico;
    for (var i = 0; i < huecos; i++) {
      final periodo = 0.42 + _ruido(i * 5 + 1) * 0.3;
      final vez = ((t + _ruido(i * 9 + 2) * periodo) / periodo).floor();
      final local = (t + _ruido(i * 9 + 2) * periodo) - vez * periodo;
      if (local > 0.1) continue;
      final semilla = i * 977 + vez * 31;
      final p = Offset(_ruido(semilla) * w, arriba + 12 + _ruido(semilla + 1) * (abajo - arriba - 18));
      final a = 1 - local / 0.1;
      final r = 5.0 * a;
      final pintura = Paint()..color = Colors.white.withValues(alpha: a);
      c.drawCircle(p, r * 0.45, pintura);
      c.drawPath(
        Path()
          ..moveTo(p.dx - r, p.dy)
          ..lineTo(p.dx, p.dy - r * 0.22)
          ..lineTo(p.dx + r, p.dy)
          ..lineTo(p.dx, p.dy + r * 0.22)
          ..close()
          ..moveTo(p.dx, p.dy - r)
          ..lineTo(p.dx + r * 0.22, p.dy)
          ..lineTo(p.dx, p.dy + r)
          ..lineTo(p.dx - r * 0.22, p.dy)
          ..close(),
        pintura,
      );
    }
  }

  /// Vallas publicitarias que corren despacio, como las pantallas LED.
  void _vallas(Canvas c, double w) {
    final arriba = yVallas;
    final abajo = yCesped;
    c.drawRect(Rect.fromLTRB(-24, arriba, w + 24, abajo), Paint()..color = _valla);
    final ancho = w / 2.2;
    final desliz = (t * 22) % (ancho * 2);
    final alto = abajo - arriba;
    for (var i = -1; i < 4; i++) {
      final x = i * ancho - desliz;
      final caja = Rect.fromLTWH(x + 2, arriba + 2, ancho - 4, alto - 4);
      final par = (i + 100).isEven;
      c.drawRRect(
        RRect.fromRectAndRadius(caja, const Radius.circular(2)),
        Paint()..color = (par ? const Color(0xFF2EC4B6) : const Color(0xFFFF6F61)).withValues(alpha: 0.28),
      );
      final texto = TextPainter(
        text: TextSpan(
          text: par ? 'MIRDAILY' : 'VERSUS',
          style: TextStyle(
            fontFamily: 'Lexend',
            color: Colors.white.withValues(alpha: 0.88),
            fontSize: (alto * 0.52).clamp(7.0, 16.0),
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      texto.paint(c, caja.center - Offset(texto.width / 2, texto.height / 2));
    }
  }
}

/// El médico de perfil, mirando a la derecha, con sus posturas en unidades del dibujo (mide 100 de
/// pie). Lo pintan la salida y la ceremonia del podio.
mixin _Medico {
  double get t;

  void _cuerpo(Canvas c, _Pose p, _Aspecto a, int k, {void Function(Offset hombro, Offset u, Offset pecho)? sobrePecho}) {
    final u = Offset(math.sin(p.tronco), -math.cos(p.tronco));
    final pecho = Offset(math.cos(p.tronco), math.sin(p.tronco));
    final hombro = p.cadera + u * _espalda;

    // Sombra en el suelo.
    c.drawOval(
      Rect.fromCenter(center: Offset(p.cadera.dx + 6, 0.8), width: 56, height: 7),
      Paint()..color = const Color(0x55000000),
    );

    final rodillaCerca = _articulacion(p.cadera, p.pieCerca, _muslo, _pierna, -1);
    final rodillaLejos = _articulacion(p.cadera, p.pieLejos, _muslo, _pierna, -1);
    final codoCerca = _articulacion(hombro, p.manoCerca, _brazo, _antebrazo, 1);
    final codoLejos = _articulacion(hombro, p.manoLejos, _brazo, _antebrazo, 1);

    // De atrás adelante: brazo y pierna del otro lado, pierna de este lado,
    // bata, cabeza y, por delante de todo, el brazo de este lado.
    _brazoCon(c, hombro - pecho * 1.5, codoLejos, p.manoLejos, _bataLejos, _bataLejosSombra, a.pielSombra, a.pielSombra);
    _piernaCon(c, p.cadera, rodillaLejos, p.pieLejos, a.equipoSombra, Color.lerp(a.equipoSombra, Colors.black, 0.25)!,
        _zapaSombra, Color.lerp(_zapaSombra, Colors.black, 0.2)!);
    _piernaCon(c, p.cadera, rodillaCerca, p.pieCerca, a.equipo, a.equipoSombra, _zapa, _zapaSombra);
    _bataCon(c, p, hombro, u, pecho, a, k);
    _cabezaCon(c, p, hombro, u, a, k);
    _brazoCon(c, hombro, codoCerca, p.manoCerca, _bata, _bataSombra, a.piel, a.pielSombra);
    // Lo que cuelga del pecho (la medalla) va por encima de todo: si el brazo la tapara al
    // aplaudir, no se sabría quién tiene cuál.
    sobrePecho?.call(hombro, u, pecho);
  }

  void _piernaCon(Canvas c, Offset cadera, Offset rodilla, Offset pie, Color base, Color sombra, Color zapa,
      Color zapaSombra) {
    final forma = Path.combine(PathOperation.union, _capsula(cadera, rodilla, 6.6, 5.4), _capsula(rodilla, pie, 5.4, 4.2));
    _dosTonos(c, forma, base, sombra, _luzFocos);
    // La zapatilla apunta hacia delante respecto a la espinilla.
    final d = pie - rodilla;
    final largo = d.distance;
    if (largo < 0.01) return;
    final espinilla = d / largo;
    final adelante = Offset(espinilla.dy, -espinilla.dx);
    _dosTonos(c, _capsula(pie - adelante * 1.5, pie + adelante * 6.5, 4.0, 3.6), zapa, zapaSombra, _luzFocos * 0.6);
  }

  void _brazoCon(Canvas c, Offset hombro, Offset codo, Offset mano, Color base, Color sombra, Color piel,
      Color pielSombra) {
    final forma =
        Path.combine(PathOperation.union, _capsula(hombro, codo, 5.2, 4.4), _capsula(codo, mano, 4.4, 3.8));
    _dosTonos(c, forma, base, sombra, _luzFocos);
    _dosTonos(c, Path()..addOval(Rect.fromCircle(center: mano, radius: 3.9)), piel, pielSombra, _luzFocos * 0.6);
  }

  /// La bata: cubre el tronco y la parte de arriba de los muslos. Cuelga por
  /// su peso y, al correr, el faldón sale volando hacia atrás.
  void _bataCon(Canvas c, _Pose p, Offset hombro, Offset u, Offset pecho, _Aspecto a, int k) {
    final cuelga = const Offset(-3, 15) * (1 - 0.35 * math.sin(p.tronco).abs());
    final vuela = Offset(-21, 1 + 3 * math.sin(t * 38 + k));
    final faldon = Offset.lerp(cuelga, vuela, p.viento)!;
    final cadera = p.cadera;

    final frenteHombro = hombro + pecho * 8.5;
    final frenteCadera = cadera + pecho * 8.0;
    final bajoFrente = frenteCadera + faldon * 0.95;
    final espaldaCadera = cadera - pecho * 8.5;
    final bajoEspalda = espaldaCadera + faldon * 1.08;
    final espaldaHombro = hombro - pecho * 9.0;

    final contorno = Path()
      ..moveTo(frenteHombro.dx, frenteHombro.dy)
      ..lineTo(frenteCadera.dx, frenteCadera.dy)
      ..lineTo(bajoFrente.dx, bajoFrente.dy)
      ..quadraticBezierTo(
        (bajoFrente.dx + bajoEspalda.dx) / 2 + faldon.dy * 0.15,
        (bajoFrente.dy + bajoEspalda.dy) / 2 + 2,
        bajoEspalda.dx,
        bajoEspalda.dy,
      )
      ..lineTo(espaldaCadera.dx, espaldaCadera.dy)
      ..lineTo(espaldaHombro.dx, espaldaHombro.dy)
      ..close();
    final bata = Path.combine(
        PathOperation.union, contorno, Path()..addOval(Rect.fromCircle(center: hombro, radius: 9.0)));
    _dosTonos(c, bata, _bata, _bataSombra, _luzFocos);

    // Pico del pijama de quirófano asomando por el cuello.
    c.drawPath(
      Path()
        ..moveTo(hombro.dx + pecho.dx * 8.6 + u.dx, hombro.dy + pecho.dy * 8.6 + u.dy)
        ..lineTo(hombro.dx + pecho.dx * 4.0 - u.dx * 7.5, hombro.dy + pecho.dy * 4.0 - u.dy * 7.5)
        ..lineTo(hombro.dx + pecho.dx * 8.4 - u.dx * 10, hombro.dy + pecho.dy * 8.4 - u.dy * 10)
        ..close(),
      Paint()..color = a.equipo,
    );
    // Abertura de la bata.
    c.drawLine(
      frenteHombro - u * 9,
      frenteCadera,
      Paint()
        ..color = _bataSombra
        ..strokeWidth = 1.2,
    );

    // Fonendo: cruza por el hombro y cuelga sobre el pecho.
    final campana = hombro + pecho * 9.5 - u * 13 + Offset(-2.5 * p.viento, 1.5 * math.sin(t * 30 + k) * p.viento);
    c.drawPath(
      Path()
        ..moveTo(hombro.dx - pecho.dx * 5 + u.dx * 3, hombro.dy - pecho.dy * 5 + u.dy * 3)
        ..quadraticBezierTo(
          hombro.dx + pecho.dx * 2 + u.dx * 7,
          hombro.dy + pecho.dy * 2 + u.dy * 7,
          hombro.dx + pecho.dx * 8 - u.dx * 2,
          hombro.dy + pecho.dy * 8 - u.dy * 2,
        )
        ..lineTo(campana.dx, campana.dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = _tubo
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
    c.drawCircle(campana, 2.7, Paint()..color = _campana);
  }

  void _cabezaCon(Canvas c, _Pose p, Offset hombro, Offset u, _Aspecto a, int k) {
    final angulo = p.tronco + p.cabeza;
    final arriba = Offset(math.sin(angulo), -math.cos(angulo));
    final centro = hombro + arriba * 12.5;

    // Cuello.
    c.drawPath(_capsula(hombro + u * 1.5, hombro + arriba * 8, 3.6, 3.4), Paint()..color = a.pielSombra);

    // Coleta: nace en la nuca y cuelga por su peso (o vuela al correr), así
    // que va en el espacio del mundo y no gira con la cabeza.
    if (a.coleta) {
      final nuca = centro + Offset(math.cos(angulo) * -8.5 - math.sin(angulo) * -1, math.sin(angulo) * -8.5 + math.cos(angulo) * -1);
      final punta = nuca + Offset(-2 - 9 * p.viento, 8 - 7 * p.viento + math.sin(t * 34 + k) * 1.5 * p.viento);
      c.drawPath(_capsula(nuca, punta, 3.0, 1.8), Paint()..color = a.pelo);
    }

    c.save();
    c.translate(centro.dx, centro.dy);
    c.rotate(angulo);
    // A partir de aquí la cara mira a +x y arriba es −y.

    final craneo = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 10));
    _dosTonos(c, craneo, a.piel, a.pielSombra, const Offset(1.2, -1.2));
    // Nariz.
    c.drawCircle(const Offset(9.6, 2.2), 2.4, Paint()..color = a.piel);
    // Oreja.
    c.drawCircle(const Offset(-1.2, 1.6), 2.0, Paint()..color = a.pielSombra);

    // Pelo en la nuca y gorro de quirófano del color de su equipo.
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 10.9)));
    c.drawRect(const Rect.fromLTRB(-12, -3, -4.5, 6), Paint()..color = a.pelo);
    final gorro = Path()..addRect(const Rect.fromLTRB(-12, -12, 8.5, -2.6));
    _dosTonos(c, gorro, a.equipo, a.equipoSombra, const Offset(1.0, -1.0));
    c.drawLine(const Offset(-12, -2.8), const Offset(8.5, -2.8), Paint()
      ..color = a.equipoSombra
      ..strokeWidth = 1.4);
    c.restore();
    // Lazada del gorro en la nuca.
    c.drawCircle(const Offset(-10.6, -3.4), 1.9, Paint()..color = a.equipoSombra);

    // Ojo, ceja y boca.
    c.drawOval(Rect.fromCenter(center: const Offset(5.4, 0.6), width: 2.2, height: 2.8), Paint()..color = _pupila);
    c.drawCircle(const Offset(5.9, 0.0), 0.55, Paint()..color = Colors.white);
    c.drawLine(
      const Offset(2.6, -3.9),
      Offset(8.3, -3.4 + 1.3 * p.ceno),
      Paint()
        ..color = a.pelo
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );
    if (p.boca > 0.5) {
      c.drawOval(
        Rect.fromCenter(center: const Offset(7.4, 6.2), width: 3.8, height: 3.6 * p.boca),
        Paint()..color = _boca,
      );
    } else {
      c.drawLine(
        const Offset(5.6, 6.3),
        const Offset(8.6, 6.0),
        Paint()
          ..color = _boca
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round,
      );
    }
    c.restore();
  }
}
