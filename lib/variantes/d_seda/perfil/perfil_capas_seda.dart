import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart' show OverScrollHeaderStretchConfiguration, ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/models/models.dart' show ActivityHeatmap;
import '../../../core/models/progress.dart';
import '../../../core/models/progreso_semana.dart' show numeroEs;
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/progress_provider.dart';
import '../../../core/theme/levels.dart';
import '../../../features/profile/widgets/progress_section.dart';
import '../../comun/ajustes.dart';
import '../tema_seda.dart';
import 'carne_3d_seda.dart';
import 'piezas_perfil_seda.dart';

// Perfil de la D · Capas.
//
// Una cabecera de aurora coral con tu avatar y tu nombre que, al bajar, se pliega en una barra (el
// avatar viaja a la izquierda y el nombre se encoge a su lado) y, al tirar hacia abajo, se estira.
// Debajo, fija, una pastilla con dos pestañas: «Tú» (nivel, cifras, un mes de actividad en
// calendario y el carné) y «Ajustes» (todos, con buscador). Se pasa de una a otra con el eje
// compartido de Material: lo que se va sale hacia un lado y se funde; lo que llega entra por el otro.

class PerfilCapasSeda extends StatelessWidget {
  const PerfilCapasSeda({super.key});

  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<PerfilVivo>(create: (ctx) => PerfilVivo(ctx)..cargarTrasElFotograma(), child: const _Capas());
}

/// Alto de la cabecera desplegada y plegada (sin la barra de estado).
const double _altoCabecera = 276;
const double _altoBarra = 64;
const double _altoPestanas = 64;

class _Capas extends StatefulWidget {
  const _Capas();

  @override
  State<_Capas> createState() => _CapasState();
}

class _CapasState extends State<_Capas> {
  final ScrollController _scroll = ScrollController();
  final TextEditingController _texto = TextEditingController();
  final FocusNode _foco = FocusNode();
  int _pestana = 0;

  @override
  void dispose() {
    _scroll.dispose();
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _cambiar(int i) {
    if (i == _pestana) return;
    HapticFeedback.selectionClick();
    _foco.unfocus();
    setState(() => _pestana = i);
    // Lo nuevo empieza arriba: si se estaba más abajo de la cabecera plegada, se sube hasta ella.
    const plegado = _altoCabecera - _altoBarra;
    if (_scroll.hasClients && _scroll.offset > plegado) {
      _scroll.animateTo(plegado, duration: const Duration(milliseconds: 420), curve: kCurvaSeda);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vivo = context.watch<PerfilVivo>();
    final pad = MediaQuery.paddingOf(context);
    final ancho = MediaQuery.sizeOf(context).width;
    final lateral = ancho > kAnchoPaginaSeda + 40 ? (ancho - kAnchoPaginaSeda) / 2 : 20.0;

    final lista = CustomScrollView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _DelegadoCabecera(arriba: pad.top, lateral: lateral),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: _DelegadoPestanas(indice: _pestana, alCambiar: _cambiar, lateral: lateral),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(lateral, 8, lateral, 150),
          sliver: SliverToBoxAdapter(
            child: _EjeCompartido(
              indice: _pestana,
              child: _pestana == 0 ? _PestanaTu(vivo: vivo) : _PestanaAjustes(texto: _texto, foco: _foco),
            ),
          ),
        ),
      ],
    );

    return ColoredBox(
      color: kFondoSeda,
      child: RefreshIndicator(
        color: kTintaSeda,
        backgroundColor: kSuperficieSeda,
        displacement: pad.top + 40,
        onRefresh: vivo.cargar,
        child: lista,
      ),
    );
  }
}

// =============================================================================
// Cabecera que se pliega
// =============================================================================

class _DelegadoCabecera extends SliverPersistentHeaderDelegate {
  _DelegadoCabecera({required this.arriba, required this.lateral});

  final double arriba;
  final double lateral;

  @override
  double get maxExtent => arriba + _altoCabecera;

  @override
  double get minExtent => arriba + _altoBarra;

