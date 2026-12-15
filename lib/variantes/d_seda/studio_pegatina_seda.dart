import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models/progreso_semana.dart';
import '../../core/models/simulacro_a_medida.dart';
import '../../core/models/tutoriales.dart';
import '../../core/providers/progress_provider.dart';
import '../../core/services/api_service.dart';
import '../../features/resumenes/resumenes_api.dart';
import '../../features/resumenes/resumenes_screen.dart';
import '../../features/simulacro/simulacro_a_medida_sheet.dart';
import '../../features/tutorial/tutorial_ancla.dart';
import '../../shared/sticker/sticker.dart';
import '../../shared/sticker/textures.dart';
import '../comun/destinos.dart';
import 'documento/arte_documento_seda.dart';
import 'documento/documento_seda.dart';
import 'portadas_seda.dart';
import 'ruta_seda.dart';
import 'tema_seda.dart';

// Studio de la D con un toque pegatina. Es la misma portada que `PortadaStudioSeda` (mismas piezas,
// mismo orden, mismas animaciones: el halo que respira, el punto que late, las cifras que cuentan,
// las ilustraciones en bucle, la entrada escalonada y la herramienta que crece desde su tarjeta),
// pero las tarjetas son pegatinas: trazo de tinta fino, sombra dura corta y la textura de cada
// herramienta asomando arriba. Al pulsar, la tarjeta se hunde contra su sombra, vuelve con muelle y
// solo entonces se abre lo que sea (ver [_Pegatina]).
//
// Las dos conviven: se elige en Perfil → Preferencias → «Studio con pegatina» (estilo_studio_seda.dart).
//
// Reglas de esta portada, para que todo case:
//  - pegatina (trazo + sombra dura) = se pulsa. Lo que solo informa (la cifra del mes) va plano
//    sobre el papel, y dentro de una tarjeta solo «Empezar» tiene pinta de botón;
//  - un solo trazo (1,5) en todo, y una sola sombra (3) en lo que se pulsa;
//  - la sombra forma parte de la tarjeta (ocupa su sitio), así que los bordes de todas las caras
//    quedan alineados y no se recorta nada al aparecer;
//  - una sola escala de texto ([_Texto]): cifra 28, destacado 22, título 15, detalle 12,5 y
//    etiqueta 10,5;
//  - cada texto en una línea, sin «…»: si no cabe, se encoge un pelo (en móviles estrechos);
//  - las tarjetas hermanas tienen la misma anatomía, así que sus textos caen a la misma altura.

/// El trazo de tinta de las pegatinas de Studio (el kit lleva 2: aquí es un toque).
const double _trazo = 1.5;

/// La sombra dura de todas las pegatinas de Studio (el kit lleva 5).
const double _hondo = 3;

/// Gris de los detalles: el del kit, un punto más oscuro para que se lea bien sobre blanco.
const Color _gris = Color(0xFF66727E);

/// La escala de texto de la portada.
abstract final class _Texto {
  static const TextStyle destacado = TextStyle(
    color: kInk,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.15,
  );
  static const TextStyle titulo = TextStyle(
    color: kInk,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    height: 1.25,
  );
  static const TextStyle detalle = TextStyle(color: _gris, fontSize: 12.5, height: 1.3);
  static const TextStyle cifra = TextStyle(
    color: kAcentoProfundoSeda,
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    height: 1.1,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const TextStyle etiqueta = TextStyle(
    color: kInk,
    fontSize: 10.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
    height: 1.2,
  );
  static const TextStyle rotulo = TextStyle(color: _gris, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5);
}

// =============================================================================
// La portada
// =============================================================================

class PortadaStudioPegatina extends StatelessWidget {
  const PortadaStudioPegatina({super.key});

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
          const _Rotulo('Herramientas'),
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
          const _Rotulo('Juego rápido'),
          const Row(children: [
            Expanded(child: _JuegoRapido(herramienta: herramientaGramSwipe, detalle: 'Antibióticos')),
            SizedBox(width: 12),
            Expanded(child: _JuegoRapido(herramienta: herramientaMedGuess, detalle: 'Reto del día')),
          ]),
        ],
      ),
    );
  }
}

// =============================================================================
// Piezas de pegatina
// =============================================================================

