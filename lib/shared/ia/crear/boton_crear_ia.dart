// La entrada a «Crear con IA» en la lista de mapas y en la de flashcards: una tarjeta con el color y la
// textura de la herramienta. Solo sale si el servidor dice que la IA está disponible para esta cuenta
// (plan con IA, interruptor encendido): el permiso lo valida SIEMPRE el backend.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/ia_service.dart';
import '../../sticker/sticker.dart';
import 'kit_crear.dart';

class BotonCrearConIa extends StatefulWidget {
  final IaArea area;
  final HerramientaIa herramienta;
  final String titulo;
  final String subtitulo;

  /// Abre la pantalla de crear; al volver, la lista se recarga.
  final Future<void> Function() onAbrir;

  const BotonCrearConIa({super.key, required this.area, required this.herramienta, required this.titulo, required this.subtitulo, required this.onAbrir});

  @override
  State<BotonCrearConIa> createState() => _BotonCrearConIaState();
}

class _BotonCrearConIaState extends State<BotonCrearConIa> with SingleTickerProviderStateMixin {
  bool _disponible = false;
  bool _abajo = false;
  late final AnimationController _brillo = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();

  @override
  void initState() {
    super.initState();
    _comprobar();
  }

  Future<void> _comprobar() async {
    IaService ia;
    try {
      ia = context.read<IaService>();
    } on ProviderNotFoundException {
      return;
    }
    final e = await ia.estado(widget.area);
    if (mounted) setState(() => _disponible = e != null);
  }

  @override
  void dispose() {
    _brillo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TemaCrear.de(widget.herramienta);
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      child: !_disponible
          ? const SizedBox(width: double.infinity)
          : EntraSuave(
              child: GestureDetector(
                onTapDown: (_) => setState(() => _abajo = true),
                onTapCancel: () => setState(() => _abajo = false),
                onTapUp: (_) => setState(() => _abajo = false),
                onTap: widget.onAbrir,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  transform: Matrix4.translationValues(_abajo ? 3 : 0, _abajo ? 3 : 0, 0),
                  margin: const EdgeInsets.only(bottom: 16),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: t.soft,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: kInk, width: 2),
                    boxShadow: _abajo ? const [] : inkShadow(4),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                    child: Row(children: [
                      AnimatedBuilder(
                        animation: _brillo,
                        builder: (_, child) => Transform.rotate(
                          angle: sinMovimiento(context) ? 0 : math.sin(_brillo.value * 2 * math.pi) * 0.12,
                          child: child,
                        ),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(color: t.acc, borderRadius: BorderRadius.circular(14), border: Border.all(color: kInk, width: 2)),
                          child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 22),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(widget.titulo, style: const TextStyle(color: kInk, fontSize: 15, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 2),
                          Text(widget.subtitulo, style: TextStyle(color: t.ink, fontSize: 12, fontWeight: FontWeight.w600, height: 1.3)),
                        ]),
                      ),
                      Icon(Icons.arrow_forward_rounded, color: t.accD),
                    ]),
                  ),
                ),
              ),
            ),
    );
  }
}
