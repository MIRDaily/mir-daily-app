import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models/progreso_semana.dart';
import '../../core/models/simulacro_a_medida.dart';
import '../../core/models/tutoriales.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/daily_provider.dart';
import '../../core/providers/progress_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/responsive/content_shell.dart';
import '../../core/services/api_service.dart';
import '../../features/flashcards/flashcards_screen.dart';
import '../../features/premium/widgets/panel_section.dart';
import '../../features/profile/widgets/progress_section.dart';
import '../../features/results/results_screen.dart';
import '../../features/resumenes/resumenes_screen.dart';
import '../../features/simulacro/simulacro_a_medida_sheet.dart';
import '../../features/tutorial/tutorial_ancla.dart';
import '../comun/acciones_versus.dart';
import '../comun/ajustes.dart';
import '../comun/destinos.dart';
import '../comun/escaparate_premium.dart';
import 'armazon_hoy.dart';
import 'tema_hoy.dart';

// Las páginas de la variante C: la portada de hoy y los cuatro capítulos. Todo en tinta sobre papel;
// lo que viene del mundo sticker (el Panel, el carné, el progreso) entra con el tema de siempre.

Widget _pagina(BuildContext context, List<Widget> hijos, {Future<void> Function()? recargar}) {
  final lista = ListView(
    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
    scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
    padding: centeringGutter(context).add(const EdgeInsets.fromLTRB(0, 8, 0, 120)),
    children: hijos,
  );
  return ColoredBox(
    color: kPapel,
    child: SafeArea(
      bottom: false,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: kTinta, fontFamily: 'Lexend'),
        child: recargar == null ? lista : RefreshIndicator(color: kRojo, onRefresh: recargar, child: lista),
      ),
    ),
  );
}

