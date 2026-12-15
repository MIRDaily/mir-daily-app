import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../features/versus/models/versus_models.dart';
import '../../../features/versus/providers/versus_room_controller.dart';
import '../../../shared/widgets/zoomable_image.dart';
import '../tema_seda.dart';
import 'efectos_versus_seda.dart';
import 'piezas_versus_seda.dart';
import 'podio_versus_seda.dart';
import 'salida_versus_seda.dart';

// La partida del Versus renovado de la D. Pinta la fase que dice el controlador, con las reglas del
// runner de siempre (`VersusRunner`):
//  - los 3 s antes de cada pregunta absorben la latencia (el enunciado sale a la vez en todos); antes
//    de la primera se presentan los jugadores;
//  - se responde con un toque y queda bloqueado (estilo Kahoot); en `picks` se ve qué eligió cada uno
//    sin saber cuál es la buena; en `reveal`, la corrección, que vive a la derecha de la pregunta;
//  - en Clásico y Número de orden, entre la pregunta y la corrección, la clasificación con los puntos
//    subiendo (no si se llega con menos de 10 s de revelado: se perdería la explicación);
//  - en Guardia, el golpe (perder una vida, caer, que caiga otro) va por encima de todo;
//  - «Continuar» se vota (mayoría), no antes de `skipFrom`, y los caídos no votan.
// Además: al destaparse la respuesta, primero se ve en las opciones (la buena se ilumina, la tuya si
// fallaste tiembla) y luego llega la clasificación o la corrección.

/// Lo que se deja ver la respuesta en las opciones antes de pasar a la clasificación o la corrección.
const Duration _verRespuesta = Duration(milliseconds: 1700);

class PartidaVersusSeda extends StatefulWidget {
  const PartidaVersusSeda({
    super.key,
    required this.controlador,
    required this.alCerrar,
    required this.alOtraPartida,
    required this.alSalir,
    required this.alIrARevancha,
  });

  final VersusRoomController controlador;

  /// La X: salir (pregunta antes si la partida sigue).
  final VoidCallback alCerrar;

  /// Del podio: montar otra sala.
  final VoidCallback alOtraPartida;

  /// Del podio: volver a la pestaña.
  final VoidCallback alSalir;

  /// Del podio: entrar en la sala de revancha sin haber votado.
  final ValueChanged<String> alIrARevancha;

  @override
  State<PartidaVersusSeda> createState() => _PartidaVersusSedaState();
}

class _PartidaVersusSedaState extends State<PartidaVersusSeda> {
  /// Rondas cuya clasificación ya se ha visto (una vez por ronda).
  final Set<int> _marcadorVisto = {};

  /// Ronda cuya clasificación está en pantalla: una vez empezada, se termina aunque cambie el reloj.
  int? _marcadorEnCurso;

  /// Rondas cuya respuesta ya se ha dejado ver en las opciones (pasado [_verRespuesta]).
  final Set<int> _respuestaVista = {};

  /// Un temporizador por ronda destapada: al vencer, la respuesta se da por vista.
  final Map<int, Timer> _relojRespuesta = {};

  /// Ronda cuyo acierto o fallo ya se ha sentido en la mano.
  int? _sentida;

  Timer? _despertador;

  /// Cómo te fue en cada ronda (acierto, fallo; null = en blanco), para pintar los tramos de arriba.
  final Map<int, bool?> _historial = {};

  /// La pantalla tiembla con los fallos y los golpes.
  final GlobalKey<SacudidaVersusState> _sacudida = GlobalKey();

  /// La escena que se ve, para elegir cómo se pasa a la siguiente.
  String? _claveVista;

  /// El último golpe que ya sacudió la pantalla.
  String? _golpeSentido;

  /// Si la presentación de esta partida es la salida del clásico. Null hasta la primera cuenta.
  bool? _salidaClasica;

  @override
  void dispose() {
    _despertador?.cancel();
    _sacudidaPendiente?.cancel();
    for (final t in _relojRespuesta.values) {
      t.cancel();
    }
    super.dispose();
  }

  /// Vuelve a pintar dentro de [espera] (el fin de la cuenta atrás, el fin del «ver la respuesta»).
  void _despertar(Duration espera) {
    _despertador?.cancel();
    _despertador = Timer(espera + const Duration(milliseconds: 16), () {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controlador;
    final fase = c.phase;
    if (fase == null) {
      return const Center(child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4)));
    }
    _sentir(c, fase);
    final (clave, vista) = _vista(c, fase);
    final golpe = c.strike;
    final pad = MediaQuery.paddingOf(context);
    _momentos(c, clave, golpe);

    return EscenarioVersus(
      animo: _animo(c, fase),
      child: Stack(children: [
      Positioned.fill(
        child: SacudidaVersus(
          key: _sacudida,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 560),
            reverseDuration: const Duration(milliseconds: 380),
            layoutBuilder: (actual, previos) => Stack(fit: StackFit.expand, children: [...previos, ?actual]),
            // El paso de una escena a otra depende de cuál entra y cuál sale (ver `_TransicionVersus`).
            transitionBuilder: (hijo, a) => _TransicionVersus(animacion: a, entrante: clave, child: hijo),
            child: KeyedSubtree(key: ValueKey(clave), child: vista),
          ),
        ),
      ),
      // El golpe de Guardia, por encima de lo que se esté mirando.
      if (golpe != null)
        Positioned.fill(
          child: GolpeVersusSeda(
            key: ValueKey('golpe-${golpe.kind.name}-${golpe.idx}'),
            golpe: golpe,
            alAcabar: c.consumeStrike,
          ),
        ),
      if (fase is! VersusEndedPhase)
        Positioned(
          left: 14,
          top: pad.top + 10,
          child: BotonRedondoSeda(
            key: const ValueKey('versus.seda.salirPartida'),
            icono: Icons.close_rounded,
            lado: 38,
            color: kGrisSeda,
            onTap: widget.alCerrar,
          ),
        ),
    ]),
    );
  }

  /// El fondo acompaña: presión en los últimos segundos, azul o teja al destaparse, el golpe y la
  /// fiesta del final.
  AnimoVersus _animo(VersusRoomController c, VersusPhase fase) {
    if (c.strike != null) return AnimoVersus.golpe;
    if (fase is VersusEndedPhase) return AnimoVersus.fiesta;
    if (fase is VersusRevealPhase) {
      final mia = _historial[fase.idx];
      return mia == null ? AnimoVersus.calma : (mia ? AnimoVersus.acierto : AnimoVersus.fallo);
    }
    if (fase is VersusQuestionPhase && c.serverNow >= fase.startsAt && !c.answered && !c.amEliminated) {
      final queda = fase.endsAt - c.serverNow;
      if (queda <= 5000) return AnimoVersus.presion;
      _despertar(Duration(milliseconds: queda - 5000));
    }
    return AnimoVersus.calma;
  }

  /// Lo que pasa UNA vez al cambiar de escena: el «¡ya!» al salir de la cuenta atrás (un estallido en
  /// el centro) y el temblor de un golpe de Guardia.
  void _momentos(VersusRoomController c, String clave, VersusStrike? golpe) {
    final antes = _claveVista;
    _claveVista = clave;
    if (antes != null && antes != clave && (antes.startsWith('cuenta-') || antes == 'intro') && clave.startsWith('ronda-')) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final caja = context.findRenderObject();
        if (caja is! RenderBox || !caja.hasSize) return;
        lanzarEstallido(context, en: caja.localToGlobal(caja.size.center(Offset.zero)), cantidad: 34, fuerza: 1.3, gravedad: 120);
      });
    }
    if (golpe != null) {
      final id = '${golpe.kind.name}-${golpe.idx}';
      if (_golpeSentido != id) {
        _golpeSentido = id;
        final fuerza = switch (golpe.kind) {
          VersusStrikeKind.knockout => 16.0,
          VersusStrikeKind.hit => 10.0,
          VersusStrikeKind.rivalDown => 4.0,
        };
        // Cuando el corazón se rompe (el golpe tarda un poco en llegar).
        _despertarSacudida(fuerza, const Duration(milliseconds: 260));
      }
    }
  }

  Timer? _sacudidaPendiente;

  void _despertarSacudida(double fuerza, Duration espera) {
    _sacudidaPendiente?.cancel();
    _sacudidaPendiente = Timer(espera, () => _sacudida.currentState?.sacudir(fuerza));
  }

  (String, Widget) _vista(VersusRoomController c, VersusPhase fase) {
    if (fase is VersusEndedPhase) {
      return (
        'podio',
        PodioVersusSeda(
          controlador: c,
          fase: fase,
          alOtraPartida: widget.alOtraPartida,
          alSalir: widget.alSalir,
          alIrARevancha: widget.alIrARevancha,
        ),
      );
    }

    // Los 3 s de antes: presentación (la primera) o cuenta atrás.
    if (fase is VersusQuestionPhase && c.serverNow < fase.startsAt) {
      _despertar(Duration(milliseconds: fase.startsAt - c.serverNow));
      if (fase.idx == 0 && c.players.length >= 2) {
        // El clásico tiene su propia salida, una carrera, porque ahí puntúa la velocidad. Se decide
        // una vez: si el refresco de la sala llega a mitad de la cuenta, no se cambia a medias.
        _salidaClasica ??= !c.isSurvival && c.startingMode == VersusMode.classic;
        if (_salidaClasica!) return ('intro', SalidaVersusSeda(controlador: c, fase: fase));
        return ('intro', IntroVersusSeda(controlador: c, fase: fase));
      }
      return ('cuenta-${fase.idx}', _CuentaAtras(controlador: c, fase: fase));
    }

    if (fase is VersusRevealPhase) {
      final idx = fase.idx;
      _relojRespuesta.putIfAbsent(
        idx,
        () => Timer(_verRespuesta, () {
          if (!mounted) return;
          setState(() => _respuestaVista.add(idx));
        }),
      );
      if (_quiereMarcador(c, fase)) {
        if (_respuestaVista.contains(idx) || _marcadorEnCurso == idx) {
          _marcadorEnCurso = fase.idx;
          return (
            'marcador-${fase.idx}',
            MarcadorVersusSeda(
              controlador: c,
              fase: fase,
              alAcabar: () => setState(() {
                _marcadorVisto.add(fase.idx);
                _marcadorEnCurso = null;
              }),
            ),
          );
        }
      }
    }

    // Si después viene la clasificación, la ronda no se va sola a la corrección: la tapa el marcador.
    final viene = fase is VersusRevealPhase && _quiereMarcador(c, fase);
    return (
      'ronda-${fase.idx}',
      _Ronda(
        controlador: c,
        fase: fase,
        respuestaVista: _respuestaVista.contains(fase.idx),
        deslizarSola: !viene,
        historial: _historial,
      ),
    );
  }

  /// Clasificación entre la pregunta y la corrección: no en Guardia (ahí manda el golpe), una vez por
  /// ronda, y no si quedan menos de 10 s (se ha entrado tarde: se perdería la explicación).
  bool _quiereMarcador(VersusRoomController c, VersusRevealPhase fase) {
    if (_marcadorEnCurso == fase.idx) return true;
    if (c.isSurvival || c.strike != null) return false;
    if (_marcadorVisto.contains(fase.idx)) return false;
    return fase.endsAt - c.serverNow > 10000;
  }

  /// Acierto o fallo se notan en la mano al destaparse. En Guardia, el golpe trae su vibración.
  void _sentir(VersusRoomController c, VersusPhase fase) {
    if (fase is! VersusRevealPhase) return;
    VersusResult? mia;
    for (final r in fase.results) {
      if (r.playerId == c.playerId) mia = r;
    }
    if (mia != null) _historial[fase.idx] = mia.selected == null ? null : mia.isCorrect == true;
    if (_sentida == fase.idx) return;
    _sentida = fase.idx;
    if (c.strike != null) return;
    if (mia == null || mia.selected == null) return;
    final bien = mia.isCorrect == true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (bien) {
        VibraSeda.bien();
      } else {
        VibraSeda.mal();
        SystemSound.play(SystemSoundType.alert);
        _sacudida.currentState?.sacudir(5);
      }
    });
  }
}

