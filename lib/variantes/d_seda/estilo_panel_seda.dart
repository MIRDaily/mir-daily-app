import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'panel_tablero_seda.dart';
import 'portadas_seda.dart';
import 'tema_seda.dart';

// Los dos Panel de la D, para compararlos: el de siempre (`PortadaPanelSeda`: tres cifras y el Panel
// de la web tal cual) y el tablero (`PortadaPanelTablero`: lo mismo, reordenado como un dashboard).
// Se cambia en Perfil → Preferencias → «Panel en tablero» y se guarda en el disco. Solo existe en la
// D: ni la app de siempre ni las variantes A, B y C saben de esto. Mismo patrón que
// `estilo_studio_seda.dart`.

/// Si el Panel de la D es el tablero o el de siempre. Lo crea el armazón de la D y lo leen la portada
/// del Panel y el interruptor del Perfil.
class EstiloPanelSeda extends ChangeNotifier {
  static const String clave = 'seda.panel.tablero';

  /// Si no se ha elegido nunca: el tablero, para verlo nada más abrir.
  static const bool porDefecto = true;

  /// Lo último leído o elegido en esta ejecución (al volver a montar el armazón no hay que esperar
  /// al disco).
  static bool? _ultimo;

  EstiloPanelSeda() : _tablero = _ultimo ?? porDefecto, _listo = _ultimo != null;

  bool _tablero;
  bool get tablero => _tablero;

  /// Ya se sabe cuál toca. Antes, el Panel no se pinta (no se monta uno para cambiarlo enseguida).
  bool _listo;
  bool get listo => _listo;

  bool _vivo = true;

  Future<void> cargar() async {
    if (_listo) return;
    try {
      final p = await SharedPreferences.getInstance();
      _tablero = p.getBool(clave) ?? porDefecto;
    } catch (_) {
      // Sin disco, el de por defecto.
    }
    _ultimo = _tablero;
    _listo = true;
    if (_vivo) notifyListeners();
  }

  Future<void> ponerTablero(bool si) async {
    _listo = true;
    if (si == _tablero) return;
    _tablero = si;
    _ultimo = si;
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

  /// Solo para los tests: olvida lo leído en esta ejecución.
  @visibleForTesting
  static void olvidar() => _ultimo = null;
}

/// La portada del Panel de la D según lo elegido. Sin [EstiloPanelSeda] encima, la de siempre.
class PanelSeda extends StatelessWidget {
  const PanelSeda({super.key});

  @override
  Widget build(BuildContext context) {
    final estilo = context.watch<EstiloPanelSeda?>();
    if (estilo == null) return const PortadaPanelSeda();
    if (!estilo.listo) return const ColoredBox(color: kFondoSeda, child: SizedBox.expand());
    return estilo.tablero ? const PortadaPanelTablero() : const PortadaPanelSeda();
  }
}