class _ConTemaBase extends StatelessWidget {
  const _ConTemaBase({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(data: ControlHoy.of(context).temaBase, child: child);
}

// =============================================================================
// La portada de hoy
// =============================================================================

class PortadaDeHoy extends StatelessWidget {
  const PortadaDeHoy({super.key});

  @override
  Widget build(BuildContext context) {
    final control = ControlHoy.of(context);
    final datos = control.datos;
    return ListenableBuilder(
      listenable: datos,
      builder: (context, _) {
        final hoy = DateTime.now();
        return _pagina(context, recargar: () => datos.cargar(forzar: true), [
          FolioHoy(folio: 'Edición de hoy', onVolver: control.alDaily, icono: Icons.close_rounded),
          const SizedBox(height: 6),
          const FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('MIRDaily',
                style: TextStyle(color: kTinta, fontSize: 56, fontWeight: FontWeight.w900, letterSpacing: -3, height: 1)),
          ),
          const Filete(doble: true, margen: EdgeInsets.only(top: 8, bottom: 6)),
          Row(children: [
            Expanded(
              child: Text(fechaLarga(hoy).toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: kTinta, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
            ),
            Text('Nº ${numeroEdicion(hoy)}',
                style: const TextStyle(color: kTinta, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          ]),
          const Filete(margen: EdgeInsets.only(top: 6, bottom: 20)),
          const _Titular(),
          const SizedBox(height: 26),
          const Antetitulo('Lo que toca hoy'),
          const Filete(grosor: 1.5, margen: EdgeInsets.only(top: 8)),
          if (datos.cargando) const _Esqueleto() else const _Agenda(),
          const SizedBox(height: 30),
          const Antetitulo('En este número', color: kTinta),
          const Filete(grosor: 1.5, margen: EdgeInsets.only(top: 8)),
          for (final (i, e) in const [
            (PaginaHoy.studio, 'Studio', 'Mazos, flashcards, simulacros, electros, mapas, resúmenes, biblioteca y juegos.'),
            (PaginaHoy.versus, 'Versus', 'Compite en directo con el mismo reloj.'),
            (PaginaHoy.datos, 'Panel', 'Cómo vas: progreso, la más fallada, esfuerzo y puntos débiles.'),
            (PaginaHoy.tu, 'Perfil', 'Tu carné, tu nivel y tus ajustes.'),
          ].indexed)
            EntradaNumerada(
              key: ValueKey('c.indice.${e.$1.name}'),
              numero: '${i + 2}',
              titulo: e.$2,
              texto: e.$3,
              onTap: () => control.abrir(e.$1),
            ),
        ]);
      },
    );
  }
}

/// El titular depende del daily: si está por abrir, si está hecho o si no ha llegado.
class _Titular extends StatelessWidget {
  const _Titular();

  @override
  Widget build(BuildContext context) {
    final control = ControlHoy.of(context);
    final estado = context.watch<DailyProvider>().status;
    final racha = context.watch<ProgressProvider?>()?.progress?.currentStreak ?? 0;
    final String antetitulo;
    final String titular;
    final String entradilla;
    final Widget boton;
    switch (estado) {
      case DailyStatus.completed:
        antetitulo = 'Daily hecho';
        titular = racha > 1 ? '$racha días seguidos abriendo el sobre' : 'Sobre de hoy, abierto';
        entradilla = 'Ya están contadas tus cinco de hoy. Mañana llega otro sobre; mientras, lo de abajo es lo que más rinde.';
        boton = BotonTinta(
          key: const ValueKey('c.hoy.resultados'),
          texto: 'Ver resultados',
          icono: Icons.arrow_forward_rounded,
          onTap: () => abrirPantalla(context, const ResultsScreen()),
        );
      case DailyStatus.error:
        antetitulo = 'Sin conexión';
        titular = 'El sobre de hoy no ha llegado';
        entradilla = 'No se pudo cargar. Vuelve al daily para reintentarlo.';
        boton = BotonTinta(texto: 'Ir al daily', icono: Icons.arrow_forward_rounded, onTap: control.alDaily);
      default:
        antetitulo = 'Portada';
        titular = 'Tu sobre de hoy sigue cerrado';
        entradilla = racha > 0
            ? 'Cinco preguntas nuevas, una vez al día. Llevas $racha ${racha == 1 ? 'día' : 'días'} de racha: no la dejes caer.'
            : 'Cinco preguntas nuevas, una vez al día. Ábrelo y ya está.';
        boton = BotonTinta(
          key: const ValueKey('c.hoy.abrir'),
          texto: 'Abrir el sobre',
          icono: Icons.arrow_forward_rounded,
          onTap: control.alDaily,
        );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Antetitulo(antetitulo),
      const SizedBox(height: 8),
      Titular(titular),
      const SizedBox(height: 10),
      Entradilla(entradilla),
      const SizedBox(height: 16),
      Align(alignment: Alignment.centerLeft, child: boton),
    ]);
  }
}

class _Agenda extends StatelessWidget {
  const _Agenda();

  @override
  Widget build(BuildContext context) {
    final datos = ControlHoy.of(context).datos;
    final punto = puntoDebilDe(context.watch<ProgressProvider?>()?.data?.daily ?? const []);
    var n = 0;
    String num() => '${++n}';
    final entradas = <Widget>[
      if (datos.avisoResumenes case final a?)
        EntradaNumerada(
          key: const ValueKey('c.agenda.resumenes'),
          numero: num(),
          destacada: true,
          etiqueta: 'Resúmenes',
          titulo: a.titulo,
          texto: a.detalle,
          onTap: () => abrirPantalla(context, const ResumenesScreen()),
        ),
      if (datos.flashcardsHoy > 0)
        EntradaNumerada(
          key: const ValueKey('c.agenda.flashcards'),
          numero: num(),
          destacada: true,
          etiqueta: 'Flashcards',
          titulo: '${datos.flashcardsHoy} ${datos.flashcardsHoy == 1 ? 'tarjeta' : 'tarjetas'} para hoy',
          texto: datos.gruposConFlashcards > 1 ? 'En ${datos.gruposConFlashcards} grupos.' : null,
          onTap: () => abrirPantalla(context, const FlashcardsScreen()),
        ),
      EntradaNumerada(
        key: const ValueKey('c.agenda.amedida'),
        numero: num(),
        destacada: punto != null,
        etiqueta: punto != null ? 'Recomendado' : 'Simulacro',
        titulo: 'Simulacro a tu medida',
        texto: descripcionAMedida(punto),
        onTap: () => abrirSimulacroAMedida(context),
      ),
      EntradaNumerada(
        key: const ValueKey('c.agenda.medguess'),
        numero: num(),
        etiqueta: 'Reto del día',
        titulo: 'MedGuess',
        texto: 'Adivina el término médico de hoy.',
        onTap: () => abrirHerramienta(context, herramientaMedGuess),
      ),
    ];
    final sinRepasos = datos.avisoResumenes == null && datos.flashcardsHoy == 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (sinRepasos)
        const Padding(
          padding: EdgeInsets.only(top: 12, bottom: 2),
          child: Text('Nada pendiente en tus repasos de hoy. Lo de abajo es opcional.',
              style: TextStyle(color: kTintaSuave, fontSize: 13.5, fontStyle: FontStyle.italic)),
        ),
      ...entradas,
    ]);
  }
}

/// Mientras llega lo pendiente: líneas grises con la forma de las entradas.
class _Esqueleto extends StatefulWidget {
  const _Esqueleto();

