import 'package:flutter/widgets.dart';

/// Interruptor del orden nuevo de las pantallas de dentro de Studio (Mazos, Flashcards,
/// Simulacros, Electros, Mapas, Resúmenes, Biblioteca, Minijuegos y lo que abren).
///
/// El orden nuevo mantiene el estilo pegatina, pero reorganiza el contenido para que sea sencillo y
/// estable:
///  - lo que se ve mientras carga ocupa el mismo sitio y tiene la misma forma que lo que llega;
///  - nada aparece encima de lo que ya se ve ni empuja lo de debajo;
///  - las entradas solo funden (sin deslizar ni escalar), una vez;
///  - sin huecos sueltos: márgenes y separaciones de una misma escala.
///
/// **Apagado es lo de siempre.** Hoy solo lo enciende la variante D · Seda, para toda su app
/// (`main_variantes.dart`), así que la app oficial y las variantes A, B y C se ven igual que antes.
/// Para llevarlo a la app oficial basta con envolver `MIRDailyApp` en `OrdenNuevo(activo: true)`
/// en `main.dart`; cuando se quede para siempre, se borran las ramas antiguas de cada pantalla.
///
/// Va por encima del `MaterialApp`: así llega también a las pantallas que se abren desde dentro
/// (un mazo, una sesión de estudio), que son rutas hermanas y no hijas de la que las abre.
class OrdenNuevo extends InheritedWidget {
  const OrdenNuevo({super.key, required this.activo, required super.child});

  final bool activo;

  /// Si el orden nuevo está encendido aquí. Sin [OrdenNuevo] encima, apagado.
  static bool de(BuildContext context) => context.dependOnInheritedWidgetOfExactType<OrdenNuevo>()?.activo ?? false;

  /// Lo mismo sin suscribirse: para `initState` y para lo que se decide una vez (cargas).
  static bool leer(BuildContext context) => context.getInheritedWidgetOfExactType<OrdenNuevo>()?.activo ?? false;

  @override
  bool updateShouldNotify(OrdenNuevo oldWidget) => oldWidget.activo != activo;
}
