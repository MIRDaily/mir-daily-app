// Capturas de las ocho pantallas de dentro de Studio en la D · Seda, ya cargadas y quietas, con la
// cabecera de siempre («siempre»: la flecha sola en la barra y el título debajo) y con la compacta
// («compacta»: la flecha, el título y las acciones en la misma barra). Datos realistas
// (datos_studio.dart).
//
// No corre en la batería normal: solo con la variable CAPTURAS_CABECERA, que dice dónde dejarlas.
//
//   CAPTURAS_CABECERA=<carpeta> [HERRAMIENTAS=mazos,flashcards] flutter test test/variantes/cabecera_capturas_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'datos_studio.dart';
import 'fuentes.dart';

final String? _carpeta = Platform.environment['CAPTURAS_CABECERA'];
final List<String> _herramientas = (Platform.environment['HERRAMIENTAS'] ??
        'mazos,flashcards,simulacros,electros,mapas,resumenes,biblioteca,minijuegos')
    .split(',');

void main() {
  setUpAll(cargarFuentes);
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  for (final id in _herramientas) {
    for (final compacta in [false, true]) {
      final nombre = '${id}_${compacta ? 'compacta' : 'siempre'}';
      testWidgets('captura de $nombre', skip: _carpeta == null, (tester) async {
        final m = await montarVariantes(tester, variante: Variante.d, cabeceraCompacta: compacta);
        final previa = m.red.respuesta;
        m.red.respuesta = (req) => datosStudio(req) ?? previa?.call(req);
        await irA(tester, Variante.d, Seccion.studio);
        await bajarHasta(tester, clave('d.her.$id'), lista: listaDe(Variante.d, Seccion.studio));
        await bombear(tester, 8);
        await tester.tap(clave('d.her.$id'));
        await esperarHerramienta(tester, id);
        await bombear(tester, 30);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_carpeta/$nombre.png')));
        await cerrarArriba(tester);
        await tester.pump(const Duration(seconds: 3));
      });
    }
  }
}
