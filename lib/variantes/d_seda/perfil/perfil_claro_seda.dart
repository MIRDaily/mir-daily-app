import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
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
import '../../comun/destinos.dart' show rectDe;
import '../../comun/escaparate_premium.dart';
import '../ruta_seda.dart';
import '../tema_seda.dart';
import 'carne_3d_seda.dart';
import 'piezas_perfil_seda.dart';

// Perfil de la D · Claro.
//
// Casi sin coral: sobre el papel de siempre (el mismo fondo que el resto de la D, para que al
// deslizar no haya corte), tarjetas y filas blancas. El color lo ponen los iconos, cada ajuste con el suyo (en su círculo tonal, como los
// ajustes de Android), y el nivel, que va en el color de su rango. Arriba, tu avatar con el aro del
// nivel, el nombre y dos botones; luego las cifras, el nivel, un mes de actividad y los ajustes en
// listas segmentadas (la primera y la última fila, más redondeadas; entre filas, un hilo de aire),
// con la onda de Material al tocar.

const Color _blanco = Colors.white;
/// Las tarjetas y las filas: blancas sobre el papel de la D (el fondo es el mismo que el de las
/// demás pantallas, para que al pasar de una a otra no haya corte).
const Color _superficie = Colors.white;
const Color _tinta = Color(0xFF1B1C1F);
const Color _gris = Color(0xFF5E636B);
const Color _grisClaro = Color(0xFFA2A7AE);
const Color _linea = Color(0xFFE3E5E9);

/// Un color tonal de Material 3: el fondo claro del círculo y el icono, saturado.
class _Tono {
  const _Tono(this.fondo, this.icono);

  final Color fondo;
  final Color icono;
}

const _azul = _Tono(Color(0xFFDCE6FF), Color(0xFF2F5BD3));
const _verde = _Tono(Color(0xFFD3F0DD), Color(0xFF1C8448));
const _ambar = _Tono(Color(0xFFFFE8BF), Color(0xFFA86500));
const _violeta = _Tono(Color(0xFFE9DDFF), Color(0xFF6B42C2));
const _rosa = _Tono(Color(0xFFFFD9E3), Color(0xFFB4294F));
const _turquesa = _Tono(Color(0xFFCDEFEC), Color(0xFF0F7A72));
const _naranja = _Tono(Color(0xFFFFDCC9), Color(0xFFC0520E));
const _indigo = _Tono(Color(0xFFDFE1FF), Color(0xFF4347B8));
const _pizarra = _Tono(Color(0xFFE4E7EB), Color(0xFF4A5059));
const _rojo = _Tono(Color(0xFFFFE4E0), Color(0xFFBA1A1A));

/// El color de cada ajuste. Dentro de un grupo no se repite ninguno.
_Tono _tonoDe(String id) => switch (id) {
      'avatar' => _violeta,
      'datos' => _azul,
      'rehacer' => _turquesa,
      'creditos' => _ambar,
      'inbox' => _indigo,
      'privacidad' => _verde,
      'ayuda' => _pizarra,
      'navegacion' => _indigo,
      'estilo_perfil' => _rosa,
      'estilo_studio' => _naranja,
      'estilo_cabecera' => _violeta,
      'estilo_panel' => _turquesa,
      'estilo_daily' => _azul,
      'estilo_versus' => _ambar,
      'notificaciones' => _naranja,
      'tutoriales' => _verde,
      'sobre' => _violeta,
      'novedades' => _azul,
      'musica' => _rosa,
      'musica_carga' => _violeta,
      'simular' => _ambar,
      _ => _pizarra,
    };

/// El rango como tono: su color, y de fondo ese color muy aclarado.
_Tono _tonoRango(Rank r) => _Tono(Color.alphaBlend(r.color.withValues(alpha: 0.16), _blanco), r.color);

