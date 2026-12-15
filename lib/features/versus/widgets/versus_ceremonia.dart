part of 'versus_salida.dart';

/* ════════════════════════════════════════════════════════════════════════
   La ceremonia del podio del clásico: el final de la carrera de la salida.

   Mismo estadio de noche y mismos médicos (cada jugador conserva el color
   que tenía en su calle). Llegan corriendo por la izquierda, del tercero al
   primero, y suben de un salto a su cajón; al posarse, la medalla les cae
   en el pecho. Cuando aterriza el ganador, estallan los fuegos artificiales
   y el público se viene arriba.

   EL GUION (segundos desde que se abre el podio):

     0,15 – 0,90  el tercero cruza la pista y salta al cajón de la derecha;
                  se da la vuelta para mirar al centro y aplaude
     0,62 – 1,37  el segundo, al de la izquierda; saluda con la mano
     1,10 – 2,10  el primero, al del centro (salto más alto); brazos en alto
     2,10 –       fuegos artificiales cada 0,8 s; a los 16 s se queda quieto

   Debajo de cada cajón va su etiqueta (avatar, nombre y puntos), que pone
   quien la use con su estilo; aparece cuando su médico se ha subido.
═══════════════════════════════════════════════════════════════════════════ */

/// Cuándo aterriza el ganador en lo alto del podio: la fiesta de cada diseño (confeti, vibración)
/// debería caer a la vez.
const Duration kCeremoniaGanador = Duration(milliseconds: 2100);

/// Un puesto del podio. [jugador] puede faltar si se fue de la sala.
typedef PuestoCeremonia = ({String id, VersusPlayer? jugador});

/// Lo que va debajo de cada cajón. Recibe el puesto (1, 2 o 3) y los segundos desde que su médico se
/// subió (negativo mientras no ha llegado).
typedef EtiquetaCeremonia = Widget Function(BuildContext context, int puesto, double desdeQueLlego);

/// Guion de cada puesto: empieza a correr, salta y aterriza.
const Map<int, (double, double, double)> _guionPuesto = {
  3: (0.15, 0.68, 0.90),
  2: (0.62, 1.15, 1.37),
  1: (1.10, 1.78, 2.10),
};

/// A partir de aquí la ceremonia se queda quieta: no gasta batería si nadie toca nada.
const double _finCeremonia = 16;

/// El fotograma que se ve con «reducir movimiento»: todos arriba, con su medalla.
const double _quietoCeremonia = 3.0;

const Color _oro = Color(0xFFD9A93B);
const Color _plata = Color(0xFFA9B0B8);
const Color _bronce = Color(0xFFC98B5E);

Color _medallaDe(int puesto) => switch (puesto) { 1 => _oro, 2 => _plata, _ => _bronce };

const List<Color> _fuegosColores = [
  Color(0xFFFFC65C),
  Color(0xFFFF6F61),
  Color(0xFF2EC4B6),
  Color(0xFFF2F5FF),
  Color(0xFF9B5DE5),
];

class VersusCeremonia extends StatefulWidget {
  /// Los jugadores en el orden de la sala: de ahí sale el color de cada uno, el mismo de la salida.
  final List<VersusPlayer> sala;

  /// Los primeros, del 1.º al 3.º (o al 2.º si solo hay dos).
  final List<PuestoCeremonia> podio;
  final String? meId;
  final EtiquetaCeremonia etiqueta;
  final double radio;
  final List<BoxShadow> sombra;

  const VersusCeremonia({
    super.key,
    required this.sala,
    required this.podio,
    required this.meId,
    required this.etiqueta,
    this.radio = 28,
    this.sombra = const [],
  });

  @override
  State<VersusCeremonia> createState() => _VersusCeremoniaState();
}

