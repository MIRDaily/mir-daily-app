// Piezas compartidas de «Crear con IA» (mapa, flashcards, resumen). Puerto de la web:
// src/components/ia/crear/Kit.tsx y crearIA.css (prototipo aprobado en LAB/ia-popups).
//
// Cada herramienta tiene su color y su textura: puntos (mapa), pauta (flashcards) y cuaderno con margen
// (resumen). Las opciones grandes llevan una escena animada (escenas_crear.dart): la elegida se reproduce
// en bucle; las demás enseñan su fotograma final.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../sticker/sticker.dart';

enum HerramientaIa { mapa, flashcards, resumen }

/// Los colores de una herramienta (--cia-acc, --cia-acc-d, --cia-soft, --cia-ink, --cia-boton).
class TemaCrear {
  final Color acc;
  final Color accD;
  final Color soft;
  final Color ink;
  final Color boton;
  final IconData icono;
  const TemaCrear({required this.acc, required this.accD, required this.soft, required this.ink, required this.boton, required this.icono});

  static TemaCrear de(HerramientaIa h) => switch (h) {
        HerramientaIa.mapa => const TemaCrear(
            acc: Color(0xFFE8A598), accD: Color(0xFFC97D6F), soft: Color(0xFFFCEFEC), ink: Color(0xFF8E4F43), boton: Color(0xFFE8A598), icono: Icons.account_tree_rounded),
        HerramientaIa.flashcards => const TemaCrear(
            acc: Color(0xFF7FB3D5), accD: Color(0xFF3F7EA6), soft: Color(0xFFEAF3FA), ink: Color(0xFF2B5A7A), boton: Color(0xFF3F7EA6), icono: Icons.style_rounded),
        HerramientaIa.resumen => const TemaCrear(
            acc: Color(0xFF8BA888), accD: Color(0xFF5E7F5B), soft: Color(0xFFEEF4EC), ink: Color(0xFF3F5A3D), boton: Color(0xFF5E7F5B), icono: Icons.text_snippet_rounded),
      };
}

const Color kFondoCrear = Color(0xFFFAF7F4);
const Color kBordeSuave = Color(0xFFEDE6DE);
const Color kRojoCrear = Color(0xFFB04A5E);

/// ¿Animaciones reducidas en el sistema?
bool sinMovimiento(BuildContext context) => MediaQuery.maybeOf(context)?.disableAnimations ?? false;

// ---- Textura de la cabecera ------------------------------------------------------------------------

class _Textura extends CustomPainter {
  final HerramientaIa h;
  const _Textura(this.h);

  @override
  void paint(Canvas canvas, Size size) {
    switch (h) {
      case HerramientaIa.mapa:
        final p = Paint()..color = const Color(0xFFC97D6F).withValues(alpha: 0.35 * 0.55);
        for (var y = 1.0; y < size.height; y += 14) {
          for (var x = 1.0; x < size.width; x += 14) {
            canvas.drawCircle(Offset(x, y), 1.2, p);
          }
        }
      case HerramientaIa.flashcards:
        final p = Paint()
          ..color = const Color(0xFF3F7EA6).withValues(alpha: 0.18 * 0.55)
          ..strokeWidth = 1;
        for (var y = 17.5; y < size.height; y += 18) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
        }
      case HerramientaIa.resumen:
        final p = Paint()
          ..color = const Color(0xFF5E7F5B).withValues(alpha: 0.22 * 0.55)
          ..strokeWidth = 1;
        for (var y = 21.5; y < size.height; y += 22) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
        }
        canvas.drawLine(const Offset(34.5, 0), Offset(34.5, size.height), Paint()
          ..color = const Color(0xFFB04A5E).withValues(alpha: 0.25 * 0.55)
          ..strokeWidth = 1);
    }
  }

  @override
  bool shouldRepaint(_Textura old) => old.h != h;
}

/// Icono, título, subtítulo y la ficha del documento con «Cambiar».
class CabeceraCrear extends StatelessWidget {
  final HerramientaIa herramienta;
  final String titulo;
  final String subtitulo;
  final ({String nombre, String datos})? documento;
  final VoidCallback? onCambiarDocumento;
  final VoidCallback? onCerrar;
  final bool iconoVivo;