class PerfilClaroSeda extends StatelessWidget {
  const PerfilClaroSeda({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<PerfilVivo>(
        create: (ctx) => PerfilVivo(ctx)..cargarTrasElFotograma(),
        child: const _Claro(),
      );
}

class _Claro extends StatefulWidget {
  const _Claro();

  @override
  State<_Claro> createState() => _ClaroState();
}

class _ClaroState extends State<_Claro> {
  final ValueNotifier<double> _compacta = ValueNotifier(0);

  @override
  void dispose() {
    _compacta.dispose();
    super.dispose();
  }

  bool _alScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final v = ((n.metrics.pixels - 170) / 40).clamp(0.0, 1.0);
    if ((v - _compacta.value).abs() > 0.01 || v == 0 || v == 1) _compacta.value = v;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final vivo = context.watch<PerfilVivo>();
    final progreso = context.watch<ProgressProvider?>()?.progress;
    final grupos = gruposPerfilSeda(context);
    final pad = MediaQuery.paddingOf(context);
    final ancho = MediaQuery.sizeOf(context).width;
    final lateral = ancho > kAnchoPaginaSeda + 40 ? (ancho - kAnchoPaginaSeda) / 2 : 18.0;
    // La onda de Material, que el resto de la D no usa (allí todo se hunde con un muelle).
    final tema = Theme.of(context).copyWith(
      splashFactory: InkRipple.splashFactory,
      highlightColor: const Color(0x0A000000),
      splashColor: const Color(0x14000000),
    );

    var orden = 0;
    Widget entra(Widget hijo) => AparicionSeda(orden: orden++, child: hijo);

    final lista = ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
      padding: EdgeInsets.fromLTRB(lateral, pad.top + 24, lateral, 150),
      children: [
        entra(_Cabecera(progreso: progreso)),
        const SizedBox(height: 20),
        entra(_Botones(vivo: vivo)),
        const SizedBox(height: 26),
        entra(_Cifras(heatmap: vivo.heatmap)),
        const SizedBox(height: 10),
        entra(_Nivel(progreso: progreso, vivo: vivo)),
        const SizedBox(height: 10),
        entra(_Actividad(heatmap: vivo.heatmap)),
        const SizedBox(height: 10),
        entra(const _Pro()),
        for (final g in grupos)
          entra(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Rotulo(g.titulo),
            _Segmentos(ajustes: g.ajustes),
          ])),
        const SizedBox(height: 26),
        const _Salir(),
        const PieSeda(),
      ],
    );

    return Theme(
      data: tema,
      child: ColoredBox(
        color: kFondoSeda,
        child: Stack(children: [
          NotificationListener<ScrollNotification>(
            onNotification: _alScroll,
            child: RefreshIndicator(
              color: _tinta,
              backgroundColor: _superficie,
              displacement: pad.top + 40,
              onRefresh: vivo.cargar,
              child: lista,
            ),
          ),
          // La barra de arriba aparece al pasar la cabecera.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: ValueListenableBuilder<double>(
              valueListenable: _compacta,
              builder: (context, v, _) {
                if (v <= 0) return const SizedBox.shrink();
                return IgnorePointer(
                  child: Opacity(
                    opacity: v,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                        child: Container(
                          padding: EdgeInsets.only(top: pad.top + 12, bottom: 12),
                          decoration: BoxDecoration(
                            color: kFondoSeda.withValues(alpha: 0.86),
                            border: Border(bottom: BorderSide(color: _linea.withValues(alpha: v))),
                          ),
                          alignment: Alignment.center,
                          child: Transform.translate(
                            offset: Offset(0, 6 * (1 - v)),
                            child: const Text('Perfil', style: TextStyle(color: _tinta, fontSize: 16, fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

// =============================================================================
// Piezas
// =============================================================================

/// El icono en su círculo tonal.
class _IconoTono extends StatelessWidget {
  const _IconoTono(this.tono, this.icono, {this.lado = 40});

  final _Tono tono;
  final IconData icono;
  final double lado;

  @override
  Widget build(BuildContext context) => Container(
        width: lado,
        height: lado,
        decoration: BoxDecoration(color: tono.fondo, shape: BoxShape.circle),
        child: Icon(icono, size: lado * 0.52, color: tono.icono),
      );
}

/// Algo que se toca: la onda de Material y, además, se hunde un poco y vuelve con un pequeño rebote.
class _Toque extends StatefulWidget {
  const _Toque({
    super.key,
    required this.child,
    required this.alTocar,
    this.color = _superficie,
    this.radio = const BorderRadius.all(Radius.circular(24)),
    this.borde,
    this.hundir = true,
  });

  final Widget child;
  final void Function(BuildContext) alTocar;
  final Color color;
  final BorderRadius radio;
  final Color? borde;
  final bool hundir;

  @override
  State<_Toque> createState() => _ToqueState();
}

class _ToqueState extends State<_Toque> {
  bool _abajo = false;

  @override
  Widget build(BuildContext context) {
    final material = Material(
      color: widget.color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: widget.radio,
        side: widget.borde == null ? BorderSide.none : BorderSide(color: widget.borde!, width: 1.2),
      ),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          widget.alTocar(context);
        },
        onHighlightChanged: widget.hundir ? (v) => setState(() => _abajo = v) : null,
        child: widget.child,
      ),
    );
    if (!widget.hundir) return material;
    return AnimatedScale(
      scale: _abajo ? 0.975 : 1,
      duration: Duration(milliseconds: _abajo ? 110 : 420),
      curve: _abajo ? Curves.easeOut : Curves.easeOutBack,
      child: material,
    );
  }
}

/// El aro del nivel de Material 3, plano: lo hecho en el color del rango y, tras un hueco, lo que
/// falta en gris.
class _AroPlano extends StatelessWidget {
  const _AroPlano({required this.fraccion, required this.color, required this.lado, required this.child});

  final double fraccion;
  final Color color;
  final double lado;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: lado,
        height: lado,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fraccion.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 1200),
              curve: kCurvaSeda,
              builder: (context, f, _) => CustomPaint(painter: _PintorAroPlano(f, color)),
            ),
          ),
          child,
        ]),
      );
}

class _PintorAroPlano extends CustomPainter {
  const _PintorAroPlano(this.f, this.color);

  final double f;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const grosor = 4.0;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - grosor / 2;
    final caja = Rect.fromCircle(center: c, radius: r);
    const inicio = -math.pi / 2;
    final pincel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round;
    final hueco = (f <= 0.002 || f >= 0.998) ? 0.0 : (grosor * 2.6) / r;
    if (f < 0.998) {
      final barrido = 2 * math.pi * (1 - f) - 2 * hueco;
      if (barrido > 0) canvas.drawArc(caja, inicio + 2 * math.pi * f + hueco, barrido, false, pincel..color = const Color(0xFFE9EBEE));
    }
    if (f > 0.002) canvas.drawArc(caja, inicio, 2 * math.pi * f, false, pincel..color = color);
  }

  @override
  bool shouldRepaint(covariant _PintorAroPlano old) => old.f != f || old.color != color;
}

/// La barra del nivel de Material 3: lo hecho, un hueco, lo que falta y el punto de parada.
class _BarraPlana extends StatelessWidget {
  const _BarraPlana({required this.fraccion, required this.color});

  final double fraccion;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 8,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: fraccion.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 1200),
          curve: kCurvaSeda,
          builder: (context, f, _) => CustomPaint(painter: _PintorBarraPlana(f, color)),
        ),
      );
}