  @override
  State<_Esqueleto> createState() => _EsqueletoState();
}

class _EsqueletoState extends State<_Esqueleto> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.45, end: 0.9).animate(_c),
        child: Column(children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 26, height: 26, color: kPapelOscuro),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(height: 10, width: 90, color: kPapelOscuro),
                    const SizedBox(height: 8),
                    Container(height: 16, color: kPapelOscuro),
                    const SizedBox(height: 6),
                    Container(height: 12, width: 200, color: kPapelOscuro),
                  ]),
                ),
              ]),
            ),
        ]),
      );
}

// =============================================================================
// Capítulo Studio
// =============================================================================

class CapituloStudio extends StatelessWidget {
  const CapituloStudio({super.key});

  @override
  Widget build(BuildContext context) {
    final control = ControlHoy.of(context);
    final punto = puntoDebilDe(context.watch<ProgressProvider?>()?.data?.daily ?? const []);
    return TutorialListo(
      id: tutorialStudio.id,
      listo: true,
      child: ListenableBuilder(
        listenable: control.datos,
        builder: (context, _) => _pagina(context, [
          FolioHoy(folio: 'Capítulo 2 · Studio', onVolver: control.volver),
          const SizedBox(height: 10),
          const Antetitulo('Studio'),
          const SizedBox(height: 6),
          const Titular('Elige qué estudiar'),
          const SizedBox(height: 10),
          const Entradilla('Sin esperar al sobre del día: repasa, ponte a prueba y consulta el temario.'),
          const SizedBox(height: 20),
          TutorialAncla(
            nombre: anclaStudioSimulacro,
            child: Recuadro(
              key: const ValueKey('c.amedida'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Antetitulo(punto != null ? 'Destacado · recomendado' : 'Destacado'),
                const SizedBox(height: 6),
                const Text('Simulacro a tu medida',
                    style: TextStyle(color: kTinta, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -0.6)),
                const SizedBox(height: 6),
                Text(descripcionAMedida(punto), style: const TextStyle(color: kTintaSuave, fontSize: 14, height: 1.45)),
                const SizedBox(height: 14),
                BotonTinta(
                  texto: 'Generar sesión',
                  icono: Icons.arrow_forward_rounded,
                  onTap: () => abrirSimulacroAMedida(context),
                ),
              ]),
            ),
          ),
          const _ProgresoMensualHoy(),
          if (control.datos.avisoResumenes case final a?)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: EntradaNumerada(
                key: const ValueKey('c.aviso.resumenes'),
                numero: '!',
                destacada: true,
                etiqueta: 'Resúmenes',
                titulo: a.titulo,
                texto: a.detalle,
                onTap: () => abrirPantalla(context, const ResumenesScreen()),
              ),
            ),
          const SizedBox(height: 26),
          const Antetitulo('Herramientas', color: kTinta),
          const Filete(grosor: 1.5, margen: EdgeInsets.only(top: 8)),
          for (final (i, h) in herramientasStudio.indexed)
            _ConAncla(
              ancla: h.ancla,
              child: EntradaNumerada(
                key: ValueKey('c.her.${h.id}'),
                numero: (i + 1).toString().padLeft(2, '0'),
                etiqueta: h.etiqueta,
                titulo: h.titulo,
                texto: h.subtitulo,
                onTap: () => abrirHerramienta(context, h),
              ),
            ),
          const SizedBox(height: 18),
          Row(children: [
            const Text('JUEGO RÁPIDO  ', style: TextStyle(color: kTintaSuave, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 2)),
            for (final h in const [herramientaGramSwipe, herramientaMedGuess])
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: GestureDetector(
                  key: ValueKey('c.her.${h.id}'),
                  onTap: () => abrirHerramienta(context, h),
                  child: Text(h.titulo,
                      style: const TextStyle(
                        color: kTinta,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        decoration: TextDecoration.underline,
                        decorationColor: kRojo,
                        decorationThickness: 2,
                      )),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}

class _ConAncla extends StatelessWidget {
  const _ConAncla({required this.ancla, required this.child});

  final String? ancla;
  final Widget child;

  @override
  Widget build(BuildContext context) => ancla == null ? child : TutorialAncla(nombre: ancla!, child: child);
}

class _ProgresoMensualHoy extends StatefulWidget {
  const _ProgresoMensualHoy();

  @override
  State<_ProgresoMensualHoy> createState() => _ProgresoMensualHoyState();
}

class _ProgresoMensualHoyState extends State<_ProgresoMensualHoy> {
  ProgresoMensual? _p;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final p = await context.read<ApiService>().getMonthlyProgress();
        if (mounted) setState(() => _p = p);
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return AnimatedSize(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: (p == null || (p.mes == 0 && p.anio == 0))
          ? const SizedBox(width: double.infinity)
          : Builder(builder: (context) {
              final t = textoProgresoMensual(p);
              return Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(t.valor, style: const TextStyle(color: kTinta, fontSize: 44, fontWeight: FontWeight.w900, letterSpacing: -2, height: 1)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Antetitulo(t.insignia == null ? 'Progreso mensual' : 'Progreso mensual · ${t.insignia}',
                          color: t.signo < 0 ? kRojo : kTinta),
                      const SizedBox(height: 2),
                      Text(t.detalle, style: const TextStyle(color: kTintaSuave, fontSize: 12.5)),
                    ]),
                  ),
                ]),
              );
            }),
    );
  }
}