/// La cara de una pegatina: trazo de tinta, relleno opaco (o el degradado coral) y, detrás del
/// contenido, lo que lleve de fondo (la textura, el halo), recortado por dentro del trazo. No lleva
/// sombra: la sombra es de [_Pegatina], que la deja quieta mientras la cara se hunde.
class _Cara extends StatelessWidget {
  const _Cara({
    required this.child,
    this.radio = 20,
    this.degradado,
    this.fondo,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final double radio;
  final Gradient? degradado;
  final Widget? fondo;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: degradado == null ? Colors.white : null,
          gradient: degradado,
          borderRadius: BorderRadius.circular(radio),
          border: Border.all(color: kInk, width: _trazo),
        ),
        child: Stack(fit: StackFit.passthrough, children: [
          if (fondo != null)
            // Recortado contra el radio INTERIOR: con el exterior se comería la curva del trazo.
            Positioned.fill(
              child: ClipRRect(borderRadius: BorderRadius.circular(radio - _trazo), child: fondo),
            ),
          Padding(padding: padding, child: child),
        ]),
      );
}

/// Una pegatina que se pulsa: su cara y, debajo a la derecha, la sombra dura. La sombra ocupa su
/// sitio (la pegatina mide la cara más [_hondo]), así que nada se sale de su hueco.
///
/// En Studio, borde de tinta y sombra dura quieren decir «esto se pulsa»: los datos (la cifra del
/// mes) van planos sobre el papel, sin pegatina.
///
/// La pulsación se ve SIEMPRE antes de que se abra nada:
///  1. al apoyar el dedo, la cara se hunde contra su sombra, encoge un pelo y se oscurece un toque;
///  2. al soltar, si fue un toque rápido (dentro de una lista el «abajo» llega a la vez que el
///     «arriba»), termina de hundirse; ya del todo hundida, aguanta un instante ([_aguante]);
///  3. vuelve con un muelle y, cuando ya casi está en su sitio, sale lo que abre (la herramienta
///     crece desde la cara ya posada, el simulacro sube su hoja).
/// Un segundo toque mientras tanto no abre nada dos veces.
class _Pegatina extends StatefulWidget {
  const _Pegatina({super.key, required this.cara, required this.alTocar, this.radio = 20});

  final Widget cara;

  /// Recibe el rectángulo de la cara en pantalla, para que lo que se abra crezca desde ella.
  final void Function(Rect? desde) alTocar;
  final double radio;

  @override
  State<_Pegatina> createState() => _PegatinaState();
}

class _PegatinaState extends State<_Pegatina> with SingleTickerProviderStateMixin {
  /// 0 = en su sitio, 1 = hundida contra la sombra.
  late final AnimationController _c = AnimationController.unbounded(vsync: this);
  static const SpringDescription _muelle = SpringDescription(mass: 1, stiffness: 520, damping: 22);

  /// Lo que aguanta del todo hundida antes de volver. Un tiempo fijo, y no «lo que falte desde que
  /// se apoyó el dedo»: medirlo con la hora real lo hacía depender de lo cargado que fuera el móvil.
  static const Duration _aguante = Duration(milliseconds: 50);

  /// Al volver, se abre cuando la cara ya ha recorrido casi todo el camino de vuelta.
  static const double _casiArriba = 0.1;

  final GlobalKey _cara = GlobalKey();
  bool _abriendo = false;

  void _hundir() {
    if (_abriendo) return;
    _c.animateTo(1, duration: const Duration(milliseconds: 90), curve: Curves.easeOut);
  }

  void _soltar() => _c.animateWith(SpringSimulation(_muelle, _c.value, 0, 0));

  void _cancelar() {
    if (!_abriendo) _soltar();
  }

  Future<void> _tocar() async {
    if (_abriendo) return;
    _abriendo = true;
    HapticFeedback.selectionClick();
    try {
      if (!MediaQuery.disableAnimationsOf(context)) {
        await _pulsar();
        // Se abre FUERA del fotograma, como un toque. El muelle avisa desde dentro de uno, y una ruta
        // que arranca a mitad de fotograma empieza a contar el tiempo desde él: el fotograma caro que
        // monta la herramienta se le comería el principio de la animación (el «salto al abrir» que
        // `RutaSeda` evita con su reloj, que cuenta con un primer tic a cero).
        await Future<void>.delayed(Duration.zero);
      }
    } on TickerCanceled {
      // Se ha desmontado a medio pulso: no queda nada que abrir.
    }
    if (!mounted) return;
    _abriendo = false;
    final ctx = _cara.currentContext;
    widget.alTocar(ctx != null && ctx.mounted ? rectDe(ctx) : null);
  }

