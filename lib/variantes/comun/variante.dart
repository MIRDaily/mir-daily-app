import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Las tres variantes de navegación que lleva la APK.
enum Variante { a, b, c }

extension VarianteX on Variante {
  String get letra => switch (this) {
        Variante.a => 'A',
        Variante.b => 'B',
        Variante.c => 'C',
      };

  String get nombre => switch (this) {
        Variante.a => 'Cartera',
        Variante.b => 'Órbita',
        Variante.c => 'Hoy',
      };

  /// Una línea: qué la hace distinta.
  String get lema => switch (this) {
        Variante.a => 'Tarjetas de pegatina que se sacan del montón.',
        Variante.b => 'Un solo botón: arrastra desde el orbe y suelta.',
        Variante.c => 'Busca cualquier cosa o mira lo que toca hoy.',
      };
}

/// La variante en uso. Se guarda al cambiarla: la app vuelve a abrir con la última.
class VarianteActual extends ChangeNotifier {
  static const String clave = 'variantes.ultima';

  VarianteActual([this._valor = Variante.a]);

  Variante _valor;
  Variante get valor => _valor;

  /// La última usada, o la A la primera vez.
  static Future<VarianteActual> cargar() async {
    try {
      final p = await SharedPreferences.getInstance();
      final guardada = p.getString(clave);
      final v = Variante.values.where((v) => v.name == guardada);
      return VarianteActual(v.isEmpty ? Variante.a : v.first);
    } catch (_) {
      return VarianteActual();
    }
  }

  Future<void> cambiar(Variante v) async {
    if (v == _valor) return;
    _valor = v;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(clave, v.name);
    } catch (_) {
      // Sin disco, la variante vale para esta sesión.
    }
  }
}
