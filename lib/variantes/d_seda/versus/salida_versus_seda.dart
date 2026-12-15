import 'package:flutter/material.dart';

import '../../../features/versus/models/versus_models.dart';
import '../../../features/versus/providers/versus_room_controller.dart';
import '../../../features/versus/widgets/versus_salida.dart';
import '../tema_seda.dart';

// La salida del Versus clásico en la D: el mismo estadio de la app de siempre («preparados, listos,
// ¡ya!», una calle por jugador), con el marco de la D en vez de la tarjeta pegatina. Ocupa los 3 s
// de antes de la primera pregunta, igual que el cara a cara (`IntroVersusSeda`), que sigue siendo la
// presentación de Guardia y de Número de orden.

/// La salida, con lo que hace falta sacado del controlador.
class SalidaVersusSeda extends StatelessWidget {
  const SalidaVersusSeda({super.key, required this.controlador, required this.fase});

  final VersusRoomController controlador;
  final VersusQuestionPhase fase;

  @override
  Widget build(BuildContext context) {
    final c = controlador;
    return VersusSalida(
      players: c.players,
      meId: c.playerId,
      total: fase.total,
      // Solo cuenta el del primer fotograma: con él la salida se coloca donde va la cuenta.
      restanteMs: fase.startsAt - c.serverNow,
      marco: marcoSedaSalida,
    );
  }
}

/// El marco de la D: sin trazo ni sombra dura, esquinas amplias y sombra de luz; la etiqueta del
/// modo, centrada y en gris como en el cara a cara, y libre la X redonda de arriba a la izquierda.
Widget marcoSedaSalida(BuildContext context, int total, double entrada, Widget escena) {
  return SafeArea(
    child: Center(
      child: ConstrainedBox(
        // En tablet no se estira la pista de lado a lado: con la página de la D basta.
        constraints: const BoxConstraints(maxWidth: 600),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(children: [
            SizedBox(
              height: 58,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 52),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${VersusMode.labelOf(VersusMode.classic)} · $total ${total == 1 ? 'pregunta' : 'preguntas'}',
                      style: const TextStyle(color: kGrisSeda, fontSize: 14, fontWeight: FontWeight.w500, letterSpacing: 0.2),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Transform.scale(
                scale: 0.96 + 0.04 * entrada,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: kCieloSalida,
                    borderRadius: const BorderRadius.all(Radius.circular(28)),
                    boxShadow: sombraSeda(1.4),
                  ),
                  child: ClipRRect(borderRadius: const BorderRadius.all(Radius.circular(28)), child: escena),
                ),
              ),
            ),
          ]),
        ),
      ),
    ),
  );
}