  /// Hundirse del todo, aguantar lo justo para que se vea y volver hasta casi arriba.
  Future<void> _pulsar() async {
    if (_c.value < 0.98) {
      final ms = (90 * (1 - _c.value)).round().clamp(40, 90);
      await _c.animateTo(1, duration: Duration(milliseconds: ms), curve: Curves.easeOut).orCancel;
    }
    await Future<void>.delayed(_aguante);
    if (!mounted) return;
    final arriba = Completer<void>();
    void mirar() {
      if (_c.value <= _casiArriba && !arriba.isCompleted) arriba.complete();
    }

    _c.addListener(mirar);
    _soltar();
    // El muelle llega en unos 60 ms; el tope es por si algo lo para antes.
    await arriba.future.timeout(const Duration(milliseconds: 200), onTimeout: () {});
    _c.removeListener(mirar);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final esquinas = BorderRadius.circular(widget.radio);
    final sombra = Positioned(
      left: _hondo,
      top: _hondo,
      right: 0,
      bottom: 0,
      child: DecoratedBox(decoration: BoxDecoration(color: kInk, borderRadius: esquinas)),
    );
    final cara = Padding(
      padding: const EdgeInsets.only(right: _hondo, bottom: _hondo),
      child: KeyedSubtree(key: _cara, child: widget.cara),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _hundir(),
      // Suelta `_tocar`, no el «arriba»: en un toque rápido la levantaría antes de verse hundida.
      onTapCancel: _cancelar,
      onTap: _tocar,
      child: AnimatedBuilder(
        animation: _c,
        child: cara,
        builder: (context, cara) {
          final v = _c.value;
          final hundida = v.clamp(0.0, 1.0);
          // `passthrough`: la cara recibe las mismas restricciones que la pegatina. Por defecto un
          // Stack las afloja, y la cara se encogía a su texto mientras la sombra ocupaba todo el ancho.
          return Transform.scale(
            scale: 1 - 0.03 * hundida,
            child: Stack(fit: StackFit.passthrough, children: [
              sombra,
              Transform.translate(
                offset: Offset(_hondo * v, _hondo * v),
                child: Stack(fit: StackFit.passthrough, children: [
                  cara!,
                  // Un velo de tinta muy leve mientras está hundida: se nota también sobre el coral.
                  if (hundida > 0.01)
                    Positioned(
                      left: 0,
                      top: 0,
                      right: _hondo,
                      bottom: _hondo,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: kInk.withValues(alpha: 0.07 * hundida),
                            borderRadius: esquinas,
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ]),
          );
        },
      ),
    );
  }
}

/// Un texto que va siempre en una línea: si no cabe, se encoge un pelo en vez de cortarse con «…».
class _UnaLinea extends StatelessWidget {
  const _UnaLinea(this.texto, this.estilo);

  final InlineSpan texto;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text.rich(texto, maxLines: 1, softWrap: false, style: estilo),
      );
}

/// Una casilla con trazo: el sitio del icono o del punto que late, igual en todas las filas.
class _Casilla extends StatelessWidget {
  const _Casilla({required this.child, this.color = kAcentoSuaveSeda, this.lado = 40});

  final Widget child;
  final Color color;
  final double lado;

  @override
  Widget build(BuildContext context) => Container(
        width: lado,
        height: lado,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kInk, width: _trazo),
        ),
        child: child,
      );
}

/// Una píldora con trazo, para las etiquetas («PARA TI»).
class _Pildora extends StatelessWidget {
  const _Pildora({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: kInk, width: _trazo),
        ),
        child: Text(texto, maxLines: 1, softWrap: false, style: _Texto.etiqueta),
      );
}

/// Un botón redondo pequeño, de adorno (lo que se pulsa es la tarjeta entera).
class _Redondo extends StatelessWidget {
  const _Redondo({required this.icono, this.lado = 30, this.tam = 16});

