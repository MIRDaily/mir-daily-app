// Piezas del modo examen: la tarjeta del creador, la página de antes de empezar, el reloj y el aviso de tiempo. La
// lógica (cuenta atrás, avisos, formatos) vive en core/models/simulacro_examen.dart.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/models/simulacro_examen.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/sticker/sticker.dart';

/// La puerta al modo examen, arriba del creador.
class TarjetaExamen extends StatelessWidget {
  final VoidCallback onTap;

  const TarjetaExamen({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return StickerCard(
      depth: 4,
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: kInk,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.timer_rounded, color: Colors.white, size: 25),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Modo examen', style: TextStyle(fontWeight: FontWeight.w900, color: kInk, fontSize: 16)),
                SizedBox(height: 3),
                Text(
                  '210 preguntas en 4 h 30, como el MIR.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.35),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: kMuted, size: 26),
        ],
      ),
    );
  }
}

/// «Antes de empezar»: a qué hora se acabaría y las reglas. Devuelve true si se empieza.
Future<bool> confirmarExamen(BuildContext context) async =>
    await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const ExamenPreviaScreen())) ?? false;

class ExamenPreviaScreen extends StatefulWidget {
  const ExamenPreviaScreen({super.key});

  @override
  State<ExamenPreviaScreen> createState() => _ExamenPreviaScreenState();
}

class _ExamenPreviaScreenState extends State<ExamenPreviaScreen> {
  /// La hora de fin se queda vieja si se deja la página abierta.
  late final Timer _tic;

  @override
  void initState() {
    super.initState();
    _tic = Timer.periodic(const Duration(seconds: 10), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tic.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('Modo examen'),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                    children: [
                      Text(
                        'Si empiezas ahora, acabas ${aLas(kSegundosExamen)}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        horaDeFin(kSegundosExamen),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: kInk,
                          fontWeight: FontWeight.w900,
                          fontSize: 60,
                          height: 1.15,
                          letterSpacing: -1.5,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 26),
                      const _Regla(
                        Icons.list_alt_rounded,
                        '210 preguntas',
                        'De todas las asignaturas, repartidas según su peso en el MIR.',
                      ),
                      const _Regla(
                        Icons.timer_rounded,
                        '4 h 30 sin pausa',
                        'El reloj sigue aunque salgas. Al acabar, se corrige lo que hayas contestado.',
                      ),
                      const _Regla(
                        Icons.calculate_rounded,
                        'Tres fallos restan un acierto',
                        'Las que dejes en blanco no restan.',
                      ),
                      const _Regla(
                        Icons.visibility_off_rounded,
                        'Sin pistas',
                        'No verás la asignatura ni la corrección hasta terminar.',
                      ),
                      const _Regla(
                        Icons.battery_charging_full_rounded,
                        'Ten el cargador cerca',
                        'La pantalla se queda encendida todo el examen.',
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: StickerButton(
                    label: 'Empezar el examen',
                    icon: Icons.play_arrow_rounded,
                    expand: true,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Regla extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String texto;

  const _Regla(this.icono, this.titulo, this.texto);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: AppColors.primary, size: 24),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 15.5)),
                const SizedBox(height: 2),
                Text(texto, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// La cuenta atrás, en la barra del test y en la del mapa. Solo pinta: quien la lleva es la pantalla del simulacro.
class RelojDeExamen extends StatelessWidget {
  final ValueNotifier<int> quedan;

  const RelojDeExamen({super.key, required this.quedan});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: quedan,
      builder: (context, s, _) {
        final apurado = s <= kAvisosExamen.last;
        final color = apurado ? AppColors.error : kInk;
        return Semantics(
          label: 'Tiempo restante: ${formatoQueda(s)}',
          excludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: color, width: 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer_rounded, size: 17, color: color),
                const SizedBox(width: 6),
                Text(
                  formatoReloj(s),
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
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

/// «Queda 1 h»: sale unos segundos arriba, encima de la pregunta, sin moverla ni tapar los botones.
class AvisoDeTiempo extends StatelessWidget {
  /// null = no hay aviso.
  final ValueNotifier<String?> aviso;

  const AvisoDeTiempo({super.key, required this.aviso});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: Alignment.topCenter,
        child: ValueListenableBuilder<String?>(
          valueListenable: aviso,
          builder: (context, texto, _) => AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: texto == null
                ? const SizedBox.shrink()
                : Semantics(
                    liveRegion: true,
                    child: Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                      decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(999)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.timer_rounded, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            texto,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Se acabó el tiempo: tapa la pregunta mientras se corrige. Sin red no hay corrección todavía: se dice, se
/// sigue intentando solo y se puede salir (el servidor lo corrige igual con lo último que guardó).
class TiempoAgotado extends StatelessWidget {
  final bool sinRed;
  final VoidCallback onSalir;

  const TiempoAgotado({super.key, required this.sinRed, required this.onSalir});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.background,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.timer_off_rounded, color: kInk, size: 46),
              const SizedBox(height: 16),
              const Text(
                'Se acabó el tiempo',
                textAlign: TextAlign.center,
                style: TextStyle(color: kInk, fontWeight: FontWeight.w900, fontSize: 24),
              ),
              const SizedBox(height: 8),
              Text(
                sinRed
                    ? 'No hay conexión para corregirlo. Se volverá a intentar solo; si sales, se corrige con lo '
                        'último que se guardó y lo verás en tus exámenes.'
                    : 'Corrigiendo tu examen…',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 14.5, height: 1.5),
              ),
              const SizedBox(height: 24),
              const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.6, color: AppColors.primary),
              ),
              if (sinRed) ...[
                const SizedBox(height: 24),
                TextButton(onPressed: onSalir, child: const Text('Salir')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// «Se acabó el tiempo de tu examen»: se cerró solo sin estar delante. Sale arriba del creador.
class AvisoExamenSinTiempo extends StatelessWidget {
  final ExamenSinTiempo examen;
  final VoidCallback onVer;
  final VoidCallback onCerrar;

  const AvisoExamenSinTiempo({super.key, required this.examen, required this.onVer, required this.onCerrar});

  @override
  Widget build(BuildContext context) {
    final netas = examen.netas, nota = examen.nota;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.warning, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.timer_off_rounded, color: kInk, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Se acabó el tiempo de tu examen',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
                      const SizedBox(height: 2),
                      Text(
                        'Corregido con las ${examen.answered} que habías contestado'
                        '${netas == null ? '' : ': ${formatoNetas(netas)} netas'}'
                        '${nota == null ? '' : ', un ${formatoNota(nota)}'}.',
                        style: const TextStyle(
                            color: AppColors.textPrimary, fontWeight: FontWeight.w500, fontSize: 12.5, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: onCerrar,
                    style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
                    child: const Text('Cerrar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: ElevatedButton(onPressed: onVer, child: const Text('Ver corrección'))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
