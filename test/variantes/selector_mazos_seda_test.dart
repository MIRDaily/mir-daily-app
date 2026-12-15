// El selector nuevo de «guardar en un mazo» (core/diseno/selector_mazos_nuevo.dart) solo lo enciende
// la D · Seda; en la A, la B y la C sigue el de siempre. Cómo se comporta lo prueba
// test/selector_mazos_nuevo_test.dart.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirdaily_app/core/diseno/selector_mazos_nuevo.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';

import 'arnes.dart';

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (call) async => null);
  });

  for (final v in Variante.values) {
    final enciende = v == Variante.d;
    testWidgets('la ${v.letra} ${enciende ? 'enciende' : 'no enciende'} el selector nuevo de mazos', (tester) async {
      await montarVariantes(tester, variante: v);
      await bombear(tester, 6);
      expect(tester.widget<SelectorMazosNuevo>(find.byType(SelectorMazosNuevo)).activo, enciende);
    });
  }
}
