import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'portadas_seda.dart';
import 'studio_pegatina_seda.dart';
import 'tema_seda.dart';

// Los dos Studio de la D, para compararlos: el liso de siempre (`PortadaStudioSeda`) y el que lleva
// un toque pegatina (`PortadaStudioPegatina`). Se cambia en Perfil → Preferencias → «Studio con
// pegatina» y se guarda en el disco. Solo existe en la D: ni la app de siempre ni las variantes A, B
// y C saben de esto.

enum EstiloStudio { liso, pegatina }

/// El estilo de Studio en uso en la D. Lo crea el armazón de la D y lo leen la portada de Studio y
/// el interruptor del Perfil.
class EstiloStudioSeda extends ChangeNotifier {
  static const String clave = 'seda.studio.estilo';

  /// Si no se ha elegido nunca: el nuevo, para verlo nada más abrir.
  static const EstiloStudio porDefecto = EstiloStudio.pegatina;

  /// Lo último leído o elegido en esta ejecución: al volver a montar el armazón (en `todas`, al
  /// cambiar de variante y volver) no hay que esperar al disco.
  static EstiloStudio? _ultimo;

  EstiloStudioSeda() : _valor = _ultimo ?? porDefecto, _listo = _ultimo != null;

  EstiloStudio _valor;
  EstiloStudio get valor => _valor;
  bool get pegatina => _valor == EstiloStudio.pegatina;

  /// Ya se sabe cuál toca (leído del disco o elegido). Antes, Studio no se pinta, para no montar uno
  /// y cambiarlo por el otro a los pocos milisegundos.
  bool _listo;
  bool get listo => _listo;

  bool _vivo = true;

  Future<void> cargar() async {
    if (_listo) return;
    try {
      final p = await SharedPreferences.getInstance();
      final guardado = p.getString(clave);
      final v = EstiloStudio.values.where((e) => e.name == guardado);
      if (v.isNotEmpty) _valor = v.first;
    } catch (_) {
      // Sin disco, el de por defecto.
    }
    _ultimo = _valor;
    _listo = true;
    if (_vivo) notifyListeners();
  }

  Future<void> cambiar(EstiloStudio v) async {
    _listo = true;
    if (v == _valor) return;
    _valor = v;
    _ultimo = v;
    if (_vivo) notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(clave, v.name);
    } catch (_) {
      // Sin disco, vale para esta sesión.
    }
  }

  Future<void> ponerPegatina(bool si) => cambiar(si ? EstiloStudio.pegatina : EstiloStudio.liso);

  @override
  void dispose() {
    _vivo = false;
    super.dispose();
  }

  /// Solo para los tests: olvida lo leído en esta ejecución.
  @visibleForTesting
  static void olvidar() => _ultimo = null;
}

/// La portada de Studio de la D según el estilo elegido. Sin [EstiloStudioSeda] encima, la de siempre.
class StudioSeda extends StatelessWidget {
  const StudioSeda({super.key});

  @override
  Widget build(BuildContext context) {
    final estilo = context.watch<EstiloStudioSeda?>();
    if (estilo == null) return const PortadaStudioSeda();
    if (!estilo.listo) return const ColoredBox(color: kFondoSeda, child: SizedBox.expand());
    return estilo.pegatina ? const PortadaStudioPegatina() : const PortadaStudioSeda();
  }
}
