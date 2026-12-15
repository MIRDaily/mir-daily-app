import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../features/versus/models/versus_models.dart';
import '../../../features/versus/providers/versus_room_controller.dart';
import '../../../features/versus/widgets/versus_salida.dart';
import '../../../shared/widgets/confetti_overlay.dart';
import '../tema_seda.dart';
import 'efectos_versus_seda.dart';
import 'piezas_versus_seda.dart';

// El final de una partida del Versus renovado de la D, con las reglas del podio de siempre:
//  - en Clásico y Número de orden manda la puntuación; en Guardia, quedar en pie (y, entre los
//    caídos, quien aguantó más), como `eliminated_at_idx` en el servidor;
//  - la revancha se vota con su cuenta atrás (la cierra el servidor); cuentan los que siguen delante;
//  - «Otra partida» monta otra sala; «Salir» vuelve a la pestaña.
// La forma: un podio de verdad que sube, tus cifras, la partida dibujándose en una gráfica y confeti
// si ganas. Además, quien no votó la revancha puede entrar en ella si ya se ha abierto.

class PodioVersusSeda extends StatefulWidget {
  const PodioVersusSeda({
    super.key,
    required this.controlador,
    required this.fase,
    required this.alOtraPartida,
    required this.alSalir,
    required this.alIrARevancha,
  });

  final VersusRoomController controlador;
  final VersusEndedPhase fase;
  final VoidCallback alOtraPartida;
  final VoidCallback alSalir;
  final ValueChanged<String> alIrARevancha;

  @override
  State<PodioVersusSeda> createState() => _PodioVersusSedaState();
}

/// Una fila del podio, ya resuelta.
typedef _Puesto = ({VersusPlayer? jugador, String id, String cifra, String? detalle, bool caido, int? puntos});

class _PodioVersusSedaState extends State<PodioVersusSeda> {
  bool _confeti = false;
  Timer? _fiesta;

  @override
  void initState() {
    super.initState();
    if (_gano) {
      // En el Clásico, la fiesta llega cuando el ganador aterriza en lo alto del podio.
      final espera = _clasico ? kCeremoniaGanador + const Duration(milliseconds: 120) : const Duration(milliseconds: 900);
      _fiesta = Timer(espera, () {
        if (!mounted) return;
        VibraSeda.celebrar();
        setState(() => _confeti = true);
      });
    }
  }

  @override
  void dispose() {
    _fiesta?.cancel();
    super.dispose();
  }

  VersusRoomController get _c => widget.controlador;

  /// El Clásico tiene su ceremonia en el estadio de la salida; los demás modos, el podio de columnas.
  bool get _clasico => !_c.isSurvival && _c.startingMode == VersusMode.classic;

  /// La clasificación, del primero al último.
  List<_Puesto> get _puestos {
    final c = _c;
    if (c.isSurvival) {
      final filas = [...c.players]..sort((a, b) {
          if (a.eliminated != b.eliminated) return a.eliminated ? 1 : -1;
          if (!a.eliminated) return 0;
          return (b.eliminatedAtIdx ?? 0).compareTo(a.eliminatedAtIdx ?? 0);
        });
      return [
        for (final j in filas)
          (
            jugador: j,
            id: j.id,
            cifra: j.eliminated ? 'Cae en la ${(j.eliminatedAtIdx ?? 0) + 1}' : (j.lives == 1 ? '1 vida' : '${j.lives ?? 0} vidas'),
            detalle: null,
            caido: j.eliminated,
            puntos: null,
          ),
      ];
    }
    return [
      for (final r in c.ranking(widget.fase.scores))
        (
          jugador: r.player,
          id: r.score.playerId,
          cifra: r.score.score < 0 ? '−${r.score.score.abs()}' : '${r.score.score}',
          detalle: '${r.score.correct} de ${r.score.answered}',
          caido: false,
          puntos: r.score.score,
        ),
    ];
  }

  int get _miPuesto => _puestos.indexWhere((p) => p.id == _c.playerId);