/// Cómo se pasa de una escena a otra. Cada una entra a su manera y sale según cuál la sustituye:
///  - la cuenta atrás entra desde lejos y sale «atravesándose» (crece y se desvanece): la pregunta
///    nace de dentro del anillo, desenfocada y pequeña, y se enfoca;
///  - la pregunta se descarta hacia la izquierda, girando, cuando viene la cuenta de la siguiente;
///    cuando viene la clasificación, se hunde y se desenfoca mientras esta sube desde abajo;
///  - el podio llega con un leve zoom desde el desenfoque.
/// Al revés (salir) se usa la misma animación hacia atrás, así que en la posición final no hay salto.
class _TransicionVersus extends StatelessWidget {
  const _TransicionVersus({required this.animacion, required this.entrante, required this.child});

  final Animation<double> animacion;

  /// La escena que entra ahora (la de [child] si es la nueva).
  final String entrante;
  final Widget child;

  static String _tipo(String clave) => clave.split('-').first;

  @override
  Widget build(BuildContext context) {
    final clave = (child.key is ValueKey<String>) ? (child.key! as ValueKey<String>).value : '';
    final yo = _tipo(clave);
    final otro = _tipo(entrante);
    final sale = clave != entrante;
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final tam = MediaQuery.sizeOf(context);
    return AnimatedBuilder(
      animation: animacion,
      child: child,
      builder: (context, hijo) {
        final v = animacion.value.clamp(0.0, 1.0);
        if (quieto) return Opacity(opacity: v, child: hijo);
        var opacidad = 1.0, escala = 1.0, dx = 0.0, dy = 0.0, giro = 0.0, borroso = 0.0;
        if (!sale) {
          final e = kCurvaSeda.transform(v);
          opacidad = Curves.easeOut.transform((v / 0.6).clamp(0.0, 1.0));
          switch (yo) {
            case 'cuenta':
              escala = 1.25 - 0.25 * e;
            case 'ronda':
              escala = 0.86 + 0.14 * e;
              dy = 30 * (1 - e);
              borroso = 12 * (1 - e);
            case 'marcador':
              dy = tam.height * 0.32 * (1 - e);
            case 'podio':
              escala = 1.06 - 0.06 * e;
              borroso = 8 * (1 - e);
          }
        } else {
          final x = Curves.easeInCubic.transform(1 - v);
          opacidad = 1 - x;
          switch ((yo, otro)) {
            case ('cuenta', _):
              escala = 1 + 0.9 * x;
              borroso = 6 * x;
            case ('intro', _):
              escala = 1 - 0.1 * x;
              borroso = 10 * x;
            case ('ronda', 'cuenta'):
              dx = -tam.width * 0.45 * x;
              giro = -0.08 * x;
            case ('ronda', _):
              escala = 1 - 0.08 * x;
              borroso = 8 * x;
            case ('marcador', _):
              dy = tam.height * 0.25 * x;
          }
        }
        final m = Matrix4.translationValues(dx, dy, 0)
          ..multiply(Matrix4.rotationZ(giro))
          ..multiply(Matrix4.diagonal3Values(escala, escala, 1));
        return Opacity(
          opacity: opacidad.clamp(0.0, 1.0),
          child: Transform(alignment: Alignment.center, transform: m, child: desenfocadoVersus(borroso, hijo!)),
        );
      },
    );
  }
}

// =============================================================================
// Presentación (antes de la primera pregunta)
// =============================================================================

/// El pase de lista en los 3 s antes de la primera pregunta. Con dos, cara a cara con el «VS» en
/// medio; con más, todos van entrando. Cabe entero en la cuenta atrás: no alarga nada.
class IntroVersusSeda extends StatefulWidget {
  const IntroVersusSeda({super.key, required this.controlador, required this.fase});

  final VersusRoomController controlador;
  final VersusQuestionPhase fase;

  @override
  State<IntroVersusSeda> createState() => _IntroVersusSedaState();
}

class _IntroVersusSedaState extends State<IntroVersusSeda> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));
  Timer? _choque;

  /// Las chispas del choque, siempre las mismas en esta presentación.
  final List<Chispa> _chispas = chispasDe(math.Random(11), cantidad: 30, colores: const [kAcentoSeda, kAcentoOscuroSeda, Color(0xFFF3C9A8), Colors.white], fuerza: 1.25);

  @override
  void initState() {
    super.initState();
    _c.forward();
    // El choque se siente cuando el «VS» cae en su sitio.
    _choque = Timer(const Duration(milliseconds: 520), VibraSeda.golpe);
  }

  @override
  void dispose() {
    _choque?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controlador;
    final yo = c.playerId;
    final jugadores = [...c.players]..sort((a, b) => a.id == yo ? -1 : (b.id == yo ? 1 : 0));
    final guardia = c.isSurvival;
    final vidas = c.room?.config.lives ?? 1;

    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        return CustomPaint(
          painter: _PintorAurora(t: t),
          child: SafeArea(
            child: Column(children: [
              const Spacer(flex: 2),
              Opacity(
                opacity: Curves.easeOut.transform((t / 0.2).clamp(0.0, 1.0)),
                child: Text(
                  VersusMode.labelOf(c.room?.mode == VersusMode.classic && guardia ? VersusMode.survival : c.room?.mode),
                  style: const TextStyle(color: kGrisSeda, fontSize: 14, fontWeight: FontWeight.w500, letterSpacing: 0.2),
                ),
              ),
              const SizedBox(height: 24),
              if (jugadores.length == 2) _caraACara(jugadores, t, guardia, vidas) else _todos(jugadores, t, guardia, vidas),
              const Spacer(flex: 3),
              ConRelojSeda(
                cada: const Duration(milliseconds: 100),
                builder: (context) {
                  final quedan = ((widget.fase.startsAt - c.serverNow) / 1000).ceil().clamp(0, 9);
                  return Text(
                    quedan > 0 ? 'Empieza en $quedan' : '¡Ya!',
                    style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 15, fontWeight: FontWeight.w600),
                  );
                },
              ),
              const SizedBox(height: 36),
            ]),
          ),
        );
      },
    );
  }

  /// El instante del choque (cuando el «VS» cae en su sitio) y lo que tiembla después.
  static const double _choqueEn = 0.38;

  Offset _temblor(double t) {
    final d = t - _choqueEn;
    if (d <= 0 || d > 0.16) return Offset.zero;
    final f = 1 - d / 0.16;
    return Offset(math.sin(d * 180) * 9 * f, math.cos(d * 140) * 4 * f);
  }

  Widget _caraACara(List<VersusPlayer> j, double t, bool guardia, int vidas) {
    double entra(double desde) => Curves.easeOutBack.transform(((t - desde) / 0.32).clamp(0.0, 1.0));
    final a = entra(0.0);
    final b = entra(0.06);
    // El «VS» cae de grande y desenfocado a su sitio, justo cuando chocan.
    final vs = Curves.easeOutCubic.transform(((t - 0.16) / 0.22).clamp(0.0, 1.0));
    final ancho = MediaQuery.sizeOf(context).width;
    // Con el choque, los dos retroceden un poco (el retroceso del impacto) y vuelven.
    final retroceso = t > _choqueEn ? math.sin(((t - _choqueEn) / 0.2).clamp(0.0, 1.0) * math.pi) * 10 : 0.0;
    return Transform.translate(
      offset: _temblor(t),
      child: SizedBox(
      height: 220,
      child: CustomPaint(
        foregroundPainter: _PintorChoque(t: (t - _choqueEn) / 0.5, chispas: _chispas),
        child: Stack(alignment: Alignment.center, children: [
        Transform.translate(
          offset: Offset(-ancho * 0.26 - (1 - a) * ancho * 0.5 - retroceso, 0),
          child: _Luchador(jugador: j[0], soyYo: j[0].id == widget.controlador.playerId, guardia: guardia, vidas: vidas),
        ),
        Transform.translate(
          offset: Offset(ancho * 0.26 + (1 - b) * ancho * 0.5 + retroceso, 0),
          child: _Luchador(jugador: j[1], soyYo: j[1].id == widget.controlador.playerId, guardia: guardia, vidas: vidas),
        ),
        Opacity(
          opacity: vs,
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 10 * (1 - vs), sigmaY: 10 * (1 - vs)),
            child: Transform.scale(
              scale: 2.4 - 1.4 * vs,
              child: ShaderMask(
                shaderCallback: (r) => kDegradadoCoral.createShader(r),
                child: const Text(
                  'VS',
                  style: TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.w700, fontStyle: FontStyle.italic, letterSpacing: -2),
                ),
              ),
            ),
          ),
        ),
      ]),
      ),
      ),
    );
  }

  Widget _todos(List<VersusPlayer> j, double t, bool guardia, int vidas) {
    final vs = Curves.easeOutBack.transform((t / 0.25).clamp(0.0, 1.0));
    return CustomPaint(
      foregroundPainter: _PintorChoque(t: (t - 0.2) / 0.5, chispas: _chispas, arriba: true),
      child: Column(children: [
      Transform.scale(
        scale: vs,
        child: ShaderMask(
          shaderCallback: (r) => kDegradadoCoral.createShader(r),
          child: const Text('Todos contra todos',
              style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.8)),
        ),
      ),
      const SizedBox(height: 26),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 16, children: [
          for (final (i, p) in j.indexed)
            Transform.scale(
              scale: Curves.easeOutBack.transform(((t - 0.1 - i * 0.06) / 0.3).clamp(0.0, 1.0)),
              child: SizedBox(
                width: 76,
                child: _Luchador(jugador: p, soyYo: p.id == widget.controlador.playerId, guardia: guardia, vidas: vidas, lado: 58),
              ),
            ),
        ]),
      ),
    ]),
    );
  }
}