  const CabeceraCrear({
    super.key,
    required this.herramienta,
    required this.titulo,
    required this.subtitulo,
    this.documento,
    this.onCambiarDocumento,
    this.onCerrar,
    this.iconoVivo = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = TemaCrear.de(herramienta);
    Widget icono = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: t.acc, borderRadius: BorderRadius.circular(16), border: Border.all(color: kInk, width: 2), boxShadow: inkShadow(3)),
      child: Icon(t.icono, color: Colors.white, size: 24),
    );
    if (iconoVivo && !sinMovimiento(context)) icono = _Balanceo(child: icono);
    return Container(
      decoration: BoxDecoration(color: t.soft, border: const Border(bottom: BorderSide(color: kInk, width: 2))),
      child: CustomPaint(
        painter: _Textura(herramienta),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              icono,
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(titulo, key: ValueKey(titulo), style: const TextStyle(color: kInk, fontSize: 18.5, fontWeight: FontWeight.w900, letterSpacing: -0.3)),
                  ),
                  if (subtitulo.isNotEmpty)
                    Text(subtitulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.ink, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              if (onCerrar != null)
                IconButton(
                  onPressed: onCerrar,
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close_rounded, color: kMuted),
                ),
            ]),
            if (documento != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kInk, width: 2)),
                child: Row(children: [
                  Icon(Icons.description_rounded, color: t.accD, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(documento!.nombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk, fontSize: 13, fontWeight: FontWeight.w800)),
                      Text(documento!.datos, style: const TextStyle(color: kMuted, fontSize: 11.5)),
                    ]),
                  ),
                  if (onCambiarDocumento != null)
                    TextButton(
                      onPressed: onCambiarDocumento,
                      style: TextButton.styleFrom(foregroundColor: t.accD, textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, fontFamily: 'Lexend')),
                      child: const Text('Cambiar'),
                    ),
                ]),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// El icono de la cabecera se balancea mientras se genera (.cia-icono-vivo).
class _Balanceo extends StatefulWidget {
  final Widget child;
  const _Balanceo({required this.child});
  @override
  State<_Balanceo> createState() => _BalanceoState();
}

class _BalanceoState extends State<_Balanceo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final s = math.sin(_c.value * 2 * math.pi);
          return Transform.rotate(angle: s * 8 * math.pi / 180, child: Transform.scale(scale: 1 + 0.04 * (s + 1), child: child));
        },
        child: widget.child,
      );
}

/// «1 ¿Cuánto detalle?», con una nota a la derecha.
class TituloBloque extends StatelessWidget {
  final int? n;
  final String texto;
  final String? nota;
  const TituloBloque({super.key, this.n, required this.texto, this.nota});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          if (n != null) ...[
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: kInk, shape: BoxShape.circle),
              child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(child: Text(texto, style: const TextStyle(color: kInk, fontSize: 13.5, fontWeight: FontWeight.w900))),
          if (nota != null) ...[
            const SizedBox(width: 8),
            Text(nota!, style: const TextStyle(color: kMuted, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ],
        ]),
      );
}

// ---- Opción con escena ------------------------------------------------------------------------------

/// Dibuja una escena en el segundo `t` de su animación (t grande = fotograma final).
typedef PintorEscena = Widget Function(double t);

/// Cuánto dura una escena; la elegida vuelve a empezar al acabar (DURACION_ESCENA de la web).
const double duracionEscena = 4.2;

class OpcionAnimada extends StatefulWidget {
  final bool activa;
  final VoidCallback onElegir;
  final String titulo;
  final String descripcion;
  final String? dato;
  final PintorEscena escena;
  final HerramientaIa herramienta;
  final bool redonda;

  const OpcionAnimada({
    super.key,
    required this.activa,
    required this.onElegir,
    required this.titulo,
    required this.descripcion,
    required this.escena,
    required this.herramienta,
    this.dato,
    this.redonda = true,
  });

  @override
  State<OpcionAnimada> createState() => _OpcionAnimadaState();
}

class _OpcionAnimadaState extends State<OpcionAnimada> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  bool _quieta = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(OpcionAnimada old) {
    super.didUpdateWidget(old);
    if (old.activa != widget.activa) _ajustar();
  }

  void _ajustar() {
    if (widget.activa && !sinMovimiento(context)) {
      _quieta = false;
      // Una escena en marcha nunca se reinicia: se sigue el bucle desde donde vaya.
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
      _quieta = true;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TemaCrear.de(widget.herramienta);
    final a = widget.activa;
    return GestureDetector(
      onTap: widget.onElegir,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: a ? kInk : kBordeSuave, width: 2),
          boxShadow: a ? [BoxShadow(color: t.acc, offset: const Offset(4, 4))] : const [],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Container(
            height: 74,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: a ? Colors.white : kFondoCrear, borderRadius: BorderRadius.circular(12)),
            clipBehavior: Clip.antiAlias,
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => widget.escena(_quieta ? 99 : _c.value * duracionEscena),
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            _Casilla(marcada: a, redonda: widget.redonda),
            const SizedBox(width: 8),
            Expanded(child: Text(widget.titulo, style: const TextStyle(color: kInk, fontSize: 13.5, fontWeight: FontWeight.w900, height: 1.15))),
          ]),
          const SizedBox(height: 3),
          Text(widget.descripcion, style: const TextStyle(color: kMuted, fontSize: 11.5, height: 1.3)),
          if (widget.dato != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(99)),
              child: Text(widget.dato!, style: TextStyle(color: t.ink, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ],
        ]),
      ),
    );
  }
}