  bool get _gano => _miPuesto == 0 && !(_c.isSurvival && (_c.me?.eliminated ?? false));

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final puestos = _puestos;
    final mio = _miPuesto;
    final pad = MediaQuery.paddingOf(context);
    final ancho = MediaQuery.sizeOf(context).width;
    final lateral = ancho > kAnchoPaginaSeda + 40 ? (ancho - kAnchoPaginaSeda) / 2 : 20.0;
    final total = c.question?.total;
    final modo = c.isSurvival ? VersusMode.survival : c.room?.mode;

    final String titulo;
    if (_gano) {
      titulo = c.isSurvival ? '¡Último en pie!' : '¡Has ganado!';
    } else if (mio > 0) {
      titulo = 'Quedas ${mio + 1}.º';
    } else {
      titulo = 'Se acabó';
    }

    VersusScore? miCifra;
    for (final s in widget.fase.scores) {
      if (s.playerId == c.playerId) miCifra = s;
    }

    return Stack(children: [
      ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(lateral, pad.top + 28, lateral, pad.bottom + 32),
        children: [
          EntraSeda(
            child: Column(children: [
              Text(
                [VersusMode.labelOf(modo), if (total != null && total > 0) '$total preguntas'].join(' · '),
                style: const TextStyle(color: kGrisSeda, fontSize: 14, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 6),
              // El título cae grande y se asienta; si ganas, un brillo lo cruza cuando sube tu columna.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (context, v, hijo) => Transform.scale(scale: 1.4 - 0.4 * v, child: Opacity(opacity: v.clamp(0.0, 1.0), child: hijo)),
                child: BrilloSeda(
                  activo: _gano,
                  retraso: const Duration(milliseconds: 1200),
                  fuerza: 0.8,
                  child: ShaderMask(
                    shaderCallback: (r) => (_gano ? kDegradadoCoral : const LinearGradient(colors: [kTintaSeda, kTintaSeda])).createShader(r),
                    child: Text(
                      titulo,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w600, letterSpacing: -1.4, height: 1.1),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 26),
          if (_clasico)
            _Ceremonia(puestos: puestos.take(3).toList(), sala: c.players, yo: c.playerId)
          else
            _Podio(puestos: puestos.take(3).toList(), yo: c.playerId),
          if (!c.isSurvival && miCifra != null) ...[
            const SizedBox(height: 16),
            EntraSeda(orden: 3, child: _MisCifras(puesto: mio + 1, cifra: miCifra)),
          ],
          if (puestos.length > 3) ...[
            const SizedBox(height: 14),
            EntraSeda(
              orden: 4,
              child: Container(
                decoration: BoxDecoration(color: kSuperficieSeda, borderRadius: BorderRadius.circular(22), boxShadow: sombraSeda(0.7)),
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  for (final (i, p) in puestos.skip(3).indexed) ...[
                    if (i > 0) const Padding(padding: EdgeInsets.only(left: 62), child: Divider(height: 1, thickness: 0.6, color: kLineaSeda)),
                    _FilaResto(puesto: i + 4, fila: p, soyYo: p.id == c.playerId),
                  ],
                ]),
              ),
            ),
          ],
          if (!c.isSurvival && widget.fase.series.isNotEmpty) ...[
            const RotuloSeda('Así ha ido'),
            EntraSeda(
              orden: 5,
              child: _Grafica(series: widget.fase.series, controlador: c),
            ),
          ],
          if (c.rematchUntil != null || c.rematchPin != null) ...[
            const SizedBox(height: 22),
            _Revancha(controlador: c, alIrARevancha: widget.alIrARevancha),
          ],
          const SizedBox(height: 22),
          BotonSeda(key: const ValueKey('versus.seda.otra'), texto: 'Otra partida', icono: Icons.bolt_rounded, onTap: widget.alOtraPartida),
          const SizedBox(height: 10),
          BotonSeda(key: const ValueKey('versus.seda.salir'), texto: 'Salir del Versus', claro: true, onTap: widget.alSalir),
        ],
      ),
      Positioned.fill(child: IgnorePointer(child: ConfettiOverlay(play: _confeti))),
    ]);
  }
}

// =============================================================================
// La ceremonia del Clásico
// =============================================================================

/// El final de la carrera: los tres primeros suben al podio del estadio de la salida, con su medalla,
/// y debajo de cada cajón su avatar, su nombre y sus puntos contando.
class _Ceremonia extends StatelessWidget {
  const _Ceremonia({required this.puestos, required this.sala, required this.yo});