// =============================================================================
// Capítulo Versus
// =============================================================================

class CapituloVersus extends StatefulWidget {
  const CapituloVersus({super.key});

  @override
  State<CapituloVersus> createState() => _CapituloVersusState();
}

class _CapituloVersusState extends State<CapituloVersus> {
  final TextEditingController _codigo = TextEditingController();

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final control = ControlHoy.of(context);
    final versus = context.watch<AccionesVersus>();
    final nav = Navigator.of(context, rootNavigator: true);
    return _pagina(context, [
      FolioHoy(folio: 'Capítulo 3 · Versus', onVolver: control.volver),
      const SizedBox(height: 10),
      const Antetitulo('Versus'),
      const SizedBox(height: 6),
      const Titular('Compite en directo'),
      const SizedBox(height: 10),
      const Entradilla('Las mismas preguntas y el mismo reloj para todos. Abre una sala y pasa el código, o entra en la de alguien.'),
      const SizedBox(height: 18),
      Align(
        alignment: Alignment.centerLeft,
        child: BotonTinta(
          key: const ValueKey('versus.crear'),
          texto: versus.creando ? 'Abriendo sala…' : 'Crear sala',
          icono: Icons.add_rounded,
          onTap: versus.ocupado ? null : () => versus.crear(nav),
        ),
      ),
      const SizedBox(height: 28),
      const Antetitulo('O únete con un código', color: kTinta),
      TextField(
        key: const ValueKey('versus.codigo'),
        controller: _codigo,
        enabled: !versus.ocupado,
        maxLength: 6,
        textCapitalization: TextCapitalization.characters,
        textInputAction: TextInputAction.go,
        inputFormatters: [_Mayusculas()],
        onSubmitted: (_) => versus.unirse(nav, _codigo.text),
        cursorColor: kRojo,
        style: const TextStyle(color: kTinta, fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: 10),
        decoration: const InputDecoration(
          counterText: '',
          hintText: 'ABC123',
          hintStyle: TextStyle(color: Color(0x33151515), letterSpacing: 10),
          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: kTinta, width: 2)),
          focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: kRojo, width: 3)),
        ),
      ),
      const SizedBox(height: 14),
      Wrap(spacing: 10, runSpacing: 10, children: [
        BotonTinta(
          key: const ValueKey('versus.entrar'),
          texto: versus.uniendo ? 'Entrando…' : 'Entrar',
          claro: true,
          icono: Icons.login_rounded,
          onTap: versus.ocupado ? null : () => versus.unirse(nav, _codigo.text),
        ),
        BotonTinta(
          key: const ValueKey('versus.escanear'),
          texto: 'Escanear QR',
          claro: true,
          icono: Icons.qr_code_scanner_rounded,
          onTap: versus.ocupado ? null : () => versus.escanear(nav),
        ),
      ]),
      if (versus.error != null)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: GestureDetector(
            onTap: versus.limpiarError,
            child: Text('— ${versus.error!}', style: const TextStyle(color: kRojo, fontWeight: FontWeight.w700, fontSize: 14)),
          ),
        ),
      const SizedBox(height: 30),
      const Antetitulo('Así se juega', color: kTinta),
      const Filete(grosor: 1.5, margen: EdgeInsets.only(top: 8, bottom: 4)),
      for (final (i, t) in const [
        'Uno abre la sala; los demás entran con el código o el QR.',
        'Todos ven la misma pregunta con el mismo reloj.',
        'Gana quien acierta más y antes. No cuenta para tus estadísticas.',
      ].indexed)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 34, child: Text('${i + 1}', style: const TextStyle(color: kRojo, fontSize: 20, fontWeight: FontWeight.w900, height: 1.1))),
            Expanded(child: Text(t, style: const TextStyle(color: kTinta, fontSize: 14.5, height: 1.45))),
          ]),
        ),
    ]);
  }
}

