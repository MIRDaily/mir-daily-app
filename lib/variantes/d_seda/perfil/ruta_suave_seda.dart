import 'package:flutter/material.dart';

// La transición sencilla del Perfil Esencial: el eje compartido horizontal de Material. Lo nuevo
// entra desde un poco a la derecha y aparece; lo de debajo se aparta un poco a la izquierda. Sin
// desenfoques ni la portada que retrocede (eso es de Studio: `RutaSeda`). Al volver, al revés.

/// La curva «enfatizada que frena» de Material 3.
const Cubic _frena = Cubic(0.05, 0.7, 0.1, 1);

class RutaSuaveSeda<T> extends PageRouteBuilder<T> {
  RutaSuaveSeda({required WidgetBuilder builder})
      : super(
          transitionDuration: const Duration(milliseconds: 380),
          reverseTransitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (context, _, __) => builder(context),
          transitionsBuilder: (context, entra, sale, hijo) {
            final llega = CurvedAnimation(parent: entra, curve: _frena, reverseCurve: Curves.easeInCubic);
            // Lo que se tapa (si esta ruta queda debajo de otra), un poco a la izquierda.
            final aparta = CurvedAnimation(parent: sale, curve: _frena, reverseCurve: Curves.easeInCubic);
            return SlideTransition(
              position: Tween(begin: Offset.zero, end: const Offset(-0.06, 0)).animate(aparta),
              child: SlideTransition(
                position: Tween(begin: const Offset(0.12, 0), end: Offset.zero).animate(llega),
                child: FadeTransition(
                  opacity: CurvedAnimation(parent: entra, curve: const Interval(0, 0.6, curve: Curves.easeOut)),
                  child: hijo,
                ),
              ),
            );
          },
        );
}

/// Abre [pantalla] con la transición sencilla.
Future<T?> abrirSuave<T>(BuildContext context, Widget pantalla) =>
    Navigator.of(context, rootNavigator: true).push<T>(RutaSuaveSeda<T>(builder: (_) => pantalla));