class _PintorBarraPlana extends CustomPainter {
  const _PintorBarraPlana(this.f, this.color);

  final double f;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final w = size.width;
    final radio = Radius.circular(h / 2);
    final x = w * f;
    final lleno = f >= 0.998;
    const hueco = 5.0;
    if (!lleno) {
      final desde = f <= 0.002 ? 0.0 : math.min(w, x + hueco);
      if (w - desde > h) {
        canvas.drawRRect(RRect.fromLTRBR(desde, 0, w, h, radio), Paint()..color = const Color(0xFFE6E8EC));
      }
      canvas.drawCircle(Offset(w - h / 2, h / 2), h * 0.22, Paint()..color = color);
    }
    if (f > 0.002) {
      canvas.drawRRect(RRect.fromLTRBR(0, 0, math.max(h, lleno ? w : x), h, radio), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _PintorBarraPlana old) => old.f != f || old.color != color;
}

// =============================================================================
// Cabecera y botones
// =============================================================================

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.progreso});

  final UserProgress? progreso;

  @override
  Widget build(BuildContext context) {
    final perfil = context.watch<AuthProvider>().profile;
    final usuario = perfil?.username;
    final p = progreso;
    final rango = p == null ? null : rankForLevel(p.level);
    return Column(children: [
      Pulsable(
        key: const ValueKey('d.avatar'),
        onTap: () => abrirSelectorAvatar(context),
        child: _AroPlano(
          lado: 112,
          fraccion: p == null ? 0 : (p.esTope ? 1 : p.fraccionNivel),
          color: rango?.color ?? _grisClaro,
          child: Container(
            width: 94,
            height: 94,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: kAcentoSuaveSeda),
            child: ClipOval(child: imagenAvatar(perfil?.avatarId ?? 1)),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Text(
        perfil?.fullName ?? 'Tu perfil',
        textAlign: TextAlign.center,
        maxLines: 2,
        style: const TextStyle(color: _tinta, fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: -0.7, height: 1.15),
      ),
      if (usuario != null && usuario.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text('@$usuario', style: const TextStyle(color: _gris, fontSize: 14.5)),
      ],
      if (p != null && rango != null) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
          decoration: BoxDecoration(color: _tonoRango(rango).fondo, borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: rango.color, shape: BoxShape.circle)),
            const SizedBox(width: 7),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Nivel ${p.level} · ${rango.name}',
                    style: const TextStyle(color: _tinta, fontSize: 13, fontWeight: FontWeight.w500)),
              ),
            ),
          ]),
        ),
      ],
    ]);
  }
}

