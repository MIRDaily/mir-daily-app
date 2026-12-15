import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/audio/background_music.dart';
import '../../core/models/progreso_semana.dart';
import '../../core/models/simulacro_a_medida.dart';
import '../../core/models/tutoriales.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/progress_provider.dart';
import '../../core/responsive/adaptive_modal.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/levels.dart';
import '../../features/biblioteca/widgets/studio_card_art.dart';
import '../../features/musica/musica_screen.dart';
import '../../features/premium/widgets/panel_section.dart';
import '../../features/profile/widgets/progress_section.dart';
import '../../features/progress/widgets/anillo_nivel.dart';
import '../../features/resumenes/resumenes_api.dart';
import '../../features/resumenes/resumenes_logica.dart';
import '../../features/resumenes/resumenes_screen.dart';
import '../../features/simulacro/simulacro_a_medida_sheet.dart';
import '../../features/tutorial/tutorial_ancla.dart';
import '../../shared/sticker/sticker.dart' show kInk;
import '../comun/acciones_versus.dart';
import '../comun/ajustes.dart';
import '../comun/destinos.dart';
import '../comun/escaparate_premium.dart';
import 'artes_seda.dart';
import 'estilo_cabecera_seda.dart';
import 'estilo_daily_seda.dart';
import 'estilo_panel_seda.dart';
import 'estilo_studio_seda.dart';
import 'versus/estilo_versus_seda.dart';
import 'ruta_seda.dart';
import 'tema_seda.dart';
import 'documento/arte_documento_seda.dart';
import 'documento/documento_seda.dart';
import 'perfil/carne_3d_seda.dart';

// Las portadas de la variante D. El interior de cada herramienta es el de siempre; esto son las
// puertas, con el mismo cuidado en todas: superficies blancas, una sola voz tipográfica y movimiento
// en todo lo que se toca.

/// El tema de la app (sticker), para lo que viene de él tal cual (el Panel, el carné, el progreso).
ThemeData _temaApp(BuildContext context) => Theme.of(context).copyWith(
      scaffoldBackgroundColor: const Color(0xFFFAF6F4),
    );

// =============================================================================
// Studio
// =============================================================================

class PortadaStudioSeda extends StatelessWidget {
  const PortadaStudioSeda({super.key});

  @override
  Widget build(BuildContext context) {
    return TutorialListo(
      id: tutorialStudio.id,
      listo: true,
      child: PaginaSeda(
        titulo: 'Studio',
        subtitulo: 'Elige qué estudiar.',
        // En una tablet en horizontal, a lo ancho: las ocho herramientas caben en dos filas de cuatro.
        anchoMaximo: tabletApaisadaSeda(context) ? kAnchoPaginaAnchaSeda : kAnchoPaginaSeda,
        hijos: [
          const TutorialAncla(nombre: anclaStudioSimulacro, child: _ParaTi()),
          const _ProgresoMes(),
          const _AvisoResumenes(),
          const _DelDocumento(),
          const RotuloSeda('Herramientas'),
          LayoutBuilder(builder: (context, c) {
            final columnas = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 620 ? 3 : 2);
            const hueco = 12.0;
            final ancho = (c.maxWidth - hueco * (columnas - 1)) / columnas;
            return Wrap(spacing: hueco, runSpacing: hueco, children: [
              for (final (i, h) in herramientasStudio.indexed)
                SizedBox(
                  width: ancho,
                  child: ApareceSeda(
                    orden: i,
                    child: h.ancla == null ? _Herramienta(h) : TutorialAncla(nombre: h.ancla!, child: _Herramienta(h)),
                  ),
                ),
            ]);
          }),
          const RotuloSeda('Juego rápido'),
          const Row(children: [
            Expanded(child: _JuegoRapido(herramienta: herramientaGramSwipe)),
            SizedBox(width: 12),
            Expanded(child: _JuegoRapido(herramienta: herramientaMedGuess)),
          ]),
        ],
      ),
    );
  }
}

/// «Para ti»: el simulacro a tu medida, la única pieza oscura de la portada.
class _ParaTi extends StatelessWidget {
  const _ParaTi();

