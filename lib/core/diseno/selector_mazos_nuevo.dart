import 'package:flutter/widgets.dart';

/// Interruptor del selector nuevo de «guardar en un mazo» (el del daily, el simulacro y sus
/// resultados), el mismo que la web desde el 28/11/2026 (`SaveToDeckButton.tsx` y
/// `deckPickerStore.ts` del frontend):
///
/// - el último mazo en el que guardaste sale arriba (uno en el que nunca guardaste cuenta desde que
///   se creó), y mientras el selector está abierto el orden no se mueve;
/// - la lista de mazos se pide una vez y vale 10 minutos para todas las preguntas; de cada pregunta
///   solo se pregunta en qué mazos está;
/// - en un simulacro, la primera apertura pregunta de una vez por todas sus preguntas, y el
///   marcador de cada una sale ya bien sin abrirla;
/// - un mazo borrado en otro sitio se dice («ya no existe») y sale de la lista.
///
/// Lo guarda `features/decks/widgets/almacen_selector_mazos.dart`; lo pinta `save_to_deck.dart`.
///
/// **Apagado es lo de siempre** (los mazos en el orden de la galería, pedidos en cada apertura).
/// Hoy solo lo enciende la variante D · Seda (`main_variantes.dart`); la app oficial y las
/// variantes A, B y C no cambian.
///
/// Va por encima del `MaterialApp`, como `OrdenNuevo`: el selector es un diálogo del Navigator raíz.
class SelectorMazosNuevo extends InheritedWidget {
  const SelectorMazosNuevo({super.key, required this.activo, required super.child});

  final bool activo;

  /// Si el selector nuevo está encendido aquí. Sin [SelectorMazosNuevo] encima, apagado.
  static bool de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SelectorMazosNuevo>()?.activo ?? false;

  /// Lo mismo sin suscribirse, para leerlo al pulsar (fuera de `build`).
  static bool leer(BuildContext context) => context.getInheritedWidgetOfExactType<SelectorMazosNuevo>()?.activo ?? false;

  @override
  bool updateShouldNotify(SelectorMazosNuevo oldWidget) => oldWidget.activo != activo;
}
