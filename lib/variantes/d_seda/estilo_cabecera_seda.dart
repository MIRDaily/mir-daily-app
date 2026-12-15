import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La cabecera de las pantallas de dentro de Studio en la D (core/diseno/cabecera_compacta.dart),
// para compararla con la de siempre: la flecha sola en la barra y el título debajo, o la flecha, el
// título y las acciones juntos en la barra. Se elige en Perfil → Diseño → «Cabecera compacta» y se
// guarda en el disco. Solo en la D: ni la app de siempre ni las variantes A, B y C saben de esto.
//
// A diferencia de los otros estilos de la D (estilo_studio_seda.dart, estilo_daily_seda.dart…), que
// crea el armazón de la D, este se crea en main_variantes.dart, por encima del MaterialApp: lo que
// cambia son las herramientas, que se abren en el Navigator raíz y no ven lo que pone el armazón.

/// Si las herramientas de Studio de la D llevan la cabecera compacta o la de siempre.
class EstiloCabeceraSeda extends ChangeNotifier {
  static const String clave = 'seda.studio.cabecera_compacta';

  /// Si no se ha elegido nunca: la compacta, para verla nada más abrir.
  static const bool porDefecto = true;

  bool _compacta = porDefecto;
  bool get compacta => _compacta;

  bool _vivo = true;

  /// Lee lo elegido. Se espera antes de pintar la app, para no montar una cabecera y cambiarla por
  /// la otra al llegar el disco.
  Future<void> cargar() async {
    try {
      final p = await SharedPreferences.getInstance();
      _compacta = p.getBool(clave) ?? porDefecto;
    } catch (_) {
      // Sin disco, la de por defecto.
    }
    if (_vivo) notifyListeners();
  }

  Future<void> ponerCompacta(bool si) async {
    if (si == _compacta) return;
    _compacta = si;
    if (_vivo) notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(clave, si);
    } catch (_) {
      // Sin disco, vale para esta sesión.
    }
  }

  @override
  void dispose() {
    _vivo = false;
    super.dispose();
  }
}