  final List<_Puesto> puestos;
  final List<VersusPlayer> sala;
  final String? yo;

  @override
  Widget build(BuildContext context) {
    return VersusCeremonia(
      sala: sala,
      podio: [for (final p in puestos) (id: p.id, jugador: p.jugador)],
      meId: yo,
      sombra: sombraSeda(1.2),
      etiqueta: (context, puesto, desde) =>
          _EtiquetaCeremonia(puesto: puesto, fila: puestos[puesto - 1], soyYo: puestos[puesto - 1].id == yo, desde: desde),
    );
  }
}

class _EtiquetaCeremonia extends StatelessWidget {
  const _EtiquetaCeremonia({required this.puesto, required this.fila, required this.soyYo, required this.desde});

  final int puesto;
  final _Puesto fila;
  final bool soyYo;

  /// Segundos desde que su médico se subió al cajón.
  final double desde;

  @override
  Widget build(BuildContext context) {
    final aparece = Curves.easeOutBack.transform((desde / 0.35).clamp(0.0, 1.0));
    final cuenta = Curves.easeOutCubic.transform((desde / 1.1).clamp(0.0, 1.0));
    final medalla = medallaVersus(puesto);
    final lado = puesto == 1 ? 46.0 : 38.0;
    return Opacity(
      opacity: aparece.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, 12 * (1 - aparece)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (fila.jugador != null)
            AvatarVersusSeda.de(fila.jugador!, lado: lado, aro: soyYo ? kAcentoSeda : medalla, grosorAro: puesto == 1 ? 3 : 2)
          else
            SizedBox(width: lado, height: lado),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              soyYo ? 'Tú' : (fila.jugador?.nickname ?? 'Jugador'),
              maxLines: 1,
              style: TextStyle(color: soyYo ? kAcentoProfundoSeda : kTintaSeda, fontSize: 14.5, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 18,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: fila.puntos == null
                  ? Text(fila.cifra, maxLines: 1, style: const TextStyle(color: kGrisSeda, fontSize: 13, fontWeight: FontWeight.w500))
                  : NumeroRodante(
                      valor: fila.puntos! * cuenta,
                      estilo: const TextStyle(color: kGrisSeda, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
            ),
          ),
        ]),
      ),
    );
  }
}

// =============================================================================
// El podio
// =============================================================================

class _Podio extends StatefulWidget {
  const _Podio({required this.puestos, required this.yo});

  final List<_Puesto> puestos;
  final String? yo;

  @override
  State<_Podio> createState() => _PodioState();
}

/// Cuándo se ha posado ya la columna del primero (y se encienden los focos).
const Duration _primeroSube = Duration(milliseconds: 220 + 2 * 260);

class _PodioState extends State<_Podio> with TickerProviderStateMixin {
  /// Los focos se encienden al subir el primero y se mecen despacio.
  late final AnimationController _focos = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final AnimationController _vaiven = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  Timer? _enciende;

  @override
  void initState() {
    super.initState();
    _enciende = Timer(_primeroSube + const Duration(milliseconds: 250), () {
      if (!mounted) return;
      _focos.forward();
      if (!MediaQuery.disableAnimationsOf(context)) _vaiven.repeat();
    });
  }

  @override
  void dispose() {
    _enciende?.cancel();
    _focos.dispose();
    _vaiven.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final puestos = widget.puestos;
    if (puestos.isEmpty) return const SizedBox.shrink();
    // Segundo, primero, tercero; suben del tercero al primero.
    final orden = <(int, _Puesto)>[
      if (puestos.length > 1) (2, puestos[1]),
      (1, puestos[0]),
      if (puestos.length > 2) (3, puestos[2]),
    ];
    return SizedBox(
      height: 330,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: Listenable.merge([_focos, _vaiven]),
              builder: (context, _) => CustomPaint(
                painter: _PintorFocos(
                  luz: Curves.easeOut.transform(_focos.value),
                  vaiven: _vaiven.value,
                  // El primero va en medio salvo si solo hay uno o dos.
                  x: puestos.length == 2 ? 0.75 : 0.5,
                ),
              ),
            ),
          ),
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (puesto, p) in orden)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: _Columna(puesto: puesto, fila: p, soyYo: p.id == widget.yo),
              ),
            ),
        ]),
      ]),
    );
  }
}