class _Botones extends StatelessWidget {
  const _Botones({required this.vivo});

  final PerfilVivo vivo;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: _Boton(
            key: const ValueKey('d.editar'),
            icono: Icons.edit_outlined,
            texto: 'Editar perfil',
            relleno: true,
            alTocar: (_) => abrirEditorDatos(context),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Boton(
            key: const ValueKey('d.carne'),
            icono: Icons.badge_outlined,
            texto: 'Tu carné',
            alTocar: (_) => abrirCarne3D(context, vivo),
          ),
        ),
      ]);
}

/// Un botón de Material 3 en píldora: relleno de tinta o de contorno.
class _Boton extends StatelessWidget {
  const _Boton({super.key, required this.icono, required this.texto, required this.alTocar, this.relleno = false});

  final IconData icono;
  final String texto;
  final void Function(BuildContext) alTocar;
  final bool relleno;

  @override
  Widget build(BuildContext context) {
    final color = relleno ? _blanco : _tinta;
    return _Toque(
      alTocar: alTocar,
      color: relleno ? _tinta : _blanco,
      borde: relleno ? null : _linea,
      radio: BorderRadius.circular(99),
      child: SizedBox(
        height: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icono, size: 18, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(texto, maxLines: 1, style: TextStyle(color: color, fontSize: 14.5, fontWeight: FontWeight.w600)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// =============================================================================
// Cifras, nivel y actividad (datos: planos, salvo el nivel, que abre el progreso)
// =============================================================================

class _Cifras extends StatelessWidget {
  const _Cifras({required this.heatmap});

  final ActivityHeatmap? heatmap;

  @override
  Widget build(BuildContext context) {
    final c = cifrasDe(heatmap);
    return Row(children: [
      Expanded(child: _Cifra(tono: _naranja, icono: Icons.local_fire_department_rounded, valor: c.racha, texto: 'Racha')),
      const SizedBox(width: 10),
      Expanded(child: _Cifra(tono: _ambar, icono: Icons.emoji_events_outlined, valor: c.record, texto: 'Récord')),
      const SizedBox(width: 10),
      Expanded(child: _Cifra(tono: _azul, icono: Icons.mail_outline_rounded, valor: c.dailys, texto: 'Dailys')),
    ]);
  }
}

class _Cifra extends StatelessWidget {
  const _Cifra({required this.tono, required this.icono, required this.valor, required this.texto});

  final _Tono tono;
  final IconData icono;
  final int valor;
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
        decoration: BoxDecoration(color: _superficie, borderRadius: BorderRadius.circular(22)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _IconoTono(tono, icono, lado: 34),
          const SizedBox(height: 12),
          CifraSeda(valor,
              estilo: const TextStyle(color: _tinta, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -0.6, height: 1.1)),
          const SizedBox(height: 2),
          Text(texto, style: const TextStyle(color: _gris, fontSize: 12.5)),
        ]),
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
    final tono = rango == null ? _pizarra : _tonoRango(rango);
    return _Toque(
      key: const ValueKey('d.progreso'),
      alTocar: (_) => hojaPerfilSeda(context, vivo, const SingleChildScrollView(child: ProgressSection())),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _IconoTono(tono, Icons.trending_up_rounded),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Tu progreso', style: TextStyle(color: _gris, fontSize: 12.5)),
                const SizedBox(height: 1),
                Text(rango?.name ?? 'Nivel y desafíos',
                    style: const TextStyle(color: _tinta, fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3)),
              ]),
            ),
            if (p != null && p.xpTodayTotal > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: _verde.fondo, borderRadius: BorderRadius.circular(99)),
                child: Text('+${numeroEs(p.xpTodayTotal)} XP hoy',
                    style: TextStyle(color: _verde.icono, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            const SizedBox(width: 2),
            const Icon(Icons.chevron_right_rounded, color: _grisClaro, size: 22),
          ]),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: _BarraPlana(fraccion: p == null ? 0 : (p.esTope ? 1 : p.fraccionNivel), color: tono.icono),
          ),
          const SizedBox(height: 9),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Row(children: [
              Text(p == null ? 'XP' : '${numeroEs(p.xpIntoLevel)} / ${numeroEs(p.xpForNext)} XP',
                  style: const TextStyle(color: _gris, fontSize: 12.5)),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      p == null ? '' : (p.esTope ? 'Nivel máximo' : 'Nivel ${p.level + 1} en ${numeroEs(p.xpRestante)} XP'),
                      style: const TextStyle(color: _tinta, fontSize: 12.5, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// El verde de cada nivel de actividad (0-4): de gris a verde hondo.
Color _verdeActividad(int n) => switch (n) {
      <= 0 => const Color(0xFFE1E4E8),
      1 => const Color(0xFFC3EACF),
      2 => const Color(0xFF8ED2A6),
      3 => const Color(0xFF4CB079),
      _ => const Color(0xFF1C8448),
    };

class _Actividad extends StatelessWidget {
  const _Actividad({required this.heatmap});

  final ActivityHeatmap? heatmap;

  @override
  Widget build(BuildContext context) {
    final niveles = nivelesUltimosDias(heatmap);
    final activos = niveles.where((n) => n > 0).length;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(color: _superficie, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const _IconoTono(_verde, Icons.calendar_month_outlined),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Actividad', style: TextStyle(color: _tinta, fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3)),
              SizedBox(height: 1),
              Text('Tus últimos 30 días', style: TextStyle(color: _gris, fontSize: 12.5)),
            ]),
          ),
          Text('$activos/30', style: TextStyle(color: _verde.icono, fontSize: 15, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 16),
        TweenAnimationBuilder<double>(
          key: ValueKey(Object.hashAll(niveles)),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1000),
          builder: (context, v, _) => LayoutBuilder(builder: (context, c) {
            const sep = 5.0;
            final lado = (c.maxWidth - sep * 14) / 15;
            return CustomPaint(
              size: Size(c.maxWidth, lado * 2 + sep),
              painter: _PintorActividad(niveles, v, lado, sep),
            );
          }),
        ),
      ]),
    );
  }
}

