import 'package:flutter/widgets.dart';

/// Interruptor de la cabecera compacta de las pantallas de dentro de Studio (Mazos, Flashcards,
/// Simulacros, Electros, Mapas, Resúmenes, Biblioteca y Minijuegos), en el orden nuevo
/// (`orden_nuevo.dart`).
///
/// Con el orden nuevo, la barra de arriba lleva solo la flecha de volver y el título va debajo, en
/// la cabecera de la pantalla: una fila casi vacía arriba y otra para el título. Con la cabecera
/// compacta, la flecha, el título y las acciones de la cabecera (ajustes, papelera, la cifra de
/// hoy…) van juntos en la barra, que se queda fija al bajar; debajo solo queda la frase. Se gana
/// esa fila para la lista y el título y las acciones no se van al desplazarse.
///
/// **Apagado es lo de siempre.** Solo tiene efecto con el orden nuevo encendido y donde hay barra
/// (no en los dos paneles de la tablet, que llevan su propia cabecera). Hoy solo lo enciende la
/// variante D · Seda (`main_variantes.dart`), y solo si en su Perfil está encendido «Cabecera
/// compacta»; la app oficial y las variantes A, B y C se ven igual que antes.
///
/// Va por encima del `MaterialApp`, como `OrdenNuevo`: las herramientas se abren en el Navigator
/// raíz y sus rutas son hermanas, no hijas, de la que las abre.
class CabeceraCompacta extends InheritedWidget {
  const CabeceraCompacta({super.key, required this.activo, required super.child});

  final bool activo;

  /// Si la cabecera compacta está encendida aquí. Sin [CabeceraCompacta] encima, apagada.
  static bool de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CabeceraCompacta>()?.activo ?? false;

  @override
  bool updateShouldNotify(CabeceraCompacta oldWidget) => oldWidget.activo != activo;
}