class _VersusCeremoniaState extends State<VersusCeremonia> with SingleTickerProviderStateMixin {
  late final Ticker _reloj = createTicker(_tic);
  double _t = 0;
  bool _quieto = false;
  bool _arrancada = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_arrancada) return;
    _arrancada = true;
    _quieto = MediaQuery.disableAnimationsOf(context);
    if (!_quieto) _reloj.start();
  }

  void _tic(Duration pasado) {
    final antes = _t;
    final ahora = pasado.inMicroseconds / 1e6;
    // Un toque al posarse cada uno. El del ganador lo pone la fiesta del podio si el ganador eres tú.
    final ganoYo = widget.podio.isNotEmpty && widget.podio.first.id == widget.meId;
    for (final MapEntry(key: puesto, value: (_, _, llega)) in _guionPuesto.entries) {
      if (puesto > widget.podio.length || antes >= llega || ahora < llega) continue;
      if (puesto == 1) {
        if (!ganoYo) HapticsService.medium();
      } else {
        HapticsService.light();
      }
    }
    setState(() => _t = ahora);
    if (ahora > _finCeremonia) _reloj.stop();
  }

  @override
  void dispose() {
    _reloj.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return VersusCeremoniaFotograma(
      t: _quieto ? _quietoCeremonia : _t,
      sala: widget.sala,
      podio: widget.podio,
      meId: widget.meId,
      etiqueta: widget.etiqueta,
      radio: widget.radio,
      sombra: widget.sombra,
      quieto: _quieto,
    );
  }
}

/// Un fotograma suelto de la ceremonia, en el segundo [t]. Para capturas y pruebas.
class VersusCeremoniaFotograma extends StatelessWidget {
  final double t;
  final List<VersusPlayer> sala;
  final List<PuestoCeremonia> podio;
  final String? meId;
  final EtiquetaCeremonia etiqueta;
  final double radio;
  final List<BoxShadow> sombra;
  final bool quieto;

  const VersusCeremoniaFotograma({
    super.key,
    required this.t,
    required this.sala,
    required this.podio,
    required this.meId,
    required this.etiqueta,
    this.radio = 28,
    this.sombra = const [],
    this.quieto = false,
  });

  @override
  Widget build(BuildContext context) {
    final puestos = podio.take(3).toList();
    if (puestos.isEmpty) return const SizedBox.shrink();
    // De izquierda a derecha: segundo, primero, tercero.
    final orden = switch (puestos.length) { 1 => [1], 2 => [2, 1], _ => [2, 1, 3] };
    final aspectos = [
      for (var i = 0; i < puestos.length; i++)
        _Aspecto.porId(puestos[i].id, _ordenEnSala(puestos[i].id, i)),
    ];
    final nombres = [
      for (var i = 0; i < puestos.length; i++) '${i + 1}.º ${puestos[i].jugador?.nickname ?? 'Jugador'}',
    ];

    return LayoutBuilder(builder: (context, caja) {
      final ancho = caja.maxWidth;
      final alto = (ancho * 0.8).clamp(250.0, 330.0);
      final tam = Size(ancho, alto);
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Semantics(
          label: 'Podio: ${nombres.join(', ')}',
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: kCieloSalida,
              borderRadius: BorderRadius.circular(radio),
              boxShadow: sombra,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radio),
              child: SizedBox.fromSize(
                size: tam,
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: _PintorCeremonia(t: t, tam: tam, orden: orden, aspectos: aspectos, quieto: quieto),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final puesto in orden)
            Expanded(child: etiqueta(context, puesto, quieto ? 10 : t - _guionPuesto[puesto]!.$3)),
        ]),
      ]);
    });
  }

  /// El puesto de cada uno en la sala, que es lo que decide su color (como en la salida).
  int _ordenEnSala(String id, int siNoEsta) {
    final i = sala.indexWhere((p) => p.id == id);
    return i < 0 ? siNoEsta : i;
  }
}

class _PintorCeremonia extends CustomPainter with _Estadio, _Medico {
  @override
  final double t;
  final Size tam;

  /// Los puestos de izquierda a derecha.
  final List<int> orden;

  /// El aspecto de cada puesto (índice 0 = el primero).
  final List<_Aspecto> aspectos;
  final bool quieto;

  _PintorCeremonia({
    required this.t,
    required this.tam,
    required this.orden,
    required this.aspectos,
    required this.quieto,
  });

  double get _h => tam.height;
  double get _w => tam.width;

