import 'package:flutter/widgets.dart';

import '../services/medguess_api.dart';

/// La pantalla de MedGuess, cuando una variante la cambia.
///
/// `MedGuessScreen` es por donde entra todo (Studio, Minijuegos, el daily hecho, los resultados,
/// los atajos…). Con un [MedGuessAlternativo] encima que traiga [pantalla], `MedGuessScreen` pinta
/// esa en lugar de la de siempre; el juego (servidor, controlador y reglas) es el mismo.
///
/// **Sin él, o con [pantalla] a null, es lo de siempre.** Hoy solo lo pone la variante D · Seda
/// (`main_variantes.dart`), así que la app oficial y las variantes A, B y C no cambian.
///
/// Va por encima del `MaterialApp`, como `OrdenNuevo`: MedGuess se abre en el Navigator raíz y su
/// ruta es hermana, no hija, de la que la abre.
class MedGuessAlternativo extends InheritedWidget {
  const MedGuessAlternativo({super.key, required this.pantalla, required super.child});

  /// La pantalla de la variante. Recibe la API de los tests (o null: la real, con la sesión).
  final Widget Function(BuildContext context, MedGuessApi? api)? pantalla;

  /// La pantalla de la variante, si hay una aquí. Sin [MedGuessAlternativo] encima, null.
  static Widget Function(BuildContext context, MedGuessApi? api)? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MedGuessAlternativo>()?.pantalla;

  @override
  bool updateShouldNotify(MedGuessAlternativo oldWidget) => (oldWidget.pantalla == null) != (pantalla == null);
}
