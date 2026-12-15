// Cómo se llega, CON TOQUES DE VERDAD, a cada sitio en cada variante. Lo usan los tests de destinos,
// de contratos y de capturas: si un camino del README deja de funcionar, se rompe aquí.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirdaily_app/features/quiz/screens/quiz_screen.dart';
import 'package:mirdaily_app/variantes/a_cartera/portadas_cartera.dart';
import 'package:mirdaily_app/variantes/b_orbita/portadas_orbita.dart';
import 'package:mirdaily_app/variantes/c_hoy/paginas_hoy.dart';
import 'package:mirdaily_app/variantes/comun/destinos.dart';
import 'package:mirdaily_app/variantes/comun/secciones.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/estilo_panel_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/estilo_studio_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/perfil/estilo_perfil_seda.dart';
import 'package:mirdaily_app/variantes/d_seda/versus/estilo_versus_seda.dart';

import 'arnes.dart';

Finder clave(String k) => find.byKey(ValueKey(k));

/// El widget de la portada de [s] en [v] (para comprobar que es la que se ve).
Type tipoPortada(Variante v, Seccion s) => switch ((v, s)) {
      (_, Seccion.daily) => QuizScreen,
      (Variante.a, Seccion.studio) => PortadaStudioCartera,
      (Variante.a, Seccion.versus) => PortadaVersusCartera,
      (Variante.a, Seccion.panel) => PortadaPanelCartera,
      (Variante.a, Seccion.perfil) => PortadaPerfilCartera,
      (Variante.b, Seccion.studio) => PortadaStudioOrbita,
      (Variante.b, Seccion.versus) => PortadaVersusOrbita,
      (Variante.b, Seccion.panel) => PortadaPanelOrbita,
      (Variante.b, Seccion.perfil) => PortadaPerfilOrbita,
      (Variante.c, Seccion.studio) => CapituloStudio,
      (Variante.c, Seccion.versus) => CapituloVersus,
      (Variante.c, Seccion.panel) => CapituloDatos,
      (Variante.c, Seccion.perfil) => CapituloTu,
      // La D tiene dos Studio (liso y con pegatina, se elige en Perfil): vale cualquiera de los dos.
      (Variante.d, Seccion.studio) => StudioSeda,
      // Y dos Versus (el de siempre y el renovado, se elige en Perfil): vale cualquiera.
      (Variante.d, Seccion.versus) => VersusSeda,
      // También dos Panel (el de siempre y el tablero, se elige en Perfil): vale cualquiera.
      (Variante.d, Seccion.panel) => PanelSeda,
      // Y tres Perfil (el de siempre, Retrato y Capas, se elige en el propio Perfil): vale cualquiera.
      (Variante.d, Seccion.perfil) => PerfilSeda,
    };

/// La portada visible (las demás están montadas fuera de escena).
Finder portada(Variante v, Seccion s) => find.byType(tipoPortada(v, s));

/// La lista con scroll de la portada visible.
Finder listaDe(Variante v, Seccion s) => find.descendant(of: portada(v, s), matching: find.byType(Scrollable)).first;

QuizScreen sobre(WidgetTester tester) => tester.widget<QuizScreen>(find.byKey(const ValueKey('quiz'), skipOffstage: false));

String _paginaC(Seccion s) => switch (s) {
      Seccion.studio => 'studio',
      Seccion.versus => 'versus',
      Seccion.panel => 'datos',
      Seccion.perfil => 'tu',
      Seccion.daily => '',
    };

/// Va a la sección [s] por el camino principal de [v] (el que dice el README).
Future<void> irA(WidgetTester tester, Variante v, Seccion s) async {
  switch (v) {
    case Variante.a:
      // El lomo de la tarjeta en el canto.
      await tocar(tester, clave('a.lomo.${s.name}'), veces: 12);
    case Variante.b:
      // El orbe y su satélite (Studio abre el arco de herramientas; desde ahí, «Abrir Studio»).
      await tocar(tester, clave('b.orbe'), veces: 6);
      if (s == Seccion.studio) {
        await tocar(tester, clave('b.sat.studio'), veces: 6);
        await tocar(tester, clave('b.abrir.studio'), veces: 10);
      } else {
        await tocar(tester, clave('b.sat.${s.name}'), veces: 10);
      }
    case Variante.c:
      // Al daily, el botón de la barra; al resto, por el índice de la portada de Hoy (Perfil, por el
      // avatar de la barra, que es su camino corto).
      if (clave('c.daily').evaluate().isNotEmpty) await tocar(tester, clave('c.daily'), veces: 8);
      if (s == Seccion.daily) return;
      if (s == Seccion.perfil) {
        await tocar(tester, clave('c.avatar'), veces: 8);
        return;
      }
      await tocar(tester, clave('c.hoy'), veces: 8);
      final lista = find.descendant(of: find.byType(PortadaDeHoy), matching: find.byType(Scrollable)).first;
      await bajarHasta(tester, clave('c.indice.${_paginaC(s)}'), lista: lista);
      await tocar(tester, clave('c.indice.${_paginaC(s)}'), veces: 8);
    case Variante.d:
      // Un toque en su icono de la isla.
      await tocar(tester, clave('d.tab.${s.name}'), veces: 10);
  }
}

