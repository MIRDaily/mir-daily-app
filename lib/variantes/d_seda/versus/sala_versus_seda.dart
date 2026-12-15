import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/audio/background_music.dart';
import '../../../core/services/api_service.dart';
import '../../../features/versus/models/versus_models.dart';
import '../../../features/versus/providers/versus_room_controller.dart';
import '../../../features/versus/services/versus_api.dart';
import '../tema_seda.dart';
import 'efectos_versus_seda.dart';
import 'lobby_versus_seda.dart';
import 'partida_versus_seda.dart';
import 'piezas_versus_seda.dart';

// Una sala del Versus renovado de la D: la sala de espera y, cuando arranca, la partida y el podio.
// Es `VersusRoomScreen` con otra cara: el mismo `VersusRoomController` (latido, canal, avance de
// fase, reconexión, revancha), las mismas salidas (con la partida empezada, la sala sigue sin ti;
// en el lobby, el anfitrión la cierra) y el mismo salto a la revancha (solo los que votaron).

/// La ruta de una sala renovada, para `AccionesVersus.rutaSala`.
Route<Object?> rutaSalaVersusSeda(String pin, VersusRoomState? inicial) =>
    RutaSalaSeda<Object?>(builder: (_) => SalaVersusSeda(pin: pin, inicial: inicial));

class SalaVersusSeda extends StatefulWidget {
  const SalaVersusSeda({super.key, required this.pin, this.inicial, this.controlador});

  final String pin;

  /// Con lo que se entró (crear o unirse), para no pintar una espera mientras llega el primer refresco.
  final VersusRoomState? inicial;

  /// Solo para los tests y las capturas: un controlador ya hecho, que aquí ni se arranca ni se libera.
  @visibleForTesting
  final VersusRoomController? controlador;

  @override
  State<SalaVersusSeda> createState() => _SalaVersusSedaState();
}

class _SalaVersusSedaState extends State<SalaVersusSeda> with SilencesBackgroundMusic {
  late final VersusRoomController _c;
  bool _propio = false;
  bool _saliendo = false;

  /// Ya se ha saltado a la sala de revancha: sin esto, cada aviso del controlador empujaría otra.
  bool _saltado = false;

  @override
  void initState() {
    super.initState();
    final dado = widget.controlador;
    if (dado != null) {
      _c = dado;
    } else {
      _propio = true;
      _c = VersusRoomController(api: VersusApi(context.read<ApiService>()), pin: widget.pin);
    }
    _c.addListener(_quizaRevancha);
    if (_propio) _c.start();
  }

  @override
  void dispose() {
    _c.removeListener(_quizaRevancha);
    if (_propio) _c.dispose();
    super.dispose();
  }

  /// En cuanto existe la sala de revancha, los que VOTARON entran solos (el servidor ya les ha
  /// metido). Con `pushReplacement`: atrás no debe volver a un podio terminado.
  void _quizaRevancha() {
    final siguiente = _c.rematchPin;
    if (siguiente == null || _saltado || _saliendo || !mounted) return;
    if (!_c.votedRematch) return;
    _irA(siguiente);
  }

  void _irA(String pin) {
    if (_saltado) return;
    _saltado = true;
    VibraSeda.golpe();
    Navigator.of(context).pushReplacement(rutaSalaVersusSeda(pin, null));
  }