class _PintorActividad extends CustomPainter {
  const _PintorActividad(this.niveles, this.v, this.lado, this.sep);

  final List<int> niveles;
  final double v;
  final double lado;
  final double sep;

  @override
  void paint(Canvas canvas, Size size) {
    final n = niveles.length;
    for (var i = 0; i < n; i++) {
      final x = (i % 15) * (lado + sep);
      final y = (i ~/ 15) * (lado + sep);
      final p = ((v - i / n * 0.5) / 0.5).clamp(0.0, 1.0);
      final e = 0.5 + 0.5 * Curves.easeOutBack.transform(p);
      final rect = Rect.fromCenter(center: Offset(x + lado / 2, y + lado / 2), width: lado * e, height: lado * e);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(lado * 0.3 * e)),
        Paint()..color = _verdeActividad(niveles[i]).withValues(alpha: (0.25 + 0.75 * p).clamp(0.0, 1.0)),
      );
      if (i == n - 1) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.inflate(2), Radius.circular(lado * 0.3 * e + 2)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = _tinta.withValues(alpha: p),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PintorActividad old) => old.v != v || old.lado != lado || !identical(old.niveles, niveles);
}

class _Pro extends StatelessWidget {
  const _Pro();

  @override
  Widget build(BuildContext context) => _Toque(
        key: const ValueKey('ajuste.premium'),
        color: const Color(0xFFFFF6E3),
        alTocar: (ctx) => abrirEnSeda(ctx, const EscaparatePremium(), desde: rectDe(ctx), radio: 24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: Color(0xFFFFE4A8), shape: BoxShape.circle),
              child: const Icon(Icons.workspace_premium_rounded, size: 22, color: Color(0xFF9A5B00)),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Hazte PRO', style: TextStyle(color: _tinta, fontSize: 16, fontWeight: FontWeight.w600)),
                SizedBox(height: 1),
                Text('Próximamente', style: TextStyle(color: Color(0xFF9A5B00), fontSize: 13)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFC99A4A), size: 22),
          ]),
        ),
      );
}