class _Casilla extends StatelessWidget {
  final bool marcada;
  final bool redonda;
  const _Casilla({required this.marcada, this.redonda = true});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: marcada ? kInk : Colors.white,
          shape: redonda ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: redonda ? null : BorderRadius.circular(5),
          border: Border.all(color: kInk, width: 2),
        ),
        child: AnimatedScale(
          scale: marcada ? 1 : 0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          child: const Icon(Icons.check_rounded, size: 12, color: Colors.white),
        ),
      );
}

/// Varias opciones en fila (2 o 3), a la misma altura.
class Opciones extends StatelessWidget {
  final List<Widget> children;
  const Opciones({super.key, required this.children});

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: children[i]),
          ],
        ]),
      );
}

// ---- Interruptor ------------------------------------------------------------------------------------

class LineaInterruptor extends StatelessWidget {
  final bool activo;
  final ValueChanged<bool> onCambiar;
  final String etiqueta;
  final String? info;
  final HerramientaIa herramienta;

  const LineaInterruptor({super.key, required this.activo, required this.onCambiar, required this.etiqueta, required this.herramienta, this.info});

  @override
  Widget build(BuildContext context) {
    final t = TemaCrear.de(herramienta);
    return GestureDetector(
      onTap: () => onCambiar(!activo),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: activo ? kInk : kBordeSuave, width: 2)),
        child: Row(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 40,
            height: 24,
            decoration: BoxDecoration(color: activo ? t.acc : kBordeSuave, borderRadius: BorderRadius.circular(99), border: Border.all(color: kInk, width: 2)),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              alignment: activo ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.all(2),
                width: 16,
                height: 16,
                decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: kInk, width: 2)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(etiqueta, style: const TextStyle(color: kInk, fontSize: 13, fontWeight: FontWeight.w800))),
          if (info != null)
            Tooltip(
              message: info!,
              triggerMode: TooltipTriggerMode.tap,
              showDuration: const Duration(seconds: 6),
              child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.info_outline_rounded, size: 18, color: kMuted)),
            ),
        ]),
      ),
    );
  }
}

// ---- Detalles plegables -----------------------------------------------------------------------------

class Detalles extends StatelessWidget {
  final List<Widget> children;
  const Detalles({super.key, required this.children});

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kInk, width: 2)),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: kBordeSuave),
            children[i],
          ],
        ]),
      );
}

class FilaDetalle extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final String valor;
  final bool abierta;
  final VoidCallback onAlternar;
  final Widget child;
  final HerramientaIa herramienta;

  const FilaDetalle({
    super.key,
    required this.icono,
    required this.etiqueta,
    required this.valor,
    required this.abierta,
    required this.onAlternar,
    required this.child,
    required this.herramienta,
  });

  @override
  Widget build(BuildContext context) {
    final t = TemaCrear.de(herramienta);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InkWell(
        onTap: onAlternar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(10)),
              child: Icon(icono, size: 18, color: t.accD),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(etiqueta.toUpperCase(), style: const TextStyle(color: kMuted, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                Text(valor, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk, fontSize: 13, fontWeight: FontWeight.w800)),
              ]),
            ),
            AnimatedRotation(
              turns: abierta ? 0.5 : 0,
              duration: const Duration(milliseconds: 250),
              child: const Icon(Icons.expand_more_rounded, color: kMuted),
            ),
          ]),
        ),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: abierta ? Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), child: child) : const SizedBox(width: double.infinity),
      ),
    ]);
  }
}

// ---- Pie: precio y botón ----------------------------------------------------------------------------

class PieCrear extends StatelessWidget {
  final Widget? precio;
  final String boton;
  final VoidCallback onGenerar;
  final bool puede;
  final String? falta;
  final HerramientaIa herramienta;

  const PieCrear({super.key, required this.boton, required this.onGenerar, required this.puede, required this.herramienta, this.precio, this.falta});