/// Abre una herramienta por el camino principal de [v].
Future<void> abrirHerramientaEn(WidgetTester tester, Variante v, Herramienta h) async {
  switch (v) {
    case Variante.a:
      await irA(tester, v, Seccion.studio);
      await bajarHasta(tester, clave('a.ficha.${h.id}'), lista: listaDe(v, Seccion.studio));
      await tocar(tester, clave('a.ficha.${h.id}'), veces: 12);
    case Variante.b:
      if (herramientasStudio.contains(h)) {
        // Un solo gesto: orbe → Studio → herramienta, desde donde se esté.
        await tocar(tester, clave('b.orbe'), veces: 6);
        await tocar(tester, clave('b.sat.studio'), veces: 6);
        await tocar(tester, clave('b.her.${h.id}'), veces: 12);
      } else {
        await irA(tester, v, Seccion.studio);
        await bajarHasta(tester, clave('b.teja.${h.id}'), lista: listaDe(v, Seccion.studio));
        await tocar(tester, clave('b.teja.${h.id}'), veces: 12);
      }
    case Variante.c:
      await irA(tester, v, Seccion.studio);
      await bajarHasta(tester, clave('c.her.${h.id}'), lista: listaDe(v, Seccion.studio));
      await tocar(tester, clave('c.her.${h.id}'), veces: 12);
    case Variante.d:
      if (herramientasStudio.contains(h)) {
        // Atajo: pulsación larga en Studio y la herramienta, desde donde se esté.
        await tester.longPress(clave('d.tab.studio'));
        await bombear(tester, 6);
        await tocar(tester, clave('d.rapida.${h.id}'), veces: 12);
      } else {
        await irA(tester, v, Seccion.studio);
        await bajarHasta(tester, clave('d.her.${h.id}'), lista: listaDe(v, Seccion.studio));
        await tocar(tester, clave('d.her.${h.id}'), veces: 12);
      }
  }
}

/// La D también llega a las herramientas por su tarjeta en la portada de Studio.
Future<void> abrirHerramientaPorTarjetaD(WidgetTester tester, Herramienta h) async {
  await irA(tester, Variante.d, Seccion.studio);
  await bajarHasta(tester, clave('d.her.${h.id}'), lista: listaDe(Variante.d, Seccion.studio));
  await tocar(tester, clave('d.her.${h.id}'), veces: 12);
}

/// Tras tocar una tarjeta de Studio en la D: espera, en fotogramas de 16 ms, a que la herramienta
/// [id] esté montada. El Studio con pegatina enseña primero la pulsación (la tarjeta se hunde y
/// vuelve) y abre después, así que lo que mide tiempos desde que se abre la herramienta empieza aquí.
Future<void> esperarHerramienta(WidgetTester tester, String id) async {
  final herramienta = find.byType(herramientaPorId(id).pantalla().runtimeType, skipOffstage: false);
  for (var i = 0; i < 40 && herramienta.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(herramienta, findsOneWidget, reason: 'se abre $id');
}

/// Toca una fila de ajustes del Perfil de [v].
Future<void> tocarAjuste(WidgetTester tester, Variante v, String id) async {
  await irA(tester, v, Seccion.perfil);
  await bajarHasta(tester, clave('ajuste.$id'), lista: listaDe(v, Seccion.perfil));
  if (v == Variante.d) {
    // En los Perfil nuevos de la D hay accesos a la derecha: pegados arriba, caerían bajo la pastilla
    // A·B·C·D (que solo existe en la app de comparar). A media pantalla, como los tocaría el dedo.
    await Scrollable.ensureVisible(tester.element(clave('ajuste.$id')), alignment: 0.4);
    await bombear(tester, 6);
  }
  await tocar(tester, clave('ajuste.$id'), veces: 10);
}

/// Cierra lo de arriba del Navigator raíz (una herramienta o una hoja).
Future<void> cerrarArriba(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await bombear(tester, 8);
}
