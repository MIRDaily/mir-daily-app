import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models/progreso_semana.dart';
import '../../core/models/simulacro_a_medida.dart';
import '../../core/models/tutoriales.dart';
import '../../core/providers/progress_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/responsive/content_shell.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../features/premium/widgets/panel_section.dart';
import '../../features/profile/widgets/progress_section.dart';
import '../../features/resumenes/resumenes_api.dart';
import '../../features/resumenes/resumenes_logica.dart';
import '../../features/resumenes/resumenes_screen.dart';
import '../../features/simulacro/simulacro_a_medida_sheet.dart';
import '../../features/tutorial/tutorial_ancla.dart';
import '../comun/acciones_versus.dart';
import '../comun/ajustes.dart';
import '../comun/destinos.dart';
import '../comun/escaparate_premium.dart';
import 'armazon_orbita.dart' show temaClaroDe;
import 'tema_orbita.dart';

// Las portadas de la variante B, de noche. Lo que viene del mundo de papel (el Panel de la web, el
// progreso, el carné) entra como una «ventana encendida» con el tema de siempre; y todo lo que abre
// una hoja la abre con el tema claro, para que las hojas de siempre se lean igual que siempre.

Widget _lista(BuildContext context, List<Widget> hijos, {Future<void> Function()? recargar}) {
  final lista = ListView(
    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
    scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
    padding: centeringGutter(context, wide: true).add(const EdgeInsets.fromLTRB(0, 22, 0, 170)),
    children: hijos,
  );
  return SafeArea(
    bottom: false,
    child: recargar == null
        ? lista
        : RefreshIndicator(color: kLuz, backgroundColor: kNocheMedia, onRefresh: recargar, child: lista),
  );
}

/// Las hojas que abre una acción se abren con el tema de siempre (ver arriba).
class _Claro extends StatelessWidget {
  const _Claro({required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => Theme(data: temaClaroDe(context), child: Builder(builder: builder));
}

// =============================================================================
// Studio: la constelación de herramientas
// =============================================================================

class PortadaStudioOrbita extends StatelessWidget {
  const PortadaStudioOrbita({super.key});

  @override
  Widget build(BuildContext context) {
    return TutorialListo(
      id: tutorialStudio.id,
      listo: true,
      child: _lista(context, [
        CabeceraOrbita(titulo: 'Studio', lema: 'Elige qué estudiar', color: colorOrbita(0)),
        const TutorialAncla(nombre: anclaStudioSimulacro, child: _AMedidaOrbita()),
        const _ProgresoMensualOrbita(),
        const _AvisoResumenesOrbita(),
        const EtiquetaOrbita('Herramientas'),
        LayoutBuilder(builder: (context, c) {
          final columnas = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 560 ? 3 : 2);
          const hueco = 12.0;
          final ancho = (c.maxWidth - hueco * (columnas - 1)) / columnas;
          return Wrap(spacing: hueco, runSpacing: hueco, children: [
            for (final h in herramientasStudio)
              SizedBox(
                width: ancho,
                child: h.ancla == null ? _Teja(herramienta: h) : TutorialAncla(nombre: h.ancla!, child: _Teja(herramienta: h)),
              ),
          ]);
        }),
        const EtiquetaOrbita('Juego rápido'),
        const Row(children: [
          Expanded(child: _Teja(herramienta: herramientaGramSwipe, compacta: true)),
          SizedBox(width: 12),
          Expanded(child: _Teja(herramienta: herramientaMedGuess, compacta: true)),
        ]),
      ]),
    );
  }
}

/// Una herramienta en la constelación. Al abrirla, la teja se transforma en la pantalla (la
/// transformación de contenedor de `animations`): la noche se funde con el papel de la herramienta.
class _Teja extends StatelessWidget {
  const _Teja({required this.herramienta, this.compacta = false});

  final Herramienta herramienta;
  final bool compacta;

