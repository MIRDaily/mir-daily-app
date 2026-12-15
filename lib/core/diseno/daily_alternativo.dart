import 'package:flutter/widgets.dart';

/// Lo que sigue al sobre del daily, cuando una variante lo cambia.
///
/// El sobre (su pantalla, su textura y el gesto de abrirlo: rasgar, apretar o retorcer) es siempre
/// el de [QuizScreen]. Con un [DailyAlternativo] activo encima, al abrirse el sobre NO salen las
/// cartas de Flame: el sobre se va como siempre y [flujo] da la ruta que lo continúa (las cartas,
/// el quiz y los resultados de la variante), con la boca del sobre en pantalla para que las cartas
/// salgan de ahí. Además, [completado] pinta el daily ya hecho y [resultados] es la página de «Ver
/// resultados».
///
/// **Sin él, o con [activo] apagado, es lo de siempre.** Hoy solo lo pone la variante D · Seda, y
/// solo si en su Perfil está encendido «Daily renovado». Va siempre en el árbol (encendido o no),
/// para que al cambiarlo no se vuelva a montar el sobre.
class DailyAlternativo extends InheritedWidget {
  const DailyAlternativo({
    super.key,
    required this.activo,
    required this.flujo,
    required this.completado,
    required this.resultados,
    required super.child,
  });

  final bool activo;

  /// La ruta que sigue al sobre: recibe las asignaturas de las cartas y dónde estaba la boca del
  /// sobre en pantalla (o null si no se sabe).
  final Route<void> Function(BuildContext context, List<String> asignaturas, Rect? boca) flujo;

  /// El daily ya hecho, en lugar de «¡Daily completado!».
  final WidgetBuilder completado;

  /// La página de resultados, en lugar de `ResultsScreen`.
  final WidgetBuilder resultados;

  /// El que manda aquí, si está activo. Sin ninguno encima, o apagado, null.
  static DailyAlternativo? de(BuildContext context) {
    final d = context.dependOnInheritedWidgetOfExactType<DailyAlternativo>();
    return (d?.activo ?? false) ? d : null;
  }

  /// Lo mismo sin suscribirse (para lo que se decide una vez, fuera de `build`).
  static DailyAlternativo? leer(BuildContext context) {
    final d = context.getInheritedWidgetOfExactType<DailyAlternativo>();
    return (d?.activo ?? false) ? d : null;
  }

  @override
  bool updateShouldNotify(DailyAlternativo oldWidget) => oldWidget.activo != activo;
}
