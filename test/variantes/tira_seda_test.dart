// Las secciones de la D forman una tira continua, como la app de siempre: se mueven juntas,
// pegadas, sin retroceder ni encogerse; con la app quieta están todas construidas, y lo que se
// construyó sin verse llega terminado.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/estilo_panel_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/estilo_studio_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/perfil/estilo_perfil_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/versus/estilo_versus_seda.dart';

import 'arnes.dart';
import 'caminos.dart';
import 'fuentes.dart';

Finder _seccion(int i) => find.byKey(ValueKey('d.pagina.$i'), skipOffstage: false);

void main() {
  // Las fuentes de verdad: con las de prueba (cuadrados, más anchos que Lexend) el botón «Escanear»
  // de Versus desborda 6 px al pasar la tira por él; en el móvil cabe.
  setUpAll(cargarFuentes);
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  testWidgets('al arrastrar, las dos secciones van pegadas y a tamaño completo', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    final pantalla = tester.getSize(find.byType(MaterialApp));
    final dedo = await tester.startGesture(const Offset(330, 300));
    for (var i = 0; i < 10; i++) {
      await dedo.moveBy(const Offset(-15, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final daily = tester.getRect(_seccion(2));
    final panel = tester.getRect(_seccion(3));
    expect(daily.size, pantalla, reason: 'ni se encoge ni se queda atrás');
    expect(panel.size, pantalla);
    expect(daily.left, lessThan(-100), reason: 'se ha movido con el dedo');
    expect(panel.left, moreOrLessEquals(daily.right, epsilon: 0.5), reason: 'pegadas: una empieza donde acaba la otra');
    await dedo.up();
    await bombear(tester, 10);
  });

  testWidgets('con la app quieta, todas las secciones están construidas (Panel incluido)', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    expect(find.byType(PerfilSeda, skipOffstage: false), findsNothing, reason: 'al abrir, solo las vecinas');
    await bombear(tester, 25);
    for (final tipo in [StudioSeda, VersusSeda, PanelSeda, PerfilSeda]) {
      expect(find.byType(tipo, skipOffstage: false), findsOneWidget, reason: '$tipo, ya lista antes de llegar');
    }
  });

  testWidgets('lo construido sin verse llega terminado: Studio, sin tarjetas a medio aparecer', (tester) async {
    await montarVariantes(tester, variante: Variante.d);
    await bombear(tester, 25);
    // Hacia Studio tocando la isla, y se mira mientras aún está llegando (a media tira): ahí era
    // donde sus tarjetas entraban a medio aparecer.
    await tester.tap(clave('d.tab.studio'));
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(portada(Variante.d, Seccion.studio), findsOneWidget);
    // Nada más llegar, ninguna tarjeta de Studio está a medio aparecer (lo que envuelve a cada una:
    // dentro, las ilustraciones tienen sus transparencias de diseño).
    for (final id in const ['mazos', 'flashcards', 'simulacros', 'electros']) {
      final envoltorios = tester.widgetList<Opacity>(
        find.ancestor(of: clave('d.her.$id'), matching: find.byType(Opacity)),
      );
      expect(envoltorios.every((o) => o.opacity == 1), isTrue, reason: '$id: ${envoltorios.map((o) => o.opacity)}');
    }
  });
}
