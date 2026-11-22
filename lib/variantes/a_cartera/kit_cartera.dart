import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/providers/daily_provider.dart';
import '../../core/providers/progress_provider.dart';
import '../../core/services/avisos_service.dart';
import '../../features/profile/screens/avisos_screen.dart' show GloboAvisos;
import '../../features/progress/widgets/anillo_nivel.dart';
import '../../shared/sticker/sticker.dart';
import '../../shared/sticker/textures.dart';
import '../comun/secciones.dart';

// El kit sticker de siempre (borde de tinta, sombra dura sin blur, coral, Lexend, texturas),
// llevado a objetos: lomos de tarjeta, caras de cartera y la pestaña de cada tarjeta. Vive aquí y
// no en lib/shared/sticker/, que no se toca.

/// El color de cada tarjeta de la cartera.
Color colorCartera(Seccion s) => switch (s) {
      Seccion.daily => kAccent,
      Seccion.studio => const Color(0xFFD68C7F),
      Seccion.versus => const Color(0xFF7BA7C4),
      Seccion.panel => const Color(0xFF6E8E6B),
      Seccion.perfil => const Color(0xFF7D8A96),
    };

/// La textura de cada tarjeta: el anticipo de lo que hay dentro, como en las fichas de Studio.
Decoration texturaCartera(Seccion s) => switch (s) {
      Seccion.daily => tintedPaper(kAccent, step: 26),
      Seccion.studio => ruledPaper(step: 22),
      Seccion.versus => graphPaper(tint: const Color(0xFF7BA7C4), step: 12),
      Seccion.panel => graphPaper(tint: const Color(0xFF6E8E6B), step: 16),
      Seccion.perfil => laminatedPaper(),
    };

String lemaCartera(Seccion s) => switch (s) {
      Seccion.daily => 'Tu sobre de hoy',
      Seccion.studio => 'Tu centro de estudio',
      Seccion.versus => 'Compite en directo',
      Seccion.panel => 'Cómo vas, en datos',
      Seccion.perfil => 'Tu carné y tus ajustes',
    };

/// Lo que la variante A ofrece a sus portadas: volver a la cartera (tocar o arrastrar la pestaña) y
/// sacar otra tarjeta.
class ControlCartera extends InheritedWidget {
  const ControlCartera({
    super.key,
    required this.abrirCartera,
    required this.arrastrar,
    required this.soltar,
    required this.sacar,
    required super.child,
  });

  final VoidCallback abrirCartera;
  final ValueChanged<double> arrastrar;
  final ValueChanged<double> soltar;
  final ValueChanged<Seccion> sacar;

  static ControlCartera? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ControlCartera>();

  @override
  bool updateShouldNotify(ControlCartera oldWidget) => false;
}

/// La pestaña de arriba de cada tarjeta abierta: dice qué tarjeta es y, tocándola o tirando de
/// ella hacia abajo, la devuelve a la cartera.
class PestanaTarjeta extends StatelessWidget {
  const PestanaTarjeta({super.key, required this.seccion, this.titulo, this.lema});

  final Seccion seccion;
  final String? titulo;
  final String? lema;

  @override
  Widget build(BuildContext context) {
    final control = ControlCartera.of(context);
    final color = colorCartera(seccion);
    return GestureDetector(
      key: ValueKey('a.pestana.${seccion.name}'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        control?.abrirCartera();
      },
      onVerticalDragUpdate: (d) => control?.arrastrar(d.delta.dy),
      onVerticalDragEnd: (d) => control?.soltar(d.primaryVelocity ?? 0),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kInk, width: 2),
              boxShadow: inkShadow(3),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(seccion.icono, size: 18, color: Colors.white),
              const SizedBox(width: 6),
              Text(
                (titulo ?? seccion.titulo).toUpperCase(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1.4),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              lema ?? lemaCartera(seccion),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kInk, fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: -0.4),
            ),
          ),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: kInk, width: 2),
            ),
            child: const Icon(Icons.keyboard_arrow_down_rounded, color: kInk),
          ),
        ]),
      ),
    );
  }
}

/// Una frase viva para la cara de cada tarjeta en la cartera.
String resumenCartera(BuildContext context, Seccion s) {
  switch (s) {
    case Seccion.daily:
      final st = context.watch<DailyProvider>().status;
      return switch (st) {
        DailyStatus.completed => 'Hecho hoy · vuelve mañana a por otro',
        DailyStatus.ready || DailyStatus.playing || DailyStatus.submitting => 'Cinco preguntas te esperan',
        DailyStatus.error => 'No se pudo cargar · toca para reintentar',
        _ => 'Preparando tu sobre…',
      };
    case Seccion.studio:
      return 'Mazos, flashcards, simulacros y 5 más';
    case Seccion.versus:
      return 'Abre una sala o únete con un código';
    case Seccion.panel:
      final p = context.watch<ProgressProvider?>()?.progress;
      return p == null ? 'Tus estadísticas' : 'Nivel ${p.level} · racha de ${p.currentStreak} días';
    case Seccion.perfil:
      final n = context.watch<Avisos?>()?.noLeidas ?? 0;
      if (n > 0) return n == 1 ? '1 aviso sin leer' : '$n avisos sin leer';
      final u = context.watch<AuthProvider>().profile?.username;
      return (u == null || u.isEmpty) ? 'Carné, cuenta y preferencias' : '@$u';
  }
}

