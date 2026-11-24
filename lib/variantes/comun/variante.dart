import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Las tres variantes de navegación que lleva la APK.
enum Variante { a, b, c, d }

extension VarianteX on Variante {
  String get letra => switch (this) {
        Variante.a => 'A',
        Variante.b => 'B',
        Variante.c => 'C',
        Variante.d => 'D',
      };

  String get nombre => switch (this) {
        Variante.a => 'Cartera',
        Variante.b => 'Órbita',
        Variante.c => 'Hoy',
        Variante.d => 'Seda',
      };

  /// Una línea: qué la hace distinta.
  String get lema => switch (this) {
        Variante.a => 'Tarjetas de pegatina que se sacan del montón.',
        Variante.b => 'Un solo botón: arrastra desde el orbe y suelta.',
        Variante.c => 'Busca cualquier cosa o mira lo que toca hoy.',
        Variante.d => 'Lo de siempre, pulido: una isla que se desliza y responde.',
      };
}

/// La variante que fija el sabor de Android con el que se compiló la APK (`--flavor`), o null en
/// la APK que las lleva todas (`todas`). Así cada variante puede instalarse como su propia app.
Variante? varianteDeSabor(String? sabor) => switch (sabor) {
      'cartera' => Variante.a,
      'orbita' => Variante.b,
      'hoy' => Variante.c,
      'seda' => Variante.d,
      _ => null,
    };

/// La variante en uso. Se guarda al cambiarla: la app vuelve a abrir con la última.
class VarianteActual extends ChangeNotifier {
  static const String clave = 'variantes.ultima';

  VarianteActual([this._valor = Variante.a, this.fija = false]);

  Variante _valor;
  Variante get valor => _valor;

  /// `true` en las apps de una sola variante: no se puede cambiar (ni hay pastilla).
  final bool fija;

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
    if (fija || v == _valor) return;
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