  @override
  double get yGradas => _h * 0.30;
  @override
  double get yVallas => _h * 0.52;
  @override
  double get yCesped => _h * 0.57;
  @override
  double get yFocos => _h * 0.17;

  double get _yBase => _h * 0.92;

  double get _llegaGanador => _guionPuesto[1]!.$3;

  @override
  double get animoPublico => t < _llegaGanador ? 1.3 : 2.4;
  @override
  int get flashesPublico => t < _llegaGanador ? 9 : 18;

  /// Píxeles por unidad del médico (mide 100 de pie).
  double get _esc => _h * 0.34 / 100;

  double _centro(int puesto) => _w * (orden.indexOf(puesto) + 0.5) / orden.length;
  double get _anchoCajon => math.min(_w / orden.length * 0.84, _h * 0.42);
  double _altoCajon(int puesto) => _h * switch (puesto) { 1 => 0.25, 2 => 0.175, _ => 0.125 };

  @override
  void paint(Canvas canvas, Size size) {
    final w = _w;
    final h = _h;
    final todo = Rect.fromLTRB(-4, -4, w + 4, h + 4);

    _cielo(canvas, todo, w, h);
    _fuegos(canvas, w, h);
    _focos(canvas, w, h);
    _gradas(canvas, w, h);
    _vallas(canvas, w);
    _suelo(canvas, w, h);
    _focoGanador(canvas);
    for (final puesto in orden) {
      _cajon(canvas, puesto);
    }
    for (final puesto in orden) {
      _medico(canvas, puesto);
    }
  }

  void _suelo(Canvas c, double w, double h) {
    final pisa = yCesped + h * 0.03;
    c.drawRect(Rect.fromLTRB(-4, yCesped, w + 4, pisa), Paint()..color = _cesped);
    c.drawRect(Rect.fromLTRB(-4, pisa, w + 4, h + 4), Paint()..color = _tartanCerca);
    // Dos líneas de calle para que se lea que es la pista de la carrera.
    for (final y in [pisa + (h - pisa) * 0.28, pisa + (h - pisa) * 0.62]) {
      c.drawLine(Offset(-4, y), Offset(w + 4, y), Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 1.6);
    }
  }

