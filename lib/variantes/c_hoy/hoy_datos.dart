import 'package:flutter/foundation.dart';

import '../../core/services/api_service.dart';
import '../../features/resumenes/resumenes_api.dart';
import '../../features/resumenes/resumenes_logica.dart';

/// Lo pendiente de hoy que no está en los providers: los resúmenes que tocan (la misma previsión y
/// el mismo texto que el aviso de Studio) y las flashcards para hoy. Todo de producción, sin
/// inventar nada: si una petición falla, esa línea simplemente no sale.
///
/// Se pide la primera vez que se abre «Hoy» o la paleta, no al arrancar la app.
class HoyDatos extends ChangeNotifier {
  HoyDatos({required this.api, required this.resumenes});

  final ApiService api;
  final ResumenesApi resumenes;

  bool _pedido = false;
  bool cargando = false;
  ({String titulo, String detalle})? avisoResumenes;
  int flashcardsHoy = 0;
  int gruposConFlashcards = 0;
  bool _vivo = true;

  /// La primera vez (o al tirar para recargar con [forzar]).
  Future<void> cargar({bool forzar = false}) async {
    if (_pedido && !forzar) return;
    _pedido = true;
    cargando = true;
    _avisar();
    await Future.wait([_resumenes(), _flashcards()]);
    cargando = false;
    _avisar();
  }

  Future<void> _resumenes() async {
    try {
      avisoResumenes = textoAviso(await resumenes.cargarPrevision());
    } catch (_) {
      avisoResumenes = null;
    }
  }

  Future<void> _flashcards() async {
    try {
      final grupos = await api.getFlashDecks();
      flashcardsHoy = grupos.fold<int>(0, (n, g) => n + g.dueCards);
      gruposConFlashcards = grupos.where((g) => g.dueCards > 0).length;
    } catch (_) {
      flashcardsHoy = 0;
      gruposConFlashcards = 0;
    }
  }

  void _avisar() {
    if (_vivo) notifyListeners();
  }

  @override
  void dispose() {
    _vivo = false;
    super.dispose();
  }
}
