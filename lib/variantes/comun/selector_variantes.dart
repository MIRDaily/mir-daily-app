import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/responsive/adaptive_modal.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/sticker/sticker.dart';
import 'variante.dart';

/// Hoja para elegir variante: la abre la entrada «Navegación» del Perfil de cada variante y la
/// pulsación larga sobre su elemento principal (el canto, el orbe o la barra).
Future<void> abrirSelectorVariantes(BuildContext context) {
  final actual = context.read<VarianteActual>();
  if (actual.fija) return _hojaVarianteFija(context, actual.valor);
  return showAdaptiveModal<void>(
    context: context,
    builder: (hoja) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Navegación', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: kInk)),
            const SizedBox(height: 4),
            const Text(
              'Tres formas de moverse por la app. El daily, tus datos y tu sesión son los mismos en las tres.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            for (final v in Variante.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: StickerCard(
                  key: ValueKey('variantes.hoja.${v.letra}'),
                  depth: v == actual.valor ? 4 : 2,
                  radius: 16,
                  background: v == actual.valor ? const Color(0xFFFFF4EF) : Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(hoja).pop();
                    actual.cambiar(v);
                  },
                  child: Row(children: [
                    _Letra(letra: v.letra, activa: v == actual.valor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(v.nombre, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: kInk)),
                        const SizedBox(height: 2),
                        Text(v.lema, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                      ]),
                    ),
                    if (v == actual.valor) const Icon(Icons.check_circle_rounded, color: AppColors.primaryDark),
                  ]),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// En una app de una sola variante: cuál es esta y dónde están las otras.
Future<void> _hojaVarianteFija(BuildContext context, Variante esta) {
  return showAdaptiveModal<void>(
    context: context,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          key: const ValueKey('variantes.fija'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Navegación', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: kInk)),
            const SizedBox(height: 4),
            Text(
              'Esta app es solo la variante ${esta.letra} · ${esta.nombre}. Las otras dos se instalan aparte, '
              'con su propio nombre, para compararlas a la vez. Cada una tiene su sesión; el daily y tus datos son los mismos.',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            for (final v in Variante.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: StickerCard(
                  depth: v == esta ? 4 : 2,
                  radius: 16,
                  background: v == esta ? const Color(0xFFFFF4EF) : Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    _Letra(letra: v.letra, activa: v == esta),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('App «${v.nombre}»',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: kInk)),
                        const SizedBox(height: 2),
                        Text(v.lema, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                      ]),
                    ),
                    if (v == esta)
                      const Text('ESTA',
                          style: TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1.2, color: AppColors.primaryDark)),
                  ]),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _Letra extends StatelessWidget {
  const _Letra({required this.letra, required this.activa});

  final String letra;
  final bool activa;

  @override
  Widget build(BuildContext context) => Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: activa ? AppColors.primary : Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: kInk, width: 2),
        ),
        child: Text(letra,
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: activa ? Colors.white : kInk)),
      );
}

/// La pastilla A·B·C: discreta, arrastrable a cualquier borde, y siempre a mano en las tres
/// variantes. Tocarla despliega las tres letras; tocar una cambia de variante sin cerrar nada.
///
/// Va oscura y translúcida a propósito: tiene que leerse igual sobre el papel de la A, la noche de
/// la B y el periódico de la C, sin parecer de ninguna.
class PastillaVariantes extends StatefulWidget {
  const PastillaVariantes({super.key});

  static const String _claveX = 'variantes.pastilla.x';
  static const String _claveY = 'variantes.pastilla.y';

  @override
  State<PastillaVariantes> createState() => _PastillaVariantesState();
}

class _PastillaVariantesState extends State<PastillaVariantes> {
  /// Posición como fracción del área libre: sobrevive a giros y a otros tamaños.
  // Por defecto, arriba a la derecha: las cabeceras de las tres variantes dejan ese hueco libre,
  // queda lejos de la zona del sobre y no tapa el anillo de la B ni la barra de la C.
  double _fx = 1;
  double _fy = 0;
  bool _abierta = false;
  Offset? _arrastre;