  /// Cuando llega el primero, un foco cae sobre él desde arriba.
  void _focoGanador(Canvas c) {
    final luz = quieto ? 1.0 : _suave(_avance(t, _llegaGanador - 0.1, 0.35));
    if (luz <= 0) return;
    final x = _centro(1);
    final arriba = _yBase - _altoCajon(1);
    final ancho = _anchoCajon * 0.75;
    final cono = Path()
      ..moveTo(x - 10, -4)
      ..lineTo(x + 10, -4)
      ..lineTo(x + ancho, arriba)
      ..lineTo(x - ancho, arriba)
      ..close();
    c.drawPath(
      cono,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_foco.withValues(alpha: 0.02 * luz), _foco.withValues(alpha: 0.20 * luz)],
        ).createShader(Rect.fromLTRB(x - ancho, 0, x + ancho, arriba)),
    );
    c.drawOval(
      Rect.fromCenter(center: Offset(x, arriba), width: ancho * 2.2, height: _h * 0.07),
      Paint()..color = _foco.withValues(alpha: 0.18 * luz),
    );
  }

  /// Un cajón del podio, con su número en el color de la medalla.
  void _cajon(Canvas c, int puesto) {
    final x = _centro(puesto);
    final ancho = _anchoCajon;
    final alto = _altoCajon(puesto);
    final caja = Rect.fromLTWH(x - ancho / 2, _yBase - alto, ancho, alto);

    c.drawOval(
      Rect.fromCenter(center: Offset(x, _yBase + 2), width: ancho * 1.15, height: _h * 0.035),
      Paint()..color = const Color(0x44000000),
    );
    final frente = Path()..addRRect(RRect.fromRectAndCorners(caja, topLeft: const Radius.circular(6), topRight: const Radius.circular(6)));
    _dosTonos(c, frente, const Color(0xFFE9ECF8), const Color(0xFFBFC6E2), const Offset(4, 0));
    // Canto de arriba, más claro, y una franja del color del puesto.
    c.drawRRect(
      RRect.fromRectAndCorners(Rect.fromLTWH(caja.left, caja.top, ancho, 5), topLeft: const Radius.circular(6), topRight: const Radius.circular(6)),
      Paint()..color = const Color(0xFFFAFBFF),
    );
    c.drawRect(Rect.fromLTWH(caja.left, caja.top + 5, ancho, 3), Paint()..color = _medallaDe(puesto).withValues(alpha: 0.75));

    final numero = TextPainter(
      text: TextSpan(
        text: '$puesto',
        style: TextStyle(
          fontFamily: 'Lexend',
          color: Color.lerp(_medallaDe(puesto), const Color(0xFF151515), 0.25),
          fontSize: (alto * 0.52).clamp(14.0, 40.0),
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    numero.paint(c, Offset(x - numero.width / 2, caja.top + 8 + (alto - 8 - numero.height) / 2));
  }

  /// Fuegos artificiales: una tanda de tres al llegar el ganador y luego uno cada 0,8 s.
  void _fuegos(Canvas c, double w, double h) {
    final inicio = _llegaGanador + 0.02;
    if (t < inicio) return;
    final tandas = <(double, int)>[
      for (var i = 0; i < 3; i++) (inicio + i * 0.14, i),
    ];
    final n = ((t - inicio) / 0.8).floor();
    for (var k = math.max(1, n - 2); k <= n; k++) {
      tandas.add((inicio + k * 0.8, 10 + k));
    }
    for (final (momento, semilla) in tandas) {
      final edad = t - momento;
      if (edad < 0 || edad > 1.3) continue;
      _palmera(c, edad, semilla, w, h);
    }
  }

  void _palmera(Canvas c, double edad, int semilla, double w, double h) {
    final centro = Offset(
      (0.14 + 0.72 * _ruido(semilla * 7 + 1)) * w,
      (0.07 + 0.16 * _ruido(semilla * 11 + 2)) * h,
    );
    final radio = (0.10 + 0.07 * _ruido(semilla * 5 + 3)) * w * Curves.easeOutCubic.transform((edad / 0.7).clamp(0.0, 1.0));
    final color = _fuegosColores[semilla % _fuegosColores.length];
    final vida = (1 - edad / 1.3).clamp(0.0, 1.0);
    final caida = Offset(0, 16 * edad * edad);

    if (edad < 0.14) {
      c.drawCircle(centro, 11 * (1 - edad / 0.14), Paint()..color = Colors.white.withValues(alpha: 0.9));
    }
    const chispas = 16;
    final estela = Paint()
      ..color = color.withValues(alpha: 0.55 * vida)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final punto = Paint()..color = color.withValues(alpha: vida);
    for (var i = 0; i < chispas; i++) {
      final ang = i * 2 * math.pi / chispas + _ruido(semilla * 13 + i) * 0.25;
      final dir = Offset(math.cos(ang), math.sin(ang));
      final p = centro + dir * radio + caida;
      c.drawLine(centro + dir * radio * 0.72 + caida * 0.8, p, estela);
      c.drawCircle(p, 2.4 * (0.4 + 0.6 * vida), punto);
    }
  }

  /// Dónde está y cómo va el médico de [puesto] en este instante: ancla (los pies) y postura, y si
  /// mira a la izquierda (el tercero se da la vuelta para mirar al centro).
  void _medico(Canvas c, int puesto) {
    final (empieza, salta, llega) = _guionPuesto[puesto]!;
    if (t < empieza) return;
    final esc = _esc;
    final x = _centro(puesto);
    final arriba = _yBase - _altoCajon(puesto);
    const desde = -40.0;
    final despega = x - _anchoCajon / 2 - 22 * esc;
    final k = puesto * 7;

    Offset ancla;
    _Pose pose;
    var giro = 1.0;
    var polvo = -1.0;

    if (t < salta) {
      // Corriendo por la pista.
      final f = (t - empieza) / (salta - empieza);
      ancla = Offset(desde + (despega - desde) * f, _yBase);
      final zancada = (ancla.dx - desde) / (esc * 42);
      pose = _corre(zancada, 0.42);
    } else if (t < llega) {
      // El salto al cajón, con el arco más alto para el primero.
      final f = (t - salta) / (llega - salta);
      final cumbre = _h * (puesto == 1 ? 0.16 : 0.11);
      ancla = Offset(despega + (x - despega) * f, _yBase + (arriba - _yBase) * f - cumbre * 4 * f * (1 - f));
      final corrida = _corre((despega - desde) / (esc * 42), 0.42);
      pose = f < 0.3
          ? _Pose.mezcla(corrida, _salto, _suave(f / 0.3))
          : f > 0.8
              ? _Pose.mezcla(_salto, _aterriza, _suave((f - 0.8) / 0.2))
              : _salto;
    } else {
      final tau = t - llega;
      ancla = Offset(x, arriba);
      final fiesta = _celebra(puesto, tau);
      pose = tau < 0.24 ? _Pose.mezcla(_aterriza, fiesta, Curves.easeOutBack.transform(tau / 0.24)) : fiesta;
      polvo = tau;
      if (puesto == 3) {
        // Se da la vuelta (como una carta) para mirar al centro.
        giro = math.cos(math.pi * _suave(_avance(tau, 0.12, 0.18)));
        if (giro.abs() < 0.08) giro = giro.isNegative ? -0.08 : 0.08;
      }
    }

    final a = aspectos[puesto - 1];
    c.save();
    c.translate(ancla.dx, ancla.dy);
    c.scale(esc);

    if (polvo >= 0 && polvo < 0.4) {
      final f = polvo / 0.4;
      for (var j = 0; j < 4; j++) {
        final lado = j.isEven ? 1.0 : -1.0;
        c.drawCircle(
          Offset(lado * (10 + 16 * f + j * 3), -2 - 5 * f),
          3 + 6 * f,
          Paint()..color = Colors.white.withValues(alpha: 0.35 * (1 - f)),
        );
      }
    }

    c.scale(giro, 1);
    final medalla = t - llega - 0.15;
    _cuerpo(c, pose, a, k, sobrePecho: medalla <= 0 ? null : (hombro, u, pecho) => _colgar(c, puesto, a, medalla, hombro, u, pecho));
    c.restore();
  }

  /// La medalla al cuello: cae con un rebote y suelta un destello.
  void _colgar(Canvas c, int puesto, _Aspecto a, double edad, Offset hombro, Offset u, Offset pecho) {
    final pop = quieto ? 1.0 : Curves.elasticOut.transform((edad / 0.5).clamp(0.0, 1.0));
    final disco = hombro + pecho * 9.5 - u * 13;
    final cinta = Paint()
      ..color = a.equipo
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    c.drawLine(hombro + u * 4 - pecho * 2, disco, cinta);
    c.drawLine(hombro + u * 4 + pecho * 6, disco, cinta);
    final r = (puesto == 1 ? 5.2 : 4.4) * pop;
    final color = _medallaDe(puesto);
    _dosTonos(c, Path()..addOval(Rect.fromCircle(center: disco, radius: r)), Color.lerp(color, Colors.white, 0.25)!, color, _luzFocos * 0.5);
    c.drawCircle(disco + Offset(-r * 0.3, -r * 0.3), r * 0.28, Paint()..color = Colors.white.withValues(alpha: 0.8));

    if (!quieto && edad < 0.45) {
      final f = edad / 0.45;
      final destello = Paint()
        ..color = color.withValues(alpha: 1 - f)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      final largo = puesto == 1 ? 16.0 : 10.0;
      for (var i = 0; i < 8; i++) {
        final ang = i * math.pi / 4;
        final dir = Offset(math.cos(ang), math.sin(ang));
        c.drawLine(disco + dir * (r + 2 + largo * f * 0.5), disco + dir * (r + 2 + largo * f), destello);
      }
    }
  }

  @override
  bool shouldRepaint(_PintorCeremonia old) => old.t != t || old.tam != tam || old.quieto != quieto;
}

// ---- Las posturas de la ceremonia ---------------------------------------------------------------------
// Con el ancla entre los pies (x = 0) y los pies en y = 0, como las de la salida.

/// Corriendo a toda velocidad; [zancada] cuenta ciclos (dos pasos por ciclo).
_Pose _corre(double zancada, double tronco) {
  final a = 2 * math.pi * zancada;
  final bote = math.sin(2 * a).abs();
  final cadera = Offset(0, -43 - 2.2 * bote);
  final hombro = cadera + Offset(math.sin(tronco), -math.cos(tronco)) * _espalda;

  Offset pie(double fa) {
    final s = math.sin(fa);
    return Offset(cadera.dx + 4 + 19 * math.cos(fa), s > 0 ? 0 : 15 * s);
  }

  Offset mano(double fa) {
    final sw = 1.1 * math.cos(fa);
    return hombro + Offset(20 * math.sin(sw), 22 * math.cos(sw) - 4);
  }

  return _Pose(
    cadera: cadera,
    tronco: tronco,
    cabeza: -0.1,
    pieCerca: pie(a),
    pieLejos: pie(a + math.pi),
    manoCerca: mano(a + math.pi),
    manoLejos: mano(a),
    ceno: 0.3,
    viento: 1,
  );
}

/// En el aire: rodillas arriba y brazos estirados hacia el cajón.
const _salto = _Pose(
  cadera: Offset(0, -46),
  tronco: 0.25,
  cabeza: -0.15,
  pieCerca: Offset(10, -14),
  pieLejos: Offset(-5, -11),
  manoCerca: Offset(20, -96),
  manoLejos: Offset(12, -100),
  boca: 1,
  viento: 0.6,
);

/// Al caer: rodillas dobladas, amortiguando.
const _aterriza = _Pose(
  cadera: Offset(0, -36),
  tronco: 0.18,
  cabeza: 0.1,
  pieCerca: Offset(7, 0),
  pieLejos: Offset(-7, 0),
  manoCerca: Offset(15, -40),
  manoLejos: Offset(-8, -40),
);

/// De pie en el cajón, cada puesto con su manera de celebrarlo, [tau] segundos después de subir.
_Pose _celebra(int puesto, double tau) {
  const base = _Pose(
    cadera: Offset(0, -47),
    tronco: 0.03,
    cabeza: -0.05,
    pieCerca: Offset(5, 0),
    pieLejos: Offset(-5, 0),
    manoCerca: Offset(8, -47),
    manoLejos: Offset(-6, -47),
  );
  switch (puesto) {
    case 1:
      // Brazos en alto, bombeando, y saltitos; gritando.
      final golpe = 0.5 + 0.5 * math.sin(2 * math.pi * 1.6 * tau);
      final salto = 3.5 * math.max(0.0, math.sin(2 * math.pi * 1.6 * tau));
      return _Pose(
        cadera: base.cadera - Offset(0, salto),
        tronco: base.tronco,
        cabeza: -0.2,
        pieCerca: base.pieCerca - Offset(0, salto * 0.6),
        pieLejos: base.pieLejos - Offset(0, salto * 0.6),
        manoCerca: Offset.lerp(const Offset(19, -95), const Offset(24, -109), golpe)! - Offset(0, salto),
        manoLejos: Offset.lerp(const Offset(-12, -96), const Offset(-16, -110), golpe)! - Offset(0, salto),
        boca: 1,
      );
    case 2:
      // Saluda con la mano.
      return _Pose(
        cadera: base.cadera,
        tronco: base.tronco,
        cabeza: -0.1,
        pieCerca: base.pieCerca,
        pieLejos: base.pieLejos,
        manoCerca: Offset(17 + 6 * math.sin(2 * math.pi * 2.2 * tau), -108),
        manoLejos: const Offset(-5, -50),
      );
    default:
      // Aplaude.
      final abre = math.sin(2 * math.pi * 2.0 * tau).abs();
      return _Pose(
        cadera: base.cadera,
        tronco: base.tronco,
        cabeza: 0,
        pieCerca: base.pieCerca,
        pieLejos: base.pieLejos,
        manoCerca: Offset(22 + 4 * abre, -72),
        manoLejos: Offset(19 - 4 * abre, -72),
      );
  }
}
