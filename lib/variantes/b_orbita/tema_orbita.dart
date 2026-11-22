import 'dart:math' as math;

import 'package:flutter/material.dart';

// La estética de la variante B: noche profunda, cristal y luz. No depende del kit sticker; el
// puente con el daily (que sigue siendo de papel) es el orbe, oscuro sobre el papel, y el
// hundimiento del papel en la noche al abrir el anillo.

const Color kNoche = Color(0xFF0D1224);
const Color kNocheMedia = Color(0xFF161D3A);
const Color kNocheAlta = Color(0xFF232C57);
const Color kLuz = Color(0xFFFF9A86); // coral encendido
const Color kCian = Color(0xFF7FE3F0);
const Color kTextoNoche = Color(0xFFF2F4FF);
const Color kTextoNocheSuave = Color(0xFFA9B1D6);

/// Color de cada sección en la órbita.
Color colorOrbita(int i) => const [kLuz, Color(0xFFFFC56E), kCian, Color(0xFF9BE58C), Color(0xFFC7A6FF)][i % 5];

ThemeData temaOrbita(ThemeData base) {
  final esquema = ColorScheme.fromSeed(
    seedColor: kLuz,
    brightness: Brightness.dark,
    primary: kLuz,
    secondary: kCian,
    surface: kNocheMedia,
    onSurface: kTextoNoche,
  );
  return base.copyWith(
    brightness: Brightness.dark,
    colorScheme: esquema,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: kNocheMedia,
    textTheme: base.textTheme.apply(bodyColor: kTextoNoche, displayColor: kTextoNoche, fontFamily: 'Lexend'),
    iconTheme: const IconThemeData(color: kTextoNoche),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : kTextoNocheSuave),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? kLuz : Colors.white12),
      trackOutlineColor: WidgetStateProperty.all(Colors.white24),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: kLuz),
  );
}

/// Un panel de cristal SIN desenfoque: degradado blanco translúcido, borde de luz y un brillo en el
/// canto de arriba. Sobre un fondo quieto se ve igual que el cristal esmerilado y no cuesta nada al
/// hacer scroll (un `BackdropFilter` por tarjeta repintaría el fondo en cada fotograma).
class Vidrio extends StatelessWidget {
  const Vidrio({
    super.key,
    required this.child,
    this.radio = 22,
    this.padding = const EdgeInsets.all(16),
    this.brillo = 0.10,
    this.acento,
    this.onTap,
  });

  final Widget child;
  final double radio;
  final EdgeInsetsGeometry padding;
  final double brillo;
  final Color? acento;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final caja = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radio),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: brillo + 0.04),
            Colors.white.withValues(alpha: brillo * 0.45),
          ],
        ),
        border: Border.all(color: (acento ?? Colors.white).withValues(alpha: acento == null ? 0.16 : 0.55), width: 1.2),
        boxShadow: [
          if (acento != null) BoxShadow(color: acento!.withValues(alpha: 0.28), blurRadius: 24, spreadRadius: -6),
          BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 18, offset: const Offset(0, 10)),
        ],
      ),
      child: child,
    );
    if (onTap == null) return caja;
    return _Pulsable(onTap: onTap!, child: caja);
  }
}

/// Se hunde un poco al pulsar (en profundidad, como todo en la órbita).
class _Pulsable extends StatefulWidget {
  const _Pulsable({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_Pulsable> createState() => _PulsableState();
}

class _PulsableState extends State<_Pulsable> {
  bool _abajo = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _abajo = true),
        onTapCancel: () => setState(() => _abajo = false),
        onTapUp: (_) => setState(() => _abajo = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _abajo ? 0.965 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

/// El fondo de la noche: degradado, dos nebulosas y estrellas. Se pinta una vez (`RepaintBoundary`).
class FondoNoche extends StatelessWidget {
  const FondoNoche({super.key});

  @override
  Widget build(BuildContext context) => const RepaintBoundary(child: CustomPaint(painter: _NochePainter(), child: SizedBox.expand()));
}

class _NochePainter extends CustomPainter {
  const _NochePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF151B3A), kNoche, Color(0xFF080B18)],
          stops: [0, 0.55, 1],
        ).createShader(r),
    );
    void nebulosa(Offset c, double radio, Color color) {
      canvas.drawCircle(
        c,
        radio,
        Paint()
          ..shader = RadialGradient(colors: [color.withValues(alpha: 0.32), color.withValues(alpha: 0)]).createShader(
            Rect.fromCircle(center: c, radius: radio),
          ),
      );
    }

    nebulosa(Offset(size.width * 0.85, size.height * 0.12), size.width * 0.7, const Color(0xFF5B3FD0));
    nebulosa(Offset(size.width * 0.1, size.height * 0.78), size.width * 0.8, const Color(0xFFB0476A));
    final azar = math.Random(7);
    final estrella = Paint();
    for (var i = 0; i < 90; i++) {
      final p = Offset(azar.nextDouble() * size.width, azar.nextDouble() * size.height);
      final t = azar.nextDouble();
      estrella.color = Colors.white.withValues(alpha: 0.15 + 0.55 * t * t);
      canvas.drawCircle(p, 0.5 + 1.1 * t * t, estrella);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Cabecera de una sección de la órbita: título grande con su punto de luz.
class CabeceraOrbita extends StatelessWidget {
  const CabeceraOrbita({super.key, required this.titulo, required this.lema, required this.color, this.final_});

  final String titulo;
  final String lema;
  final Color color;
  final Widget? final_;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // A la derecha queda sitio para la pastilla A·B·C.
      padding: const EdgeInsets.only(bottom: 22, right: 84),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: color, blurRadius: 12, spreadRadius: 1)],
                ),
              ),
              const SizedBox(width: 8),
              Text(lema.toUpperCase(),
                  style: const TextStyle(color: kTextoNocheSuave, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 2)),
            ]),
            const SizedBox(height: 6),
            Text(titulo,
                style: const TextStyle(color: kTextoNoche, fontSize: 34, fontWeight: FontWeight.w600, letterSpacing: -1.2, height: 1.05)),
          ]),
        ),
        if (final_ != null) final_!,
      ]),
    );
  }
}

/// Etiqueta de bloque dentro de la noche.
class EtiquetaOrbita extends StatelessWidget {
  const EtiquetaOrbita(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 22, 0, 12),
        child: Text(texto.toUpperCase(),
            style: const TextStyle(color: kTextoNocheSuave, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 2)),
      );
}

/// Un panel de luz para lo que viene del mundo de papel (el Panel de estadísticas, el progreso):
/// es la «ventana encendida» en la noche, y dentro rige el tema de siempre.
class VentanaClara extends StatelessWidget {
  const VentanaClara({super.key, required this.temaClaro, required this.child, this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 16)});

  final ThemeData temaClaro;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFAF6F4),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.5),
        boxShadow: [
          BoxShadow(color: kLuz.withValues(alpha: 0.18), blurRadius: 40, spreadRadius: -4),
          BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 14)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: temaClaro,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: temaClaro.colorScheme.onSurface),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