  final IconData icono;
  final double lado;
  final double tam;

  @override
  Widget build(BuildContext context) => Container(
        width: lado,
        height: lado,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: kInk, width: _trazo),
        ),
        child: Icon(icono, size: tam, color: kInk),
      );
}

/// Rótulo de bloque, en versalitas y con su línea, como los del kit.
class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 28, 2, 12),
        child: Row(children: [
          Text(texto.toUpperCase(), style: _Texto.rotulo),
          const SizedBox(width: 12),
          const Expanded(child: SizedBox(height: 1, child: ColoredBox(color: Color(0xFFE6DEDA)))),
        ]),
      );
}

/// Lo que llega con la red (el progreso, el aviso): su hueco crece suave cuando llega.
class _AlLlegar extends StatelessWidget {
  const _AlLlegar({required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
        duration: const Duration(milliseconds: 420),
        curve: kCurvaSeda,
        alignment: Alignment.topCenter,
        child: child == null
            ? const SizedBox(width: double.infinity)
            : Padding(padding: const EdgeInsets.only(top: 12), child: child),
      );
}

// =============================================================================
// «Para ti»
// =============================================================================

/// «Para ti»: el simulacro a tu medida. La pegatina grande, en coral.
class _ParaTi extends StatelessWidget {
  const _ParaTi();

  @override
  Widget build(BuildContext context) {
    final punto = puntoDebilDe(context.watch<ProgressProvider?>()?.data?.daily ?? const []);
    return _Pegatina(
      key: const ValueKey('d.amedida'),
      radio: 24,
      alTocar: (_) => abrirSimulacroAMedida(context),
      cara: _Cara(
        radio: 24,
        degradado: kDegradadoCoral,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        // El halo blanco de la esquina, que respira despacio (el mismo de la portada lisa).
        fondo: const Stack(children: [Positioned(right: -60, top: -70, child: RepaintBoundary(child: HaloSeda()))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _Pildora(texto: punto != null ? 'PARA TI' : 'SIMULACRO'),
            const Spacer(),
            // Un emblema, sin sombra: dentro de la tarjeta, lo único con pinta de botón es «Empezar».
            const _Redondo(icono: Icons.psychology_alt_rounded, lado: 34, tam: 18),
          ]),
          const SizedBox(height: 14),
          const _UnaLinea(TextSpan(text: 'Simulacro a tu medida'), _Texto.destacado),
          const SizedBox(height: 6),
          Text(
            punto == null ? 'Se monta con tus fallos.' : '30 preguntas de ${punto.tema}.',
            maxLines: 2,
            style: TextStyle(color: kInk.withValues(alpha: 0.8), fontSize: 14, height: 1.35),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 9, 12, 9),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: kInk, width: _trazo),
              boxShadow: inkShadow(2),
            ),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Empezar', style: TextStyle(color: kInk, fontWeight: FontWeight.w700, fontSize: 14)),
              SizedBox(width: 6),
              Icon(Icons.arrow_forward_rounded, size: 18, color: kInk),
            ]),
          ),
        ]),
      ),
    );
  }
}

// =============================================================================
// Progreso del mes (un dato, plano) y aviso de resúmenes (una fila que se pulsa)
// =============================================================================

/// Una fila de Studio que se pulsa: casilla, título y detalle (una línea cada uno) y una flecha a la
/// derecha.
class _CaraFila extends StatelessWidget {
  const _CaraFila({required this.casilla, required this.titulo, required this.detalle, required this.extremo});

  final Widget casilla;
  final InlineSpan titulo;
  final String detalle;
  final Widget extremo;

