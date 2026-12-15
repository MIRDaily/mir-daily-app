// La entrada al estudio de un mazo: la baraja se mezcla, sale la carta de arriba y aterriza en la
// tarjeta de la primera pregunta. Cuándo da paso a la carta, qué hace si tarda o no hay a dónde ir.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirdaily_app/core/models/models.dart';
import 'package:mirdaily_app/core/services/api_service.dart';
import 'package:mirdaily_app/core/services/auth_service.dart';
import 'package:mirdaily_app/core/services/reportes_api.dart';
import 'package:mirdaily_app/core/theme/app_theme.dart';
import 'package:mirdaily_app/features/decks/deck_study_screen.dart';
import 'package:mirdaily_app/features/decks/widgets/deck_study_options.dart';
import 'package:mirdaily_app/shared/animaciones/entrada_mazo.dart';
import 'package:provider/provider.dart';

const _enunciado = 'Mujer de 34 años con fiebre, artralgias y eritema malar. ¿Qué anticuerpo es más específico?';

class _Api extends ApiService {
  _Api() : super(AuthService());

  /// La primera carta llega cuando se completa.
  final Completer<void> llega = Completer<void>();

  @override
  Future<String> startDeckSession(String deckId, int limit) async => 'ses-1';

  @override
  Future<DeckCard?> getNextDeckItem(String deckId, String sessionId,
      {int? subjectId, String? status, String mode = 'normal'}) async {
    await llega.future;
    return const DeckCard(
      itemId: '11',
      questionId: '4265',
      statement: _enunciado,
      options: ['Anti-ADN de doble cadena', 'Antinucleares', 'Anti-Ro', 'Factor reumatoide'],
      correctAnswer: 1,
      subject: 'Reumatología',
    );
  }

  @override
  Future<void> endDeckSession(String sessionId) async {}
}

ReportesApi _reportes() => ReportesApi(
      token: () async => 'TOKEN',
      baseUrl: 'https://api.test',
      client: MockClient((req) async => http.Response('{"reports":[]}', 200)),
    );

Widget _estudio(_Api api) => MultiProvider(
      providers: [
        Provider<ApiService>.value(value: api),
        Provider<ReportesApi>.value(value: _reportes()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const DeckStudyScreen(
          deck: Deck(
            id: 'd1',
            name: 'Reuma',
            systemGenerated: false,
            autoType: 'none',
            accuracy: 0.5,
            totalReviews: 3,
            visualState: 'clean',
            totalItems: 1,
            bannerGradient: 'blueNight',
          ),
          options: DeckStudyOptions(limit: 20),
        ),
      ),
    );

Widget _entrada({
  required bool listo,
  required ValueChanged<bool> alTerminar,
  Rect? Function()? destino,
  VoidCallback? alCancelar,
  bool quieto = false,
}) =>
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: quieto),
        child: Scaffold(
          body: EntradaMazo(
            listo: listo,
            destino: destino ?? () => const Rect.fromLTWH(20, 80, 320, 200),
            alTerminar: alTerminar,
            alCancelar: alCancelar,
            titulo: 'Barajando tu mazo',
          ),
        ),
      ),
    );

/// Avanza [ms] milisegundos a 60 fps.
Future<void> _avanza(WidgetTester tester, int ms) async {
  for (var hecho = 0; hecho < ms; hecho += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Cuánto se ve el enunciado de la carta (el producto de las opacidades por encima).
double _seVe(WidgetTester tester, Finder texto) {
  var alfa = 1.0;
  for (final o in tester.widgetList<Opacity>(find.ancestor(of: texto, matching: find.byType(Opacity)))) {
    alfa *= o.opacity;
  }
  for (final f in tester.widgetList<FadeTransition>(find.ancestor(of: texto, matching: find.byType(FadeTransition)))) {
    alfa *= f.opacity.value;
  }
  return alfa;
}

void main() {
  testWidgets('la baraja tapa el estudio y la carta aterriza en la tarjeta de la primera pregunta', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _Api();
    await tester.pumpWidget(_estudio(api));
    await _avanza(tester, 100);
    expect(find.text('Barajando tu mazo'), findsOneWidget);
    expect(find.text('Hasta 20 cartas'), findsOneWidget);

    // La carta llega enseguida, pero la baraja se mezcla una vez entera.
    api.llega.complete();
    await _avanza(tester, 700);
    expect(find.byType(EntradaMazo), findsOneWidget);
    expect(_seVe(tester, find.text(_enunciado)), 0, reason: 'su sitio se queda vacío mientras vuela');

    // 0,98 s de mezcla + 0,9 s de salida.
    await _avanza(tester, 1300);
    expect(find.byType(EntradaMazo), findsNothing);
    await _avanza(tester, 700);
    expect(_seVe(tester, find.text(_enunciado)), 1);
    expect(_seVe(tester, find.text('Antinucleares')), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('si la carta tarda, sigue barajando y a los 8 s avisa y deja volver', (tester) async {
    var avisos = 0;
    var vuelve = 0;
    await tester.pumpWidget(_entrada(listo: false, alTerminar: (_) => avisos++, alCancelar: () => vuelve++));
    await _avanza(tester, 7000);
    expect(
      tester
          .widget<AnimatedOpacity>(
            find.ancestor(of: find.text('Está tardando más de lo normal'), matching: find.byType(AnimatedOpacity)).first,
          )
          .opacity,
      0,
    );
    await _avanza(tester, 1500);
    await tester.tap(find.text('Volver'));
    expect(vuelve, 1);
    expect(avisos, 0);
  });

  testWidgets('un toque la adelanta en cuanto hay carta: vuela sin esperar a mezclar', (tester) async {
    bool? volo;
    await tester.pumpWidget(_entrada(listo: true, alTerminar: (v) => volo = v));
    await _avanza(tester, 48);
    await tester.tap(find.byType(EntradaMazo));
    await _avanza(tester, 950);
    expect(volo, isTrue);
  });

  testWidgets('sin a dónde volar (no había cartas), la carta se levanta y la entrada se funde', (tester) async {
    var avisos = 0;
    bool? volo;
    await tester.pumpWidget(_entrada(
      listo: true,
      destino: () => null,
      alTerminar: (v) {
        avisos++;
        volo = v;
      },
    ));
    await _avanza(tester, 2000);
    expect(avisos, 1);
    expect(volo, isFalse);
    await _avanza(tester, 500);
    expect(avisos, 1, reason: 'se avisa una sola vez');
  });

  testWidgets('con «reducir movimiento» no hay entrada: pasa a la carta en cuanto llega', (tester) async {
    bool? volo;
    await tester.pumpWidget(_entrada(listo: false, quieto: true, alTerminar: (v) => volo = v));
    await _avanza(tester, 3000);
    expect(volo, isNull);
    await tester.pumpWidget(_entrada(listo: true, quieto: true, alTerminar: (v) => volo = v));
    await tester.pump();
    await tester.pump();
    expect(volo, isFalse);
  });
}