/// Dos focos desde arriba que se cruzan sobre el primero y se mecen.
class _PintorFocos extends CustomPainter {
  _PintorFocos({required this.luz, required this.vaiven, required this.x});

  final double luz;
  final double vaiven;
  final double x;

  @override
  void paint(Canvas canvas, Size size) {
    if (luz <= 0) return;
    final a = vaiven * math.pi * 2;
    final destino = Offset(size.width * x, size.height * 0.42);
    for (final (desdeX, fase, color) in [
      (-0.15, 0.0, const Color(0xFFD9A93B)),
      (1.15, math.pi, kAcentoSeda),
    ]) {
      final desde = Offset(size.width * desdeX, -60);
      final meta = destino + Offset(math.sin(a + fase) * 18, 0);
      final dir = meta - desde;
      final normal = Offset(-dir.dy, dir.dx) / dir.distance;
      const ancho = 70.0;
      final cono = Path()
        ..moveTo(desde.dx, desde.dy)
        ..lineTo(meta.dx + normal.dx * ancho, meta.dy + normal.dy * ancho + 60)
        ..lineTo(meta.dx - normal.dx * ancho, meta.dy - normal.dy * ancho + 60)
        ..close();
      canvas.drawPath(
        cono,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.22 * luz), color.withValues(alpha: 0)],
            stops: const [0, 0.7, 1],
          ).createShader(Rect.fromPoints(desde, meta + const Offset(0, 120)))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    // El charco de luz bajo el primero.
    canvas.drawOval(
      Rect.fromCenter(center: destino + const Offset(0, 40), width: 190, height: 70),
      Paint()
        ..color = const Color(0xFFD9A93B).withValues(alpha: 0.16 * luz)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
  }

  @override
  bool shouldRepaint(_PintorFocos old) => old.luz != luz || old.vaiven != vaiven || old.x != x;
}

class _Columna extends StatefulWidget {
  const _Columna({required this.puesto, required this.fila, required this.soyYo});

  final int puesto;
  final _Puesto fila;
  final bool soyYo;

  @override
  State<_Columna> createState() => _ColumnaState();
}

class _ColumnaState extends State<_Columna> with TickerProviderStateMixin {
  late final AnimationController _sube = AnimationController.unbounded(vsync: this, value: 0);
  late final AnimationController _cuenta = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  /// La corona del primero cae desde arriba y rebota al posarse.
  late final AnimationController _corona = AnimationController(vsync: this, duration: const Duration(milliseconds: 820));

  /// Y luego el primero brilla, latiendo despacio.
  late final AnimationController _brilla = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  static const SpringDescription _muelle = SpringDescription(mass: 1, stiffness: 140, damping: 15);
  final List<Timer> _esperas = [];
  final GlobalKey _claveCorona = GlobalKey();

