import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/diseno/daily_alternativo.dart';
import 'daily/flujo_daily_seda.dart';
import 'daily/hecho_daily_seda.dart';
import 'daily/resultados_daily_seda.dart';

// El daily de la D, para compararlo con el de siempre. El sobre (la pantalla, su textura y el gesto
// de abrirlo) es el mismo; lo que cambia es lo que viene después: las cartas, el quiz, los
// resultados y el daily ya hecho. Se elige en Perfil → Preferencias → «Daily renovado» y se guarda.
// Solo en la D: ni la app de siempre ni las variantes A, B y C saben de esto. Mismo patrón que
// `estilo_studio_seda.dart` y `estilo_panel_seda.dart`.

/// Si el daily de la D es el renovado o el de siempre.
class EstiloDailySeda extends ChangeNotifier {
  static const String clave = 'seda.daily.renovado';

  /// Si no se ha elegido nunca: el renovado, para verlo nada más abrir.
  static const bool porDefecto = true;

  static bool? _ultimo;

  EstiloDailySeda() : _renovado = _ultimo ?? porDefecto;

  bool _renovado;
  bool get renovado => _renovado;

  bool _vivo = true;

  Future<void> cargar() async {
    if (_ultimo != null) return;
    try {
      final p = await SharedPreferences.getInstance();
      _renovado = p.getBool(clave) ?? porDefecto;
    } catch (_) {
      // Sin disco, el de por defecto.
    }
    _ultimo = _renovado;
    if (_vivo) notifyListeners();
  }

  Future<void> ponerRenovado(bool si) async {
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

/// Envuelve el daily de la D: con «Daily renovado» encendido, lo que sigue al sobre es lo de la D.
/// Va siempre en el árbol (encendido o apagado), para que al cambiarlo no se vuelva a montar el
/// sobre. Sin [EstiloDailySeda] encima, apagado.
class DailyAlternativoSeda extends StatelessWidget {
  const DailyAlternativoSeda({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final activo = context.watch<EstiloDailySeda?>()?.renovado ?? false;
    return DailyAlternativo(
      activo: activo,
      flujo: (context, asignaturas, boca) => RutaDailySeda(asignaturas: asignaturas, boca: boca),
      completado: (_) => const HechoDailySeda(),
      resultados: (_) => const ResultadosDailySeda(),
      child: child,
    );
  }
}