/// La cara de una tarjeta en la cartera: su color, su textura y su resumen. Es ligera a propósito
/// (la portada de verdad no se pinta en la vista de cartera).
class CaraTarjeta extends StatelessWidget {
  const CaraTarjeta({super.key, required this.seccion, required this.alto, this.onTap});

  final Seccion seccion;

  /// Lo que asoma de la tarjeta en la cascada: la cabecera se encaja ahí.
  final double alto;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = colorCartera(seccion);
    final dosLineas = alto >= 72;
    return GestureDetector(
      key: ValueKey('a.cara.${seccion.name}'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: kInk, width: 2.5),
          boxShadow: inkShadow(5),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(children: [
            Positioned.fill(child: DecoratedBox(decoration: texturaCartera(seccion))),
            // Franja de color en el canto, como el lomo que se ve desde el montón.
            Positioned(left: 0, top: 0, right: 0, height: 7, child: ColoredBox(color: color)),
            Padding(
              padding: EdgeInsets.fromLTRB(16, dosLineas ? 18 : 12, 16, 0),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _IconoSeccion(seccion: seccion, lado: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(seccion.titulo,
                        style: const TextStyle(color: kInk, fontWeight: FontWeight.w900, fontSize: 19, letterSpacing: -0.3)),
                    if (dosLineas) ...[
                      const SizedBox(height: 2),
                      Text(resumenCartera(context, seccion),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: kMuted,
                            fontSize: 12.5,
                            backgroundColor: Colors.white.withValues(alpha: 0.6),
                          )),
                    ],
                  ]),
                ),
                const Icon(Icons.open_in_full_rounded, size: 18, color: kMuted),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// El icono de una sección en su pastilla de color. El de Perfil lleva el aro del nivel y el globo
/// de avisos, como el icono de Perfil de la barra de siempre.
class _IconoSeccion extends StatelessWidget {
  const _IconoSeccion({required this.seccion, required this.lado});

  final Seccion seccion;
  final double lado;

  @override
  Widget build(BuildContext context) {
    final icono = Icon(seccion.icono, color: Colors.white, size: lado * 0.5);
    Widget dentro = seccion == Seccion.perfil ? AnilloNivel(lado: lado * 0.8, child: icono) : icono;
    final caja = Container(
      width: lado,
      height: lado,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colorCartera(seccion),
        borderRadius: BorderRadius.circular(lado * 0.3),
        border: Border.all(color: kInk, width: 2),
      ),
      child: dentro,
    );
    return seccion == Seccion.perfil ? GloboAvisos(child: caja) : caja;
  }
}

/// Un lomo del canto: la parte de una tarjeta que asoma del montón. El de la tarjeta que está fuera
/// se pinta como su hueco (borde a trazos), para que se vea adónde volverá.
class LomoCartera extends StatelessWidget {
  const LomoCartera({super.key, required this.seccion, required this.fuera, required this.onTap, this.vertical = false});

  final Seccion seccion;
  final bool fuera;
  final VoidCallback onTap;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final color = colorCartera(seccion);
    final cuerpo = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        _IconoLomo(seccion: seccion, fuera: fuera),
        const SizedBox(height: 3),
        Text(
          seccion.titulo,
          maxLines: 1,
          overflow: TextOverflow.clip,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.2,
            color: fuera ? kMuted : kInk,
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      selected: fuera,
      label: seccion.titulo,
      child: GestureDetector(
        key: ValueKey('a.lomo.${seccion.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: kEaseOut,
          margin: EdgeInsets.only(top: (!vertical && fuera) ? 8 : 0, left: (vertical && fuera) ? 8 : 0),
          decoration: fuera
              ? BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.5),
                  borderRadius: _radio,
                  border: Border.all(color: kInk.withValues(alpha: 0.25), width: 2),
                )
              : BoxDecoration(
                  color: Colors.white,
                  borderRadius: _radio,
                  border: Border.all(color: kInk, width: 2),
                  boxShadow: inkShadow(3),
                ),
          child: ClipRRect(
            borderRadius: _radio,
            child: Stack(children: [
              if (!fuera)
                Positioned(
                  left: 0,
                  top: 0,
                  right: vertical ? null : 0,
                  bottom: vertical ? 0 : null,
                  width: vertical ? 6 : null,
                  height: vertical ? null : 6,
                  child: ColoredBox(color: color),
                ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(3, 6, 3, 2),
                  child: FittedBox(fit: BoxFit.scaleDown, child: cuerpo),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  BorderRadius get _radio => vertical
      ? const BorderRadius.horizontal(right: Radius.circular(16), left: Radius.circular(6))
      : const BorderRadius.vertical(top: Radius.circular(16), bottom: Radius.circular(6));
}

class _IconoLomo extends StatelessWidget {
  const _IconoLomo({required this.seccion, required this.fuera});

  final Seccion seccion;
  final bool fuera;

  @override
  Widget build(BuildContext context) {
    final color = fuera ? kMuted : colorCartera(seccion);
    final icono = Icon(seccion.icono, size: 20, color: color);
    if (seccion != Seccion.perfil) return SizedBox(width: 26, height: 26, child: Center(child: icono));
    return GloboAvisos(child: AnilloNivel(lado: 26, child: icono));
  }
}
