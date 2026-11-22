import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models/tutoriales.dart';
import '../../core/providers/progress_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/responsive/adaptive_grid.dart';
import '../../core/responsive/content_shell.dart';
import '../../core/theme/app_theme.dart';
import '../../features/biblioteca/widgets/a_medida_card.dart';
import '../../features/biblioteca/widgets/progreso_mensual.dart';
import '../../features/biblioteca/widgets/studio_card_art.dart';
import '../../features/premium/widgets/panel_section.dart';
import '../../features/profile/widgets/progress_section.dart';
import '../../features/resumenes/resumenes_screen.dart';
import '../../features/resumenes/widgets/prevision_resumenes.dart';
import '../../features/tutorial/tutorial_ancla.dart';
import '../../shared/sticker/sticker.dart';
import '../../shared/sticker/textures.dart';
import '../comun/acciones_versus.dart';
import '../comun/ajustes.dart';
import '../comun/destinos.dart';
import '../comun/escaparate_premium.dart';
import '../comun/secciones.dart';
import 'kit_cartera.dart';

// Las portadas de la variante A: lo que hay en cada tarjeta cuando se saca del montón. El interior de
// cada herramienta es el de siempre; esto es solo la tarjeta que lleva a ella.

const EdgeInsets _relleno = EdgeInsets.fromLTRB(0, 14, 0, 132);

Widget _lista(BuildContext context, List<Widget> hijos, {bool ancho = true, Future<void> Function()? recargar}) {
  final lista = ListView(
    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
    // Las portadas son cortas: se construyen enteras para que la mascota pueda señalar (y llevar a la
    // vista) cualquier tarjeta, también las de debajo del borde.
    scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
    padding: centeringGutter(context, wide: ancho).add(_relleno),
    children: hijos,
  );
  return ColoredBox(
    color: AppColors.background,
    child: SafeArea(
      bottom: false,
      child: recargar == null ? lista : RefreshIndicator(color: AppColors.primary, onRefresh: recargar, child: lista),
    ),
  );
}

// =============================================================================
// Studio: el fichero
// =============================================================================

class PortadaStudioCartera extends StatelessWidget {
  const PortadaStudioCartera({super.key});

  @override
  Widget build(BuildContext context) {
    return TutorialListo(
      id: tutorialStudio.id,
      listo: true,
      child: _lista(context, [
        const PestanaTarjeta(seccion: Seccion.studio),
        const TutorialAncla(nombre: anclaStudioSimulacro, child: AMedidaCard()),
        const _CreceAlLlegar(child: ProgresoMensualCard()),
        _CreceAlLlegar(child: AvisoResumenes(onAbrir: () => abrirPantalla(context, const ResumenesScreen()))),
        const SizedBox(height: 8),
        const SectionLabel('Tu fichero'),
        const SizedBox(height: 10),
        AdaptiveGrid(
          // Dos columnas en el móvil (las fichas son cartulinas, no filas); hasta cuatro en tablet.
          targetItemWidth: 160,
          maxColumns: 4,
          spacing: 12,
          runSpacing: 22,
          children: [
            for (var i = 0; i < herramientasStudio.length; i++) _FichaHerramienta(herramienta: herramientasStudio[i], orden: i),
          ],
        ),
        const SizedBox(height: 26),
        const SectionLabel('Juego rápido'),
        const Row(children: [
          Expanded(child: _FichaMini(herramienta: herramientaGramSwipe)),
          SizedBox(width: 12),
          Expanded(child: _FichaMini(herramienta: herramientaMedGuess)),
        ]),
      ]),
    );
  }
}

Widget? _arteDe(String id) => switch (id) {
      'mazos' => const DeckCardArt(),
      'flashcards' => const FlashcardFlipArt(),
      'simulacros' => const ExamSheetArt(),
      'electros' => const EcgMonitorArt(),
      _ => null,
    };

Decoration _texturaDe(String id, Color color) => switch (id) {
      'electros' => graphPaper(tint: color, step: 9),
      'mapas' => graphPaper(step: 16),
      'biblioteca' => lomosArchivador(),
      'minijuegos' => graphPaper(tint: color, step: 14),
      _ => ruledPaper(step: 20),
    };

/// Una ficha del fichero: cartulina con pestaña, como las de un archivador. Al tocarla, la
/// herramienta crece desde ella.
class _FichaHerramienta extends StatelessWidget {
  const _FichaHerramienta({required this.herramienta, required this.orden});

  final Herramienta herramienta;
  final int orden;