  @override
  Widget build(BuildContext context) {
    final punto = puntoDebilDe(context.watch<ProgressProvider?>()?.data?.daily ?? const []);
    return Pulsable(
      key: const ValueKey('d.amedida'),
      escala: 0.975,
      onTap: () => abrirSimulacroAMedida(context),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [kAcentoSeda, kAcentoOscuroSeda],
          ),
          boxShadow: [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.4), blurRadius: 28, offset: const Offset(0, 12))],
        ),
        child: Stack(clipBehavior: Clip.none, children: [
          // Un halo del acento en la esquina, que respira despacio.
          const Positioned(right: -60, top: -70, child: HaloSeda()),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(punto != null ? 'PARA TI' : 'SIMULACRO',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: 1.6)),
            const SizedBox(height: 8),
            const Text('Simulacro a tu medida',
                style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.6)),
            const SizedBox(height: 6),
            Text(
              punto == null ? 'Se monta con tus fallos.' : '30 preguntas de ${punto.tema}.',
              maxLines: 2,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: 14, height: 1.35),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Text('Empezar', style: TextStyle(color: kAcentoProfundoSeda, fontWeight: FontWeight.w600, fontSize: 14)),
                SizedBox(width: 6),
                Icon(Icons.arrow_forward_rounded, size: 18, color: kAcentoProfundoSeda),
              ]),
            ),
          ]),
        ]),
      ),
    );
  }
}

class HaloSeda extends StatefulWidget {
  const HaloSeda({super.key});

  @override
  State<HaloSeda> createState() => _HaloState();
}

class _HaloState extends State<HaloSeda> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = Curves.easeInOutSine.transform(_c.value);
          return Transform.translate(
            offset: Offset(-14 * v, 10 * v),
            child: Transform.scale(
              scale: 0.9 + 0.25 * v,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [
                    Colors.white.withValues(alpha: 0.22 + 0.14 * v),
                    Colors.white.withValues(alpha: 0),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

class _ProgresoMes extends StatefulWidget {
  const _ProgresoMes();

  @override
  State<_ProgresoMes> createState() => _ProgresoMesState();
}

class _ProgresoMesState extends State<_ProgresoMes> {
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
      duration: const Duration(milliseconds: 420),
      curve: kCurvaSeda,
      alignment: Alignment.topCenter,
      child: (p == null || (p.mes == 0 && p.anio == 0))
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Builder(builder: (context) {
                final t = textoProgresoMensual(p);
                return SuperficieSeda(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  child: Row(children: [
                    // El número cuenta hasta su valor al aparecer.
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: p.mes.toDouble()),
                      duration: const Duration(milliseconds: 900),
                      curve: kCurvaSeda,
                      builder: (context, v, _) => Text(
                        p.mes > 0 ? '+${numeroEs(v.round())}' : '0',
                        style: const TextStyle(color: kTintaSeda, fontSize: 30, fontWeight: FontWeight.w600, letterSpacing: -1),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Este mes', style: TextStyle(color: kTintaSeda, fontSize: 14, fontWeight: FontWeight.w500)),
                        Text('${numeroEs(p.anio)} en el último año', maxLines: 1, style: const TextStyle(color: kGrisSeda, fontSize: 12)),
                      ]),
                    ),
                    if (t.insignia != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: (t.signo < 0 ? kAcentoSeda : const Color(0xFF5FA777)).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(t.insignia!,
                            style: TextStyle(
                              color: t.signo < 0 ? const Color(0xFFC56B5A) : const Color(0xFF3E8A5A),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            )),
                      ),
                  ]),
                );
              }),
            ),
    );
  }
}

class _AvisoResumenes extends StatefulWidget {
  const _AvisoResumenes();

  @override
  State<_AvisoResumenes> createState() => _AvisoResumenesState();
}

/// El aviso, corto: «4 párrafos por repasar» y «3 de repaso · 1 nuevo». Null si no hay nada.
({String titulo, String detalle})? avisoResumenesCorto(PrevisionResumenes p) {
  if (p.pendientes <= 0) return null;
  final partes = [
    if (p.repasoAhora > 0) '${numeroEs(p.repasoAhora)} de repaso',
    if (p.nuevos > 0) p.nuevos == 1 ? '1 nuevo' : '${numeroEs(p.nuevos)} nuevos',
  ];
  return (
    titulo: '${numeroEs(p.pendientes)} ${p.pendientes == 1 ? 'párrafo' : 'párrafos'} por repasar',
    detalle: partes.join(' · '),
  );
}