  /// Salir avisando al servidor. [resultado] `true` = «monta otra sala» (lo recoge `AccionesVersus`).
  Future<void> _salir({required bool confirmar, Object? resultado}) async {
    if (_saliendo) return;
    // Con el podio ya no hay nada que abandonar: preguntar ahí solo estorba.
    if (confirmar && !_c.closed && !_c.finished) {
      final enLobby = (_c.room?.status ?? VersusStatus.lobby) == VersusStatus.lobby && _c.phase == null;
      final ok = await confirmarSalirSala(context, cierraSala: _c.isHost && enLobby);
      if (!ok || !mounted) return;
    }
    _saliendo = true;
    if (!_c.closed) await _c.leave();
    if (mounted) Navigator.of(context).pop(resultado);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: temaSeda(Theme.of(context)),
      child: ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
          final c = _c;
          final (clave, cuerpo) = _cuerpo(c);
          final enLobby = clave == 'lobby';
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (hecho, _) {
              if (!hecho) _salir(confirmar: true);
            },
            child: Scaffold(
              backgroundColor: kFondoSeda,
              // A todo lo que da el Scaffold: sin `expand`, los avisos vacíos dejaban la pila en 0×0.
              body: Stack(fit: StackFit.expand, children: [
                Positioned.fill(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 760),
                    reverseDuration: const Duration(milliseconds: 620),
                    layoutBuilder: (actual, previos) => Stack(fit: StackFit.expand, children: [...previos, ?actual]),
                    transitionBuilder: (hijo, a) => _TransicionSala(animacion: a, entrante: clave, child: hijo),
                    child: KeyedSubtree(key: ValueKey(clave), child: cuerpo),
                  ),
                ),
                // Por encima de todo, lobby y partida por igual: saber que a alguien se le ha caído
                // el wifi explica por qué la ronda avanza de golpe.
                AvisosVersusSeda(avisos: c.notices, abajo: enLobby && c.isHost ? 130 : 20),
              ]),
            ),
          );
        },
      ),
    );
  }

  (String, Widget) _cuerpo(VersusRoomController c) {
    if (c.closed) {
      return (
        'cerrada',
        _Final(
          icono: Icons.door_front_door_outlined,
          titulo: 'La sala se ha cerrado',
          texto: 'El anfitrión ha salido o la sala ha caducado.',
          boton: 'Volver a Versus',
          onTap: () => _salir(confirmar: false),
        ),
      );
    }
    if (c.loading && c.room == null && widget.inicial == null) return ('cargando', const _Cargando());

    final sala = c.room ?? widget.inicial?.room;
    if (sala == null) {
      return (
        'error',
        _Final(
          icono: Icons.wifi_off_rounded,
          titulo: 'Sin conexión',
          texto: c.error ?? 'No se pudo cargar la sala.',
          boton: 'Reintentar',
          onTap: c.refresh,
          alCerrar: () => _salir(confirmar: false),
        ),
      );
    }

    // Manda la FASE, no el estado de la sala: que exista una significa que la partida ha arrancado.
    if (c.phase == null && sala.status == VersusStatus.lobby) {
      final jugadores = c.players.isNotEmpty ? c.players : (widget.inicial?.players ?? const <VersusPlayer>[]);
      final anfitrion = c.room != null ? c.isHost : (widget.inicial?.isHost ?? false);
      return (
        'lobby',
        LobbyVersusSeda(
          controlador: c,
          sala: sala,
          jugadores: jugadores,
          anfitrion: anfitrion,
          alCerrar: () => _salir(confirmar: true),
        ),
      );
    }

    // Una sala que ya juega sin estar dentro: la fase solo viaja a los de dentro.
    if (c.playerId == null && c.phase == null) {
      return (
        'fuera',
        _Final(
          icono: Icons.lock_clock_outlined,
          titulo: 'La partida ya ha empezado',
          texto: 'Y no estás en ella. Pídeles el código de la siguiente, o monta tú una sala.',
          boton: 'Volver a Versus',
          onTap: () => _salir(confirmar: false),
        ),
      );
    }

    return (
      'partida',
      PartidaVersusSeda(
        controlador: c,
        alCerrar: () => _salir(confirmar: true),
        alOtraPartida: () => _salir(confirmar: false, resultado: true),
        alSalir: () => _salir(confirmar: false),
        alIrARevancha: _irA,
      ),
    );
  }
}

/// De la sala de espera a la partida: la partida se abre en un círculo que crece desde el botón de
/// empezar, con un filo de luz coral, mientras la sala se hunde y se desenfoca. El resto de cambios
/// (cargando, cerrada…), un fundido con un leve zoom.
class _TransicionSala extends StatelessWidget {
  const _TransicionSala({required this.animacion, required this.entrante, required this.child});