  @override
  Widget build(BuildContext context) => _Cara(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        child: Row(children: [
          _Casilla(child: casilla),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              _UnaLinea(titulo, _Texto.titulo),
              const SizedBox(height: 2),
              _UnaLinea(TextSpan(text: detalle), _Texto.detalle),
            ]),
          ),
          const SizedBox(width: 10),
          extremo,
        ]),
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
    if (p == null || (p.mes == 0 && p.anio == 0)) return const _AlLlegar(child: null);
    final tendencia = p.tendencia;
    // Un dato, no un botón: plano sobre el papel, sin trazo ni sombra (eso es de lo que se pulsa).
    return _AlLlegar(
      child: Padding(
        key: const ValueKey('d.progreso.mes'),
        padding: const EdgeInsets.fromLTRB(2, 6, 2, 4),
        child: Row(children: [
          TweenAnimationBuilder<double>(
            // La cifra cuenta hasta su valor al aparecer.
            tween: Tween(begin: 0, end: p.mes.toDouble()),
            duration: const Duration(milliseconds: 900),
            curve: kCurvaSeda,
            builder: (context, v, _) => Text(p.mes > 0 ? '+${numeroEs(v.round())}' : '0', style: _Texto.cifra),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              _UnaLinea(const TextSpan(text: 'preguntas este mes'), _Texto.titulo.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              _UnaLinea(TextSpan(text: '${numeroEs(p.anio)} en el último año'), _Texto.detalle),
            ]),
          ),
          if (tendencia != null) ...[const SizedBox(width: 10), _Tendencia(tendencia)],
        ]),
      ),
    );
  }
}

/// La tendencia frente al mes anterior: una píldora suave, sin trazo (es un dato).
class _Tendencia extends StatelessWidget {
  const _Tendencia(this.pct);

  final double pct;

  @override
  Widget build(BuildContext context) {
    final baja = pct < 0;
    final tinta = baja ? const Color(0xFFB0564A) : const Color(0xFF2F7449);
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 4, 9, 4),
      decoration: BoxDecoration(
        color: tinted(baja ? kAcentoSeda : const Color(0xFF5FA777), 0.16),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(baja ? Icons.trending_down_rounded : Icons.trending_up_rounded, size: 15, color: tinta),
        const SizedBox(width: 4),
        Text(
          '${pct > 0 ? '+' : ''}${numeroEs(pct)} %',
          style: TextStyle(color: tinta, fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ]),
    );
  }
}

class _AvisoResumenes extends StatefulWidget {
  const _AvisoResumenes();

  @override
  State<_AvisoResumenes> createState() => _AvisoResumenesState();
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
    if (a == null) return const _AlLlegar(child: null);
    final cara = _CaraFila(
      casilla: const LatidoSeda(),
      titulo: TextSpan(text: a.titulo),
      // Siempre dos líneas: la fila mide lo mismo haya o no detalle.
      detalle: a.detalle.isEmpty ? 'Para hoy' : a.detalle,
      extremo: const _Redondo(icono: Icons.arrow_forward_rounded),
    );
    return _AlLlegar(
      child: _Pegatina(
        key: const ValueKey('d.aviso.resumenes'),
        alTocar: (desde) => abrirEnSeda(context, const ResumenesScreen(), desde: desde, vistaPrevia: cara, radio: 20),
        cara: cara,
      ),
    );
  }
}

// =============================================================================
// «Sube un documento»
// =============================================================================

/// Un documento, y luego mapa, flashcards o resumen (documento/documento_seda.dart). Una pegatina con la
/// hoja de la que salen las tres piezas. Solo si la IA está disponible para la cuenta.
class _DelDocumento extends StatelessWidget {
  const _DelDocumento();

  static Widget _cara() => _CaraFila(
        casilla: const Padding(padding: EdgeInsets.all(2), child: ArteDocumentoSeda(tinta: true)),
        titulo: const TextSpan(text: 'Sube un documento'),
        detalle: 'Mapa, flashcards o resumen: tú eliges',
        extremo: const _Redondo(icono: Icons.upload_rounded),
      );

  @override
  Widget build(BuildContext context) => SiHayIaSeda(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _Pegatina(
            key: const ValueKey('d.documento'),
            alTocar: (desde) => abrirEnSeda(context, const DocumentoSedaScreen(), desde: desde, vistaPrevia: _cara(), radio: 20),
            cara: _cara(),
          ),
        ),
      );
}

// =============================================================================
// Herramientas
// =============================================================================

/// Lo que es cada herramienta, en pocas palabras y de largo parecido (caben en una línea).
String _breve(String id) => switch (id) {
      'mazos' => 'Repaso espaciado',
      'flashcards' => 'Anverso y reverso',
      'simulacros' => 'Exámenes a medida',
      'electros' => 'Lectura del ECG',
      'mapas' => 'Esquemas editables',
      'resumenes' => 'Rellena los huecos',
      'biblioteca' => 'Material por temas',
      _ => 'Aprende jugando',
    };

