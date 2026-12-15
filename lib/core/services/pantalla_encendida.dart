import 'package:flutter/services.dart';

/// Que la pantalla no se apague sola (canal en `MainActivity.kt`). Lo usa el modo examen: en 4 h 30 se está más de
/// una vez leyendo un caso sin tocar el móvil.
///
/// Si el canal no está (otra plataforma, o un APK anterior), no pasa nada: la pantalla se apaga como siempre.
class PantallaEncendida {
  PantallaEncendida._();

  static const _canal = MethodChannel('com.mirdaily.app/pantalla');

  static Future<void> poner(bool encendida) async {
    try {
      await _canal.invokeMethod<void>('encendida', encendida);
    } on MissingPluginException {
      // Sin canal no hay nada que hacer.
    } on PlatformException {
      // Ídem.
    }
  }
}