  bool _arrancada = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_arrancada) return;
    _arrancada = true;
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (quieto) {
      _sube.value = 1;
      _cuenta.value = 1;
      _corona.value = 1;
      return;
    }
    // El tercero primero, el primero al final.
    final empieza = Duration(milliseconds: 220 + (3 - widget.puesto) * 260);
    _esperas.add(Timer(empieza, () {
      if (!mounted) return;
      if (widget.puesto == 1) VibraSeda.golpe();
      _sube.animateWith(SpringSimulation(_muelle, 0, 1, 0));
      _cuenta.forward();
    }));
    if (widget.puesto == 1 && !widget.fila.caido) {
      _esperas.add(Timer(empieza + const Duration(milliseconds: 520), () {
        if (mounted) _corona.forward();
      }));
      // Al posarse la corona: chispas doradas y el brillo que late.
      _esperas.add(Timer(empieza + const Duration(milliseconds: 520 + 470), () {
        if (!mounted) return;
        VibraSeda.toque();
        final ctx = _claveCorona.currentContext;
        final en = ctx == null ? null : centroDe(ctx);
        if (en != null) {
          lanzarEstallido(context, en: en, cantidad: 26, fuerza: 0.8, gravedad: 200, colores: const [Color(0xFFD9A93B), Color(0xFFF3D27A), Colors.white, kAcentoSeda]);
        }
        _brilla.repeat(reverse: true);
      }));
    }
  }

  @override
  void dispose() {
    for (final t in _esperas) {
      t.cancel();
    }
    _sube.dispose();
    _cuenta.dispose();
    _corona.dispose();
    _brilla.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.fila;
    final alto = switch (widget.puesto) { 1 => 132.0, 2 => 98.0, _ => 74.0 };
    final lado = widget.puesto == 1 ? 72.0 : 56.0;
    final medalla = medallaVersus(widget.puesto);
    final nombre = widget.soyYo ? 'Tú' : (p.jugador?.nickname ?? 'Jugador');

    return AnimatedBuilder(
      animation: Listenable.merge([_sube, _cuenta, _corona, _brilla]),
      builder: (context, _) {
        final v = _sube.value;
        final aparece = v.clamp(0.0, 1.0);
        final cae = _corona.value;
        final brillo = _brilla.value;
        return Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          Opacity(
            opacity: aparece,
            child: Transform.translate(
              offset: Offset(0, 20 * (1 - v)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (widget.puesto == 1 && !p.caido)
                  SizedBox(
                    key: _claveCorona,
                    height: 28,
                    child: Opacity(
                      opacity: cae <= 0 ? 0 : 1,
                      child: Transform.translate(
                        offset: Offset(0, -70 * (1 - Curves.bounceOut.transform(cae))),
                        child: Transform.rotate(
                          angle: -0.5 * (1 - Curves.easeOut.transform(cae)),
                          child: Icon(Icons.workspace_premium_rounded, color: medalla, size: 28),
                        ),
                      ),
                    ),
                  ),
                if (p.jugador != null)
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: brillo > 0 ? [BoxShadow(color: medalla.withValues(alpha: 0.25 + 0.3 * brillo), blurRadius: 14 + 12 * brillo)] : null,
                    ),
                    child: AvatarVersusSeda.de(
                      p.jugador!,
                      lado: lado,
                      apagado: p.caido,
                      aro: widget.soyYo ? kAcentoSeda : medalla,
                      grosorAro: widget.puesto == 1 ? 3 : 2,
                    ),
                  )
                else
                  SizedBox(width: lado, height: lado),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(nombre,
                      maxLines: 1,
                      style: TextStyle(color: widget.soyYo ? kAcentoProfundoSeda : kTintaSeda, fontSize: 14.5, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  height: 18,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    // Los puntos cuentan mientras sube la columna; en Guardia, las vidas o dónde cayó.
                    child: p.puntos == null
                        ? Text(p.cifra,
                            maxLines: 1,
                            style: const TextStyle(color: kGrisSeda, fontSize: 13, fontWeight: FontWeight.w500, fontFeatures: [FontFeature.tabularFigures()]))
                        : NumeroRodante(
                            valor: p.puntos! * Curves.easeOutCubic.transform(_cuenta.value),
                            estilo: const TextStyle(color: kGrisSeda, fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
              ]),
            ),
          ),
          Container(
            height: math.max(0, alto * v),
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color.lerp(medalla, Colors.white, 0.55)!, Color.lerp(medalla, Colors.white, 0.8)!],
              ),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              boxShadow: widget.puesto == 1 ? [BoxShadow(color: medalla.withValues(alpha: 0.3 + 0.15 * brillo), blurRadius: 18 + 8 * brillo, offset: const Offset(0, 6))] : null,
            ),
            alignment: const Alignment(0, -0.5),
            child: alto * v < 40
                ? null
                : Transform.scale(
                    scale: 0.6 + 0.4 * ((alto * v - 40) / 30).clamp(0.0, 1.0),
                    child: Text(
                      '${widget.puesto}',
                      style: TextStyle(color: Color.lerp(medalla, kTintaSeda, 0.35), fontSize: widget.puesto == 1 ? 40 : 30, fontWeight: FontWeight.w700),
                    ),
                  ),
          ),
        ]);
      },
    );
  }
}