class _AvisoResumenesState extends State<_AvisoResumenes> {
  ({String titulo, String detalle})? _aviso;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final p = await context.read<ResumenesApi>().cargarPrevision();
        if (mounted) setState(() => _aviso = avisoResumenesCorto(p));
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = _aviso;
    return AnimatedSize(
      duration: const Duration(milliseconds: 420),
      curve: kCurvaSeda,
      alignment: Alignment.topCenter,
      child: a == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Builder(
                builder: (ctx) => Pulsable(
                  key: const ValueKey('d.aviso.resumenes'),
                  onTap: () => abrirEnSeda(ctx, const ResumenesScreen(), desde: rectDe(ctx), radio: 24),
                  child: SuperficieSeda(
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                    child: Row(children: [
                      const LatidoSeda(),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a.titulo, style: const TextStyle(color: kTintaSeda, fontSize: 14.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 1),
                          if (a.detalle.isNotEmpty) Text(a.detalle, maxLines: 1, style: const TextStyle(color: kGrisSeda, fontSize: 12.5)),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: kGrisClaroSeda),
                    ]),
                  ),
                ),
              ),
            ),
    );
  }
}

/// «Sube un documento»: un documento, y luego mapa, flashcards o resumen (documento/documento_seda.dart).
/// Solo si la IA está disponible para la cuenta.
class _DelDocumento extends StatelessWidget {
  const _DelDocumento();

  static Widget _cara() => SuperficieSeda(
        radio: 24,
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        child: Row(children: [
          Container(
            width: 72,
            height: 62,
            decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(18)),
            child: const ArteDocumentoSeda(),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Sube un documento', style: TextStyle(color: kTintaSeda, fontSize: 15.5, fontWeight: FontWeight.w600, letterSpacing: -0.2)),
              SizedBox(height: 2),
              Text('Mapa, flashcards o resumen: tú eliges.', maxLines: 2, style: TextStyle(color: kGrisSeda, fontSize: 12.5, height: 1.3)),
            ]),
          ),
          const SizedBox(width: 10),
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(gradient: kDegradadoCoral, shape: BoxShape.circle),
            child: const Icon(Icons.upload_rounded, color: Colors.white, size: 20),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => SiHayIaSeda(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Builder(
            builder: (ctx) => Pulsable(
              key: const ValueKey('d.documento'),
              onTap: () => abrirEnSeda(ctx, const DocumentoSedaScreen(), desde: rectDe(ctx), vistaPrevia: _cara(), radio: 24),
              child: _cara(),
            ),
          ),
        ),
      );
}

/// Un punto del acento que late despacio: «hay algo pendiente».
class LatidoSeda extends StatefulWidget {
  const LatidoSeda({super.key});

  @override
  State<LatidoSeda> createState() => _LatidoState();
}

class _LatidoState extends State<LatidoSeda> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 18,
        height: 18,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            return Stack(alignment: Alignment.center, children: [
              Container(
                width: 8 + 10 * t,
                height: 8 + 10 * t,
                decoration: BoxDecoration(shape: BoxShape.circle, color: kAcentoSeda.withValues(alpha: 0.35 * (1 - t))),
              ),
              Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: kAcentoSeda)),
            ]);
          },
        ),
      );
}

/// La ilustración animada de cada herramienta: las cuatro del Studio de siempre (los mazos que
/// rotan, la flashcard que se voltea, el abanico del examen y el monitor del ECG) y las cuatro nuevas
/// de la misma familia (`artes_seda.dart`).
Widget arteHerramientaSeda(String id, double lado) => switch (id) {
      'mazos' => DeckCardArt(size: lado),
      'flashcards' => FlashcardFlipArt(size: lado),
      'simulacros' => ExamSheetArt(size: lado),
      'electros' => EcgMonitorArt(size: lado),
      'mapas' => ArteMapas(size: lado),
      'resumenes' => ArteResumenes(size: lado),
      'biblioteca' => ArteBiblioteca(size: lado),
      _ => ArteMinijuegos(size: lado),
    };

/// Lo que es cada herramienta, al grano (cabe entero en la tarjeta, sin «…»).
String _breve(String id) => switch (id) {
      'mazos' => 'Repasa tus preguntas guardadas',
      'flashcards' => 'Tus tarjetas de memoria',
      'simulacros' => 'Exámenes a tu medida',
      'electros' => 'Aprende a leer el ECG',
      'mapas' => 'Tus esquemas, editables',
      'resumenes' => 'Párrafos con huecos',
      'biblioteca' => 'Tu material por temas',
      _ => 'GramSwipe y MedGuess',
    };

/// La cara de una herramienta: superficie blanca, su ilustración animada, título y una línea. Es la
/// tarjeta y también lo que crece y se funde al abrirla.
class _CaraHerramienta extends StatelessWidget {
  const _CaraHerramienta(this.h);

  final Herramienta h;