  @override
  Widget build(BuildContext context) {
    final h = herramienta;
    return OpenContainer<void>(
      key: ValueKey('b.teja.${h.id}'),
      useRootNavigator: true,
      tappable: false,
      transitionType: ContainerTransitionType.fadeThrough,
      transitionDuration: const Duration(milliseconds: 420),
      closedColor: Colors.transparent,
      middleColor: kNocheMedia,
      openColor: AppColors.background,
      closedElevation: 0,
      openElevation: 0,
      closedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      openBuilder: (context, _) => h.pantalla(),
      closedBuilder: (context, abrir) => Vidrio(
        onTap: () {
          HapticFeedback.selectionClick();
          abrir();
        },
        padding: EdgeInsets.all(compacta ? 12 : 14),
        child: compacta
            ? Row(children: [
                _Luz(icono: h.icono, color: h.color, lado: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(h.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kTextoNoche, fontWeight: FontWeight.w600, fontSize: 14)),
                ),
              ])
            : SizedBox(
                height: 128,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Luz(icono: h.icono, color: h.color, lado: 40),
                  const Spacer(),
                  Text(h.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kTextoNoche, fontWeight: FontWeight.w600, fontSize: 15.5, letterSpacing: -0.2)),
                  const SizedBox(height: 3),
                  Text(h.etiqueta.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: h.color, fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 1.4)),
                  const SizedBox(height: 4),
                  Text(h.subtitulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kTextoNocheSuave, fontSize: 11, height: 1.3)),
                ]),
              ),
      ),
    );
  }
}

class _Luz extends StatelessWidget {
  const _Luz({required this.icono, required this.color, required this.lado});

  final IconData icono;
  final Color color;
  final double lado;

  @override
  Widget build(BuildContext context) => Container(
        width: lado,
        height: lado,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.16),
          border: Border.all(color: color.withValues(alpha: 0.6)),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 16, spreadRadius: -4)],
        ),
        child: Icon(icono, color: color, size: lado * 0.5),
      );
}

class _AMedidaOrbita extends StatelessWidget {
  const _AMedidaOrbita();

  @override
  Widget build(BuildContext context) {
    final punto = puntoDebilDe(context.watch<ProgressProvider?>()?.data?.daily ?? const []);
    final listo = punto != null;
    return _Claro(
      builder: (claro) => Vidrio(
        key: const ValueKey('b.amedida'),
        acento: listo ? kLuz : null,
        brillo: listo ? 0.14 : 0.08,
        onTap: () => abrirSimulacroAMedida(claro),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _Luz(icono: Icons.psychology_alt_rounded, color: kLuz, lado: 46),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Flexible(
                  child: Text('Simulacro a tu medida',
                      style: TextStyle(color: kTextoNoche, fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.2)),
                ),
                if (listo) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: kLuz, borderRadius: BorderRadius.circular(99)),
                    child: const Text('PARA TI', style: TextStyle(color: kNoche, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1)),
                  ),
                ],
              ]),
              const SizedBox(height: 4),
              Text(descripcionAMedida(punto), style: const TextStyle(color: kTextoNocheSuave, fontSize: 12.5, height: 1.4)),
            ]),
          ),
          const Padding(padding: EdgeInsets.only(top: 12), child: Icon(Icons.arrow_forward_rounded, color: kTextoNocheSuave)),
        ]),
      ),
    );
  }
}

class _ProgresoMensualOrbita extends StatefulWidget {
  const _ProgresoMensualOrbita();

  @override
  State<_ProgresoMensualOrbita> createState() => _ProgresoMensualOrbitaState();
}

class _ProgresoMensualOrbitaState extends State<_ProgresoMensualOrbita> {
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
    // Como la tarjeta de siempre: sin datos, no sale.
    final hijo = (p == null || (p.mes == 0 && p.anio == 0))
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Builder(builder: (context) {
              final t = textoProgresoMensual(p);
              final color = t.signo > 0 ? const Color(0xFF9BE58C) : (t.signo < 0 ? kLuz : kTextoNocheSuave);
              return Vidrio(
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('PROGRESO MENSUAL',
                          style: TextStyle(color: kTextoNocheSuave, fontSize: 10.5, letterSpacing: 1.6, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(t.detalle, style: const TextStyle(color: kTextoNocheSuave, fontSize: 12)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(t.valor, style: const TextStyle(color: kTextoNoche, fontSize: 26, fontWeight: FontWeight.w600)),
                    if (t.insignia != null) Text(t.insignia!, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                ]),
              );
            }),
          );
    return AnimatedSize(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic, alignment: Alignment.topCenter, child: hijo);
  }
}

class _AvisoResumenesOrbita extends StatefulWidget {
  const _AvisoResumenesOrbita();

  @override
  State<_AvisoResumenesOrbita> createState() => _AvisoResumenesOrbitaState();
}