  final Animation<double> animacion;
  final String entrante;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final clave = (child.key is ValueKey<String>) ? (child.key! as ValueKey<String>).value : '';
    final sale = clave != entrante;
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedBuilder(
      animation: animacion,
      child: child,
      // Siempre la misma estructura (opacidad, escala, filo, recorte, desenfoque), con lo que no toca
      // desactivado: cambiar de envoltorio al acabar volvería a montar la partida.
      builder: (context, hijo) {
        final v = animacion.value.clamp(0.0, 1.0);
        var opacidad = 1.0, escala = 1.0, recorte = 1.0, borroso = 0.0;
        var filo = false;
        if (quieto) {
          opacidad = v;
        } else if (!sale && clave == 'partida') {
          recorte = Curves.easeInOutCubic.transform(v);
          filo = true;
        } else if (sale && clave == 'lobby' && entrante == 'partida') {
          final x = Curves.easeInCubic.transform(1 - v);
          opacidad = 1 - 0.6 * x;
          escala = 1 - 0.08 * x;
          borroso = 8 * x;
        } else {
          final e = sale ? v : kCurvaSeda.transform(v);
          opacidad = e;
          escala = 0.97 + 0.03 * e;
        }
        return Opacity(
          opacity: opacidad,
          child: Transform.scale(
            scale: escala,
            child: CustomPaint(
              foregroundPainter: filo ? _PintorFilo(fraccion: recorte) : null,
              child: ClipPath(
                clipper: ClipCirculoVersus(fraccion: recorte),
                clipBehavior: recorte < 1 ? Clip.antiAlias : Clip.none,
                child: desenfocadoVersus(borroso, hijo!),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// El filo de luz del círculo que descubre la partida.
class _PintorFilo extends CustomPainter {
  _PintorFilo({required this.fraccion});

  final double fraccion;

  @override
  void paint(Canvas canvas, Size size) {
    if (fraccion <= 0 || fraccion >= 1) return;
    final camino = ClipCirculoVersus(fraccion: fraccion).getClip(size);
    final alfa = math.sin(fraccion * math.pi);
    canvas.drawPath(
      camino,
      Paint()
        ..color = kAcentoSeda.withValues(alpha: 0.8 * alfa)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawPath(
      camino,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9 * alfa)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_PintorFilo old) => old.fraccion != fraccion;
}

class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) => const Center(
        child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4, color: kAcentoOscuroSeda)),
      );
}

/// Sala cerrada, sin conexión o ya empezada sin ti: un icono, dos líneas y una salida.
class _Final extends StatelessWidget {
  const _Final({required this.icono, required this.titulo, required this.texto, required this.boton, required this.onTap, this.alCerrar});

  final IconData icono;
  final String titulo;
  final String texto;
  final String boton;
  final VoidCallback onTap;
  final VoidCallback? alCerrar;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Stack(children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: EntraSeda(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(color: kSuperficieSeda, shape: BoxShape.circle, boxShadow: sombraSeda()),
                  child: Icon(icono, size: 34, color: kAcentoProfundoSeda),
                ),
                const SizedBox(height: 20),
                Text(titulo,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: kTintaSeda, fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.4)),
                const SizedBox(height: 8),
                Text(texto, textAlign: TextAlign.center, style: const TextStyle(color: kGrisSeda, fontSize: 14.5, height: 1.45)),
                const SizedBox(height: 24),
                BotonSeda(key: const ValueKey('versus.seda.final'), texto: boton, onTap: onTap),
              ]),
            ),
          ),
        ),
      ),
      if (alCerrar != null)
        Positioned(
          left: 16,
          top: pad.top + 10,
          child: BotonRedondoSeda(icono: Icons.close_rounded, onTap: alCerrar),
        ),
    ]);
  }
}