  @override
  Widget build(BuildContext context) => SuperficieSeda(
        radio: 22,
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
        child: SizedBox(
          height: 124,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 52, height: 52, child: arteHerramientaSeda(h.id, 52)),
            const Spacer(),
            Text(h.titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kTintaSeda, fontSize: 15.5, fontWeight: FontWeight.w600, letterSpacing: -0.2)),
            const SizedBox(height: 3),
            Text(_breve(h.id), maxLines: 2, style: const TextStyle(color: kGrisSeda, fontSize: 12, height: 1.3)),
          ]),
        ),
      );
}

/// Una herramienta. Al tocarla se levanta y crece hasta ser la herramienta (ver [RutaSeda]).
class _Herramienta extends StatelessWidget {
  const _Herramienta(this.h);

  final Herramienta h;

  @override
  Widget build(BuildContext context) {
    return Builder(builder: (ctx) {
      return Pulsable(
        key: ValueKey('d.her.${h.id}'),
        onTap: () => abrirEnSeda(ctx, h.pantalla(), desde: rectDe(ctx), vistaPrevia: _CaraHerramienta(h)),
        child: _CaraHerramienta(h),
      );
    });
  }
}

class _CaraJuego extends StatelessWidget {
  const _CaraJuego(this.h);

  final Herramienta h;

  @override
  Widget build(BuildContext context) => SuperficieSeda(
        radio: 20,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(children: [
          Icon(h.icono, size: 20, color: Color.lerp(h.color, kTintaSeda, 0.45)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(h.titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kTintaSeda, fontWeight: FontWeight.w600, fontSize: 14.5)),
          ),
        ]),
      );
}

class _JuegoRapido extends StatelessWidget {
  const _JuegoRapido({required this.herramienta});

  final Herramienta herramienta;

  @override
  Widget build(BuildContext context) {
    final h = herramienta;
    return Builder(builder: (ctx) {
      return Pulsable(
        key: ValueKey('d.her.${h.id}'),
        onTap: () => abrirEnSeda(ctx, h.pantalla(), desde: rectDe(ctx), vistaPrevia: _CaraJuego(h), radio: 20),
        child: _CaraJuego(h),
      );
    });
  }
}

/// Entrada escalonada y suave (sube un poco y aparece).
class ApareceSeda extends StatefulWidget {
  const ApareceSeda({super.key, required this.orden, required this.child});

  final int orden;
  final Widget child;

  @override
  State<ApareceSeda> createState() => _ApareceState();
}

class _ApareceState extends State<ApareceSeda> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 560));

  /// Un Timer y no `Future.delayed`: se cancela si la tarjeta se desmonta antes de entrar.
  Timer? _espera;

  bool _decidido = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decidido) return;
    _decidido = true;
    // Construida fuera de la vista (la tira precarga Studio): ya en su sitio, para que al deslizar
    // hasta Studio las tarjetas lleguen enteras y no a medio aparecer.
    if (!TickerMode.valuesOf(context).enabled) {
      _c.value = 1;
      return;
    }
    _espera = Timer(Duration(milliseconds: 60 + widget.orden * 40), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _espera?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    final v = CurvedAnimation(parent: _c, curve: kCurvaSeda);
    return AnimatedBuilder(
      animation: v,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _c.value,
        child: Transform.translate(offset: Offset(0, 18 * (1 - v.value)), child: child),
      ),
    );
  }
}

// =============================================================================
// Versus
// =============================================================================

class PortadaVersusSeda extends StatefulWidget {
  const PortadaVersusSeda({super.key});

  @override
  State<PortadaVersusSeda> createState() => _PortadaVersusSedaState();
}