class _Luchador extends StatelessWidget {
  const _Luchador({required this.jugador, required this.soyYo, required this.guardia, required this.vidas, this.lado = 92});

  final VersusPlayer jugador;
  final bool soyYo;
  final bool guardia;
  final int vidas;
  final double lado;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
            BoxShadow(color: (soyYo ? kAcentoOscuroSeda : const Color(0xFF5A3027)).withValues(alpha: 0.22), blurRadius: 22, offset: const Offset(0, 8)),
          ]),
          child: AvatarVersusSeda.de(jugador, lado: lado, apagado: false, aro: soyYo ? kAcentoSeda : kSuperficieSeda, grosorAro: lado > 70 ? 3 : 2),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: lado + 40,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              soyYo ? 'Tú' : jugador.nickname,
              maxLines: 1,
              style: TextStyle(color: kTintaSeda, fontSize: lado > 70 ? 17 : 13, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        if (guardia) ...[
          const SizedBox(height: 6),
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < math.min(vidas, 5); i++)
              const Padding(padding: EdgeInsets.symmetric(horizontal: 1.5), child: CorazonSeda(lado: 13)),
          ]),
        ],
      ]);
}

/// La aurora coral del fondo de la presentación: dos manchas que se acercan y laten.
class _PintorAurora extends CustomPainter {
  _PintorAurora({required this.t});

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final acerca = Curves.easeOutCubic.transform(t.clamp(0.0, 1.0));
    for (final (x, alfa) in [(0.15 + 0.15 * acerca, 0.28), (0.85 - 0.15 * acerca, 0.22)]) {
      final c = Offset(size.width * x, size.height * 0.42);
      final r = size.width * (0.55 + 0.05 * math.sin(t * math.pi * 4));
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [kAcentoSeda.withValues(alpha: alfa), kAcentoSeda.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(_PintorAurora old) => old.t != t;
}

/// El choque de la presentación: una onda que se abre desde el centro y un estallido de chispas.
class _PintorChoque extends CustomPainter {
  _PintorChoque({required this.t, required this.chispas, this.arriba = false});

  /// 0 al chocar, 1 al acabar (fuera de ese tramo no pinta nada).
  final double t;
  final List<Chispa> chispas;

  /// Con muchos jugadores, el estallido sale del título, arriba.
  final bool arriba;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = arriba ? Offset(size.width / 2, 18) : size.center(Offset.zero);
    final onda = Curves.easeOutCubic.transform(t);
    for (final (retraso, grosor) in const [(0.0, 5.0), (0.12, 2.5)]) {
      final f = ((onda - retraso) / (1 - retraso)).clamp(0.0, 1.0);
      if (f <= 0) continue;
      canvas.drawCircle(
        c,
        24 + size.width * 0.55 * f,
        Paint()
          ..color = kAcentoOscuroSeda.withValues(alpha: 0.5 * (1 - f))
          ..style = PaintingStyle.stroke
          ..strokeWidth = grosor * (1 - f) + 0.5,
      );
    }
    // Un destello blanco en el punto del choque.
    canvas.drawCircle(
      c,
      60 * (1 - t),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.7 * (1 - t))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    PintorChispas(chispas: chispas, origen: c, t: t, gravedad: 160).paint(canvas, size);
  }

  @override
  bool shouldRepaint(_PintorChoque old) => old.t != t;
}

// =============================================================================
// Cuenta atrás (antes de cada pregunta)
// =============================================================================

class _CuentaAtras extends StatefulWidget {
  const _CuentaAtras({required this.controlador, required this.fase});

  final VersusRoomController controlador;
  final VersusQuestionPhase fase;

  @override
  State<_CuentaAtras> createState() => _CuentaAtrasState();
}

class _CuentaAtrasState extends State<_CuentaAtras> with SingleTickerProviderStateMixin {
  late final ValueNotifier<int> _ahora = ValueNotifier(widget.controlador.serverNow);
  late final Ticker _reloj;
  int? _ultimo;

  @override
  void initState() {
    super.initState();
    _reloj = createTicker((_) => _ahora.value = widget.controlador.serverNow)..start();
  }

  @override
  void dispose() {
    _reloj.dispose();
    _ahora.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.fase;
    return Center(
      child: ValueListenableBuilder<int>(
        valueListenable: _ahora,
        builder: (context, ahora, _) {
          final falta = (f.startsAt - ahora).clamp(0, 3000);
          final n = (falta / 1000).ceil();
          if (n != _ultimo) {
            _ultimo = n;
            if (n > 0) WidgetsBinding.instance.addPostFrameCallback((_) => VibraSeda.tic());
          }
          return Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Pregunta ${f.idx + 1} de ${f.total}', style: const TextStyle(color: kGrisSeda, fontSize: 15, fontWeight: FontWeight.w500)),
            if (f.subject != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(99)),
                child: Text(f.subject!, style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 13, fontWeight: FontWeight.w500)),
              ),
            ],
            const SizedBox(height: 28),
            SizedBox(
              width: 150,
              height: 150,
              child: CustomPaint(
                // Late con cada segundo: un pulso del anillo y una onda que se abre.
                painter: _PintorAnillo(fraccion: falta / 3000, pulso: n > 0 ? ((falta % 1000) / 1000 - 0.78).clamp(0.0, 0.22) / 0.22 : 0),
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (h, a) => ScaleTransition(
                      scale: Tween<double>(begin: 1.6, end: 1).animate(CurvedAnimation(parent: a, curve: kCurvaSeda)),
                      child: FadeTransition(opacity: a, child: h),
                    ),
                    child: Text(
                      n > 0 ? '$n' : '¡Ya!',
                      key: ValueKey(n),
                      style: TextStyle(
                        color: kAcentoProfundoSeda,
                        fontSize: n > 0 ? 64 : 34,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _PintorAnillo extends CustomPainter {
  _PintorAnillo({required this.fraccion, this.pulso = 0});

  final double fraccion;

  /// 1 justo al cambiar de segundo, y baja a 0 enseguida.
  final double pulso;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 6;
    if (pulso > 0) {
      // La onda: sale del anillo y se desvanece.
      final f = 1 - pulso;
      canvas.drawCircle(
        c,
        r + 26 * f,
        Paint()
          ..color = kAcentoSeda.withValues(alpha: 0.55 * pulso)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * pulso + 0.5,
      );
      canvas.drawCircle(c, r + 6, Paint()..color = kAcentoSeda.withValues(alpha: 0.18 * pulso)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    }
    canvas.drawCircle(c, r, Paint()..color = kSuperficieSeda);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = kLineaSeda
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * fraccion.clamp(0.0, 1.0),
      false,
      Paint()
        ..shader = const SweepGradient(colors: [Color(0xFFEBAA9C), Color(0xFFD9867A), Color(0xFFEBAA9C)]).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_PintorAnillo old) => old.fraccion != fraccion || old.pulso != pulso;
}

// =============================================================================
// La ronda (pregunta, picks y revelado)
// =============================================================================

class _Ronda extends StatefulWidget {
  const _Ronda({
    required this.controlador,
    required this.fase,
    required this.respuestaVista,
    required this.deslizarSola,
    required this.historial,
  });

  final VersusRoomController controlador;
  final VersusPhase fase;

  /// La respuesta ya se ha dejado ver en las opciones: toca la corrección (o se nace en ella).
  final bool respuestaVista;

  /// Irse sola a la corrección tras dejar ver la respuesta (no si después viene la clasificación).
  final bool deslizarSola;

  /// Cómo te fue en cada ronda, para los tramos de arriba.
  final Map<int, bool?> historial;

  @override
  State<_Ronda> createState() => _RondaState();
}

class _RondaState extends State<_Ronda> {
  late final PageController _carrusel;
  int _pagina = 0;

  /// Ya se ha ido sola a la corrección (una vez: si no, volver a la pregunta sería imposible).
  bool _deslizada = false;

  /// El tramo de esta ronda (adonde vuelan los puntos) y las opciones (de la tuya salen). Fijas por
  /// opción: cambiar la llave al responder volvería a montar la opción y cortaría su relleno.
  final GlobalKey _claveTramo = GlobalKey();
  final List<GlobalKey> _clavesOpciones = List.generate(8, (_) => GlobalKey());

  /// Los puntos ya han salido volando (o no había nada que volar).
  bool _volado = false;

  /// El tramo de esta ronda ya enseña tu resultado (al posarse los puntos).
  bool _tramoPintado = false;
  Timer? _vuelo;

  @override
  void initState() {
    super.initState();
    // Se nace en la corrección si la respuesta ya se vio (al volver de la clasificación): así no
    // parpadea la pregunta. Y entonces los puntos ya volaron.
    _deslizada = widget.fase is VersusRevealPhase && widget.respuestaVista;
    _volado = _deslizada;
    _tramoPintado = _deslizada;
    _pagina = _deslizada ? 1 : 0;
    _carrusel = PageController(initialPage: _pagina);
    WidgetsBinding.instance.addPostFrameCallback((_) => _quizaVolar());
  }

  @override
  void didUpdateWidget(covariant _Ronda old) {
    super.didUpdateWidget(old);
    _quizaDeslizar();
    _quizaVolar();
  }

  /// Vista la respuesta en las opciones, se va sola a la corrección (tras el fotograma: la página de
  /// la corrección acaba de aparecer).
  void _quizaDeslizar() {
    if (_deslizada || widget.fase is! VersusRevealPhase || !widget.respuestaVista || !widget.deslizarSola) return;
    _deslizada = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _carrusel.hasClients) {
        _carrusel.animateToPage(1, duration: const Duration(milliseconds: 520), curve: kCurvaSeda);
      }
    });
  }

  /// Si has acertado, tus puntos salen de tu opción y vuelan hasta el tramo de esta ronda, que se
  /// tiñe al recibirlos. Si no, el tramo se tiñe sin más.
  void _quizaVolar() {
    if (!mounted || _volado) return;
    final fase = widget.fase;
    if (fase is! VersusRevealPhase) return;
    _volado = true;
    VersusResult? mia;
    for (final r in fase.results) {
      if (r.playerId == widget.controlador.playerId) mia = r;
    }
    if (mia == null || mia.isCorrect != true || mia.points == 0) {
      _vuelo = Timer(const Duration(milliseconds: 380), () {
        if (mounted) setState(() => _tramoPintado = true);
      });
      return;
    }
    final puntos = mia.points;
    _vuelo = Timer(const Duration(milliseconds: 520), () {
      if (!mounted) return;
      final sel = widget.controlador.selected;
      final clave = sel == null || sel >= _clavesOpciones.length ? null : _clavesOpciones[sel];
      final desde = clave?.currentContext == null ? null : rectDeVersus(clave!.currentContext!);
      final hasta = _claveTramo.currentContext == null ? null : rectDeVersus(_claveTramo.currentContext!);
      if (desde == null || hasta == null) {
        setState(() => _tramoPintado = true);
        return;
      }
      lanzarVuelo(
        context,
        desde: Rect.fromLTWH(desde.right - 90, desde.top, 80, desde.height),
        hasta: hasta,
        hijo: _ChipPuntos(puntos: puntos),
        alLlegar: () {
          if (!mounted) return;
          setState(() => _tramoPintado = true);
          VibraSeda.tic();
          lanzarEstallido(context,
              en: hasta.center,
              cantidad: 12,
              fuerza: 0.45,
              gravedad: 60,
              colores: const [kAciertoVersus, Color(0xFF9FD0E8), Colors.white]);
        },
      );
    });
  }

  @override
  void dispose() {
    _vuelo?.cancel();
    _carrusel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controlador;
    final fase = widget.fase;
    final pregunta = c.question;
    final revelado = fase is VersusRevealPhase ? fase : null;
    final pad = MediaQuery.paddingOf(context);

    // Quién eligió qué: en `picks` y en el revelado (durante la pregunta sería copiar).
    final porOpcion = <int, List<VersusPlayer>>{};
    void apuntar(String id, int? sel) {
      if (sel == null) return;
      final j = c.playerById(id);
      if (j != null) porOpcion.putIfAbsent(sel, () => []).add(j);
    }

    if (fase is VersusPicksPhase) {
      for (final p in fase.picks) {
        apuntar(p.playerId, p.selected);
      }
    } else if (revelado != null) {
      for (final r in revelado.results) {
        apuntar(r.playerId, r.selected);
      }
    }

    final paginas = <Widget>[
      _PaginaPregunta(controlador: c, fase: fase, pregunta: pregunta, porOpcion: porOpcion, claves: _clavesOpciones),
      if (revelado != null) _Correccion(controlador: c, fase: revelado),
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(children: [
          SizedBox(height: pad.top + 10),
          // La cabecera y las vidas viven FUERA del carrusel: al deslizar a la corrección se quedan
          // quietas (de las vidas se despega el corazón que cae).
          _Cabecera(
            controlador: c,
            fase: fase,
            pregunta: pregunta,
            historial: widget.historial,
            tramoPintado: _tramoPintado,
            claveTramo: _claveTramo,
          ),
          if (c.isSurvival) ...[
            const SizedBox(height: 10),
            _TiraVidas(controlador: c),
          ],
          const SizedBox(height: 8),
          Expanded(
            child: PageView(
              controller: _carrusel,
              physics: const BouncingScrollPhysics(),
              onPageChanged: (p) => setState(() => _pagina = p),
              children: paginas,
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            child: paginas.length < 2
                ? SizedBox(height: pad.bottom)
                : Padding(
                    padding: EdgeInsets.only(top: 4, bottom: pad.bottom + 10),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (var i = 0; i < paginas.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          curve: kCurvaSeda,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _pagina ? 20 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _pagina ? kAcentoOscuroSeda : kGrisClaroSeda.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ]),
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Los puntos que vuelan de tu opción a su tramo.
class _ChipPuntos extends StatelessWidget {
  const _ChipPuntos({required this.puntos});

  final int puntos;

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: kAciertoVersus,
            borderRadius: BorderRadius.circular(99),
            boxShadow: [BoxShadow(color: kAciertoVersus.withValues(alpha: 0.4), blurRadius: 14, offset: const Offset(0, 5))],
          ),
          child: Text(
            puntos >= 0 ? '+$puntos' : '−${puntos.abs()}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              fontFamily: 'Lexend',
              decoration: TextDecoration.none,
            ),
          ),
        ),
      );
}

/// Arriba: por dónde vas (un tramo por pregunta, del color de cómo te fue) y el reloj; debajo, la
/// barra de tiempo.
class _Cabecera extends StatelessWidget {
  const _Cabecera({
    required this.controlador,
    required this.fase,
    required this.pregunta,
    required this.historial,
    required this.tramoPintado,
    required this.claveTramo,
  });

  final VersusRoomController controlador;
  final VersusPhase fase;
  final VersusQuestionPhase? pregunta;
  final Map<int, bool?> historial;
  final bool tramoPintado;
  final GlobalKey claveTramo;

  /// El color de un tramo: acierto, fallo, en blanco; coral si no se sabe (rondas de antes de
  /// reconectar); el de ahora, coral profundo hasta que llega tu resultado.
  Color _color(int i) {
    final idx = fase.idx;
    if (i > idx) return kLineaSeda;
    if (i == idx && !tramoPintado) return kAcentoProfundoSeda;
    if (!historial.containsKey(i)) return i == idx ? kAcentoProfundoSeda : kAcentoSeda;
    final r = historial[i];
    return r == null ? kGrisClaroSeda : (r ? kAciertoVersus : kFalloVersus);
  }

  @override
  Widget build(BuildContext context) {
    final c = controlador;
    final total = pregunta?.total ?? 0;
    final respondiendo = fase is VersusQuestionPhase;
    return Padding(
      padding: const EdgeInsets.fromLTRB(64, 0, 18, 0),
      child: Column(children: [
        SizedBox(
          height: 38,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(
                  total > 0 ? 'Pregunta ${fase.idx + 1} de $total' : 'Pregunta ${fase.idx + 1}',
                  style: const TextStyle(color: kTintaSeda, fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                if (total > 0 && total <= 30)
                  SizedBox(
                    height: 7,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      for (var i = 0; i < total; i++) ...[
                        if (i > 0) const SizedBox(width: 3),
                        Expanded(
                          child: _TramoCabecera(
                            key: i == fase.idx ? claveTramo : null,
                            color: _color(i),
                            actual: i == fase.idx && respondiendo,
                          ),
                        ),
                      ],
                    ]),
                  ),
              ]),
            ),
            const SizedBox(width: 14),
            _Reloj(controlador: c, fase: fase, pregunta: pregunta),
          ]),
        ),
        const SizedBox(height: 10),
        // La barra no se quita al cerrar las respuestas: se vacía y se apaga, sin mover nada.
        SizedBox(
          height: 6,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 300),
            opacity: respondiendo ? 1 : 0,
            child: pregunta == null || !respondiendo
                ? const SizedBox.expand()
                : _BarraTiempo(key: ValueKey('barra-${fase.idx}'), controlador: c, desde: pregunta!.startsAt, hasta: pregunta!.endsAt),
          ),
        ),
      ]),
    );
  }
}

