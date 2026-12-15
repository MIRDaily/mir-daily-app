import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../portadas_seda.dart';
import '../tema_seda.dart';
import 'portada_versus_seda.dart';

// El Versus de la D, para compararlo con el de siempre: la pestaña, la sala de espera, la partida y
// el podio, rehechos en el lenguaje de la D. La lógica es la misma (el mismo `VersusRoomController`,
// el mismo servidor, las mismas reglas): solo cambia cómo se ve y cómo se siente. Se elige en
// Perfil → Diseño → «Versus renovado» y se guarda. Solo en la D: ni la app de siempre ni las
// variantes A, B y C saben de esto. Mismo patrón que `estilo_daily_seda.dart`.

/// Si el Versus de la D es el renovado o el de siempre.
class EstiloVersusSeda extends ChangeNotifier {
  static const String clave = 'seda.versus.renovado';

  /// Si no se ha elegido nunca: el renovado, para verlo nada más abrir.
  static const bool porDefecto = true;

  static bool? _ultimo;

  EstiloVersusSeda() : _renovado = _ultimo ?? porDefecto, _listo = _ultimo != null;

  bool _renovado;
  bool get renovado => _renovado;

  /// Ya se sabe cuál toca. Antes, la portada no se pinta, para no montar una y cambiarla por la otra
  /// a los pocos milisegundos.
  bool _listo;
  bool get listo => _listo;

  bool _vivo = true;

  Future<void> cargar() async {
    if (_listo) return;
    try {
      final p = await SharedPreferences.getInstance();
      _renovado = p.getBool(clave) ?? porDefecto;
    } catch (_) {
      // Sin disco, el de por defecto.
    }
    _ultimo = _renovado;
    _listo = true;
    if (_vivo) notifyListeners();
  }

  Future<void> ponerRenovado(bool si) async {
    _listo = true;
    if (si == _renovado) return;
    _renovado = si;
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

/// La pestaña Versus de la D según el estilo elegido. Sin [EstiloVersusSeda] encima, la de siempre.
class VersusSeda extends StatelessWidget {
  const VersusSeda({super.key});

  @override
  Widget build(BuildContext context) {
    final estilo = context.watch<EstiloVersusSeda?>();
    if (estilo == null) return const PortadaVersusSeda();
    if (!estilo.listo) return const ColoredBox(color: kFondoSeda, child: SizedBox.expand());
    return estilo.renovado ? const PortadaVersusRenovada() : const PortadaVersusSeda();
  }
}