class _MisCifras extends StatelessWidget {
  const _MisCifras({required this.puesto, required this.cifra});

  final int puesto;
  final VersusScore cifra;

  @override
  Widget build(BuildContext context) {
    Widget dato(String valor, String texto) => Expanded(
          child: Column(children: [
            Text(valor,
                style: const TextStyle(color: kTintaSeda, fontSize: 22, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
            const SizedBox(height: 2),
            Text(texto, style: const TextStyle(color: kGrisSeda, fontSize: 12.5)),
          ]),
        );
    return SuperficieSeda(
      radio: 22,
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: IntrinsicHeight(
        child: Row(children: [
          Expanded(
            child: Column(children: [
              // Tus puntos cuentan desde cero.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? cifra.score.toDouble() : 0, end: cifra.score.toDouble()),
                duration: const Duration(milliseconds: 1500),
                curve: const Interval(0.25, 1, curve: Curves.easeOutCubic),
                builder: (context, v, _) => NumeroRodante(
                  valor: v,
                  estilo: const TextStyle(color: kTintaSeda, fontSize: 22, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 2),
              const Text('Puntos', style: TextStyle(color: kGrisSeda, fontSize: 12.5)),
            ]),
          ),
          const VerticalDivider(width: 1, thickness: 0.8, color: kLineaSeda),
          dato('${cifra.correct}/${cifra.answered}', 'Aciertos'),
          const VerticalDivider(width: 1, thickness: 0.8, color: kLineaSeda),
          dato('$puesto.º', 'Puesto'),
        ]),
      ),
    );
  }
}

class _FilaResto extends StatelessWidget {
  const _FilaResto({required this.puesto, required this.fila, required this.soyYo});

  final int puesto;
  final _Puesto fila;
  final bool soyYo;

  @override
  Widget build(BuildContext context) => Container(
        color: soyYo ? kAcentoSuaveSeda : null,
        padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
        child: Row(children: [
          SizedBox(
            width: 22,
            child: Text('$puesto', textAlign: TextAlign.center, style: const TextStyle(color: kGrisSeda, fontSize: 14, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          if (fila.jugador != null) AvatarVersusSeda.de(fila.jugador!, lado: 32, apagado: fila.caido) else const SizedBox(width: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              soyYo ? 'Tú' : (fila.jugador?.nickname ?? 'Jugador'),
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: const TextStyle(color: kTintaSeda, fontSize: 14.5, fontWeight: FontWeight.w500),
            ),
          ),
          if (fila.detalle != null) ...[
            Text(fila.detalle!, style: const TextStyle(color: kGrisSeda, fontSize: 12.5)),
            const SizedBox(width: 12),
          ],
          Text(fila.cifra,
              style: const TextStyle(color: kTintaSeda, fontSize: 15, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
        ]),
      );
}

// =============================================================================
// La gráfica de la partida
// =============================================================================

/// Colores del resto de jugadores (tú, en coral).
const List<Color> _otros = [Color(0xFF5B6F82), Color(0xFF2A7FA8), Color(0xFFD9A93B), Color(0xFF8C8A85), Color(0xFF9B7BB8)];

class _Grafica extends StatefulWidget {
  const _Grafica({required this.series, required this.controlador});

  final List<VersusScoreSeries> series;
  final VersusRoomController controlador;

  @override
  State<_Grafica> createState() => _GraficaState();
}

class _GraficaState extends State<_Grafica> with SingleTickerProviderStateMixin {
  late final AnimationController _dibuja = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    _espera = Timer(const Duration(milliseconds: 900), () {
      if (mounted) _dibuja.forward();
    });
  }

  @override
  void dispose() {
    _espera?.cancel();
    _dibuja.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controlador;
    // Tú, al final (encima de todo); el resto, en orden.
    final series = [...widget.series]..sort((a, b) => a.playerId == c.playerId ? 1 : (b.playerId == c.playerId ? -1 : 0));
    var i = 0;
    final colores = <String, Color>{
      for (final s in series) s.playerId: s.playerId == c.playerId ? kAcentoProfundoSeda : _otros[(i++) % _otros.length],
    };
    return SuperficieSeda(
      radio: 24,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 170,
          child: AnimatedBuilder(
            animation: _dibuja,
            builder: (context, _) => CustomPaint(
              painter: _PintorGrafica(
                series: series,
                colores: colores,
                yo: c.playerId,
                avance: Curves.easeInOutCubic.transform(_dibuja.value),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 6, children: [
          for (final s in series.reversed)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: colores[s.playerId], shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Text(
                s.playerId == c.playerId ? 'Tú' : (c.playerById(s.playerId)?.nickname ?? 'Jugador'),
                style: TextStyle(color: s.playerId == c.playerId ? kTintaSeda : kGrisSeda, fontSize: 12.5, fontWeight: FontWeight.w500),
              ),
            ]),
        ]),
      ]),
    );
  }
}

class _PintorGrafica extends CustomPainter {
  _PintorGrafica({required this.series, required this.colores, required this.yo, required this.avance});

  final List<VersusScoreSeries> series;
  final Map<String, Color> colores;
  final String? yo;
  final double avance;

  @override
  void paint(Canvas canvas, Size size) {
    final n = series.fold<int>(0, (m, s) => math.max(m, s.points.length));
    if (n == 0) return;
    // Con el rango entero, no solo el máximo: en Número de orden el acumulado puede bajar de cero.
    var minY = 0;
    var maxY = 1;
    for (final s in series) {
      for (final p in s.points) {
        minY = math.min(minY, p);
        maxY = math.max(maxY, p);
      }
    }
    const arriba = 8.0;
    const abajo = 8.0;
    final alto = size.height - arriba - abajo;
    double x(int i) => n == 1 ? size.width / 2 : size.width * i / (n - 1);
    double y(num v) => arriba + alto * (1 - (v - minY) / (maxY - minY));

    // Guías: el cero (si se baja de él, punteado) y la línea de arriba.
    final guia = Paint()
      ..color = kLineaSeda
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, y(maxY)), Offset(size.width, y(maxY)), guia);
    final cero = y(0);
    if (minY < 0) {
      for (double xx = 0; xx < size.width; xx += 8) {
        canvas.drawLine(Offset(xx, cero), Offset(math.min(xx + 4, size.width), cero), guia..color = kGrisClaroSeda);
      }
    } else {
      canvas.drawLine(Offset(0, cero), Offset(size.width, cero), guia);
    }

    for (final s in series) {
      if (s.points.isEmpty) continue;
      final mio = s.playerId == yo;
      final camino = Path()..moveTo(x(0), y(s.points[0]));
      for (var i = 1; i < s.points.length; i++) {
        // Curvas suaves entre puntos (punto medio en x).
        final x0 = x(i - 1), x1 = x(i);
        final y0 = y(s.points[i - 1]), y1 = y(s.points[i]);
        final mx = (x0 + x1) / 2;
        camino.cubicTo(mx, y0, mx, y1, x1, y1);
      }
      final pintura = Paint()
        ..color = colores[s.playerId] ?? kGrisSeda
        ..style = PaintingStyle.stroke
        ..strokeWidth = mio ? 3.2 : 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final m in camino.computeMetrics()) {
        final trozo = m.extractPath(0, m.length * avance);
        if (mio) {
          canvas.drawPath(trozo, Paint()
            ..color = kAcentoSeda.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
        }
        canvas.drawPath(trozo, pintura);
        final punta = m.getTangentForOffset(m.length * avance)?.position;
        if (punta != null && (mio || avance >= 1)) {
          canvas.drawCircle(punta, mio ? 5 : 3, Paint()..color = colores[s.playerId] ?? kGrisSeda);
          if (mio) canvas.drawCircle(punta, 2.2, Paint()..color = Colors.white);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PintorGrafica old) => old.avance != avance || old.series != series;
}

// =============================================================================
// La revancha
// =============================================================================

class _Revancha extends StatefulWidget {
  const _Revancha({required this.controlador, required this.alIrARevancha});

  final VersusRoomController controlador;
  final ValueChanged<String> alIrARevancha;

  @override
  State<_Revancha> createState() => _RevanchaState();
}

class _RevanchaState extends State<_Revancha> {
  /// El plazo entero, tal y como se vio la primera vez (el servidor no dice cuánto da).
  int? _plazo;

  @override
  Widget build(BuildContext context) {
    final c = widget.controlador;
    final alIrARevancha = widget.alIrARevancha;
    final pin = c.rematchPin;
    // Ya existe y no votaste: puedes entrar igualmente (el servidor te mete al abrirla, si sigue en espera).
    if (pin != null && !c.votedRematch) {
      return SuperficieSeda(
        radio: 26,
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('La revancha ya está abierta', style: TextStyle(color: kTintaSeda, fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Código $pin.', style: const TextStyle(color: kGrisSeda, fontSize: 13.5)),
          const SizedBox(height: 14),
          BotonSeda(key: const ValueKey('versus.seda.irRevancha'), texto: 'Entrar en la revancha', icono: Icons.login_rounded, onTap: () => alIrARevancha(pin)),
        ]),
      );
    }
    final hasta = c.rematchUntil;
    if (hasta == null) return const SizedBox.shrink();
    return ConRelojSeda(
      cada: const Duration(milliseconds: 200),
      builder: (context) {
        final quedaMs = hasta - c.serverNow;
        final acabada = quedaMs <= 0;
        _plazo ??= math.max(quedaMs, 1);
        final votado = c.votedRematch;
        // Solo cuentan los que siguen delante de la pantalla (lo mismo que mira el servidor).
        final presentes = c.players.where((p) => !p.left && p.connected).length;
        final votantes = c.rematchVotes.map(c.playerById).whereType<VersusPlayer>().toList();
        return ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [kAcentoSuaveSeda, Color.lerp(kAcentoSuaveSeda, Colors.white, 0.6)!],
              ),
              border: Border.all(color: kAcentoSeda.withValues(alpha: 0.6)),
              borderRadius: BorderRadius.circular(26),
            ),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Expanded(
                  child: Text('¿Revancha?', style: TextStyle(color: kTintaSeda, fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -0.3)),
                ),
                if (!acabada)
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: CustomPaint(
                      painter: _PintorPlazo(fraccion: (quedaMs / _plazo!).clamp(0.0, 1.0)),
                      child: Center(
                        child: Text(
                          '${(quedaMs / 1000).ceil()}',
                          style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 13, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]),
                        ),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 6),
              Text(
                acabada
                    ? 'Se acabó el tiempo de votar.'
                    : '${c.rematchVotes.length} de $presentes quieren repetir. Si votáis todos, se abre sola.',
                style: const TextStyle(color: kGrisSeda, fontSize: 13.5, height: 1.4),
              ),
              if (votantes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final j in votantes)
                    TweenAnimationBuilder<double>(
                      key: ValueKey(j.id),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.elasticOut,
                      builder: (context, v, hijo) => Transform.scale(scale: v, child: hijo),
                      child: AvatarVersusSeda.de(j, lado: 30, aro: j.id == c.playerId ? kAcentoSeda : kSuperficieSeda, grosorAro: 1.5),
                    ),
                ]),
              ],
              const SizedBox(height: 14),
              BotonSeda(
                key: const ValueKey('versus.seda.revancha'),
                texto: votado ? 'Has votado. Esperando al resto' : (acabada ? 'Votación cerrada' : 'Quiero revancha'),
                icono: votado ? Icons.check_rounded : (acabada ? null : Icons.replay_rounded),
                ocupado: c.votingRematch,
                onTap: votado || acabada || c.votingRematch
                    ? null
                    : () {
                        VibraSeda.toque();
                        c.voteRematch();
                      },
              ),
            ]),
          ),
        );
      },
    );
  }
}

class _PintorPlazo extends CustomPainter {
  _PintorPlazo({required this.fraccion});

  final double fraccion;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    canvas.drawCircle(c, r, Paint()..color = kSuperficieSeda);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      math.pi * 2 * fraccion,
      false,
      Paint()
        ..color = kAcentoOscuroSeda
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_PintorPlazo old) => old.fraccion != fraccion;
}