  @override
  Widget build(BuildContext context) {
    final h = herramienta;
    final arte = _arteDe(h.id);
    final ficha = Builder(builder: (ctx) {
      return Stack(clipBehavior: Clip.none, children: [
        StickerCard(
          key: ValueKey('a.ficha.${h.id}'),
          pressDelay: const Duration(milliseconds: 120),
          texture: _texturaDe(h.id, h.color),
          radius: 18,
          depth: 4,
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
          onTap: () => abrirHerramienta(ctx, h, desde: rectDe(ctx)),
          child: SizedBox(
            height: 132,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 48,
                height: 48,
                child: arte ??
                    Container(
                      decoration: BoxDecoration(
                        color: h.color,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: kInk, width: 2),
                        boxShadow: inkShadow(2),
                      ),
                      child: Icon(h.icono, color: Colors.white, size: 24),
                    ),
              ),
              const SizedBox(height: 10),
              Text(h.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: kInk, fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: -0.2)),
              const SizedBox(height: 3),
              Expanded(
                child: Text(
                  h.subtitulo,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: kMuted,
                    fontSize: 11.5,
                    height: 1.35,
                    backgroundColor: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ]),
          ),
        ),
        // La pestaña del archivador, asomando por encima del borde.
        Positioned(
          top: -11,
          left: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: h.color,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
              border: Border.all(color: kInk, width: 2),
            ),
            child: Text(h.etiqueta.toUpperCase(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 9, letterSpacing: 1.1)),
          ),
        ),
      ]);
    });
    final conAncla = h.ancla == null ? ficha : TutorialAncla(nombre: h.ancla!, child: ficha);
    return _EntradaEscalonada(orden: orden, child: conAncla);
  }
}

class _FichaMini extends StatelessWidget {
  const _FichaMini({required this.herramienta});

  final Herramienta herramienta;

  @override
  Widget build(BuildContext context) {
    final h = herramienta;
    return Builder(builder: (ctx) {
      return StickerCard(
        key: ValueKey('a.ficha.${h.id}'),
        depth: 3,
        radius: 16,
        pressDelay: const Duration(milliseconds: 100),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        onTap: () => abrirHerramienta(ctx, h, desde: rectDe(ctx)),
        child: Row(children: [
          Icon(h.icono, color: h.color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(h.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk, fontWeight: FontWeight.w900, fontSize: 14)),
              Text(h.etiqueta, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kMuted, fontSize: 11.5)),
            ]),
          ),
        ]),
      );
    });
  }
}

/// Las fichas entran escalonadas, como las tarjetas del Studio de siempre.
class _EntradaEscalonada extends StatefulWidget {
  const _EntradaEscalonada({required this.orden, required this.child});

  final int orden;
  final Widget child;

  @override
  State<_EntradaEscalonada> createState() => _EntradaEscalonadaState();
}

class _EntradaEscalonadaState extends State<_EntradaEscalonada> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 90 + widget.orden * 45), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    final curva = CurvedAnimation(parent: _c, curve: Curves.easeOutBack);
    return AnimatedBuilder(
      animation: curva,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _c.value,
        child: Transform.translate(
          offset: Offset(0, (1 - curva.value) * 26),
          child: Transform.rotate(angle: (1 - curva.value) * (widget.orden.isEven ? -0.04 : 0.04), child: child),
        ),
      ),
    );
  }
}

class _CreceAlLlegar extends StatelessWidget {
  const _CreceAlLlegar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 420),
        curve: kEaseOut,
        alignment: Alignment.topCenter,
        child: child,
      );
}

// =============================================================================
// Versus: el boleto
// =============================================================================

class PortadaVersusCartera extends StatefulWidget {
  const PortadaVersusCartera({super.key});

  @override
  State<PortadaVersusCartera> createState() => _PortadaVersusCarteraState();
}

