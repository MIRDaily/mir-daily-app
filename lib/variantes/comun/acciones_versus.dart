import 'package:flutter/material.dart';

import '../../core/services/api_service.dart';
import '../../features/versus/models/versus_models.dart';
import '../../features/versus/screens/versus_room_screen.dart';
import '../../features/versus/screens/versus_scan_screen.dart';
import '../../features/versus/services/versus_api.dart';

/// Lo que hace la entrada a Versus (crear sala, unirse con el código, escanear el QR), sin su
/// pantalla. Cada variante pinta su propia entrada encima de esto; la sala por dentro
/// (`VersusRoomScreen`) es la de siempre.
///
/// Es el mismo flujo que `VersusScreen`: se abre la sala y se queda dentro mientras el podio pida
/// «Otra partida» (un bucle, no recursión). Vive en el armazón común —no en la portada— porque un
/// enlace de sala (el QR de otro móvil, WhatsApp) puede llegar con la portada de Versus sin montar.
class AccionesVersus extends ChangeNotifier {
  AccionesVersus(ApiService api) : _api = VersusApi(api);

  final VersusApi _api;

  /// La sala por dentro, cuando una variante trae la suya. Null = la de siempre (`VersusRoomScreen`).
  /// Hoy solo la pone la D · Seda, y solo con «Versus renovado» encendido en su Perfil; al irse la D
  /// lo vuelve a dejar en null. Vale también para los enlaces de sala (QR, WhatsApp), que pasan por
  /// aquí aunque la portada de Versus no esté montada.
  Route<Object?> Function(String pin, VersusRoomState? inicial)? rutaSala;

  bool _creando = false;
  bool _uniendo = false;
  String? _error;
  bool _vivo = true;

  bool get creando => _creando;
  bool get uniendo => _uniendo;
  bool get ocupado => _creando || _uniendo;
  String? get error => _error;

  void limpiarError() {
    if (_error == null) return;
    _error = null;
    _avisar();
  }

  void _avisar() {
    if (_vivo) notifyListeners();
  }

  void _fallo(Object e) {
    _error = e is VersusException ? e.message : 'No hay conexión. Inténtalo de nuevo.';
    _avisar();
  }

  Future<void> _abrirSala(NavigatorState navegador, VersusRoomState estado) async {
    var actual = estado;
    while (_vivo && navegador.mounted) {
      final pin = actual.room.pin;
      final inicial = actual;
      final otra = await navegador.push<Object?>(
        rutaSala?.call(pin, inicial) ??
            MaterialPageRoute(builder: (_) => VersusRoomScreen(pin: pin, initial: inicial)),
      );
      if (otra != true || !_vivo || !navegador.mounted) return;
      actual = await _api.createRoom();
    }
  }

  Future<void> crear(NavigatorState navegador) async {
    if (ocupado) return;
    _creando = true;
    _error = null;
    _avisar();
    try {
      await _abrirSala(navegador, await _api.createRoom());
    } catch (e) {
      _fallo(e);
    } finally {
      _creando = false;
      _avisar();
    }
  }

  /// Devuelve el error de formato sin salir a la red (el código son 6 caracteres).
  Future<void> unirse(NavigatorState navegador, String codigo) async {
    if (ocupado) return;
    final pin = codigo.trim().toUpperCase();
    if (pin.length != 6) {
      _error = 'El código son 6 caracteres.';
      _avisar();
      return;
    }
    _uniendo = true;
    _error = null;
    _avisar();
    try {
      await _abrirSala(navegador, await _api.joinRoom(pin));
    } catch (e) {
      _fallo(e);
    } finally {
      _uniendo = false;
      _avisar();
    }
  }

  Future<void> escanear(NavigatorState navegador) async {
    if (ocupado) return;
    final pin = await navegador.push<String>(MaterialPageRoute(builder: (_) => const VersusScanScreen()));
    if (pin == null || !_vivo || !navegador.mounted) return;
    await unirse(navegador, pin);
  }

  @override
  void dispose() {
    _vivo = false;
    super.dispose();
  }
}
