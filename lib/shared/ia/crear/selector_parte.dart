// «Qué parte usar»: el índice del documento con casillas. Puerto (reducido) de la web:
// src/components/mapas/ia/SelectorParte.tsx. Marcar un tema marca todo su rango; un tema a medias
// sale con la casilla a medio marcar.

import 'package:flutter/material.dart';

import '../../../core/models/ia.dart';
import '../../../core/models/ia_crear.dart';
import '../../sticker/sticker.dart';
import 'kit_crear.dart';

String fmtNum(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

class SelectorParte extends StatelessWidget {
  final List<Seccion> secciones;
  final List<EntradaIndice> indice;
  final Set<int> sel;
  final ValueChanged<Set<int>> onChange;
  final String unidad;
  final HerramientaIa herramienta;

  const SelectorParte({
    super.key,
    required this.secciones,
    required this.indice,
    required this.sel,
    required this.onChange,
    required this.unidad,
    required this.herramienta,
  });

  @override
  Widget build(BuildContext context) {
    final t = TemaCrear.de(herramienta);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        _Boton(texto: 'Todo', onTap: () => onChange({for (var i = 0; i < secciones.length; i++) i}), color: t.accD),
        const SizedBox(width: 6),
        _Boton(texto: 'Nada', onTap: () => onChange(<int>{}), color: kMuted),
        const Spacer(),
        Text('${indice.where((e) => e.nivel == 1).length} partes', style: const TextStyle(color: kMuted, fontSize: 11.5)),
      ]),
      const SizedBox(height: 6),
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: Scrollbar(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: indice.length,
            itemBuilder: (_, i) {
              final e = indice[i];
              final estado = estadoEntrada(e, sel);
              final rango = rangoLabel(e, unidad);
              return InkWell(
                onTap: () => onChange(alternarEntrada(e, sel)),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(e.nivel == 1 ? 2 : 26, 7, 4, 7),
                  child: Row(children: [
                    _Triple(estado: estado, color: t.accD, pequena: e.nivel > 1),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        e.titulo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: estado == EstadoEntrada.nada ? kMuted : kInk,
                          fontSize: e.nivel == 1 ? 13 : 12,
                          fontWeight: e.nivel == 1 ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      if (rango.isNotEmpty) Text(rango, style: const TextStyle(color: kMuted, fontSize: 10.5)),
                      Text('${fmtNum(e.caracteres)} car.', style: const TextStyle(color: kMuted, fontSize: 10)),
                    ]),
                  ]),
                ),
              );
            },
          ),
        ),
      ),
    ]);
  }
}

class _Boton extends StatelessWidget {
  final String texto;
  final VoidCallback onTap;
  final Color color;
  const _Boton({required this.texto, required this.onTap, required this.color});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: kBordeSuave, width: 2)),
          child: Text(texto, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800)),
        ),
      );
}

class _Triple extends StatelessWidget {
  final EstadoEntrada estado;
  final Color color;
  final bool pequena;
  const _Triple({required this.estado, required this.color, this.pequena = false});

  @override
  Widget build(BuildContext context) {
    final lado = pequena ? 16.0 : 19.0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: lado,
      height: lado,
      decoration: BoxDecoration(
        color: estado == EstadoEntrada.todo ? kInk : Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: estado == EstadoEntrada.nada ? kBordeSuave : kInk, width: 2),
      ),
      child: switch (estado) {
        EstadoEntrada.todo => Icon(Icons.check_rounded, size: lado - 6, color: Colors.white),
        EstadoEntrada.parte => Center(child: Container(width: lado - 9, height: 3, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)))),
        EstadoEntrada.nada => null,
      },
    );
  }
}