  static const double _alto = 34;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _fx = p.getDouble(PastillaVariantes._claveX) ?? 1;
        _fy = p.getDouble(PastillaVariantes._claveY) ?? 0;
      });
    }).catchError((_) {});
  }

  Future<void> _guardar() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setDouble(PastillaVariantes._claveX, _fx);
      await p.setDouble(PastillaVariantes._claveY, _fy);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final actual = context.watch<VarianteActual>().valor;
    final pad = MediaQuery.paddingOf(context);
    return LayoutBuilder(builder: (context, c) {
      final n = Variante.values.length;
      final ancho = _abierta ? n * 30.0 + (n - 1) * 4 + 12 + 28 : 26.0 + n * 14;
      final libreX = (c.maxWidth - ancho - 16).clamp(0.0, double.infinity);
      final libreY = (c.maxHeight - pad.top - pad.bottom - _alto - 140).clamp(0.0, double.infinity);
      final base = Offset(8 + _fx * libreX, pad.top + 10 + _fy * libreY);
      final pos = _arrastre ?? base;
      return Stack(children: [
        AnimatedPositioned(
          duration: _arrastre == null ? const Duration(milliseconds: 260) : Duration.zero,
          curve: Curves.easeOutBack,
          left: pos.dx,
          top: pos.dy,
          child: GestureDetector(
            key: const ValueKey('variantes.pastilla'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _abierta = !_abierta);
            },
            onPanStart: (_) => setState(() => _arrastre = base),
            onPanUpdate: (d) => setState(() => _arrastre = (_arrastre ?? base) + d.delta),
            onPanEnd: (_) {
              final p = _arrastre ?? base;
              setState(() {
                // Al soltar, al borde más cercano: no se queda flotando en medio de nada.
                _fx = (p.dx - 8) / (libreX == 0 ? 1 : libreX) < 0.5 ? 0 : 1;
                _fy = ((p.dy - pad.top - 10) / (libreY == 0 ? 1 : libreY)).clamp(0.0, 1.0);
                _arrastre = null;
              });
              _guardar();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: kEaseOut,
              height: _alto,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF14161C).withValues(alpha: _abierta ? 0.86 : 0.55),
                borderRadius: BorderRadius.circular(_alto / 2),
                border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
              ),
              child: _abierta
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      for (final v in Variante.values) ...[
                        _Opcion(
                          variante: v,
                          activa: v == actual,
                          onTap: () {
                            HapticFeedback.mediumImpact();
                            setState(() => _abierta = false);
                            context.read<VarianteActual>().cambiar(v);
                          },
                        ),
                        if (v != Variante.values.last) const SizedBox(width: 4),
                      ],
                      const SizedBox(width: 6),
                      Icon(Icons.close_rounded, size: 16, color: Colors.white.withValues(alpha: 0.7)),
                      const SizedBox(width: 4),
                    ])
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.drag_indicator_rounded, size: 14, color: Colors.white.withValues(alpha: 0.5)),
                      for (final v in Variante.values)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2.5),
                          child: Text(
                            v.letra,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: v == actual ? 1 : 0.45),
                              fontWeight: v == actual ? FontWeight.w900 : FontWeight.w600,
                              fontSize: v == actual ? 14 : 12,
                            ),
                          ),
                        ),
                      const SizedBox(width: 4),
                    ]),
            ),
          ),
        ),
      ]);
    });
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion({required this.variante, required this.activa, required this.onTap});

  final Variante variante;
  final bool activa;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: ValueKey('variantes.pastilla.${variante.letra}'),
        onTap: onTap,
        child: Container(
          width: 30,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: activa ? AppColors.primary : Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Text(variante.letra,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
        ),
      );
}