/// Un tramo de arriba: se tiñe con un pequeño salto al recibir tu resultado; el de la pregunta en
/// curso respira.
class _TramoCabecera extends StatefulWidget {
  const _TramoCabecera({super.key, required this.color, required this.actual});

  final Color color;
  final bool actual;

  @override
  State<_TramoCabecera> createState() => _TramoCabeceraState();
}

class _TramoCabeceraState extends State<_TramoCabecera> with TickerProviderStateMixin {
  late final AnimationController _salto = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final AnimationController _respira = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    if (widget.actual) _respira.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _TramoCabecera old) {
    super.didUpdateWidget(old);
    if (old.color != widget.color && old.color == kAcentoProfundoSeda) _salto.forward(from: 0);
    if (widget.actual && !_respira.isAnimating) _respira.repeat(reverse: true);
    if (!widget.actual && _respira.isAnimating) {
      _respira.stop();
      _respira.value = 0;
    }
  }

  @override
  void dispose() {
    _salto.dispose();
    _respira.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([_salto, _respira]),
        builder: (context, _) {
          final s = math.sin(_salto.value * math.pi);
          final r = _respira.value;
          return Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 320),
              height: 4 + 3 * s,
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(3),
                boxShadow: [
                  if (widget.actual) BoxShadow(color: widget.color.withValues(alpha: 0.35 * r), blurRadius: 6),
                  if (s > 0) BoxShadow(color: widget.color.withValues(alpha: 0.5 * s), blurRadius: 10),
                ],
              ),
            ),
          );
        },
      );
}

/// Los segundos que quedan, o en qué punto está la ronda. En los cinco últimos se vuelve teja y late
/// con cada segundo; en los tres últimos, además, un tic en la mano (si aún no has respondido).
class _Reloj extends StatefulWidget {
  const _Reloj({required this.controlador, required this.fase, required this.pregunta});

  final VersusRoomController controlador;
  final VersusPhase fase;
  final VersusQuestionPhase? pregunta;

  @override
  State<_Reloj> createState() => _RelojState();
}

class _RelojState extends State<_Reloj> {
  Timer? _t;
  int? _ultimo;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted && widget.fase is VersusQuestionPhase) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Widget _pastilla(String texto, {Color color = kTintaSeda, IconData? icono}) => AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
        decoration: BoxDecoration(
          color: color == kFalloVersus ? kFalloSuaveVersus : kSuperficieSeda,
          borderRadius: BorderRadius.circular(99),
          boxShadow: sombraSeda(0.6),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icono ?? Icons.timer_outlined, size: 15, color: color == kTintaSeda ? kGrisSeda : color),
          const SizedBox(width: 4),
          Text(texto,
              style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final fase = widget.fase;
    if (fase is VersusPicksPhase) return _pastilla('Cerrado', icono: Icons.lock_outline_rounded);
    if (fase is VersusRevealPhase) return _pastilla('Solución', icono: Icons.lightbulb_outline_rounded, color: kAcentoProfundoSeda);
    final p = widget.pregunta;
    if (p == null) return const SizedBox.shrink();
    final c = widget.controlador;
    final s = ((p.endsAt - c.serverNow) / 1000).ceil().clamp(0, 9999);
    if (s != _ultimo) {
      final antes = _ultimo;
      _ultimo = s;
      if (antes != null && s > 0 && s <= 3 && !c.answered && !c.amEliminated) {
        WidgetsBinding.instance.addPostFrameCallback((_) => VibraSeda.tic());
      }
    }
    final aprieto = s <= 5;
    return TweenAnimationBuilder<double>(
      // Un latido por segundo en los cinco últimos.
      key: ValueKey(aprieto ? s : -1),
      tween: Tween(begin: aprieto ? 1.22 : 1, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.elasticOut,
      builder: (context, v, hijo) => Transform.scale(scale: v, child: hijo),
      child: _pastilla('${s}s', color: aprieto ? kFalloVersus : kTintaSeda),
    );
  }
}

/// La barra de tiempo: se vacía de forma continua (a cada fotograma), lleva una chispa en la punta y,
/// en el último cuarto, se vuelve teja y resplandece latiendo.
class _BarraTiempo extends StatefulWidget {
  const _BarraTiempo({super.key, required this.controlador, required this.desde, required this.hasta});

  final VersusRoomController controlador;
  final int desde;
  final int hasta;