class _PortadaVersusSedaState extends State<PortadaVersusSeda> with SingleTickerProviderStateMixin {
  final TextEditingController _codigo = TextEditingController();
  final FocusNode _foco = FocusNode();
  late final AnimationController _temblor = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));
  String? _errorVisto;

  @override
  void dispose() {
    _codigo.dispose();
    _foco.dispose();
    _temblor.dispose();
    super.dispose();
  }

  void _unirse(AccionesVersus versus, NavigatorState nav) {
    _foco.unfocus();
    versus.unirse(nav, _codigo.text);
  }

  @override
  Widget build(BuildContext context) {
    final versus = context.watch<AccionesVersus>();
    final nav = Navigator.of(context, rootNavigator: true);
    // Un error nuevo hace temblar las casillas (y vibra).
    if (versus.error != null && versus.error != _errorVisto) {
      _errorVisto = versus.error;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        HapticFeedback.heavyImpact();
        _temblor.forward(from: 0);
      });
    } else if (versus.error == null) {
      _errorVisto = null;
    }

    return PaginaSeda(
      titulo: 'Versus',
      subtitulo: 'Mismas preguntas, mismo reloj.',
      hijos: [
        SuperficieSeda(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Abre una sala', style: TextStyle(color: kTintaSeda, fontSize: 19, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            const Text('Y comparte el código.', style: TextStyle(color: kGrisSeda, fontSize: 13.5)),
            const SizedBox(height: 16),
            BotonSeda(
              key: const ValueKey('versus.crear'),
              texto: 'Crear sala',
              icono: Icons.add_rounded,
              ocupado: versus.creando,
              onTap: versus.ocupado ? null : () => versus.crear(nav),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        SuperficieSeda(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Únete con un código', style: TextStyle(color: kTintaSeda, fontSize: 19, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            const Text('Entras al escribir el sexto.', style: TextStyle(color: kGrisSeda, fontSize: 13.5)),
            const SizedBox(height: 16),
            AnimatedBuilder(
              animation: _temblor,
              builder: (context, child) {
                final t = _temblor.value;
                return Transform.translate(offset: Offset(math.sin(t * math.pi * 6) * (1 - t) * 10, 0), child: child);
              },
              child: _CasillasCodigo(
                controlador: _codigo,
                foco: _foco,
                habilitado: !versus.ocupado,
                error: versus.error != null,
                alCambiar: (_) => versus.limpiarError(),
                alCompletar: () => _unirse(versus, nav),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: kCurvaSeda,
              child: versus.error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(versus.error!, style: const TextStyle(color: Color(0xFFC9503F), fontSize: 13)),
                    ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: BotonSeda(
                  key: const ValueKey('versus.entrar'),
                  texto: 'Entrar',
                  claro: true,
                  ocupado: versus.uniendo,
                  onTap: versus.ocupado ? null : () => _unirse(versus, nav),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BotonSeda(
                  key: const ValueKey('versus.escanear'),
                  texto: 'Escanear',
                  icono: Icons.qr_code_scanner_rounded,
                  claro: true,
                  onTap: versus.ocupado ? null : () => versus.escanear(nav),
                ),
              ),
            ]),
          ]),
        ),
        const RotuloSeda('Así se juega'),
        for (final (i, t) in const [
          'Uno abre la sala; el resto entra con el código.',
          'Todos responden lo mismo a la vez.',
          'Gana quien acierta más y antes. No suma a tus estadísticas.',
        ].indexed)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${i + 1}', style: const TextStyle(color: kAcentoProfundoSeda, fontWeight: FontWeight.w600, fontSize: 15)),
              const SizedBox(width: 14),
              Expanded(child: Text(t, style: const TextStyle(color: kTintaSeda, fontSize: 14, height: 1.45))),
            ]),
          ),
      ],
    );
  }
}

class _Mayusculas extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), ''));
}

/// Seis casillas para el código. Debajo hay un campo de texto de verdad (invisible) que recibe el
/// teclado; cada carácter que entra salta en su casilla, y al sexto se entra solo.
class _CasillasCodigo extends StatelessWidget {
  const _CasillasCodigo({
    required this.controlador,
    required this.foco,
    required this.habilitado,
    required this.error,
    required this.alCambiar,
    required this.alCompletar,
  });