class _AvisoResumenesOrbitaState extends State<_AvisoResumenesOrbita> {
  ({String titulo, String detalle})? _aviso;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final p = await context.read<ResumenesApi>().cargarPrevision();
        if (mounted) setState(() => _aviso = textoAviso(p));
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = _aviso;
    return AnimatedSize(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: a == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Builder(
                builder: (ctx) => Vidrio(
                  key: const ValueKey('b.aviso.resumenes'),
                  acento: kCian,
                  onTap: () => abrirPantalla(ctx, const ResumenesScreen(), desde: rectDe(ctx)),
                  child: Row(children: [
                    const _Luz(icono: Icons.text_snippet_rounded, color: kCian, lado: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(a.titulo, style: const TextStyle(color: kTextoNoche, fontWeight: FontWeight.w600, fontSize: 15)),
                        Text(a.detalle, style: const TextStyle(color: kTextoNocheSuave, fontSize: 12)),
                      ]),
                    ),
                    const Icon(Icons.arrow_forward_rounded, color: kTextoNocheSuave),
                  ]),
                ),
              ),
            ),
    );
  }
}

// =============================================================================
// Versus: la arena
// =============================================================================

class PortadaVersusOrbita extends StatefulWidget {
  const PortadaVersusOrbita({super.key});

  @override
  State<PortadaVersusOrbita> createState() => _PortadaVersusOrbitaState();
}

class _PortadaVersusOrbitaState extends State<PortadaVersusOrbita> {
  final TextEditingController _codigo = TextEditingController();

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final versus = context.watch<AccionesVersus>();
    final nav = Navigator.of(context, rootNavigator: true);
    return _lista(context, [
      CabeceraOrbita(titulo: 'Versus', lema: 'Compite en directo', color: colorOrbita(1)),
      Vidrio(
        acento: kLuz,
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Abre una sala',
              style: TextStyle(color: kTextoNoche, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -0.6)),
          const SizedBox(height: 6),
          const Text(
            'Las mismas preguntas y el mismo reloj para todos. Abre una sala y pasa el código, o entra en la de alguien.',
            style: TextStyle(color: kTextoNocheSuave, fontSize: 13, height: 1.45),
          ),
          const SizedBox(height: 16),
          _BotonLuz(
            key: const ValueKey('versus.crear'),
            texto: versus.creando ? 'Abriendo sala…' : 'Crear sala',
            icono: Icons.add_rounded,
            onTap: versus.ocupado ? null : () => versus.crear(nav),
          ),
        ]),
      ),
      const EtiquetaOrbita('O únete con un código'),
      Vidrio(
        child: Column(children: [
          TextField(
            key: const ValueKey('versus.codigo'),
            controller: _codigo,
            enabled: !versus.ocupado,
            maxLength: 6,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.go,
            inputFormatters: [_Mayusculas()],
            onSubmitted: (_) => versus.unirse(nav, _codigo.text),
            cursorColor: kLuz,
            style: const TextStyle(color: kTextoNoche, fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: 8),
            decoration: const InputDecoration(
              counterText: '',
              hintText: 'ABC123',
              hintStyle: TextStyle(color: Colors.white24, letterSpacing: 8),
              border: InputBorder.none,
            ),
          ),
          Container(height: 1, color: Colors.white12),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: _BotonLuz(
                key: const ValueKey('versus.entrar'),
                texto: versus.uniendo ? 'Entrando…' : 'Entrar',
                icono: Icons.login_rounded,
                secundario: true,
                onTap: versus.ocupado ? null : () => versus.unirse(nav, _codigo.text),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _BotonLuz(
                key: const ValueKey('versus.escanear'),
                texto: 'Escanear QR',
                icono: Icons.qr_code_scanner_rounded,
                secundario: true,
                onTap: versus.ocupado ? null : () => versus.escanear(nav),
              ),
            ),
          ]),
        ]),
      ),
      if (versus.error != null) ...[
        const SizedBox(height: 12),
        Vidrio(
          acento: const Color(0xFFFF6B6B),
          onTap: versus.limpiarError,
          child: Row(children: [
            const Icon(Icons.error_outline_rounded, color: Color(0xFFFF8A8A)),
            const SizedBox(width: 10),
            Expanded(child: Text(versus.error!, style: const TextStyle(color: kTextoNoche, fontSize: 13.5))),
          ]),
        ),
      ],
      const EtiquetaOrbita('Así se juega'),
      for (final (i, t) in const [
        'Uno abre la sala; los demás entran con el código o el QR.',
        'Todos ven la misma pregunta con el mismo reloj.',
        'Gana quien acierta más y antes. No cuenta para tus estadísticas.',
      ].indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: colorOrbita(i + 1))),
              child: Text('${i + 1}', style: TextStyle(color: colorOrbita(i + 1), fontSize: 12, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(t, style: const TextStyle(color: kTextoNoche, fontSize: 13.5, height: 1.4))),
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

class _BotonLuz extends StatelessWidget {
  const _BotonLuz({super.key, required this.texto, required this.icono, required this.onTap, this.secundario = false});

  final String texto;
  final IconData icono;
  final VoidCallback? onTap;
  final bool secundario;

  @override
  Widget build(BuildContext context) {
    final activo = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: activo ? 1 : 0.5,
        duration: const Duration(milliseconds: 150),
        child: Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: secundario ? null : const LinearGradient(colors: [Color(0xFFFFB199), kLuz, Color(0xFFE5677F)]),
            color: secundario ? Colors.white.withValues(alpha: 0.08) : null,
            border: Border.all(color: secundario ? Colors.white24 : Colors.white38),
            boxShadow: secundario ? null : [BoxShadow(color: kLuz.withValues(alpha: 0.45), blurRadius: 22, spreadRadius: -4)],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icono, color: secundario ? kTextoNoche : kNoche, size: 20),
            const SizedBox(width: 8),
            Text(texto,
                style: TextStyle(color: secundario ? kTextoNoche : kNoche, fontWeight: FontWeight.w700, fontSize: 15)),
          ]),
        ),
      ),
    );
  }
}