  /// Al tirar hacia abajo desde arriba, la cabecera se estira (y la aurora con ella).
  @override
  OverScrollHeaderStretchConfiguration get stretchConfiguration => OverScrollHeaderStretchConfiguration();

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    return _Cabecera(t: t, arriba: arriba, lateral: lateral, alto: maxExtent);
  }

  @override
  bool shouldRebuild(covariant _DelegadoCabecera old) => old.arriba != arriba || old.lateral != lateral;
}

class _Cabecera extends StatefulWidget {
  const _Cabecera({required this.t, required this.arriba, required this.lateral, required this.alto});

  /// 0 desplegada, 1 plegada en barra.
  final double t;
  final double arriba;
  final double lateral;
  final double alto;

  @override
  State<_Cabecera> createState() => _CabeceraState();
}

class _CabeceraState extends State<_Cabecera> with SingleTickerProviderStateMixin {
  late final AnimationController _aurora = AnimationController(vsync: this, duration: const Duration(seconds: 18));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _aurora.stop();
    } else if (!_aurora.isAnimating) {
      _aurora.repeat();
    }
  }

  @override
  void dispose() {
    _aurora.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final perfil = context.watch<AuthProvider>().profile;
    final progreso = context.watch<ProgressProvider?>()?.progress;
    final usuario = perfil?.username;
    final rango = progreso == null ? null : rankForLevel(progreso.level);
    final t = widget.t;
    final arriba = widget.arriba;
    final lateral = widget.lateral;

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        final estira = math.max(0.0, h - widget.alto);
        final centroBarra = arriba + _altoBarra / 2;

        // El avatar: del centro de la cabecera a la izquierda de la barra.
        // El avatar se recoge antes que el nombre (arranca rápido y se posa): así el nombre, que sube
        // detrás, nunca lo pisa.
        final ta = Curves.easeOutCubic.transform(t);
        final lado = lerpDouble(100, 38, ta)! + estira * 0.22;
        final centroAvatar = Offset.lerp(Offset(w / 2, arriba + 22 + 50 + estira * 0.55), Offset(lateral + 19, centroBarra), ta)!;

        // El nombre: debajo del avatar, centrado; plegado, a su derecha y más pequeño.
        final tamNombre = lerpDouble(25, 16.5, t)!;
        final centroNombre = lerpDouble(arriba + 22 + 100 + 30 + estira * 0.75, centroBarra, t)!;
        final izqNombre = lerpDouble(lateral, lateral + 38 + 12, t)!;
        final derNombre = lateral;

        final linea = [
          if (usuario != null && usuario.isNotEmpty) '@$usuario',
          if (progreso != null && rango != null) 'Nivel ${progreso.level} · ${rango.name}',
        ].join('  ·  ');
        final vista = (1 - t / 0.45).clamp(0.0, 1.0);

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: RepaintBoundary(child: CustomPaint(painter: _PintorAurora(_aurora, t))),
            ),
            // Plegada, un hilo la separa de lo que pasa por debajo.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Opacity(
                opacity: t,
                child: Container(height: 0.6, color: Colors.black.withValues(alpha: 0.06)),
              ),
            ),
            Positioned(
              left: centroAvatar.dx - lado / 2,
              top: centroAvatar.dy - lado / 2,
              child: Pulsable(
                key: const ValueKey('d.avatar'),
                onTap: () => abrirSelectorAvatar(context),
                child: Container(
                  width: lado,
                  height: lado,
                  padding: EdgeInsets.all(lerpDouble(3, 1.5, ta)!),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF8A3E30).withValues(alpha: 0.16 * (1 - ta) + 0.05),
                        blurRadius: lerpDouble(22, 6, ta)!,
                        offset: Offset(0, lerpDouble(8, 2, ta)!),
                      ),
                    ],
                  ),
                  child: ClipOval(child: imagenAvatar(perfil?.avatarId ?? 1)),
                ),
              ),
            ),
            // El número del nivel, colgando del avatar (solo desplegada).
            if (progreso != null && vista > 0)
              Positioned(
                left: centroAvatar.dx - 30,
                width: 60,
                top: centroAvatar.dy + lado / 2 - 12,
                child: Opacity(
                  opacity: vista,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
                      decoration: BoxDecoration(
                        gradient: kDegradadoCoral,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Text(
                        '${progreso.level}',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, height: 1.2),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: izqNombre,
              right: derNombre,
              top: centroNombre - 18,
              height: 36,
              child: Align(
                alignment: Alignment.lerp(Alignment.center, Alignment.centerLeft, t)!,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    perfil?.fullName ?? 'Tu perfil',
                    maxLines: 1,
                    style: TextStyle(color: kTintaSeda, fontSize: tamNombre, fontWeight: FontWeight.w600, letterSpacing: -0.6),
                  ),
                ),
              ),
            ),
            if (vista > 0 && linea.isNotEmpty)
              Positioned(
                left: lateral,
                right: lateral,
                top: centroNombre + 18 - 14 * (1 - vista),
                child: Opacity(
                  opacity: vista,
                  child: Text(
                    linea,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: const TextStyle(color: Color(0xFF7D6F6A), fontSize: 13.5),
                  ),
                ),
              ),
            // «Editar perfil», bajo el nombre; se funde al plegar (plegada, está en Ajustes).
            if (vista > 0)
              Positioned(
                left: 0,
                right: 0,
                top: centroNombre + 52 - 18 * (1 - vista),
                child: IgnorePointer(
                  ignoring: vista < 0.6,
                  child: Opacity(
                    opacity: vista,
                    child: Center(
                      child: _BotonCristal(
                        key: const ValueKey('d.editar'),
                        icono: Icons.edit_outlined,
                        texto: 'Editar perfil',
                        onTap: () => abrirEditorDatos(context),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Un botón de cristal claro en píldora, sobre la aurora.
class _BotonCristal extends StatelessWidget {
  const _BotonCristal({super.key, required this.icono, required this.texto, required this.onTap});

  final IconData icono;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pulsable(
    onTap: onTap,
    escala: 0.94,
    child: Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        color: Colors.white.withValues(alpha: 0.74),
        border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
        boxShadow: sombraSeda(0.5),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icono, size: 16, color: kTintaSeda),
        const SizedBox(width: 7),
        Text(texto, style: const TextStyle(color: kTintaSeda, fontSize: 13.5, fontWeight: FontWeight.w600)),
      ]),
    ),
  );
}

/// La aurora: tres manchas de luz coral que derivan despacio sobre el papel y se funden con él
/// abajo. Plegada, queda como un velo coral en la barra.
class _PintorAurora extends CustomPainter {
  _PintorAurora(this.a, this.t) : super(repaint: a);

  final Animation<double> a;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = kFondoSeda);
    final f = a.value * 2 * math.pi;
    final fuerza = 1 - 0.3 * t;

    void mancha(Offset c, double r, Color color) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    mancha(
      Offset(w * (0.16 + 0.07 * math.sin(f)), h * (0.34 + 0.10 * math.cos(f))),
      w * 0.66,
      const Color(0xFFEFA595).withValues(alpha: 0.52 * fuerza),
    );
    mancha(
      Offset(w * (0.88 + 0.06 * math.cos(f)), h * (0.20 + 0.08 * math.sin(2 * f))),
      w * 0.58,
      const Color(0xFFF5C3B4).withValues(alpha: 0.62 * fuerza),
    );
    mancha(
      Offset(w * (0.55 + 0.10 * math.sin(f + 2)), h * (0.02 + 0.06 * math.cos(f + 1))),
      w * 0.46,
      const Color(0xFFFFE1D6).withValues(alpha: 0.85 * fuerza),
    );

    // Abajo se funde con el papel (desplegada); plegada, la barra queda coral de arriba abajo.
    final fundido = Rect.fromLTWH(0, h * 0.42, w, h * 0.58);
    final papel = kFondoSeda.withValues(alpha: 1 - 0.55 * t);
    canvas.drawRect(
      fundido,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [kFondoSeda.withValues(alpha: 0), papel, papel],
          stops: const [0, 0.82, 1],
        ).createShader(fundido),
    );
  }

  @override
  bool shouldRepaint(covariant _PintorAurora old) => old.t != t;
}