class _Mayusculas extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}

// =============================================================================
// Capítulo Panel (Datos)
// =============================================================================

class CapituloDatos extends StatelessWidget {
  const CapituloDatos({super.key});

  @override
  Widget build(BuildContext context) {
    final control = ControlHoy.of(context);
    final p = context.watch<ProgressProvider?>()?.progress;
    return _pagina(context, [
      FolioHoy(folio: 'Capítulo 4 · Panel', onVolver: control.volver),
      const SizedBox(height: 10),
      const Antetitulo('Panel'),
      const SizedBox(height: 6),
      const Titular('Cómo vas, en cifras'),
      const SizedBox(height: 18),
      if (p != null) ...[
        const Filete(grosor: 1.5, margen: EdgeInsets.zero),
        IntrinsicHeight(
          child: Row(children: [
            Expanded(child: _CifraGrande(valor: '${p.level}', texto: 'Nivel')),
            Container(width: 1, color: kTinta),
            Expanded(child: _CifraGrande(valor: '${p.currentStreak}', texto: 'Días de racha')),
            Container(width: 1, color: kTinta),
            Expanded(child: _CifraGrande(valor: numeroEs(p.xpTotal), texto: 'XP')),
          ]),
        ),
        const Filete(grosor: 1.5, margen: EdgeInsets.only(bottom: 8)),
      ],
      // El Panel de la web, tal cual (con el tema de siempre). Solo estadísticas.
      const _ConTemaBase(child: PanelSection()),
    ]);
  }
}

class _CifraGrande extends StatelessWidget {
  const _CifraGrande({required this.valor, required this.texto});

  final String valor;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        child: Column(children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(valor, style: const TextStyle(color: kTinta, fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1.5, height: 1)),
          ),
          const SizedBox(height: 4),
          Text(texto.toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(color: kTintaSuave, fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
        ]),
      );
}

// =============================================================================
// Capítulo Perfil (Tú)
// =============================================================================