  final TextEditingController controlador;
  final FocusNode foco;
  final bool habilitado;
  final bool error;
  final ValueChanged<String> alCambiar;
  final VoidCallback alCompletar;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: Stack(children: [
        // El campo real, transparente, encima de todo: tocar cualquier casilla abre el teclado.
        Positioned.fill(
          child: Opacity(
            opacity: 0.01,
            child: TextField(
              key: const ValueKey('versus.codigo'),
              controller: controlador,
              focusNode: foco,
              enabled: habilitado,
              maxLength: 6,
              autocorrect: false,
              enableSuggestions: false,
              showCursor: false,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [_Mayusculas()],
              onChanged: (v) {
                HapticFeedback.selectionClick();
                alCambiar(v);
                if (v.length == 6) alCompletar();
              },
              decoration: const InputDecoration(counterText: '', border: InputBorder.none),
            ),
          ),
        ),
        IgnorePointer(
          child: ListenableBuilder(
            listenable: Listenable.merge([controlador, foco]),
            builder: (context, _) {
              final texto = controlador.text;
              return Row(children: [
                for (var i = 0; i < 6; i++) ...[
                  if (i > 0) SizedBox(width: i == 3 ? 14 : 8),
                  Expanded(child: _Casilla(caracter: i < texto.length ? texto[i] : null, activa: foco.hasFocus && i == texto.length, error: error)),
                ],
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

class _Casilla extends StatelessWidget {
  const _Casilla({required this.caracter, required this.activa, required this.error});

  final String? caracter;
  final bool activa;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final borde = error ? const Color(0xFFE0806F) : (activa ? kAcentoOscuroSeda : (caracter != null ? kAcentoSeda : kLineaSeda));
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: kCurvaSeda,
      decoration: BoxDecoration(
        color: caracter != null ? kAcentoSuaveSeda : kSuperficieSeda,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borde, width: activa ? 1.6 : 1.2),
      ),
      alignment: Alignment.center,
      child: caracter == null
          ? (activa ? const _Cursor() : const SizedBox.shrink())
          : TweenAnimationBuilder<double>(
              key: ValueKey(caracter),
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 380),
              curve: Curves.elasticOut,
              builder: (context, v, child) => Transform.scale(scale: v, child: child),
              child: Text(caracter!, style: const TextStyle(color: kTintaSeda, fontSize: 22, fontWeight: FontWeight.w600)),
            ),
    );
  }
}

class _Cursor extends StatefulWidget {
  const _Cursor();

  @override
  State<_Cursor> createState() => _CursorState();
}

class _CursorState extends State<_Cursor> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _c, child: Container(width: 2, height: 24, color: kAcentoOscuroSeda));
}

// =============================================================================
// Panel
// =============================================================================

class PortadaPanelSeda extends StatelessWidget {
  const PortadaPanelSeda({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProgressProvider?>()?.progress;
    return PaginaSeda(
      titulo: 'Panel',
      subtitulo: 'Cómo vas, en cifras.',
      hijos: [
        if (p != null)
          SuperficieSeda(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: IntrinsicHeight(
              child: Row(children: [
                Expanded(child: _Cifra(valor: p.level, texto: 'Nivel')),
                const VerticalDivider(width: 1, thickness: 0.8, color: kLineaSeda),
                Expanded(child: _Cifra(valor: p.currentStreak, texto: 'Días de racha')),
                const VerticalDivider(width: 1, thickness: 0.8, color: kLineaSeda),
                Expanded(child: _Cifra(valor: p.xpTotal, texto: 'XP')),
              ]),
            ),
          ),
        const SizedBox(height: 10),
        // El Panel de la web tal cual (progreso, la más fallada, esfuerzo, mapa de calor y puntos
        // débiles), con su tema. Se monta la primera vez que se ve esta página: antes no pide nada.
        Theme(data: _temaApp(context), child: const PanelSection()),
      ],
    );
  }
}

class _Cifra extends StatelessWidget {
  const _Cifra({required this.valor, required this.texto});

  final int valor;
  final String texto;

  @override
  Widget build(BuildContext context) => Column(children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: valor.toDouble()),
          duration: const Duration(milliseconds: 900),
          curve: kCurvaSeda,
          builder: (context, v, _) => Text(numeroEs(v.round()),
              style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: -0.8)),
        ),
        const SizedBox(height: 2),
        Text(texto, style: const TextStyle(color: kGrisSeda, fontSize: 12)),
      ]);
}

// =============================================================================
// Perfil
// =============================================================================