  @override
  State<_BarraTiempo> createState() => _BarraTiempoState();
}

class _BarraTiempoState extends State<_BarraTiempo> with SingleTickerProviderStateMixin {
  late final ValueNotifier<(double, int)> _estado = ValueNotifier(_calcular());
  late final Ticker _t;

  @override
  void initState() {
    super.initState();
    _t = createTicker((_) => _estado.value = _calcular())..start();
  }

  (double, int) _calcular() {
    final total = widget.hasta - widget.desde;
    final ahora = widget.controlador.serverNow;
    if (total <= 0) return (0, ahora);
    return (((widget.hasta - ahora) / total).clamp(0.0, 1.0), ahora);
  }

  @override
  void dispose() {
    _t.dispose();
    _estado.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _PintorBarra(_estado), size: Size.infinite);
}

class _PintorBarra extends CustomPainter {
  _PintorBarra(this.estado) : super(repaint: estado);

  final ValueNotifier<(double, int)> estado;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, r), Paint()..color = kLineaSeda);
    final (f, ms) = estado.value;
    if (f <= 0) return;
    final lleno = Rect.fromLTWH(0, 0, size.width * f, size.height);
    final aviso = f < 0.25;
    if (aviso) {
      final latido = 0.5 + 0.5 * math.sin(ms / 1000 * math.pi * 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(lleno.inflate(2), r),
        Paint()
          ..color = kFalloVersus.withValues(alpha: 0.45 * latido)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(lleno, r),
      Paint()
        ..shader = LinearGradient(
          colors: aviso ? const [Color(0xFFE88A6A), kFalloVersus] : const [Color(0xFFEBAA9C), Color(0xFFD9867A)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    // La chispa de la punta: un punto de luz que se va comiendo la barra.
    final punta = Offset(math.max(size.height / 2, lleno.right - size.height / 2), size.height / 2);
    canvas.drawCircle(
      punta,
      size.height * 1.1,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(punta, size.height * 0.32, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_PintorBarra old) => old.estado != estado;
}

/// La pregunta y las opciones.
class _PaginaPregunta extends StatelessWidget {
  const _PaginaPregunta({
    required this.controlador,
    required this.fase,
    required this.pregunta,
    required this.porOpcion,
    required this.claves,
  });

  final VersusRoomController controlador;
  final VersusPhase fase;
  final VersusQuestionPhase? pregunta;
  final Map<int, List<VersusPlayer>> porOpcion;

  /// Una por opción: de la tuya salen tus puntos volando.
  final List<GlobalKey> claves;

  @override
  Widget build(BuildContext context) {
    final c = controlador;
    final p = pregunta;
    final respondiendo = fase is VersusQuestionPhase;
    final revelado = fase is VersusRevealPhase ? fase as VersusRevealPhase : null;
    final puedePulsar = respondiendo && !c.answered && !c.amEliminated;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        if (p != null)
          // Un destello cruza la tarjeta al aparecer la pregunta.
          BrilloSeda(
            activo: true,
            retraso: const Duration(milliseconds: 260),
            fuerza: 0.4,
            child: SuperficieSeda(
              radio: 26,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (p.subject != null) ...[
                  Text(p.subject!, style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                ],
                Text(p.statement, style: const TextStyle(color: kTintaSeda, fontSize: 16.5, height: 1.5)),
                // Sin «revelar» la imagen: el reloj corre y esconderla solo penalizaría.
                if (p.hasImage && p.imageUrl != null) ...[
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ZoomableImage(url: p.imageUrl!, fit: BoxFit.contain, borderRadius: BorderRadius.circular(14)),
                  ),
                ],
              ]),
            ),
          ),
        const SizedBox(height: 14),
        for (var i = 0; i < (p?.options.length ?? 0); i++)
          KeyedSubtree(
            key: i < claves.length ? claves[i] : null,
            child: _OpcionVersus(
              key: ValueKey('versus.seda.opcion.$i'),
              orden: i,
              letra: letraVersus(i),
              texto: p!.options[i],
              mia: c.selected == i,
              respondida: c.answered,
              correcta: revelado == null ? null : revelado.correctIndex == i,
              aqui: porOpcion[i] ?? const [],
              onTap: puedePulsar
                  ? () {
                      // Bloqueo estilo Kahoot: es definitivo, y tiene que notarse.
                      VibraSeda.golpe();
                      SystemSound.play(SystemSoundType.click);
                      c.answer(i);
                    }
                  : null,
            ),
          ),
        const SizedBox(height: 6),
        _PieRonda(controlador: c, fase: fase),
      ],
    );
  }
}

class _OpcionVersus extends StatefulWidget {
  const _OpcionVersus({
    super.key,
    required this.orden,
    required this.letra,
    required this.texto,
    required this.mia,
    required this.respondida,
    required this.correcta,
    required this.aqui,
    required this.onTap,
  });

  final int orden;
  final String letra;
  final String texto;
  final bool mia;
  final bool respondida;

  /// null mientras no se ha destapado.
  final bool? correcta;
  final List<VersusPlayer> aqui;
  final VoidCallback? onTap;

  @override
  State<_OpcionVersus> createState() => _OpcionVersusState();
}

class _OpcionVersusState extends State<_OpcionVersus> with SingleTickerProviderStateMixin {
  /// El coral que se extiende desde donde tocó el dedo al responder.
  late final AnimationController _relleno = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));
  Offset? _toque;
  final GlobalKey _circulo = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.mia) _relleno.value = 1;
  }

  @override
  void didUpdateWidget(covariant _OpcionVersus old) {
    super.didUpdateWidget(old);
    if (widget.mia && !old.mia) _relleno.forward(from: 0);
    // Acertaste: un estallido sale de la marca.
    final acierto = widget.mia && widget.correcta == true;
    final antes = old.mia && old.correcta == true;
    if (acierto && !antes) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final ctx = _circulo.currentContext;
        final en = ctx == null ? null : centroDe(ctx);
        if (en != null) {
          lanzarEstallido(context,
              en: en, cantidad: 30, fuerza: 0.9, colores: const [kAciertoVersus, Color(0xFF9FD0E8), kAcentoSeda, Colors.white]);
        }
      });
    }
  }

  @override
  void dispose() {
    _relleno.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mia = widget.mia;
    final correcta = widget.correcta;
    final buena = correcta == true;
    final fallada = correcta == false && mia;
    final apagada = (correcta != null && !buena && !mia) || (correcta == null && widget.respondida && !mia);

    final Color fondo, borde, circulo, tintaLetra;
    if (buena) {
      (fondo, borde, circulo, tintaLetra) = (kAciertoSuaveVersus, kAciertoVersus, kAciertoVersus, Colors.white);
    } else if (fallada) {
      (fondo, borde, circulo, tintaLetra) = (kFalloSuaveVersus, kFalloVersus, kFalloVersus, Colors.white);
    } else if (mia) {
      // El fondo coral lo pone el relleno que sale del dedo.
      (fondo, borde, circulo, tintaLetra) = (kSuperficieSeda, kAcentoOscuroSeda, kAcentoProfundoSeda, Colors.white);
    } else {
      (fondo, borde, circulo, tintaLetra) = (kSuperficieSeda, kLineaSeda, kFondoSeda, kGrisSeda);
    }
    final resaltada = buena || fallada || mia;
    final pendiente = mia && correcta == null;

    final caja = AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: kCurvaSeda,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borde, width: resaltada ? 1.6 : 1),
        boxShadow: resaltada ? [BoxShadow(color: borde.withValues(alpha: 0.18), blurRadius: 14, offset: const Offset(0, 5))] : sombraSeda(0.5),
      ),
      child: Stack(children: [
        Positioned.fill(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 260),
            opacity: pendiente ? 1 : 0,
            child: CustomPaint(painter: _PintorRelleno(progreso: _relleno, origen: _toque, color: kAcentoSuaveSeda)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            AnimatedContainer(
              key: _circulo,
              duration: const Duration(milliseconds: 260),
              curve: kCurvaSeda,
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: circulo, border: Border.all(color: resaltada ? circulo : kLineaSeda)),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (h, a) => ScaleTransition(scale: a, child: h),
                child: buena
                    ? const IconoDibujado(key: ValueKey('bien'), trazo: TrazoVersus.bien, color: Colors.white, lado: 20)
                    : fallada
                        ? const IconoDibujado(key: ValueKey('mal'), trazo: TrazoVersus.mal, color: Colors.white, lado: 20)
                        : Text(widget.letra,
                            key: ValueKey(widget.letra), style: TextStyle(color: tintaLetra, fontSize: 13.5, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(widget.texto, style: const TextStyle(color: kTintaSeda, fontSize: 15, height: 1.4))),
            // El candado cae y rebota al responder; las caras de quien la eligió, al cerrarse.
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.elasticOut,
              transitionBuilder: (h, a) => ScaleTransition(
                scale: a,
                child: SlideTransition(position: Tween(begin: const Offset(0, -0.8), end: Offset.zero).animate(a), child: h),
              ),
              child: widget.aqui.isNotEmpty
                  ? Padding(key: const ValueKey('caras'), padding: const EdgeInsets.only(left: 8), child: _Pila(jugadores: widget.aqui))
                  : pendiente
                      ? const Padding(
                          key: ValueKey('candado'),
                          padding: EdgeInsets.only(left: 8),
                          child: Icon(Icons.lock_rounded, size: 17, color: kAcentoProfundoSeda),
                        )
                      : const SizedBox(key: ValueKey('nada')),
            ),
          ]),
        ),
      ]),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: apagada ? 0.5 : 1,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 360),
          curve: kCurvaSeda,
          // Lo que no elegiste se aparta un poco hacia el fondo.
          scale: apagada ? 0.97 : 1,
          child: EntraSeda(
            orden: widget.orden + 1,
            desde: 12,
            // La buena late una vez y la cruza un brillo; la tuya, si fallaste, tiembla.
            child: _Efecto(
              efecto: buena ? _Sacude.late : (fallada ? _Sacude.tiembla : _Sacude.nada),
              child: BrilloSeda(
                activo: buena,
                retraso: const Duration(milliseconds: 120),
                fuerza: 0.55,
                child: Listener(
                  onPointerDown: (e) => _toque = e.localPosition,
                  child: Pulsable(escala: 0.97, haptica: false, onTap: widget.onTap, child: caja),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// El relleno coral que nace donde tocó el dedo y se extiende hasta cubrir la opción.
class _PintorRelleno extends CustomPainter {
  _PintorRelleno({required this.progreso, required this.origen, required this.color}) : super(repaint: progreso);

  final Animation<double> progreso;
  final Offset? origen;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final v = kCurvaSeda.transform(progreso.value.clamp(0.0, 1.0));
    if (v <= 0) return;
    final o = origen ?? Offset(size.width * 0.15, size.height / 2);
    final lejos = [Offset.zero, Offset(size.width, 0), Offset(0, size.height), Offset(size.width, size.height)]
        .map((p) => (p - o).distance)
        .reduce(math.max);
    canvas.drawCircle(o, lejos * v, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PintorRelleno old) => old.origen != origen || old.color != color;
}

enum _Sacude { nada, late, tiembla }

/// Un latido o un temblor, una vez, cuando cambia [efecto]. No toca al hijo (sus colores siguen
/// animándose por su cuenta).
class _Efecto extends StatefulWidget {
  const _Efecto({required this.efecto, required this.child});

  final _Sacude efecto;
  final Widget child;

  @override
  State<_Efecto> createState() => _EfectoState();
}

class _EfectoState extends State<_Efecto> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));

  @override
  void initState() {
    super.initState();
    if (widget.efecto != _Sacude.nada) _c.forward();
  }

  @override
  void didUpdateWidget(covariant _Efecto old) {
    super.didUpdateWidget(old);
    if (widget.efecto != old.efecto && widget.efecto != _Sacude.nada) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        // Siempre el mismo Transform (cambiar de widget envoltorio volvería a montar al hijo).
        builder: (context, hijo) {
          final v = _c.value;
          final m = switch (widget.efecto) {
            _Sacude.late => Matrix4.diagonal3Values(1 + 0.04 * math.sin(v * math.pi), 1 + 0.04 * math.sin(v * math.pi), 1),
            _Sacude.tiembla => Matrix4.translationValues(math.sin(v * math.pi * 6) * 7 * (1 - v), 0, 0),
            _Sacude.nada => Matrix4.identity(),
          };
          return Transform(alignment: Alignment.center, transform: m, child: hijo);
        },
      );
}

/// Las caras de quien eligió una opción: caen desde arriba, una tras otra, y rebotan al posarse. Se
/// cortan a cuatro.
class _Pila extends StatelessWidget {
  const _Pila({required this.jugadores});

  final List<VersusPlayer> jugadores;

  @override
  Widget build(BuildContext context) {
    const lado = 26.0;
    const solape = 9.0;
    final vistos = jugadores.take(4).toList();
    final mas = jugadores.length - vistos.length;
    return SizedBox(
      height: lado,
      width: vistos.length * (lado - solape) + solape + (mas > 0 ? 22 : 0),
      child: Stack(clipBehavior: Clip.none, children: [
        for (var i = 0; i < vistos.length; i++)
          Positioned(
            left: i * (lado - solape),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: 560 + i * 120),
              curve: Interval((i * 120) / (560 + i * 120), 1, curve: Curves.elasticOut),
              builder: (context, v, hijo) => Transform.translate(
                offset: Offset(0, -30 * (1 - v)),
                child: Transform.rotate(
                  angle: (i.isEven ? -0.4 : 0.4) * (1 - v),
                  child: Opacity(opacity: v.clamp(0.0, 1.0), child: hijo),
                ),
              ),
              child: Container(
                padding: const EdgeInsets.all(1.5),
                decoration: const BoxDecoration(color: kSuperficieSeda, shape: BoxShape.circle),
                child: AvatarVersusSeda.de(vistos[i], lado: lado - 3, apagado: false),
              ),
            ),
          ),
        if (mas > 0)
          Positioned(
            left: vistos.length * (lado - solape),
            child: Container(
              width: lado,
              height: lado,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: kFondoSeda, shape: BoxShape.circle),
              child: Text('+$mas', style: const TextStyle(color: kGrisSeda, fontSize: 10.5, fontWeight: FontWeight.w600)),
            ),
          ),
      ]),
    );
  }
}

