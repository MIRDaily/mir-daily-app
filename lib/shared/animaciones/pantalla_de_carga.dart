/* ════════════════════════════════════════════════════════════════════════
   Pantalla de carga de los modos de juego: una animación, un título y una
   línea de detalle, tapando lo que haya debajo mientras llegan los datos.

   Dos reglas para que no moleste:

   · No sale si la carga tarda menos de [kRetrasoCarga]: aparecer y
     desaparecer en un parpadeo es peor que la rueda del botón.
   · Si sale, se queda hasta [kCargaMinima] desde que empezó la carga, para
     que se vea entera y no como un destello. Eso lo hace quien carga, con
     [esperarCargaVisible], porque es quien sabe cuándo empezó.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:async';

import 'package:flutter/material.dart';

import '../sticker/sticker.dart';

/// Lo que tiene que tardar una carga para que se enseñe la pantalla.
const Duration kRetrasoCarga = Duration(milliseconds: 250);

/// Lo mínimo que dura una carga que sí se ha enseñado, contado desde el
/// principio de la carga.
const Duration kCargaMinima = Duration(milliseconds: 1000);

/// Espera lo que falte para que una pantalla de carga que ya ha salido se
/// quede [kCargaMinima]. Si la carga fue tan rápida que no llegó a salir, o ya
/// duró bastante, vuelve enseguida.
Future<void> esperarCargaVisible(Stopwatch reloj) async {
  final hecho = reloj.elapsed;
  if (hecho <= kRetrasoCarga || hecho >= kCargaMinima) return;
  await Future<void>.delayed(kCargaMinima - hecho);
}

class PantallaDeCarga extends StatefulWidget {
  final Widget animacion;
  final String titulo;
  final String? detalle;

  /// Color con el que tapa lo de debajo. Por defecto, el del Scaffold.
  final Color? fondo;

  const PantallaDeCarga({super.key, required this.animacion, required this.titulo, this.detalle, this.fondo});

  @override
  State<PantallaDeCarga> createState() => _PantallaDeCargaState();
}

class _PantallaDeCargaState extends State<PantallaDeCarga> {
  bool _visible = false;
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    _espera = Timer(kRetrasoCarga, () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _espera?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fondo = widget.fondo ?? Theme.of(context).scaffoldBackgroundColor;
    // Mientras carga no se toca lo de debajo, tampoco en el rato en que la
    // pantalla aún es transparente.
    return AbsorbPointer(
      child: AnimatedOpacity(
        opacity: _visible ? 1 : 0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        child: ColoredBox(
          color: fondo,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      widget.animacion,
                      const SizedBox(height: 22),
                      Text(
                        widget.titulo,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: kInk,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (widget.detalle != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          widget.detalle!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: kMuted, fontSize: 14, height: 1.35),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
