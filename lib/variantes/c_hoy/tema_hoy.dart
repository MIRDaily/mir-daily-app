import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// La estética de la variante C: editorial suizo. Papel de periódico, tinta casi negra, un rojo de
// portada, filetes, versalitas y números grandes. Solo Lexend (la de la app) a pesos y tamaños de
// periódico: nada que descargar. El papel es primo del beige del daily, así que el paso del daily a
// la portada de hoy es pasar de página, no cambiar de mundo.

const Color kPapel = Color(0xFFF6F2EA);
const Color kPapelOscuro = Color(0xFFECE6DA);
const Color kTinta = Color(0xFF151515);
const Color kTintaSuave = Color(0xFF5E5A52);
const Color kRojo = Color(0xFFD7263D);
const Color kFilete = Color(0xFF151515);

ThemeData temaHoy(ThemeData base) => base.copyWith(
      scaffoldBackgroundColor: kPapel,
      colorScheme: base.colorScheme.copyWith(primary: kRojo, secondary: kTinta, surface: kPapel, onSurface: kTinta),
      textTheme: base.textTheme.apply(bodyColor: kTinta, displayColor: kTinta, fontFamily: 'Lexend'),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: kRojo),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : kTintaSuave),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? kRojo : kPapelOscuro),
        trackOutlineColor: WidgetStateProperty.all(kTinta.withValues(alpha: 0.4)),
      ),
    );

/// Versalitas de periódico: la etiqueta encima de un titular.
class Antetitulo extends StatelessWidget {
  const Antetitulo(this.texto, {super.key, this.color = kRojo});

  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
        texto.toUpperCase(),
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 2.2),
      );
}

class Titular extends StatelessWidget {
  const Titular(this.texto, {super.key, this.tamano = 34});

  final String texto;
  final double tamano;

  @override
  Widget build(BuildContext context) => Text(
        texto,
        style: TextStyle(color: kTinta, fontSize: tamano, fontWeight: FontWeight.w900, letterSpacing: -tamano * 0.045, height: 1.04),
      );
}

class Entradilla extends StatelessWidget {
  const Entradilla(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) => Text(
        texto,
        style: const TextStyle(color: kTintaSuave, fontSize: 15, height: 1.5, fontWeight: FontWeight.w400),
      );
}

/// Un filete: línea fina, o doble (la de debajo de la cabecera de un periódico).
class Filete extends StatelessWidget {
  const Filete({super.key, this.doble = false, this.grosor = 1, this.margen = const EdgeInsets.symmetric(vertical: 14)});

  final bool doble;
  final double grosor;
  final EdgeInsets margen;

  @override
  Widget build(BuildContext context) => Padding(
        padding: margen,
        child: doble
            ? Column(children: [
                Container(height: 3, color: kFilete),
                const SizedBox(height: 2),
                Container(height: 1, color: kFilete),
              ])
            : Container(height: grosor, color: kFilete),
      );
}

/// La barra de arriba de cada página: volver y el folio.
class FolioHoy extends StatelessWidget {
  const FolioHoy({super.key, required this.folio, required this.onVolver, this.icono = Icons.arrow_back_rounded});

  final String folio;
  final VoidCallback onVolver;
  final IconData icono;

  @override
  Widget build(BuildContext context) => Padding(
        // A la derecha queda sitio para la pastilla A·B·C.
        padding: const EdgeInsets.only(right: 84),
        child: Row(children: [
          GestureDetector(
            key: const ValueKey('c.volver'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              onVolver();
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 14, 8),
              child: Icon(icono, color: kTinta, size: 24),
            ),
          ),
          Expanded(
            child: Text(
              folio.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kTintaSuave, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 2),
            ),
          ),
        ]),
      );
}

/// Una entrada numerada: «01  Mazos — repaso espaciado…». Es la forma de casi todo en la C.
class EntradaNumerada extends StatelessWidget {
  const EntradaNumerada({
    super.key,
    required this.numero,
    required this.titulo,
    required this.onTap,
    this.texto,
    this.etiqueta,
    this.destacada = false,
    this.icono,
  });

  final String numero;
  final String titulo;
  final String? texto;
  final String? etiqueta;
  final bool destacada;
  final IconData? icono;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x33151515)))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 46,
            child: Text(numero,
                style: TextStyle(
                  color: destacada ? kRojo : kTinta,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1,
                  height: 1,
                )),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (etiqueta != null) ...[
                Antetitulo(etiqueta!, color: destacada ? kRojo : kTintaSuave),
                const SizedBox(height: 3),
              ],
              Text(titulo, style: const TextStyle(color: kTinta, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -0.4, height: 1.15)),
              if (texto != null) ...[
                const SizedBox(height: 4),
                Text(texto!, style: const TextStyle(color: kTintaSuave, fontSize: 13.5, height: 1.45)),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icono ?? Icons.arrow_forward_rounded, color: kTinta, size: 20),
          ),
        ]),
      ),
    );
  }
}

/// Botón de periódico: rectángulo negro, letra blanca, sin adornos.
class BotonTinta extends StatelessWidget {
  const BotonTinta({super.key, required this.texto, required this.onTap, this.icono, this.claro = false});

  final String texto;
  final VoidCallback? onTap;
  final IconData? icono;
  final bool claro;

  @override
  Widget build(BuildContext context) {
    final activo = onTap != null;
    return GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              onTap!();
            },
      child: AnimatedOpacity(
        opacity: activo ? 1 : 0.45,
        duration: const Duration(milliseconds: 150),
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: claro ? kPapel : kTinta,
            border: Border.all(color: kTinta, width: 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
              child: Text(texto.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: claro ? kTinta : Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.6, fontSize: 13)),
            ),
            if (icono != null) ...[
              const SizedBox(width: 10),
              Icon(icono, color: claro ? kTinta : Colors.white, size: 18),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Un bloque recuadrado («destacado») con filete rojo arriba.
class Recuadro extends StatelessWidget {
  const Recuadro({super.key, required this.child, this.rojo = true});

  final Widget child;
  final bool rojo;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.55),
          border: Border(
            top: BorderSide(color: rojo ? kRojo : kTinta, width: 4),
            left: const BorderSide(color: kTinta, width: 1),
            right: const BorderSide(color: kTinta, width: 1),
            bottom: const BorderSide(color: kTinta, width: 1),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: child,
      );
}

/// La hora de «hoy». Es una variable para que las capturas de los tests salgan siempre con la misma
/// fecha (en la app es siempre `DateTime.now`).
DateTime Function() relojHoy = DateTime.now;

const List<String> _dias = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
const List<String> _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

/// «Domingo, 22 de noviembre de 2026».
String fechaLarga(DateTime d) {
  final dia = _dias[d.weekday - 1];
  return '${dia[0].toUpperCase()}${dia.substring(1)}, ${d.day} de ${_meses[d.month - 1]} de ${d.year}';
}

/// El número de la edición: el día del año.
int numeroEdicion(DateTime d) => d.difference(DateTime(d.year)).inDays + 1;