/// Debajo de las opciones: qué pasa ahora (elegir, esperar al resto, mirar).
class _PieRonda extends StatelessWidget {
  const _PieRonda({required this.controlador, required this.fase});

  final VersusRoomController controlador;
  final VersusPhase fase;

  @override
  Widget build(BuildContext context) {
    final c = controlador;
    String? texto;
    Widget? extra;
    if (fase is VersusQuestionPhase) {
      if (c.amEliminated) {
        texto = 'Estás eliminado. Mira cómo cae el resto.';
      } else if (c.answered) {
        texto = 'Respuesta enviada. Esperando al resto.';
      } else {
        texto = 'Elige una opción. Al tocarla, queda enviada.';
      }
      final hechos = c.answeredCount;
      final vivos = c.aliveCount;
      if (hechos != null && vivos != null && vivos > 0) {
        extra = Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          // Cada respuesta que llega enciende un punto, que salta al encenderse.
          for (var i = 0; i < math.min(vivos, 12); i++)
            AnimatedScale(
              duration: const Duration(milliseconds: 460),
              curve: Curves.elasticOut,
              scale: i < hechos ? 1.25 : 0.85,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < hechos ? kAcentoOscuroSeda : kLineaSeda,
                  boxShadow: i < hechos ? [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.4), blurRadius: 6)] : null,
                ),
              ),
            ),
          const SizedBox(width: 8),
          Text('$hechos de $vivos', style: const TextStyle(color: kGrisSeda, fontSize: 12.5, fontWeight: FontWeight.w500)),
        ]);
      }
    } else if (fase is VersusPicksPhase) {
      texto = 'Esto ha elegido cada uno. ¿Quién tiene razón?';
    }
    if (texto == null) return const SizedBox.shrink();
    return Column(children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        child: Text(texto, key: ValueKey(texto), textAlign: TextAlign.center, style: const TextStyle(color: kGrisSeda, fontSize: 13.5)),
      ),
      if (extra != null) ...[const SizedBox(height: 10), extra],
    ]);
  }
}

// =============================================================================
// Las vidas (Guardia)
// =============================================================================

class _TiraVidas extends StatelessWidget {
  const _TiraVidas({required this.controlador});

  final VersusRoomController controlador;

  @override
  Widget build(BuildContext context) {
    // Los caídos, al final: los que siguen en pie son lo que importa.
    final jugadores = [...controlador.players]..sort((a, b) => a.eliminated == b.eliminated ? 0 : (a.eliminated ? 1 : -1));
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        children: [
          for (final j in jugadores)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              // La llave es imprescindible: la tira reordena, y sin ella la sacudida saltaría en otro.
              child: _FichaVidas(
                key: ValueKey(j.id),
                jugador: j,
                soyYo: j.id == controlador.playerId,
                maximo: controlador.room?.config.lives ?? 1,
              ),
            ),
        ],
      ),
    );
  }
}

class _FichaVidas extends StatefulWidget {
  const _FichaVidas({super.key, required this.jugador, required this.soyYo, required this.maximo});

  final VersusPlayer jugador;
  final bool soyYo;
  final int maximo;

  @override
  State<_FichaVidas> createState() => _FichaVidasState();
}

class _FichaVidasState extends State<_FichaVidas> with SingleTickerProviderStateMixin {
  late final AnimationController _golpe = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  final List<Timer> _caidas = [];

  @override
  void didUpdateWidget(covariant _FichaVidas old) {
    super.didUpdateWidget(old);
    final antes = old.jugador.lives ?? 0;
    final ahora = widget.jugador.lives ?? 0;
    final cae = !old.jugador.eliminated && widget.jugador.eliminated;
    if (ahora >= antes && !cae) return;
    _golpe.forward(from: 0);
    // Un corazón por vida perdida, despegándose de ESTA ficha (tras el fotograma: antes no tiene sitio).
    final perdidas = (antes - ahora).clamp(1, 5);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (var i = 0; i < perdidas; i++) {
        _caidas.add(Timer(Duration(milliseconds: 90 * i), () {
          if (mounted) soltarCorazonSeda(context, lado: widget.soyYo ? 30 : 22);
        }));
      }
    });
  }

  @override
  void dispose() {
    for (final t in _caidas) {
      t.cancel();
    }
    _golpe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final j = widget.jugador;
    final vidas = j.lives ?? 0;
    // Los corazones de la partida, no los que quedan: así se ve lo gastado.
    final huecos = math.max(vidas, widget.maximo);
    return AnimatedBuilder(
      animation: _golpe,
      builder: (context, hijo) {
        final t = _golpe.value;
        final tiembla = t == 0 ? 0.0 : math.sin(t * 38) * 6 * (1 - t);
        return Transform.translate(offset: Offset(tiembla, 0), child: hijo);
      },
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 400),
        opacity: j.eliminated ? 0.45 : 1,
        child: Container(
          padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
          decoration: BoxDecoration(
            color: widget.soyYo ? kAcentoSuaveSeda : kSuperficieSeda,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: widget.soyYo ? kAcentoSeda : kLineaSeda),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            AvatarVersusSeda.de(j, lado: 28, apagado: j.eliminated || j.away),
            const SizedBox(width: 6),
            if (j.eliminated)
              const Icon(Icons.close_rounded, size: 16, color: kFalloVersus)
            else if (huecos > 3)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const CorazonSeda(lado: 13),
                const SizedBox(width: 4),
                Text('$vidas/$huecos', style: const TextStyle(color: kTintaSeda, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ])
            else
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < huecos; i++)
                  Padding(padding: const EdgeInsets.only(right: 2), child: CorazonSeda(lado: 13, lleno: i < vidas)),
              ]),
          ]),
        ),
      ),
    );
  }
}

// =============================================================================
// La corrección
// =============================================================================

class _Correccion extends StatelessWidget {
  const _Correccion({required this.controlador, required this.fase});

  final VersusRoomController controlador;
  final VersusRevealPhase fase;

  String _nombres(List<String> ids) => ids.map((id) => controlador.playerById(id)?.nickname).whereType<String>().join(', ');