// =============================================================================
// Pestañas
// =============================================================================

class _DelegadoPestanas extends SliverPersistentHeaderDelegate {
  _DelegadoPestanas({required this.indice, required this.alCambiar, required this.lateral});

  final int indice;
  final ValueChanged<int> alCambiar;
  final double lateral;

  @override
  double get maxExtent => _altoPestanas;

  @override
  double get minExtent => _altoPestanas;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    // A todo su alto: una cabecera fija tiene que ocupar exactamente lo que dice medir.
    return SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: kFondoSeda,
          boxShadow: overlapsContent
              ? [BoxShadow(color: const Color(0xFF5A3027).withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 6))]
              : null,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(lateral, 10, lateral, 6),
          child: _Selector(indice: indice, alCambiar: alCambiar),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _DelegadoPestanas old) => old.indice != indice || old.lateral != lateral;
}

/// La pastilla de dos pestañas: el pulgar coral se desliza con un muelle hasta la elegida, y el
/// texto cambia de tinta según lo tiene encima.
class _Selector extends StatefulWidget {
  const _Selector({required this.indice, required this.alCambiar});

  final int indice;
  final ValueChanged<int> alCambiar;

  @override
  State<_Selector> createState() => _SelectorState();
}

class _SelectorState extends State<_Selector> with SingleTickerProviderStateMixin {
  late final AnimationController _pos = AnimationController.unbounded(vsync: this, value: widget.indice.toDouble());
  static const SpringDescription _muelle = SpringDescription(mass: 1, stiffness: 380, damping: 27);

