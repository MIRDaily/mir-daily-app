// Las fuentes de verdad para las capturas (sin esto los tests pintan cajas en vez de letras):
// Lexend, que es la de la app, y los iconos de Material del propio SDK.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

bool _cargadas = false;

Future<ByteData> _leer(String ruta) async => ByteData.sublistView(await File(ruta).readAsBytes());

Future<void> cargarFuentes() async {
  if (_cargadas) return;
  _cargadas = true;
  final lexend = FontLoader('Lexend');
  for (final peso in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    lexend.addFont(_leer('assets/fonts/lexend/Lexend-$peso.ttf'));
  }
  await lexend.load();

  final raiz = Platform.environment['FLUTTER_ROOT'];
  if (raiz != null) {
    final iconos = File('$raiz/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    if (iconos.existsSync()) {
      final loader = FontLoader('MaterialIcons')..addFont(_leer(iconos.path));
      await loader.load();
    }
    final roboto = FontLoader('Roboto');
    for (final f in ['regular', 'medium', 'bold']) {
      final ff = File('$raiz/bin/cache/artifacts/material_fonts/roboto-$f.ttf');
      if (ff.existsSync()) roboto.addFont(_leer(ff.path));
    }
    await roboto.load();
    // Lo que no dice familia (los botones del tema llevan su TextStyle sin ella) en el móvil sale en
    // la del sistema; en un test sale en «FlutterTest», que son cajas. Para las capturas, Roboto.
    final porDefecto = FontLoader('FlutterTest');
    for (final f in ['regular', 'medium', 'bold']) {
      final ff = File('$raiz/bin/cache/artifacts/material_fonts/roboto-$f.ttf');
      if (ff.existsSync()) porDefecto.addFont(_leer(ff.path));
    }
    await porDefecto.load();
  }
}