  @override
  Widget build(BuildContext context) {
    VersusResult? mia;
    for (final r in fase.results) {
      if (r.playerId == controlador.playerId) mia = r;
    }
    final final_ = (mia == null || mia.selected == null)
        ? (titulo: 'Sin respuesta', color: kGrisSeda, suave: kFondoSeda, trazo: TrazoVersus.nada)
        : mia.isCorrect == true
            ? (titulo: '¡Correcto!', color: kAciertoVersus, suave: kAciertoSuaveVersus, trazo: TrazoVersus.bien)
            : (titulo: 'Fallaste', color: kFalloVersus, suave: kFalloSuaveVersus, trazo: TrazoVersus.mal);
    final acerto = mia?.isCorrect == true;
    final puntos = mia?.points ?? 0;
    final explicacion = fase.explanation?.trim() ?? '';
    final caen = _nombres(fase.eliminated);
    final heridos = _nombres(fase.wounded);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 2, bottom: 12),
          child: Row(children: [
            Icon(Icons.chevron_left_rounded, size: 18, color: kGrisClaroSeda),
            Text('Desliza para ver la pregunta', style: TextStyle(color: kGrisSeda, fontSize: 12.5)),
          ]),
        ),
        // El veredicto: el círculo salta, la marca se dibuja trazo a trazo y, si acertaste, un brillo
        // cruza la tarjeta y saltan chispas de la marca.
        BrilloSeda(
          activo: acerto,
          retraso: const Duration(milliseconds: 380),
          fuerza: 0.5,
          child: SuperficieSeda(
          radio: 26,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Row(children: [
            _ChispasAlNacer(
              activo: acerto,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.elasticOut,
                builder: (context, v, hijo) => Transform.scale(scale: v, child: hijo),
                child: Container(
                  width: 54,
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: final_.suave, shape: BoxShape.circle),
                  child: IconoDibujado(trazo: final_.trazo, color: final_.color, lado: 32, retraso: const Duration(milliseconds: 180)),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(final_.titulo, style: TextStyle(color: final_.color, fontSize: 21, fontWeight: FontWeight.w600, letterSpacing: -0.3)),
                if (mia?.selected != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Respondiste en ${(mia!.msTaken / 1000).toStringAsFixed(1).replaceAll('.', ',')} s',
                    style: const TextStyle(color: kGrisSeda, fontSize: 13),
                  ),
                ],
              ]),
            ),
            if (puntos != 0 || mia?.isCorrect == true)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: puntos.toDouble()),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: puntos >= 0 ? kAciertoSuaveVersus : kFalloSuaveVersus, borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    puntos >= 0 ? '+${v.round()}' : '−${v.round().abs()}',
                    style: TextStyle(
                      color: puntos >= 0 ? kAciertoVersus : kFalloVersus,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
          ]),
        ),
        ),
        // Guardia: quién ha perdido vida y quién ha caído en esta ronda.
        if (heridos.isNotEmpty || caen.isNotEmpty) ...[
          const SizedBox(height: 10),
          SuperficieSeda(
            radio: 20,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (heridos.isNotEmpty)
                _Baja(
                  dibujo: const CorazonSeda(lado: 16, roto: 0.6),
                  texto: '$heridos ${fase.wounded.length == 1 ? 'pierde' : 'pierden'} una vida',
                ),
              if (caen.isNotEmpty)
                _Baja(
                  dibujo: const Icon(Icons.close_rounded, size: 18, color: kFalloVersus),
                  texto: '$caen ${fase.eliminated.length == 1 ? 'cae' : 'caen'}',
                ),
            ]),
          ),
        ],
        const RotuloSeda('Explicación', arriba: 20),
        SuperficieSeda(
          radio: 22,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Text(
            explicacion.isNotEmpty ? explicacion : 'No hay explicación para esta pregunta.',
            style: TextStyle(color: explicacion.isNotEmpty ? kTintaSeda : kGrisSeda, fontSize: 15, height: 1.55),
          ),
        ),
        const SizedBox(height: 18),
        _Seguir(controlador: controlador, fase: fase),
      ],
    );
  }
}

/// Al nacer (si [activo]), un estallido sale del centro de [child].
class _ChispasAlNacer extends StatefulWidget {
  const _ChispasAlNacer({required this.activo, required this.child});

  final bool activo;
  final Widget child;

  @override
  State<_ChispasAlNacer> createState() => _ChispasAlNacerState();
}

class _ChispasAlNacerState extends State<_ChispasAlNacer> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (!widget.activo) return;
    _t = Timer(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      final en = centroDe(context);
      if (en != null) {
        lanzarEstallido(context, en: en, cantidad: 22, fuerza: 0.7, colores: const [kAciertoVersus, Color(0xFF9FD0E8), Colors.white, kAcentoSeda]);
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Baja extends StatelessWidget {
  const _Baja({required this.dibujo, required this.texto});

  final Widget dibujo;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 22, child: Center(child: dibujo)),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: const TextStyle(color: kTintaSeda, fontSize: 14, fontWeight: FontWeight.w500))),
        ]),
      );
}

/// «Continuar»: se vota, y la ronda pasa por mayoría (o sola al acabar el minuto). Deshabilitado
/// antes de `skipFrom`, para que dos toques rápidos no se coman la caída de Guardia.
class _Seguir extends StatelessWidget {
  const _Seguir({required this.controlador, required this.fase});

  final VersusRoomController controlador;
  final VersusRevealPhase fase;

  @override
  Widget build(BuildContext context) {
    final c = controlador;
    if (!c.canVoteContinue) {
      return const Text(
        'Estás eliminado: el resto decide cuándo se sigue.',
        textAlign: TextAlign.center,
        style: TextStyle(color: kGrisSeda, fontSize: 13),
      );
    }
    return ConRelojSeda(
      cada: const Duration(milliseconds: 250),
      builder: (context) {
        final votado = c.votedContinue(fase.idx);
        final pronto = c.serverNow < fase.skipFrom;
        final activo = !votado && !pronto && !c.votingContinue;
        final quedan = ((fase.endsAt - c.serverNow) / 1000).ceil().clamp(0, 999);
        return Column(children: [
          BotonSeda(
            key: const ValueKey('versus.seda.seguir'),
            texto: votado ? 'Esperando al resto' : 'Continuar',
            icono: votado ? Icons.check_rounded : Icons.arrow_forward_rounded,
            onTap: activo
                ? () {
                    VibraSeda.toque();
                    c.voteContinue();
                  }
                : null,
          ),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (fase.continueTotal > 0) ...[
              for (var i = 0; i < math.min(fase.continueNeeded, 12); i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: i < fase.continueVotes ? kAcentoOscuroSeda : kLineaSeda),
                ),
              const SizedBox(width: 8),
            ],
            Text(
              fase.continueTotal > 0 ? '${fase.continueVotes} de ${fase.continueNeeded} · sigue sola en $quedan s' : 'Sigue sola en $quedan s',
              style: const TextStyle(color: kGrisSeda, fontSize: 12.5, fontFeatures: [FontFeature.tabularFigures()]),
            ),
          ]),
        ]);
      },
    );
  }
}

// =============================================================================
// La clasificación entre rondas (Clásico y Número de orden)
// =============================================================================

/// Unos segundos entre la pregunta y la corrección: los puntos de la ronda se suman contando y las
/// filas adelantan y se quedan atrás mientras suben. Los puntos de partida son el total menos lo que
/// cada uno acaba de sumar (el revelado trae el acumulado).
class MarcadorVersusSeda extends StatefulWidget {
  const MarcadorVersusSeda({super.key, required this.controlador, required this.fase, required this.alAcabar});

  final VersusRoomController controlador;
  final VersusRevealPhase fase;
  final VoidCallback alAcabar;

  @override
  State<MarcadorVersusSeda> createState() => _MarcadorVersusSedaState();
}

class _MarcadorVersusSedaState extends State<MarcadorVersusSeda> with SingleTickerProviderStateMixin {
  static const double _alto = 64;
  static const double _desde = 0.16;
  static const double _hasta = 0.66;

  /// Desde aquí se ve cuántos puestos ha ganado o perdido cada uno.
  static const double _flechas = 0.7;

  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 5000));
  late final Map<String, int> _antes;
  late final Map<String, int> _despues;
  late final Map<String, int> _ganados;
  late final Map<String, int> _puestoAntes;
  final Map<String, double> _y = {};
  int? _miPuesto;
  String? _lider;

  @override
  void initState() {
    super.initState();
    _ganados = {for (final r in widget.fase.results) r.playerId: r.points};
    _despues = {for (final s in widget.fase.scores) s.playerId: s.score};
    _antes = {for (final s in widget.fase.scores) s.playerId: s.score - (_ganados[s.playerId] ?? 0)};
    final antes = _antes.keys.toList()
      ..sort((a, b) {
        final d = _antes[b]!.compareTo(_antes[a]!);
        return d != 0 ? d : a.compareTo(b);
      });
    _puestoAntes = {for (final (i, id) in antes.indexed) id: i};
    _c.forward().whenComplete(() {
      if (mounted) widget.alAcabar();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controlador;
    final ids = _despues.keys.toList();
    final pad = MediaQuery.paddingOf(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, pad.top + 64, 20, pad.bottom + 20),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final cuenta = Curves.easeInOutCubic.transform(((t - _desde) / (_hasta - _desde)).clamp(0.0, 1.0));
              final ahora = {for (final id in ids) id: _antes[id]! + (_despues[id]! - _antes[id]!) * cuenta};
              final orden = [...ids]..sort((a, b) {
                  final d = ahora[b]!.compareTo(ahora[a]!);
                  return d != 0 ? d : a.compareTo(b);
                });
              // Cada fila se acerca a su puesto con suavidad: adelantar se ve como un adelantamiento.
              for (final (i, id) in orden.indexed) {
                final meta = i * _alto;
                _y[id] = _y[id] == null ? meta : _y[id]! + (meta - _y[id]!) * 0.2;
              }
              final mio = orden.indexOf(c.playerId ?? '');
              if (mio >= 0 && _miPuesto != null && mio != _miPuesto) {
                WidgetsBinding.instance.addPostFrameCallback((_) => VibraSeda.tic());
              }
              if (mio >= 0) _miPuesto = mio;
              // La corona salta al nuevo líder (y tú lo notas si eres tú).
              final lider = orden.isEmpty ? null : orden.first;
              if (_lider != null && lider != _lider && lider == c.playerId) {
                WidgetsBinding.instance.addPostFrameCallback((_) => VibraSeda.golpe());
              }
              _lider = lider;
              final entra = Curves.easeOut.transform((t / 0.1).clamp(0.0, 1.0));
              final sale = 1 - Curves.easeIn.transform(((t - 0.93) / 0.07).clamp(0.0, 1.0));

              return Opacity(
                opacity: math.min(entra, sale),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Transform.translate(
                    offset: Offset(0, 14 * (1 - Curves.easeOutCubic.transform((t / 0.12).clamp(0.0, 1.0)))),
                    child: const Text('Clasificación', style: TextStyle(color: kTintaSeda, fontSize: 30, fontWeight: FontWeight.w600, letterSpacing: -1)),
                  ),
                  const SizedBox(height: 4),
                  Text('Tras la pregunta ${widget.fase.idx + 1}', style: const TextStyle(color: kGrisSeda, fontSize: 15)),
                  const SizedBox(height: 22),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      clipBehavior: Clip.none,
                      child: SizedBox(
                        height: ids.length * _alto,
                        child: Stack(clipBehavior: Clip.none, children: [
                          // Las que se mueven, por encima de las quietas.
                          for (final id in [...ids]..sort((a, b) => _movimiento(a, orden).compareTo(_movimiento(b, orden))))
                            // La llave en el hijo directo de la pila: se reordenan en cada fotograma.
                            Builder(key: ValueKey(id), builder: (context) {
                              final i = ids.indexOf(id);
                              // Entran una tras otra desde la derecha.
                              final llega = Curves.easeOutCubic.transform(((t - 0.02 - i * 0.025) / 0.14).clamp(0.0, 1.0));
                              final puesto = orden.indexOf(id);
                              final antes = _puestoAntes[id] ?? puesto;
                              return Positioned(
                                left: 0,
                                right: 0,
                                top: _y[id] ?? 0,
                                height: _alto - 8,
                                child: Opacity(
                                  opacity: llega,
                                  child: Transform.translate(
                                    offset: Offset(60 * (1 - llega), 0),
                                    child: _FilaMarcador(
                                      puesto: puesto + 1,
                                      jugador: c.playerById(id),
                                      puntos: ahora[id]!,
                                      ganados: _ganados[id] ?? 0,
                                      mostrarGanados: t > _desde - 0.04,
                                      soyYo: id == c.playerId,
                                      elevacion: _movimiento(id, orden),
                                      lider: puesto == 0,
                                      cambio: t > _flechas && antes != puesto ? antes - puesto : null,
                                    ),
                                  ),
                                ),
                              );
                            }),
                        ]),
                      ),
                    ),
                  ),
                ]),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Cuánto le falta a una fila para llegar a su puesto (0 quieta, 1 a una fila o más): la que
  /// adelanta se eleva un poco y se pinta por encima.
  double _movimiento(String id, List<String> orden) {
    final y = _y[id];
    if (y == null) return 0;
    return ((orden.indexOf(id) * _alto - y).abs() / _alto).clamp(0.0, 1.0);
  }
}

