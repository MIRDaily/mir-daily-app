import 'package:flutter/material.dart';

import '../../core/responsive/content_shell.dart';
import '../../core/theme/app_theme.dart';
import '../../features/premium/widgets/premium_showcase.dart';
import '../../shared/sticker/sticker.dart';
import '../../shared/widgets/misc_widgets.dart';

/// El escaparate de Premium («Próximamente»), separado del Panel.
///
/// En la app de siempre la pestaña Premium es el escaparate y, debajo, el Panel. En las variantes
/// el Panel es SOLO estadísticas (regla de la casa), así que el escaparate vive aparte y se llega a
/// él desde el Perfil («Hazte PRO»), que es donde la app de siempre ya tenía esa tarjeta. Son las
/// mismas piezas y los mismos textos.
class EscaparatePremium extends StatelessWidget {
  const EscaparatePremium({super.key});

  static const _ventajas = [
    ('Preguntas ilimitadas', 'Accede a todo el banco de preguntas', 'Sin límite', Icons.all_inclusive_rounded, AppColors.primary),
    ('Estadísticas avanzadas', 'Análisis detallado por especialidad', 'Datos', Icons.bar_chart_rounded, AppColors.secondary),
    ('Simulacros de examen', 'Practica en condiciones reales', 'Examen', Icons.timer_rounded, AppColors.successDark),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: kInk,
        title: const Text('Premium', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: centeringGutter(context).add(const EdgeInsets.fromLTRB(0, 8, 0, 40)),
        children: [
          const SlideFadeIn(
            beginOffset: Offset(0, 0.12),
            child: PremiumHeroCard(
              badge: 'Premium',
              title: 'Próximamente',
              description: 'Acceso ilimitado a todas las preguntas MIR, estadísticas avanzadas y mucho más.',
            ),
          ),
          const SizedBox(height: 28),
          const SectionLabel('Qué incluye'),
          for (var i = 0; i < _ventajas.length; i++)
            SlideFadeIn(
              delay: Duration(milliseconds: 150 + i * 70),
              beginOffset: const Offset(0, 0.12),
              child: StickerCard(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _ventajas[i].$5,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kInk, width: 2),
                    ),
                    child: Icon(_ventajas[i].$4, color: Colors.white),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_ventajas[i].$1, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: kInk)),
                      const SizedBox(height: 2),
                      Text(_ventajas[i].$2, style: const TextStyle(color: kMuted, fontSize: 13)),
                    ]),
                  ),
                  DocChip(label: _ventajas[i].$3.toUpperCase(), tone: DocTone.accent),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          const SlideFadeIn(
            delay: Duration(milliseconds: 380),
            beginOffset: Offset(0, 0.12),
            child: PremiumNoticeCard(message: 'Te avisaremos cuando esté disponible'),
          ),
        ],
      ),
    );
  }
}