  @override
  Widget build(BuildContext context) {
    final t = TemaCrear.de(herramienta);
    return Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kInk, width: 2))),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (precio != null) ...[precio!, const SizedBox(height: 10)],
          StickerButton(label: boton, icon: Icons.auto_awesome_rounded, color: t.boton, expand: true, onPressed: puede ? onGenerar : null),
          if (!puede && falta != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.error_rounded, size: 16, color: kRojoCrear),
              const SizedBox(width: 6),
              Expanded(child: Text(falta!, style: const TextStyle(color: kRojoCrear, fontSize: 12, fontWeight: FontWeight.w800))),
            ]),
          ],
          const SizedBox(height: 8),
          const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.lock_rounded, size: 13, color: kMuted),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Tu archivo no se guarda. El texto va a la IA (DeepSeek) solo para generar; revisa el resultado antes de estudiar con él.',
                style: TextStyle(color: kMuted, fontSize: 10.5, height: 1.35),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Un aviso en rojo suave (errores de generación).
class AvisoError extends StatelessWidget {
  final String texto;
  const AvisoError(this.texto, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: const Color(0xFFFAEAED), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x4DD4667A))),
        child: Text(texto, style: const TextStyle(color: kRojoCrear, fontSize: 13, fontWeight: FontWeight.w600, height: 1.35)),
      );
}

/// Una pastilla elegible (p. ej. «Un mapa por tema» / «Un mapa grande»).
class PastillaCrear extends StatelessWidget {
  final String texto;
  final bool activa;
  final VoidCallback onTap;
  final HerramientaIa herramienta;
  final Color? punto;

  const PastillaCrear({super.key, required this.texto, required this.activa, required this.onTap, required this.herramienta, this.punto});

  @override
  Widget build(BuildContext context) {
    final t = TemaCrear.de(herramienta);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.fromLTRB(punto != null ? 8 : 12, 6, 12, 6),
        decoration: BoxDecoration(
          color: activa ? (punto != null ? Colors.white : t.soft) : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: activa ? kInk : kBordeSuave, width: 2),
          boxShadow: activa && punto != null ? inkShadow(2) : const [],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (punto != null) ...[
            AnimatedOpacity(
              opacity: activa ? 1 : 0.35,
              duration: const Duration(milliseconds: 180),
              child: Container(width: 14, height: 14, decoration: BoxDecoration(color: punto, shape: BoxShape.circle)),
            ),
            const SizedBox(width: 6),
          ],
          Text(texto, style: TextStyle(color: activa ? kInk : kMuted, fontSize: 12.5, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }
}

/// Entra suave desde abajo (para los bloques de los ajustes y del resultado).
class EntraSuave extends StatelessWidget {
  final Widget child;
  final int retardoMs;
  const EntraSuave({super.key, required this.child, this.retardoMs = 0});

  @override
  Widget build(BuildContext context) {
    if (sinMovimiento(context)) return child;
    final total = 380 + retardoMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      builder: (_, v, c) {
        final x = total == 0 ? 1.0 : ((v * total - retardoMs) / 380).clamp(0.0, 1.0);
        final e = Curves.easeOutCubic.transform(x);
        return Opacity(opacity: e, child: Transform.translate(offset: Offset(0, 14 * (1 - e)), child: c));
      },
      child: child,
    );
  }
}

/// Botón secundario: tinta sobre blanco, con la sombra dura del kit (el StickerButton pinta el texto en
/// blanco y sobre fondo blanco no se leería).
class BotonSecundarioCrear extends StatefulWidget {
  final String texto;
  final IconData? icono;
  final Color? colorIcono;
  final VoidCallback? onPressed;
  const BotonSecundarioCrear({super.key, required this.texto, this.icono, this.colorIcono, this.onPressed});

  @override
  State<BotonSecundarioCrear> createState() => _BotonSecundarioCrearState();
}

class _BotonSecundarioCrearState extends State<BotonSecundarioCrear> {
  bool _abajo = false;

  @override
  Widget build(BuildContext context) {
    final activo = widget.onPressed != null;
    return GestureDetector(
      onTapDown: activo ? (_) => setState(() => _abajo = true) : null,
      onTapCancel: () => setState(() => _abajo = false),
      onTapUp: (_) => setState(() => _abajo = false),
      onTap: widget.onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        transform: Matrix4.translationValues(_abajo ? 3 : 0, _abajo ? 3 : 0, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kInk, width: 2),
          boxShadow: _abajo || !activo ? const [] : inkShadow(3),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (widget.icono != null) ...[Icon(widget.icono, size: 18, color: widget.colorIcono ?? kInk), const SizedBox(width: 8)],
          Flexible(child: Text(widget.texto, textAlign: TextAlign.center, style: const TextStyle(color: kInk, fontSize: 14, fontWeight: FontWeight.w800, fontFamily: 'Lexend'))),
        ]),
      ),
    );
  }
}