/// La textura de cada herramienta, la misma familia que en el Studio de siempre: renglones para lo
/// que son fichas, papel milimetrado para el ECG, los mapas y los juegos, y lomos para la biblioteca.
Decoration _texturaDe(Herramienta h) {
  final fondo = tinted(h.color, 0.12);
  return switch (h.id) {
    'mazos' => ruledPaper(step: 12, background: fondo),
    'flashcards' => ruledPaper(step: 10, background: fondo),
    'simulacros' => ruledPaper(step: 14, background: fondo),
    'electros' => graphPaper(tint: h.color, step: 8, background: fondo),
    'mapas' => graphPaper(tint: h.color, step: 12, background: fondo),
    'resumenes' => ruledPaper(step: 12, background: fondo),
    'biblioteca' => lomosArchivador(background: fondo),
    _ => graphPaper(tint: h.color, step: 10, background: fondo),
  };
}

/// La franja de arriba de cada tarjeta: el papel de su herramienta, teñido de su color, que se
/// funde con el blanco antes de llegar al texto.
class _Franja extends StatelessWidget {
  const _Franja({required this.textura});

  final Decoration textura;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          height: 78,
          width: double.infinity,
          // Su propia capa: la ilustración de al lado se mueve sin parar y no debe repintar la trama.
          child: RepaintBoundary(
            child: Stack(fit: StackFit.expand, children: [
              DecoratedBox(decoration: textura),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00FFFFFF), Colors.white],
                    stops: [0.4, 1],
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// La cara de una herramienta: su ilustración animada sobre la franja, el título y una línea. Es la
/// tarjeta y también lo que viaja con la ventana al abrirla.
class _CaraHerramienta extends StatelessWidget {
  const _CaraHerramienta(this.h);

  final Herramienta h;

  @override
  Widget build(BuildContext context) => _Cara(
        fondo: _Franja(textura: _texturaDe(h)),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 48, height: 48, child: RepaintBoundary(child: arteHerramientaSeda(h.id, 48))),
          const SizedBox(height: 16),
          _UnaLinea(TextSpan(text: h.titulo), _Texto.titulo),
          const SizedBox(height: 2),
          _UnaLinea(TextSpan(text: _breve(h.id)), _Texto.detalle),
        ]),
      );
}

/// Una herramienta. Al tocarla se hunde y crece hasta ser la herramienta (ver [RutaSeda]).
class _Herramienta extends StatelessWidget {
  const _Herramienta(this.h);

  final Herramienta h;

  @override
  Widget build(BuildContext context) => _Pegatina(
        key: ValueKey('d.her.${h.id}'),
        alTocar: (desde) => abrirEnSeda(context, h.pantalla(), desde: desde, vistaPrevia: _CaraHerramienta(h), radio: 20),
        cara: _CaraHerramienta(h),
      );
}

// =============================================================================
// Juego rápido
// =============================================================================

class _CaraJuego extends StatelessWidget {
  const _CaraJuego(this.h, this.detalle);

  final Herramienta h;
  final String detalle;

  @override
  Widget build(BuildContext context) => _Cara(
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
        child: Row(children: [
          _Casilla(lado: 36, color: tinted(h.color, 0.22), child: Icon(h.icono, size: 19, color: Color.lerp(h.color, kInk, 0.5))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              _UnaLinea(TextSpan(text: h.titulo), _Texto.titulo),
              const SizedBox(height: 2),
              _UnaLinea(TextSpan(text: detalle), _Texto.detalle),
            ]),
          ),
        ]),
      );
}

class _JuegoRapido extends StatelessWidget {
  const _JuegoRapido({required this.herramienta, required this.detalle});

  final Herramienta herramienta;
  final String detalle;

  @override
  Widget build(BuildContext context) {
    final h = herramienta;
    return _Pegatina(
      key: ValueKey('d.her.${h.id}'),
      alTocar: (desde) =>
          abrirEnSeda(context, h.pantalla(), desde: desde, vistaPrevia: _CaraJuego(h, detalle), radio: 20),
      cara: _CaraJuego(h, detalle),
    );
  }
}