// =============================================================================
// Ajustes en listas segmentadas
// =============================================================================

class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 28, 16, 10),
        child: Text(texto, style: const TextStyle(color: _gris, fontSize: 13.5, fontWeight: FontWeight.w600, letterSpacing: 0.1)),
      );
}

/// Las filas de un grupo, cada una en su segmento: la primera y la última, muy redondeadas por
/// fuera; entre medias, esquinas pequeñas y dos píxeles de aire.
class _Segmentos extends StatelessWidget {
  const _Segmentos({required this.ajustes});

  final List<AjustePerfil> ajustes;

  @override
  Widget build(BuildContext context) {
    const grande = Radius.circular(24);
    const pequena = Radius.circular(6);
    final n = ajustes.length;
    return Column(children: [
      for (var i = 0; i < n; i++) ...[
        if (i > 0) const SizedBox(height: 2),
        _Fila(
          key: ValueKey('ajuste.${ajustes[i].id}'),
          ajuste: ajustes[i],
          radio: BorderRadius.vertical(top: i == 0 ? grande : pequena, bottom: i == n - 1 ? grande : pequena),
        ),
      ],
    ]);
  }
}

class _Fila extends StatelessWidget {
  const _Fila({super.key, required this.ajuste, required this.radio});

  final AjustePerfil ajuste;
  final BorderRadius radio;

  @override
  Widget build(BuildContext context) {
    final a = ajuste;
    final tono = _tonoDe(a.id);
    final Widget final_;
    if (a.interruptor != null && a.alCambiar != null) {
      final_ = _Interruptor(valor: a.interruptor!, alCambiar: a.alCambiar!, color: tono.icono);
    } else if (a.globo > 0) {
      final_ = Container(
        constraints: const BoxConstraints(minWidth: 22),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: _rojo.icono, borderRadius: BorderRadius.circular(99)),
        child: Text(a.globo > 9 ? '9+' : '${a.globo}',
            textAlign: TextAlign.center, style: const TextStyle(color: _blanco, fontSize: 12.5, fontWeight: FontWeight.w600)),
      );
    } else {
      final_ = const Icon(Icons.chevron_right_rounded, color: _grisClaro, size: 22);
    }
    return _Toque(
      radio: radio,
      hundir: false,
      alTocar: a.alTocar,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
          child: Row(children: [
            _IconoTono(tono, a.icono),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(a.titulo, style: const TextStyle(color: _tinta, fontSize: 16, fontWeight: FontWeight.w500, height: 1.25)),
                if (a.detalle != null && a.detalle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(a.detalle!, maxLines: 2, style: const TextStyle(color: _gris, fontSize: 13, height: 1.3)),
                ],
              ]),
            ),
            const SizedBox(width: 10),
            final_,
          ]),
        ),
      ),
    );
  }
}

/// El interruptor de Material 3 en el color de su fila: con la marca dentro cuando está activo.
class _Interruptor extends StatelessWidget {
  const _Interruptor({required this.valor, required this.alCambiar, required this.color});

  final bool valor;
  final ValueChanged<bool> alCambiar;
  final Color color;

  @override
  Widget build(BuildContext context) => Switch(
        value: valor,
        onChanged: (v) {
          HapticFeedback.selectionClick();
          alCambiar(v);
        },
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        thumbIcon: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Icon(Icons.check_rounded, size: 16, color: color) : null,
        ),
        activeThumbColor: _blanco,
        activeTrackColor: color,
        inactiveThumbColor: const Color(0xFF80858C),
        inactiveTrackColor: const Color(0xFFE6E8EC),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.transparent : const Color(0xFF80858C),
        ),
        trackOutlineWidth: const WidgetStatePropertyAll(1.6),
      );
}

class _Salir extends StatelessWidget {
  const _Salir();

  @override
  Widget build(BuildContext context) => _Toque(
        key: const ValueKey('ajuste.cerrar_sesion'),
        color: _rojo.fondo,
        radio: BorderRadius.circular(99),
        alTocar: (_) => confirmarCerrarSesion(context),
        child: SizedBox(
          height: 52,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.logout_rounded, size: 19, color: _rojo.icono),
            const SizedBox(width: 8),
            Text('Cerrar sesión', style: TextStyle(color: _rojo.icono, fontSize: 15, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}