class PortadaPerfilSeda extends StatelessWidget {
  const PortadaPerfilSeda({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<PerfilVivo>(
        create: (ctx) => PerfilVivo(ctx)..cargarTrasElFotograma(),
        child: const _PerfilSeda(),
      );
}

/// Los ajustes, con su nombre corto.
String _tituloAjuste(EntradaAjuste e) => switch (e.id) {
      'rehacer' => 'Rehacer el perfil',
      'musica' => 'Música',
      'musica_carga' => 'Música al abrir',
      'simular' => 'Simular metas',
      _ => e.titulo,
    };

/// Y su detalle, solo cuando aporta algo (un estado o lo que hay dentro), en pocas palabras.
String? _detalleAjuste(EntradaAjuste e) => switch (e.id) {
      'datos' => 'Nombre, bio y estudios',
      'rehacer' => 'Repite el alta',
      'creditos' => 'Saldo y movimientos',
      'notificaciones' => 'Recordatorio del daily',
      'privacidad' => 'Datos y borrar cuenta',
      'tutoriales' => (e.interruptor ?? false) ? 'Activados' : 'Apagados',
      'musica' || 'musica_carga' => (e.interruptor ?? false) ? 'Activada' : 'Apagada',
      'navegacion' || 'novedades' || 'sobre' => e.subtitulo,
      _ => null,
    };

class _PerfilSeda extends StatelessWidget {
  const _PerfilSeda();

  void _hoja(BuildContext context, PerfilVivo vivo, Widget hijo) {
    showAdaptiveModal<void>(
      context: context,
      dialogMaxWidth: 520,
      backgroundColor: kFondoSeda,
      builder: (_) => ChangeNotifierProvider<PerfilVivo>.value(
        value: vivo,
        child: Theme(
          data: _temaApp(context),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 36, height: 4, decoration: BoxDecoration(color: kLineaSeda, borderRadius: BorderRadius.circular(2))),
                const SizedBox(height: 16),
                hijo,
              ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vivo = context.watch<PerfilVivo>();
    final perfil = context.watch<AuthProvider>().profile;
    final progreso = context.watch<ProgressProvider?>()?.progress;
    final cifras = cifrasDe(vivo.heatmap);
    final grupos = porGrupo(entradasAjustes(context));
    // El disco puesto, para la fila de Música (y nada más: lo demás de la música no repinta el Perfil).
    final disco = context.select<BackgroundMusic?, String?>((m) => m?.album.titulo);
    final estiloStudio = context.watch<EstiloStudioSeda?>();
    final estiloCabecera = context.watch<EstiloCabeceraSeda?>();
    final estiloPanel = context.watch<EstiloPanelSeda?>();
    final estiloDaily = context.watch<EstiloDailySeda?>();
    final estiloVersus = context.watch<EstiloVersusSeda?>();
    final usuario = perfil?.username;
    final rango = progreso == null ? null : rankForLevel(progreso.level);

    final cabecera = Center(
      child: Column(children: [
        Pulsable(
          key: const ValueKey('d.avatar'),
          onTap: () => abrirSelectorAvatar(context),
          child: AnilloNivel(
            lado: 132,
            child: ClipOval(child: SizedBox(width: 132, height: 132, child: imagenAvatar(perfil?.avatarId ?? 1))),
          ),
        ),
        const SizedBox(height: 14),
        Text(perfil?.fullName ?? 'Tu perfil',
            textAlign: TextAlign.center,
            style: const TextStyle(color: kTintaSeda, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -0.6)),
        const SizedBox(height: 2),
        Text(
          [
            if (usuario != null && usuario.isNotEmpty) '@$usuario',
            if (progreso != null && rango != null) 'Nivel ${progreso.level} · ${rango.name}',
          ].join('  ·  '),
          textAlign: TextAlign.center,
          style: const TextStyle(color: kGrisSeda, fontSize: 13.5),
        ),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: _Cifra(valor: cifras.racha, texto: 'Racha')),
          Expanded(child: _Cifra(valor: cifras.record, texto: 'Récord')),
          Expanded(child: _Cifra(valor: cifras.dailys, texto: 'Dailys')),
        ]),
      ]),
    );

    return PaginaSeda(
      titulo: 'Perfil',
      cabecera: cabecera,
      recargar: vivo.cargar,
      hijos: [
        GrupoSeda(filas: [
          FilaSeda(
            key: const ValueKey('d.carne'),
            icono: Icons.badge_outlined,
            color: const Color(0xFF7D8A96),
            titulo: 'Tu carné',
            // El carné flotante en 3D (el mismo de todos los Perfil de la D); no existe hasta tocarlo.
            onTap: () => abrirCarne3D(context, vivo),
          ),
          FilaSeda(
            key: const ValueKey('d.progreso'),
            icono: Icons.trending_up_rounded,
            color: const Color(0xFF5E9AA8),
            titulo: 'Tu progreso',
            detalle: progreso == null ? 'Nivel y desafíos' : 'Nivel ${progreso.level} · ${progreso.xpIntoLevel}/${progreso.xpForNext} XP',
            onTap: () => _hoja(context, vivo, const SingleChildScrollView(child: ProgressSection())),
          ),
          Builder(
            builder: (ctx) => FilaSeda(
              key: const ValueKey('ajuste.premium'),
              icono: Icons.workspace_premium_rounded,
              color: const Color(0xFFC9A227),
              titulo: 'Hazte PRO',
              detalle: 'Próximamente',
              onTap: () => abrirEnSeda(ctx, const EscaparatePremium(), desde: rectDe(ctx), radio: 0),
            ),
          ),
        ]),
        for (final g in grupos.entries) ...[
          RotuloSeda(g.key.titulo),
          GrupoSeda(filas: [
            for (final e in g.value) ...[
              // Solo en la D: la música se elige en el tocadiscos (el interruptor sigue en la fila).
              if (e.id == 'musica')
                Builder(
                  builder: (ctx) => FilaSeda(
                    key: const ValueKey('ajuste.musica'),
                    icono: Icons.album_rounded,
                    color: e.color,
                    titulo: _tituloAjuste(e),
                    detalle: (e.interruptor ?? false) ? (disco ?? 'Activada') : 'Apagada',
                    interruptor: e.interruptor,
                    alCambiar: e.alCambiar,
                    onTap: () => abrirEnSeda(ctx, const MusicaScreen(), desde: rectDe(ctx), radio: 0),
                  ),
                )
              else
              FilaSeda(
                key: ValueKey('ajuste.${e.id}'),
                icono: e.icono,
                color: e.color,
                titulo: _tituloAjuste(e),
                detalle: _detalleAjuste(e),
                interruptor: e.interruptor,
                alCambiar: e.alCambiar,
                globo: e.globo,
                onTap: e.alTocar,
              ),
              // Solo en la D: cuál de los dos Studio se ve (el liso o el de pegatina), para compararlos.
              if (e.id == 'navegacion' && estiloStudio != null)
                FilaSeda(
                  key: const ValueKey('ajuste.estilo_studio'),
                  icono: Icons.style_outlined,
                  color: kInk,
                  titulo: 'Studio con pegatina',
                  detalle: estiloStudio.pegatina ? 'Activado' : 'Apagado',
                  interruptor: estiloStudio.pegatina,
                  alCambiar: estiloStudio.ponerPegatina,
                  onTap: () => estiloStudio.ponerPegatina(!estiloStudio.pegatina),
                ),
              // Y la cabecera de las herramientas de Studio: la flecha sola arriba y el título debajo,
              // o la flecha, el título y las acciones juntos en la barra.
              if (e.id == 'navegacion' && estiloCabecera != null)
                FilaSeda(
                  key: const ValueKey('ajuste.estilo_cabecera'),
                  icono: Icons.vertical_align_top_rounded,
                  color: kInk,
                  titulo: 'Cabecera compacta',
                  detalle: estiloCabecera.compacta ? 'Activado' : 'Apagado',
                  interruptor: estiloCabecera.compacta,
                  alCambiar: estiloCabecera.ponerCompacta,
                  onTap: () => estiloCabecera.ponerCompacta(!estiloCabecera.compacta),
                ),
              // Y cuál de los dos Panel: el de siempre o el tablero.
              if (e.id == 'navegacion' && estiloPanel != null)
                FilaSeda(
                  key: const ValueKey('ajuste.estilo_panel'),
                  icono: Icons.space_dashboard_outlined,
                  color: const Color(0xFF2A7FA8),
                  titulo: 'Panel en tablero',
                  detalle: estiloPanel.tablero ? 'Activado' : 'Apagado',
                  interruptor: estiloPanel.tablero,
                  alCambiar: estiloPanel.ponerTablero,
                  onTap: () => estiloPanel.ponerTablero(!estiloPanel.tablero),
                ),
              // Y lo que sigue al sobre del daily: las cartas, el quiz y los resultados.
              if (e.id == 'navegacion' && estiloDaily != null)
                FilaSeda(
                  key: const ValueKey('ajuste.estilo_daily'),
                  icono: Icons.style_rounded,
                  color: kAcentoOscuroSeda,
                  titulo: 'Daily renovado',
                  detalle: estiloDaily.renovado ? 'Activado' : 'Apagado',
                  interruptor: estiloDaily.renovado,
                  alCambiar: estiloDaily.ponerRenovado,
                  onTap: () => estiloDaily.ponerRenovado(!estiloDaily.renovado),
                ),
              // Y Versus: la pestaña, la sala, la partida y el podio.
              if (e.id == 'navegacion' && estiloVersus != null)
                FilaSeda(
                  key: const ValueKey('ajuste.estilo_versus'),
                  icono: Icons.bolt_rounded,
                  color: const Color(0xFFD9A93B),
                  titulo: 'Versus renovado',
                  detalle: estiloVersus.renovado ? 'Activado' : 'Apagado',
                  interruptor: estiloVersus.renovado,
                  alCambiar: estiloVersus.ponerRenovado,
                  onTap: () => estiloVersus.ponerRenovado(!estiloVersus.renovado),
                ),
            ],
          ]),
        ],
        const SizedBox(height: 26),
        GrupoSeda(filas: [
          FilaSeda(
            key: const ValueKey('ajuste.cerrar_sesion'),
            icono: Icons.logout_rounded,
            color: Colors.red,
            titulo: 'Cerrar sesión',
            destructiva: true,
            onTap: () => confirmarCerrarSesion(context),
          ),
        ]),
      ],
    );
  }
}