class _PortadaVersusCarteraState extends State<PortadaVersusCartera> {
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
    const azul = Color(0xFF7BA7C4);
    return _lista(context, ancho: false, [
      const PestanaTarjeta(seccion: Seccion.versus),
      StickerCard(
        radius: 26,
        texture: graphPaper(tint: azul, step: 12),
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: azul,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kInk, width: 2),
                    boxShadow: inkShadow(3),
                  ),
                  child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text('Abre una sala',
                      style: TextStyle(color: kInk, fontWeight: FontWeight.w900, fontSize: 21, letterSpacing: -0.4)),
                ),
              ]),
              const SizedBox(height: 10),
              Text(
                'Las mismas preguntas y el mismo reloj para todos. Abre una sala y pasa el código, o entra en la de alguien.',
                style: TextStyle(color: kMuted, fontSize: 13, height: 1.4, backgroundColor: Colors.white.withValues(alpha: 0.6)),
              ),
              const SizedBox(height: 14),
              StickerButton(
                key: const ValueKey('versus.crear'),
                label: versus.creando ? 'Abriendo sala…' : 'Crear sala',
                icon: Icons.add_rounded,
                expand: true,
                onPressed: versus.ocupado ? null : () => versus.crear(nav),
              ),
            ]),
          ),
          const _Perforado(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('ÚNETE CON UN CÓDIGO',
                  style: TextStyle(color: kMuted, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1.6)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: InkInput(
                    key: const ValueKey('versus.codigo'),
                    controller: _codigo,
                    hint: 'ABC123',
                    maxLength: 6,
                    enabled: !versus.ocupado,
                    textInputAction: TextInputAction.go,
                    formatters: [_Mayusculas()],
                    onSubmitted: (_) => versus.unirse(nav, _codigo.text),
                  ),
                ),
                const SizedBox(width: 10),
                StickerButton(
                  key: const ValueKey('versus.entrar'),
                  label: versus.uniendo ? '…' : 'Entrar',
                  color: azul,
                  compact: true,
                  onPressed: versus.ocupado ? null : () => versus.unirse(nav, _codigo.text),
                ),
              ]),
              const SizedBox(height: 10),
              GhostButton(
                key: const ValueKey('versus.escanear'),
                label: 'Escanear el QR de una sala',
                icon: Icons.qr_code_scanner_rounded,
                expand: true,
                onPressed: versus.ocupado ? null : () => versus.escanear(nav),
              ),
            ]),
          ),
        ]),
      ),
      if (versus.error != null) ...[
        const SizedBox(height: 14),
        _AvisoError(texto: versus.error!, onCerrar: versus.limpiarError),
      ],
      const SizedBox(height: 26),
      const SectionLabel('Así se juega'),
      const _Paso(n: 1, texto: 'Uno abre la sala; los demás entran con el código o el QR.'),
      const _Paso(n: 2, texto: 'Todos ven la misma pregunta con el mismo reloj.'),
      const _Paso(n: 3, texto: 'Gana quien acierta más y antes. No cuenta para tus estadísticas.'),
    ]);
  }
}

class _Mayusculas extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}

/// La línea de corte del boleto: trazos y dos muescas a los lados.
class _Perforado extends StatelessWidget {
  const _Perforado();

  @override
  Widget build(BuildContext context) => SizedBox(height: 18, child: CustomPaint(painter: _PerforadoPainter()));
}

class _PerforadoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final trazo = Paint()
      ..color = kInk.withValues(alpha: 0.5)
      ..strokeWidth = 2;
    for (double x = 22; x < size.width - 22; x += 12) {
      canvas.drawLine(Offset(x, y), Offset(x + 6, y), trazo);
    }
    final muesca = Paint()..color = AppColors.background;
    final borde = Paint()
      ..color = kInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final cx in [0.0, size.width]) {
      canvas.drawCircle(Offset(cx, y), 10, muesca);
      canvas.drawCircle(Offset(cx, y), 10, borde);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Paso extends StatelessWidget {
  const _Paso({required this.n, required this.texto});

  final int n;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          StepBadge(n: n, active: true),
          const SizedBox(width: 12),
          Expanded(child: Text(texto, style: const TextStyle(color: kInk, fontSize: 14, height: 1.4))),
        ]),
      );
}

class _AvisoError extends StatelessWidget {
  const _AvisoError({required this.texto, required this.onCerrar});

  final String texto;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) => StickerCard(
        depth: 3,
        radius: 16,
        background: const Color(0xFFFFF1EE),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(child: Text(texto, style: const TextStyle(color: kInk, fontSize: 13.5))),
          GestureDetector(onTap: onCerrar, child: const Icon(Icons.close_rounded, color: kMuted, size: 18)),
        ]),
      );
}

// =============================================================================
// Panel: solo estadísticas
// =============================================================================

class PortadaPanelCartera extends StatelessWidget {
  const PortadaPanelCartera({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProgressProvider?>()?.progress;
    return _lista(context, [
      const PestanaTarjeta(seccion: Seccion.panel),
      if (p != null)
        Wrap(spacing: 10, runSpacing: 10, children: [
          StatChip(value: '${p.level}', label: 'nivel', color: const Color(0xFF6E8E6B)),
          StatChip(value: '${p.currentStreak}', label: p.currentStreak == 1 ? 'día de racha' : 'días de racha', color: const Color(0xFFEF8354)),
          StatChip(value: '${p.xpTotal}', label: 'XP', color: AppColors.gold),
        ]),
      const SizedBox(height: 8),
      // El Panel de la web: progreso global, la más fallada de la semana, esfuerzo, mapa de calor y
      // puntos débiles. Se monta la primera vez que se saca esta tarjeta (antes no pide nada).
      const PanelSection(),
    ]);
  }
}

// =============================================================================
// Perfil: el carné y los ajustes
// =============================================================================

class PortadaPerfilCartera extends StatelessWidget {
  const PortadaPerfilCartera({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PerfilVivo>(
      create: (ctx) => PerfilVivo(ctx)..cargarTrasElFotograma(),
      child: const _CuerpoPerfil(),
    );
  }
}

class _CuerpoPerfil extends StatelessWidget {
  const _CuerpoPerfil();