  @override
  void didUpdateWidget(_Selector old) {
    super.didUpdateWidget(old);
    if (old.indice != widget.indice) {
      _pos.animateWith(SpringSimulation(_muelle, _pos.value, widget.indice.toDouble(), _pos.velocity));
    }
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const pestanas = [('Tú', Icons.person_outline_rounded), ('Ajustes', Icons.tune_rounded)];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: kSuperficieSeda,
        borderRadius: BorderRadius.circular(99),
        // Sombra corta: la cabecera se pinta encima de las pestañas y cortaría en seco una más larga.
        boxShadow: [
          BoxShadow(color: const Color(0xFF5A3027).withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 3)),
          BoxShadow(color: const Color(0xFF5A3027).withValues(alpha: 0.03), blurRadius: 2, offset: const Offset(0, 1)),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final mitad = c.maxWidth / 2;
          return Stack(
            children: [
              AnimatedBuilder(
                animation: _pos,
                builder: (context, _) => Positioned(
                  left: mitad * _pos.value.clamp(-0.05, 1.05),
                  top: 0,
                  bottom: 0,
                  width: mitad,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: kDegradadoCoral,
                      borderRadius: BorderRadius.circular(99),
                      boxShadow: [
                        BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.32), blurRadius: 12, offset: const Offset(0, 4)),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Row(
                  children: [
                    for (final (i, (texto, icono)) in pestanas.indexed)
                      Expanded(
                        child: GestureDetector(
                          key: ValueKey('capas.pestana.$i'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.alCambiar(i),
                          child: AnimatedBuilder(
                            animation: _pos,
                            builder: (context, _) {
                              final encima = (1 - (_pos.value - i).abs()).clamp(0.0, 1.0);
                              final color = Color.lerp(const Color(0xFF6F6A65), Colors.white, encima)!;
                              return Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(icono, size: 18, color: color),
                                  const SizedBox(width: 7),
                                  Text(
                                    texto,
                                    style: TextStyle(color: color, fontSize: 14.5, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// El eje compartido de Material (horizontal): lo que se va se funde en la primera parte y se
/// desplaza hacia un lado; lo que llega entra desde el otro, fundiéndose después.
class _EjeCompartido extends StatelessWidget {
  const _EjeCompartido({required this.indice, required this.child});

  final int indice;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final llave = ValueKey(indice);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 440),
      layoutBuilder: (actual, previos) =>
          Stack(alignment: Alignment.topCenter, children: [...previos, if (actual != null) actual]),
      transitionBuilder: (hijo, anim) {
        final entra = hijo.key == llave;
        // Hacia «Ajustes», lo nuevo llega desde la derecha; hacia «Tú», desde la izquierda.
        final sentido = (indice == 1 ? 1.0 : -1.0) * (entra ? 1 : -1);
        return AnimatedBuilder(
          animation: anim,
          child: hijo,
          builder: (context, h) {
            final v = anim.value;
            final opacidad = entra
                ? const Interval(0.3, 1, curve: Curves.easeOut).transform(v)
                : const Interval(0.7, 1).transform(v);
            final x = sentido * 34 * (1 - (entra ? kCurvaSeda.transform(v) : v));
            return IgnorePointer(
              ignoring: !entra,
              child: Opacity(
                opacity: opacidad,
                child: Transform.translate(offset: Offset(x, 0), child: h),
              ),
            );
          },
        );
      },
      child: KeyedSubtree(key: llave, child: child),
    );
  }
}

// =============================================================================
// Pestaña «Tú»
// =============================================================================

class _PestanaTu extends StatelessWidget {
  const _PestanaTu({required this.vivo});

  final PerfilVivo vivo;

  @override
  Widget build(BuildContext context) {
    final progreso = context.watch<ProgressProvider?>()?.progress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        AparicionSeda(
          orden: 0,
          child: _Nivel(progreso: progreso, vivo: vivo),
        ),
        const SizedBox(height: 12),
        AparicionSeda(orden: 1, child: _Cifras(heatmap: vivo.heatmap)),
        const SizedBox(height: 12),
        AparicionSeda(orden: 2, child: _Calendario(heatmap: vivo.heatmap)),
        const SizedBox(height: 12),
        // El carné ya no va montado aquí: una fila lo abre flotando en 3D (solo existe al tocarla).
        AparicionSeda(orden: 3, child: _FilaCarne(vivo: vivo)),
        const SizedBox(height: 18),
        const AparicionSeda(orden: 4, child: BandaProSeda()),
      ],
    );
  }
}

/// «Tu carné»: abre el carné flotante.
class _FilaCarne extends StatelessWidget {
  const _FilaCarne({required this.vivo});

  final PerfilVivo vivo;

  @override
  Widget build(BuildContext context) => Pulsable(
    key: const ValueKey('d.carne'),
    onTap: () => abrirCarne3D(context, vivo),
    child: const SuperficieSeda(
      radio: 24,
      padding: EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Row(
        children: [
          IconoTonalSeda(Icons.badge_outlined, lado: 40),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tu carné', style: TextStyle(color: kTintaSeda, fontSize: 16, fontWeight: FontWeight.w600)),
                SizedBox(height: 2),
                Text('Inclínalo y dale la vuelta', style: TextStyle(color: kGrisSeda, fontSize: 12.5)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: kGrisClaroSeda, size: 22),
        ],
      ),
    ),
  );
}

class _Nivel extends StatelessWidget {
  const _Nivel({required this.progreso, required this.vivo});

  final UserProgress? progreso;
  final PerfilVivo vivo;

  @override
  Widget build(BuildContext context) {
    final p = progreso;
    final rango = p == null ? null : rankForLevel(p.level);
    return Pulsable(
      key: const ValueKey('d.progreso'),
      onTap: () => hojaPerfilSeda(context, vivo, const SingleChildScrollView(child: ProgressSection())),
      child: SuperficieSeda(
        radio: 28,
        padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
        child: Row(
          children: [
            AroOndulado(
              lado: 92,
              grosor: 5,
              ondas: 9,
              amplitud: 2.2,
              fraccion: p == null ? 0 : (p.esTope ? 1 : p.fraccionNivel),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    p == null ? '–' : '${p.level}',
                    style: const TextStyle(
                      color: kTintaSeda,
                      fontSize: 27,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -1,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text('nivel', style: TextStyle(color: kGrisSeda, fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (rango != null) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: rango.color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 7),
                      ],
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            rango?.name ?? 'Tu progreso',
                            style: const TextStyle(
                              color: kTintaSeda,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p == null ? 'Nivel y desafíos' : '${numeroEs(p.xpIntoLevel)} de ${numeroEs(p.xpForNext)} XP',
                    style: const TextStyle(color: kGrisSeda, fontSize: 13),
                  ),
                  if (p != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(99)),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          p.esTope ? 'Nivel máximo' : 'Nivel ${p.level + 1} en ${numeroEs(p.xpRestante)} XP',
                          style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: kGrisClaroSeda, size: 22),
          ],
        ),
      ),
    );
  }
}

class _Cifras extends StatelessWidget {
  const _Cifras({required this.heatmap});

  final ActivityHeatmap? heatmap;

  @override
  Widget build(BuildContext context) {
    final c = cifrasDe(heatmap);
    return Row(
      children: [
        Expanded(
          child: _Tesela(icono: Icons.local_fire_department_rounded, valor: c.racha, texto: 'Racha'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Tesela(icono: Icons.emoji_events_outlined, valor: c.record, texto: 'Récord'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Tesela(icono: Icons.mail_outline_rounded, valor: c.dailys, texto: 'Dailys'),
        ),
      ],
    );
  }
}

/// Una cifra en su tesela (dato: plana, no se pulsa).
class _Tesela extends StatelessWidget {
  const _Tesela({required this.icono, required this.valor, required this.texto});

  final IconData icono;
  final int valor;
  final String texto;

  @override
  Widget build(BuildContext context) => SuperficieSeda(
    radio: 20,
    padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconoTonalSeda(icono, lado: 32),
        const SizedBox(height: 12),
        CifraSeda(
          valor,
          estilo: const TextStyle(color: kTintaSeda, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -0.6, height: 1.1),
        ),
        const SizedBox(height: 2),
        Text(texto, style: const TextStyle(color: kGrisSeda, fontSize: 12)),
      ],
    ),
  );
}

// -----------------------------------------------------------------------------
// Un mes de actividad, en calendario
// -----------------------------------------------------------------------------

/// Un día del calendario: su fecha y cuánto se hizo (0-4).
typedef _Dia = ({DateTime fecha, int nivel});

List<_Dia> _ultimosDias(ActivityHeatmap? h, {int n = 30}) {
  final hoy = relojSeda();
  final base = DateTime(hoy.year, hoy.month, hoy.day);
  final dias = <_Dia>[];
  if (h != null) {
    final orden = [...h.days]..sort((a, b) => a.date.compareTo(b.date));
    for (final d in orden) {
      final f = DateTime.tryParse(d.date);
      if (f != null) dias.add((fecha: DateTime(f.year, f.month, f.day), nivel: d.level.clamp(0, 4)));
    }
  }
  if (dias.isEmpty) {
    // Sin datos aún: el mes vacío que acaba hoy, para que el hueco no salte al llegar.
    return [for (var i = n - 1; i >= 0; i--) (fecha: base.subtract(Duration(days: i)), nivel: 0)];
  }
  return dias.length > n ? dias.sublist(dias.length - n) : dias;
}

class _Calendario extends StatelessWidget {
  const _Calendario({required this.heatmap});

  final ActivityHeatmap? heatmap;

  @override
  Widget build(BuildContext context) {
    final dias = _ultimosDias(heatmap);
    final activos = dias.where((d) => d.nivel > 0).length;
    return SuperficieSeda(
      radio: 24,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Actividad',
                style: TextStyle(color: kTintaSeda, fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Text('$activos de ${dias.length} días', style: const TextStyle(color: kGrisSeda, fontSize: 12.5)),
            ],
          ),
          const SizedBox(height: 14),
          _Rejilla(dias: dias),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              const Text('Menos', style: TextStyle(color: kGrisSeda, fontSize: 11)),
              const SizedBox(width: 6),
              for (var l = 0; l <= 4; l++)
                Container(
                  width: 11,
                  height: 11,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(color: colorActividad(l), borderRadius: BorderRadius.circular(3)),
                ),
              const SizedBox(width: 6),
              const Text('Más', style: TextStyle(color: kGrisSeda, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Las semanas, de lunes a domingo, con el número de cada día. Al llegar los datos, las casillas
/// brotan una tras otra.
class _Rejilla extends StatelessWidget {
  const _Rejilla({required this.dias});

  final List<_Dia> dias;

  @override
  Widget build(BuildContext context) {
    final hueco = dias.isEmpty ? 0 : dias.first.fecha.weekday - 1;
    final filas = ((hueco + dias.length) / 7).ceil();
    return LayoutBuilder(
      builder: (context, c) {
        const sep = 6.0;
        final lado = math.min(40.0, (c.maxWidth - sep * 6) / 7);
        final ancho = lado * 7 + sep * 6;
        return Center(
          child: SizedBox(
            width: ancho,
            child: Column(
              children: [
                Row(
                  children: [
                    for (final (i, l) in const ['L', 'M', 'X', 'J', 'V', 'S', 'D'].indexed) ...[
                      if (i > 0) const SizedBox(width: sep),
                      SizedBox(
                        width: lado,
                        child: Text(
                          l,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: kGrisSeda, fontSize: 11, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                TweenAnimationBuilder<double>(
                  key: ValueKey(Object.hashAll(dias.map((d) => d.nivel * 100 + d.fecha.day))),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1000),
                  builder: (context, v, _) => CustomPaint(
                    size: Size(ancho, filas * lado + (filas - 1) * sep),
                    painter: _PintorRejilla(dias: dias, hueco: hueco, lado: lado, sep: sep, v: v),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PintorRejilla extends CustomPainter {
  const _PintorRejilla({required this.dias, required this.hueco, required this.lado, required this.sep, required this.v});

  final List<_Dia> dias;
  final int hueco;
  final double lado;
  final double sep;
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    final n = dias.length;
    for (var i = 0; i < n; i++) {
      final celda = hueco + i;
      final x = (celda % 7) * (lado + sep);
      final y = (celda ~/ 7) * (lado + sep);
      final ini = i / math.max(1, n) * 0.5;
      final p = ((v - ini) / 0.5).clamp(0.0, 1.0);
      final escala = 0.55 + 0.45 * Curves.easeOutBack.transform(p);
      final d = dias[i];
      final centro = Offset(x + lado / 2, y + lado / 2);
      final rect = Rect.fromCenter(center: centro, width: lado * escala, height: lado * escala);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(lado * 0.28 * escala)),
        Paint()..color = colorActividad(d.nivel).withValues(alpha: (0.3 + 0.7 * p).clamp(0.0, 1.0)),
      );
      if (i == n - 1) {
        // Hoy, con un aro de tinta.
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.inflate(2.5), Radius.circular(lado * 0.28 * escala + 2.5)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = kTintaSeda.withValues(alpha: p),
        );
      }
      if (p > 0.6) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${d.fecha.day}',
            style: TextStyle(
              fontFamily: 'Lexend',
              fontSize: math.min(11.5, lado * 0.32),
              fontWeight: FontWeight.w500,
              color: (d.nivel >= 3 ? Colors.white : const Color(0xFF8A7F7A)).withValues(alpha: (p - 0.6) / 0.4),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, centro - Offset(tp.width / 2, tp.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PintorRejilla old) => old.v != v || !identical(old.dias, dias) || old.lado != lado;
}

// =============================================================================
// Pestaña «Ajustes»
// =============================================================================

class _PestanaAjustes extends StatefulWidget {
  const _PestanaAjustes({required this.texto, required this.foco});

  final TextEditingController texto;
  final FocusNode foco;

  @override
  State<_PestanaAjustes> createState() => _PestanaAjustesState();
}

class _PestanaAjustesState extends State<_PestanaAjustes> {
  @override
  void initState() {
    super.initState();
    widget.texto.addListener(_alEscribir);
  }

  @override
  void dispose() {
    widget.texto.removeListener(_alEscribir);
    super.dispose();
  }

  void _alEscribir() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final grupos = gruposPerfilSeda(context);
    final busca = sinTildes(widget.texto.text.trim());
    final palabras = busca.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();

    Widget cuerpo;
    if (palabras.isEmpty) {
      cuerpo = Column(
        key: const ValueKey('grupos'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, g) in grupos.indexed)
            AparicionSeda(
              orden: i + 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RotuloSeda(g.titulo, arriba: i == 0 ? 18 : 26),
                  TarjetaAjustesSeda(ajustes: g.ajustes, aspecto: AspectoFila.linea),
                ],
              ),
            ),
        ],
      );
    } else {
      final hallados = [
        for (final g in grupos)
          for (final a in g.ajustes)
            if (palabras.every(a.indice.contains)) a,
      ];
      cuerpo = hallados.isEmpty
          ? Padding(
              key: const ValueKey('nada'),
              padding: const EdgeInsets.only(top: 44),
              child: Column(
                children: [
                  const Icon(Icons.search_off_rounded, size: 30, color: kGrisClaroSeda),
                  const SizedBox(height: 10),
                  Text(
                    'Nada con «${widget.texto.text.trim()}»',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: kGrisSeda, fontSize: 14),
                  ),
                ],
              ),
            )
          : Column(
              key: const ValueKey('hallados'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RotuloSeda(hallados.length == 1 ? '1 ajuste' : '${hallados.length} ajustes', arriba: 18),
                TarjetaAjustesSeda(ajustes: hallados, aspecto: AspectoFila.linea),
              ],
            );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        AparicionSeda(
          orden: 0,
          child: _Buscador(texto: widget.texto, foco: widget.foco),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: kCurvaSeda,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            layoutBuilder: (actual, previos) =>
                Stack(alignment: Alignment.topCenter, children: [...previos, if (actual != null) actual]),
            child: cuerpo,
          ),
        ),
        const SizedBox(height: 28),
        const BotonSalirSeda(),
        const PieSeda(),
      ],
    );
  }
}

/// La barra de búsqueda de Material 3, en píldora: se enciende en coral al escribir.
class _Buscador extends StatelessWidget {
  const _Buscador({required this.texto, required this.foco});

  final TextEditingController texto;
  final FocusNode foco;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([foco, texto]),
      builder: (context, _) {
        final activo = foco.hasFocus;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: kCurvaSeda,
          height: 52,
          padding: const EdgeInsets.only(left: 16, right: 6),
          decoration: BoxDecoration(
            color: kSuperficieSeda,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: activo ? kAcentoOscuroSeda : Colors.transparent, width: 1.4),
            boxShadow: sombraSeda(activo ? 0.9 : 0.6),
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, size: 21, color: activo ? kAcentoProfundoSeda : const Color(0xFF8C8782)),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  type: MaterialType.transparency,
                  child: TextField(
                    key: const ValueKey('capas.buscar'),
                    controller: texto,
                    focusNode: foco,
                    textInputAction: TextInputAction.search,
                    cursorColor: kAcentoProfundoSeda,
                    style: const TextStyle(color: kTintaSeda, fontSize: 15),
                    decoration: const InputDecoration.collapsed(
                      hintText: 'Buscar un ajuste',
                      hintStyle: TextStyle(color: kGrisSeda, fontSize: 15),
                    ),
                  ),
                ),
              ),
              AnimatedScale(
                scale: texto.text.isEmpty ? 0 : 1,
                duration: const Duration(milliseconds: 220),
                curve: kCurvaSeda,
                child: Pulsable(
                  onTap: texto.text.isEmpty ? null : texto.clear,
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: const BoxDecoration(color: kLineaSeda, shape: BoxShape.circle),
                      child: const Icon(Icons.close_rounded, size: 15, color: kTintaSeda),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