class CapituloTu extends StatelessWidget {
  const CapituloTu({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<PerfilVivo>(
        create: (ctx) => PerfilVivo(ctx)..cargarTrasElFotograma(),
        child: const _Tu(),
      );
}

class _Tu extends StatelessWidget {
  const _Tu();

  @override
  Widget build(BuildContext context) {
    final control = ControlHoy.of(context);
    final vivo = context.watch<PerfilVivo>();
    final cifras = cifrasDe(vivo.heatmap);
    final nombre = context.watch<AuthProvider>().profile?.fullName ?? 'Tu perfil';
    final grupos = porGrupo(entradasAjustes(context));
    final musica = context.watch<SettingsProvider>().backgroundMusic;
    return _pagina(context, recargar: vivo.cargar, [
      FolioHoy(folio: 'Capítulo 5 · Perfil', onVolver: control.volver),
      const SizedBox(height: 10),
      const Antetitulo('Perfil'),
      const SizedBox(height: 6),
      Titular(nombre, tamano: 30),
      const SizedBox(height: 18),
      _ConTemaBase(child: CarneUsuario(vivo: vivo)),
      const SizedBox(height: 14),
      Text.rich(
        TextSpan(children: [
          TextSpan(text: '${cifras.racha}', style: const TextStyle(fontWeight: FontWeight.w900, color: kRojo)),
          const TextSpan(text: ' de racha  ·  '),
          TextSpan(text: '${cifras.record}', style: const TextStyle(fontWeight: FontWeight.w900)),
          const TextSpan(text: ' de récord  ·  '),
          TextSpan(text: '${cifras.dailys}', style: const TextStyle(fontWeight: FontWeight.w900)),
          const TextSpan(text: ' dailys'),
        ]),
        style: const TextStyle(color: kTinta, fontSize: 15),
      ),
      const SizedBox(height: 24),
      const _ConTemaBase(child: ProgressSection()),
      Builder(
        builder: (ctx) => GestureDetector(
          key: const ValueKey('ajuste.premium'),
          onTap: () => abrirPantalla(ctx, const EscaparatePremium(), desde: rectDe(ctx)),
          child: const Recuadro(
            rojo: false,
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Antetitulo('Premium · próximamente', color: kTintaSuave),
                  SizedBox(height: 4),
                  Text('Hazte PRO', style: TextStyle(color: kTinta, fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: -0.5)),
                  Text('Preguntas y estadísticas sin límites.', style: TextStyle(color: kTintaSuave, fontSize: 13)),
                ]),
              ),
              Icon(Icons.arrow_forward_rounded, color: kTinta),
            ]),
          ),
        ),
      ),
      for (final g in grupos.entries) ...[
        const SizedBox(height: 26),
        Antetitulo(g.key.titulo, color: kTinta),
        const Filete(grosor: 1.5, margen: EdgeInsets.only(top: 8)),
        for (final e in g.value) _FilaHoy(entrada: e),
        if (g.key == GrupoAjuste.sonido && musica)
          const Padding(padding: EdgeInsets.only(top: 12), child: VolumenMusica()),
      ],
      const SizedBox(height: 26),
      GestureDetector(
        key: const ValueKey('ajuste.cerrar_sesion'),
        onTap: () => confirmarCerrarSesion(context),
        child: const Text('Cerrar sesión',
            style: TextStyle(color: kRojo, fontWeight: FontWeight.w900, fontSize: 16, decoration: TextDecoration.underline, decorationColor: kRojo)),
      ),
    ]);
  }
}

class _FilaHoy extends StatelessWidget {
  const _FilaHoy({required this.entrada});

  final EntradaAjuste entrada;

  @override
  Widget build(BuildContext context) {
    final e = entrada;
    Widget final_;
    if (e.interruptor != null && e.alCambiar != null) {
      final_ = Switch(value: e.interruptor!, onChanged: e.alCambiar);
    } else if (e.globo > 0) {
      final_ = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        color: kRojo,
        child: Text(e.globo > 9 ? '9+' : '${e.globo}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
      );
    } else {
      final_ = const Icon(Icons.arrow_forward_rounded, color: kTinta, size: 18);
    }
    return InkWell(
      key: ValueKey('ajuste.${e.id}'),
      onTap: e.alTocar,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x33151515)))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.titulo, style: const TextStyle(color: kTinta, fontSize: 16, fontWeight: FontWeight.w700)),
              if (e.subtitulo != null) Text(e.subtitulo!, style: const TextStyle(color: kTintaSuave, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(width: 10),
          final_,
        ]),
      ),
    );
  }
}