  @override
  Widget build(BuildContext context) {
    final vivo = context.watch<PerfilVivo>();
    final cifras = cifrasDe(vivo.heatmap);
    final grupos = porGrupo(entradasAjustes(context));
    final musica = context.watch<SettingsProvider>().backgroundMusic;
    return _lista(context, ancho: false, recargar: vivo.cargar, [
      const PestanaTarjeta(seccion: Seccion.perfil),
      CarneUsuario(vivo: vivo),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: _Cifra(icono: Icons.local_fire_department_rounded, color: const Color(0xFFEF8354), valor: cifras.racha, texto: 'Racha')),
        const SizedBox(width: 10),
        Expanded(child: _Cifra(icono: Icons.emoji_events_rounded, color: AppColors.gold, valor: cifras.record, texto: 'Récord')),
        const SizedBox(width: 10),
        Expanded(child: _Cifra(icono: Icons.check_circle_rounded, color: AppColors.success, valor: cifras.dailys, texto: 'Dailys')),
      ]),
      const SizedBox(height: 26),
      const ProgressSection(),
      Builder(
        builder: (ctx) => StickerCard(
          key: const ValueKey('ajuste.premium'),
          background: const Color(0xFF2D3142),
          depth: 5,
          radius: 22,
          padding: const EdgeInsets.all(16),
          onTap: () => abrirPantalla(ctx, const EscaparatePremium(), desde: rectDe(ctx)),
          child: const Row(children: [
            Icon(Icons.workspace_premium_rounded, color: AppColors.gold, size: 28),
            SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Hazte PRO', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16.5)),
                Text('Preguntas y estadísticas sin límites', style: TextStyle(color: Colors.white70, fontSize: 13)),
              ]),
            ),
            Icon(Icons.arrow_forward_rounded, color: Colors.white54),
          ]),
        ),
      ),
      for (final g in grupos.entries) ...[
        const SizedBox(height: 26),
        SectionLabel(g.key.titulo),
        StickerCard(
          depth: 4,
          radius: 22,
          child: Column(children: [
            for (var i = 0; i < g.value.length; i++) ...[
              _FilaAjuste(entrada: g.value[i]),
              if (i != g.value.length - 1) const Divider(height: 1, thickness: 0.5, indent: 62, color: Color(0xFFF0EBE8)),
            ],
          ]),
        ),
        if (g.key == GrupoAjuste.sonido && musica) ...[
          const SizedBox(height: 12),
          const StickerCard(depth: 4, radius: 22, padding: EdgeInsets.fromLTRB(18, 14, 18, 6), child: VolumenMusica()),
        ],
      ],
      const SizedBox(height: 26),
      Center(
        child: TextButton.icon(
          key: const ValueKey('ajuste.cerrar_sesion'),
          onPressed: () => confirmarCerrarSesion(context),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Cerrar sesión', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ),
      ),
    ]);
  }
}

class _Cifra extends StatelessWidget {
  const _Cifra({required this.icono, required this.color, required this.valor, required this.texto});

  final IconData icono;
  final Color color;
  final int valor;
  final String texto;

  @override
  Widget build(BuildContext context) => StickerCard(
        depth: 4,
        radius: 18,
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(children: [
          Icon(icono, color: color, size: 22),
          const SizedBox(height: 6),
          Text('$valor', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: kInk)),
          Text(texto, style: const TextStyle(fontSize: 11.5, color: kMuted)),
        ]),
      );
}

class _FilaAjuste extends StatelessWidget {
  const _FilaAjuste({required this.entrada});

  final EntradaAjuste entrada;

  @override
  Widget build(BuildContext context) {
    final e = entrada;
    Widget? final_;
    if (e.interruptor != null && e.alCambiar != null) {
      final_ = InkSwitch(value: e.interruptor!, onChanged: e.alCambiar!);
    } else if (e.globo > 0) {
      final_ = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: AppColors.error, borderRadius: BorderRadius.circular(12), border: Border.all(color: kInk, width: 1.5)),
        child: Text(e.globo > 9 ? '9+' : '${e.globo}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
      );
    }
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('ajuste.${e.id}'),
        onTap: e.alTocar,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: e.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kInk.withValues(alpha: 0.12), width: 1.5),
              ),
              child: Icon(e.icono, color: e.color, size: 21),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.titulo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: kInk)),
                if (e.subtitulo != null) ...[
                  const SizedBox(height: 2),
                  Text(e.subtitulo!, style: const TextStyle(fontSize: 12.5, color: kMuted)),
                ],
              ]),
            ),
            final_ ?? const Icon(Icons.chevron_right_rounded, size: 20, color: Color(0xFFC7C7CC)),
          ]),
        ),
      ),
    );
  }
}