class _FilaMarcador extends StatelessWidget {
  const _FilaMarcador({
    required this.puesto,
    required this.jugador,
    required this.puntos,
    required this.ganados,
    required this.mostrarGanados,
    required this.soyYo,
    required this.elevacion,
    required this.lider,
    required this.cambio,
  });

  final int puesto;
  final VersusPlayer? jugador;

  /// Los puntos que se ven ahora (contando): ruedan como un cuentakilómetros.
  final double puntos;
  final int ganados;
  final bool mostrarGanados;
  final bool soyYo;

  /// 0 quieta; hasta 1 mientras adelanta (se eleva y su sombra crece).
  final double elevacion;

  /// Lleva la corona.
  final bool lider;

  /// Puestos ganados (positivo) o perdidos en esta ronda; null si no ha cambiado.
  final int? cambio;

  @override
  Widget build(BuildContext context) {
    final j = jugador;
    final sube = Curves.easeOut.transform(math.min(1, elevacion * 3));
    return Transform.scale(
      scale: 1 + 0.035 * sube,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 0, 14, 0),
        decoration: BoxDecoration(
          color: soyYo ? kAcentoSuaveSeda : kSuperficieSeda,
          borderRadius: BorderRadius.circular(18),
          border: soyYo ? Border.all(color: kAcentoSeda) : null,
          boxShadow: [
            ...sombraSeda(0.7 + 1.6 * sube),
            if (sube > 0) BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.12 * sube), blurRadius: 24, offset: Offset(0, 10 * sube)),
          ],
        ),
        child: Row(children: [
          SizedBox(
            width: 26,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (h, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: h)),
              child: Text(
                '$puesto',
                key: ValueKey(puesto),
                textAlign: TextAlign.center,
                style: TextStyle(color: puesto <= 3 ? medallaVersus(puesto) : kGrisSeda, fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 36,
            height: 36,
            child: Stack(clipBehavior: Clip.none, children: [
              if (j != null) AvatarVersusSeda.de(j, lado: 36) else const SizedBox(width: 36),
              // La corona del líder: salta de cabeza en cabeza.
              Positioned(
                top: -14,
                left: 0,
                right: 0,
                child: Center(
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 420),
                    curve: lider ? Curves.elasticOut : Curves.easeIn,
                    scale: lider ? 1 : 0,
                    child: Icon(Icons.workspace_premium_rounded, size: 18, color: medallaVersus(1)),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(children: [
              Flexible(
                child: Text(
                  soyYo ? 'Tú' : (j?.nickname ?? 'Jugador'),
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: const TextStyle(color: kTintaSeda, fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              // Los puestos que ha ganado o perdido en esta ronda.
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 360),
                switchInCurve: Curves.elasticOut,
                transitionBuilder: (h, a) => ScaleTransition(scale: a, child: h),
                child: cambio == null
                    ? const SizedBox(key: ValueKey('sin'))
                    : Padding(
                        key: ValueKey(cambio),
                        padding: const EdgeInsets.only(left: 6),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(cambio! > 0 ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
                              size: 22, color: cambio! > 0 ? kAciertoVersus : kFalloVersus),
                          Text('${cambio!.abs()}',
                              style: TextStyle(color: cambio! > 0 ? kAciertoVersus : kFalloVersus, fontSize: 12.5, fontWeight: FontWeight.w700)),
                        ]),
                      ),
              ),
            ]),
          ),
          AnimatedScale(
            duration: const Duration(milliseconds: 380),
            curve: Curves.elasticOut,
            scale: mostrarGanados && ganados != 0 ? 1 : 0,
            child: Container(
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: ganados >= 0 ? kAciertoSuaveVersus : kFalloSuaveVersus, borderRadius: BorderRadius.circular(99)),
              child: Text(
                ganados >= 0 ? '+$ganados' : '−${ganados.abs()}',
                style: TextStyle(color: ganados >= 0 ? kAciertoVersus : kFalloVersus, fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          NumeroRodante(valor: puntos, estilo: const TextStyle(color: kTintaSeda, fontSize: 18, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

// =============================================================================
// El golpe de Guardia
// =============================================================================

/// A pantalla completa cuando pierdes una vida, caes o cae un rival: el fondo se desenfoca y un
/// corazón se parte. Se quita solo y no bloquea nada.
class GolpeVersusSeda extends StatefulWidget {
  const GolpeVersusSeda({super.key, required this.golpe, required this.alAcabar});

  final VersusStrike golpe;
  final VoidCallback alAcabar;

  @override
  State<GolpeVersusSeda> createState() => _GolpeVersusSedaState();
}

class _GolpeVersusSedaState extends State<GolpeVersusSeda> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.golpe.kind == VersusStrikeKind.knockout ? const Duration(milliseconds: 3400) : const Duration(milliseconds: 2200),
  );

  Timer? _impacto;

  /// Las esquirlas del corazón al romperse (o el confeti si cae un rival).
  late final List<Chispa> _esquirlas = widget.golpe.kind == VersusStrikeKind.rivalDown
      ? chispasDe(math.Random(5), cantidad: 34, colores: const [kAciertoVersus, kAcentoSeda, Color(0xFFD9A93B), Colors.white], formas: const [1, 0])
      : chispasDe(math.Random(5), cantidad: 26, colores: const [kFalloVersus, Color(0xFFE88A6A), kAcentoOscuroSeda], fuerza: 1.15, formas: const [1, 2]);

  @override
  void initState() {
    super.initState();
    // La vibración va con el impacto: cuando el corazón se rompe.
    _impacto = Timer(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      switch (widget.golpe.kind) {
        case VersusStrikeKind.knockout:
          VibraSeda.mal();
        case VersusStrikeKind.hit:
          VibraSeda.golpe();
        case VersusStrikeKind.rivalDown:
          VibraSeda.bien();
      }
    });
    _c.forward().whenComplete(() {
      if (mounted) widget.alAcabar();
    });
  }

  @override
  void dispose() {
    _impacto?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.golpe;
    final rival = g.kind == VersusStrikeKind.rivalDown;
    final cae = g.kind == VersusStrikeKind.knockout;
    final color = rival ? kAciertoVersus : kFalloVersus;
    final titulo = switch (g.kind) {
      VersusStrikeKind.knockout => 'Has caído',
      VersusStrikeKind.hit => '−1 vida',
      VersusStrikeKind.rivalDown => g.nickname == null ? 'Caen rivales' : '${g.nickname} cae',
    };
    final texto = switch (g.kind) {
      VersusStrikeKind.knockout => 'Se acabó tu guardia. Mira cómo cae el resto.',
      VersusStrikeKind.hit => g.livesLeft == 1 ? 'Te queda una. La siguiente decide.' : 'Te quedan ${g.livesLeft}.',
      VersusStrikeKind.rivalDown => 'Sigues en pie.',
    };

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          // Entra rápido, aguanta y se va (sin el aguante no da tiempo a leer).
          final velo = t < 0.12 ? t / 0.12 : (t > 0.8 ? (1 - (t - 0.8) / 0.2).clamp(0.0, 1.0) : 1.0);
          final golpe = Curves.elasticOut.transform((t / 0.32).clamp(0.0, 1.0));
          final rompe = Curves.easeOutCubic.transform(((t - 0.1) / 0.25).clamp(0.0, 1.0));
          return BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 14 * velo, sigmaY: 14 * velo),
            child: ColoredBox(
              color: Color.lerp(kFondoSeda, color, 0.12)!.withValues(alpha: 0.82 * velo),
              child: Opacity(
                opacity: velo,
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    CustomPaint(
                      // Al romperse: una onda que se abre y las esquirlas que saltan.
                      foregroundPainter: _PintorRotura(
                        t: ((t - 0.1) / 0.6).clamp(0.0, 1.0),
                        esquirlas: _esquirlas,
                        color: color,
                      ),
                      child: Transform.scale(
                      scale: golpe,
                      child: Container(
                        width: 140,
                        height: 140,
                        decoration: BoxDecoration(color: kSuperficieSeda, shape: BoxShape.circle, boxShadow: [
                          BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 40, offset: const Offset(0, 12)),
                        ]),
                        child: Center(
                          child: rival
                              ? Icon(Icons.shield_rounded, size: 64, color: color)
                              : CorazonSeda(lado: 70, color: cae ? Color.lerp(kFalloVersus, kGrisClaroSeda, rompe)! : kFalloVersus, roto: rompe),
                        ),
                      ),
                    ),
                    ),
                    const SizedBox(height: 26),
                    Text(titulo,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: color, fontSize: 32, fontWeight: FontWeight.w600, letterSpacing: -0.8)),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 40),
                      child: Text(texto, textAlign: TextAlign.center, style: const TextStyle(color: kTintaSeda, fontSize: 15.5, height: 1.4)),
                    ),
                  ]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// La rotura del golpe: una onda que se abre desde el corazón y las esquirlas que saltan.
class _PintorRotura extends CustomPainter {
  _PintorRotura({required this.t, required this.esquirlas, required this.color});

  final double t;
  final List<Chispa> esquirlas;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = size.center(Offset.zero);
    final f = Curves.easeOutCubic.transform(t);
    canvas.drawCircle(
      c,
      size.width * 0.5 + 120 * f,
      Paint()
        ..color = color.withValues(alpha: 0.4 * (1 - f))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6 * (1 - f) + 0.5,
    );
    PintorChispas(chispas: esquirlas, origen: c, t: t, gravedad: 320).paint(canvas, size);
  }

  @override
  bool shouldRepaint(_PintorRotura old) => old.t != t;
}