// =============================================================================
// Panel: la ventana encendida
// =============================================================================

class PortadaPanelOrbita extends StatelessWidget {
  const PortadaPanelOrbita({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProgressProvider?>()?.progress;
    return _lista(context, [
      CabeceraOrbita(titulo: 'Panel', lema: 'Cómo vas', color: colorOrbita(3)),
      if (p != null) ...[
        Row(children: [
          Expanded(child: _Cifra(valor: '${p.level}', texto: 'Nivel', color: colorOrbita(3))),
          const SizedBox(width: 10),
          Expanded(child: _Cifra(valor: '${p.currentStreak}', texto: 'Días de racha', color: colorOrbita(1))),
          const SizedBox(width: 10),
          Expanded(child: _Cifra(valor: numeroEs(p.xpTotal), texto: 'XP', color: kCian)),
        ]),
        const SizedBox(height: 16),
      ],
      // El Panel de la web (progreso global, la más fallada, esfuerzo, mapa de calor y puntos
      // débiles), tal cual. Se monta la primera vez que se ve esta sección: antes no pide nada.
      VentanaClara(temaClaro: temaClaroDe(context), child: const PanelSection()),
    ]);
  }
}

class _Cifra extends StatelessWidget {
  const _Cifra({required this.valor, required this.texto, required this.color});

  final String valor;
  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => Vidrio(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        child: Column(children: [
          Text(valor,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w600, shadows: [Shadow(color: color, blurRadius: 14)])),
          const SizedBox(height: 2),
          Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kTextoNocheSuave, fontSize: 11)),
        ]),
      );
}

// =============================================================================
// Perfil
// =============================================================================

class PortadaPerfilOrbita extends StatelessWidget {
  const PortadaPerfilOrbita({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<PerfilVivo>(
        create: (ctx) => PerfilVivo(ctx)..cargarTrasElFotograma(),
        child: const _PerfilOrbita(),
      );
}

class _PerfilOrbita extends StatelessWidget {
  const _PerfilOrbita();

  @override
  Widget build(BuildContext context) {
    final vivo = context.watch<PerfilVivo>();
    final cifras = cifrasDe(vivo.heatmap);
    final musica = context.watch<SettingsProvider>().backgroundMusic;
    final claro = temaClaroDe(context);
    return _lista(context, recargar: vivo.cargar, [
      CabeceraOrbita(titulo: 'Perfil', lema: 'Tu carné y tus ajustes', color: colorOrbita(4)),
      // El carné de siempre, flotando en la noche con su luz.
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [BoxShadow(color: colorOrbita(4).withValues(alpha: 0.35), blurRadius: 40, spreadRadius: -8)],
        ),
        child: Theme(data: claro, child: CarneUsuario(vivo: vivo)),
      ),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: _Cifra(valor: '${cifras.racha}', texto: 'Racha', color: colorOrbita(1))),
        const SizedBox(width: 10),
        Expanded(child: _Cifra(valor: '${cifras.record}', texto: 'Récord', color: const Color(0xFFFFD36E))),
        const SizedBox(width: 10),
        Expanded(child: _Cifra(valor: '${cifras.dailys}', texto: 'Dailys', color: colorOrbita(3))),
      ]),
      const SizedBox(height: 16),
      VentanaClara(temaClaro: claro, padding: const EdgeInsets.fromLTRB(16, 18, 16, 0), child: const ProgressSection()),
      const SizedBox(height: 16),
      Builder(
        builder: (ctx) => Vidrio(
          key: const ValueKey('ajuste.premium'),
          acento: const Color(0xFFFFD36E),
          onTap: () => abrirPantalla(ctx, const EscaparatePremium(), desde: rectDe(ctx)),
          child: const Row(children: [
            _Luz(icono: Icons.workspace_premium_rounded, color: Color(0xFFFFD36E), lado: 42),
            SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Hazte PRO', style: TextStyle(color: kTextoNoche, fontWeight: FontWeight.w600, fontSize: 16)),
                Text('Preguntas y estadísticas sin límites', style: TextStyle(color: kTextoNocheSuave, fontSize: 12.5)),
              ]),
            ),
            Icon(Icons.arrow_forward_rounded, color: kTextoNocheSuave),
          ]),
        ),
      ),
      // Las acciones se crean con el tema claro: así las hojas que abren son las de siempre.
      Theme(
        data: claro,
        child: Builder(builder: (ctxClaro) {
          final grupos = porGrupo(entradasAjustes(ctxClaro));
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final g in grupos.entries) ...[
              EtiquetaOrbita(g.key.titulo),
              Vidrio(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (var i = 0; i < g.value.length; i++) ...[
                    _FilaOrbita(entrada: g.value[i]),
                    if (i != g.value.length - 1) Container(height: 1, margin: const EdgeInsets.only(left: 60), color: Colors.white10),
                  ],
                ]),
              ),
              if (g.key == GrupoAjuste.sonido && musica) ...[
                const SizedBox(height: 10),
                const Vidrio(padding: EdgeInsets.fromLTRB(18, 14, 18, 6), child: VolumenMusica(claro: false)),
              ],
            ],
            const SizedBox(height: 22),
            Center(
              child: TextButton.icon(
                key: const ValueKey('ajuste.cerrar_sesion'),
                onPressed: () => confirmarCerrarSesion(ctxClaro),
                style: TextButton.styleFrom(foregroundColor: kLuz),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Cerrar sesión', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
          ]);
        }),
      ),
    ]);
  }
}

class _FilaOrbita extends StatelessWidget {
  const _FilaOrbita({required this.entrada});

  final EntradaAjuste entrada;

  @override
  Widget build(BuildContext context) {
    final e = entrada;
    Widget? final_;
    if (e.interruptor != null && e.alCambiar != null) {
      final_ = Switch(
        value: e.interruptor!,
        onChanged: e.alCambiar,
        activeThumbColor: Colors.white,
        activeTrackColor: kLuz,
        inactiveThumbColor: kTextoNocheSuave,
        inactiveTrackColor: Colors.white12,
      );
    } else if (e.globo > 0) {
      final_ = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: kLuz, borderRadius: BorderRadius.circular(12)),
        child: Text(e.globo > 9 ? '9+' : '${e.globo}', style: const TextStyle(color: kNoche, fontWeight: FontWeight.w900, fontSize: 12)),
      );
    }
    return InkWell(
      key: ValueKey('ajuste.${e.id}'),
      onTap: e.alTocar,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(children: [
          _Luz(icono: e.icono, color: Color.lerp(e.color, Colors.white, 0.25)!, lado: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.titulo, style: const TextStyle(color: kTextoNoche, fontSize: 14.5, fontWeight: FontWeight.w500)),
              if (e.subtitulo != null) Text(e.subtitulo!, style: const TextStyle(color: kTextoNocheSuave, fontSize: 12)),
            ]),
          ),
          final_ ?? const Icon(Icons.chevron_right_rounded, color: Colors.white38),
        ]),
      ),
    );
  }
}
