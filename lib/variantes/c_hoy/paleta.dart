import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tema_hoy.dart';

/// Los bloques en que se agrupan los resultados.
enum GrupoPaleta { paraHoy, secciones, herramientas, acciones, ajustes }

extension GrupoPaletaX on GrupoPaleta {
  String get titulo => switch (this) {
        GrupoPaleta.paraHoy => 'Para hoy',
        GrupoPaleta.secciones => 'Ir a',
        GrupoPaleta.herramientas => 'Herramientas',
        GrupoPaleta.acciones => 'Acciones',
        GrupoPaleta.ajustes => 'Ajustes y cuenta',
      };
}

/// Un destino o una acción que la paleta sabe encontrar.
class EntradaPaleta {
  const EntradaPaleta({
    required this.id,
    required this.titulo,
    required this.icono,
    required this.grupo,
    required this.accion,
    this.subtitulo,
    this.claves = const [],
  });

  final String id;
  final String titulo;
  final String? subtitulo;
  final IconData icono;
  final GrupoPaleta grupo;
  final List<String> claves;
  final VoidCallback accion;
}

/// Minúsculas y sin tildes: «Resúmenes» se encuentra escribiendo «resu».
String normalizar(String s) {
  const de = 'áàäâéèëêíìïîóòöôúùüûñç';
  const a = 'aaaaeeeeiiiioooouuuunc';
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = de.indexOf(c);
    b.write(i < 0 ? c : a[i]);
  }
  return b.toString();
}

/// Cuánto se parece una entrada a lo escrito (null = nada). El título manda sobre las claves.
int? puntuar(EntradaPaleta e, String consulta) {
  final q = normalizar(consulta.trim());
  if (q.isEmpty) return 0;
  final t = normalizar(e.titulo);
  if (t.startsWith(q)) return 100;
  if (t.split(RegExp(r'[\s()·,]+')).any((p) => p.startsWith(q))) return 85;
  if (t.contains(q)) return 70;
  for (final k in e.claves) {
    final kk = normalizar(k);
    if (kk.startsWith(q)) return 55;
    if (kk.contains(q)) return 40;
  }
  if (e.subtitulo != null && normalizar(e.subtitulo!).contains(q)) return 20;
  return null;
}

List<EntradaPaleta> buscar(List<EntradaPaleta> todas, String consulta) {
  final puntuadas = <(EntradaPaleta, int)>[];
  for (final e in todas) {
    final p = puntuar(e, consulta);
    if (p != null) puntuadas.add((e, p));
  }
  puntuadas.sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final p in puntuadas) p.$1];
}

/// Abre la paleta y ejecuta lo elegido cuando ya se ha cerrado (así lo que abra, se abre encima de
/// la app y no de la paleta).
Future<void> abrirPaleta(BuildContext context, {required List<EntradaPaleta> entradas, List<EntradaPaleta> sugeridas = const []}) async {
  HapticFeedback.selectionClick();
  final elegida = await showModal<EntradaPaleta>(
    context: context,
    configuration: FadeScaleTransitionConfiguration(
      barrierColor: kTinta.withValues(alpha: 0.35),
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 140),
    ),
    builder: (_) => Theme(
      data: Theme.of(context),
      child: _Paleta(entradas: entradas, sugeridas: sugeridas),
    ),
  );
  elegida?.accion();
}

class _Paleta extends StatefulWidget {
  const _Paleta({required this.entradas, required this.sugeridas});

  final List<EntradaPaleta> entradas;
  final List<EntradaPaleta> sugeridas;

  @override
  State<_Paleta> createState() => _PaletaState();
}

class _PaletaState extends State<_Paleta> {
  final TextEditingController _campo = TextEditingController();

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _campo.text;
    final List<EntradaPaleta> resultados;
    if (q.trim().isEmpty) {
      resultados = [
        ...widget.sugeridas,
        ...widget.entradas.where((e) => e.grupo == GrupoPaleta.secciones || e.grupo == GrupoPaleta.herramientas),
      ];
    } else {
      resultados = buscar([...widget.sugeridas, ...widget.entradas], q);
    }

    // Agrupadas, en el orden en que llegan (que ya es el de la puntuación).
    final grupos = <GrupoPaleta, List<EntradaPaleta>>{};
    final vistos = <String>{};
    for (final r in resultados) {
      if (!vistos.add(r.id)) continue;
      (grupos[r.grupo] ??= []).add(r);
    }
    final orden = q.trim().isEmpty
        ? GrupoPaleta.values
        : grupos.keys.toList(); // con búsqueda, primero el grupo del mejor resultado

    final alto = MediaQuery.sizeOf(context).height;
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 640, maxHeight: alto * 0.82),
            child: Material(
              color: kPapel,
              shape: const RoundedRectangleBorder(side: BorderSide(color: kTinta, width: 1.5)),
              clipBehavior: Clip.antiAlias,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                  child: Row(children: [
                    const Icon(Icons.search_rounded, color: kTinta),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('c.paleta.campo'),
                        controller: _campo,
                        autofocus: true,
                        cursorColor: kRojo,
                        textInputAction: TextInputAction.go,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) {
                          final primero = resultados.isEmpty ? null : resultados.first;
                          if (primero != null) Navigator.of(context).pop(primero);
                        },
                        style: const TextStyle(color: kTinta, fontSize: 18, fontWeight: FontWeight.w600),
                        decoration: const InputDecoration(
                          hintText: 'Buscar o ir a…',
                          hintStyle: TextStyle(color: kTintaSuave, fontWeight: FontWeight.w400),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('c.paleta.cerrar'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: kTinta),
                    ),
                  ]),
                ),
                Container(height: 1.5, color: kTinta),
                Flexible(
                  child: resultados.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.fromLTRB(20, 28, 20, 32),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text('Nada con ese nombre',
                                style: TextStyle(color: kTinta, fontWeight: FontWeight.w900, fontSize: 18)),
                            SizedBox(height: 6),
                            Text('Prueba con «mazos», «ecg», «recordatorio» o «sala».',
                                textAlign: TextAlign.center, style: TextStyle(color: kTintaSuave, fontSize: 13.5)),
                          ]),
                        )
                      : ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.only(bottom: 10),
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          children: [
                            for (final g in orden)
                              if (grupos[g] case final lista?) ...[
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                                  child: Antetitulo(g.titulo, color: g == GrupoPaleta.paraHoy ? kRojo : kTintaSuave),
                                ),
                                for (final e in lista) _Resultado(entrada: e),
                              ],
                          ],
                        ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Resultado extends StatelessWidget {
  const _Resultado({required this.entrada});

  final EntradaPaleta entrada;

  @override
  Widget build(BuildContext context) {
    final e = entrada;
    return InkWell(
      key: ValueKey('c.res.${e.id}'),
      onTap: () => Navigator.of(context).pop(e),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          Icon(e.icono, color: kTinta, size: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.titulo, style: const TextStyle(color: kTinta, fontSize: 15.5, fontWeight: FontWeight.w700)),
              if (e.subtitulo != null)
                Text(e.subtitulo!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kTintaSuave, fontSize: 12.5)),
            ]),
          ),
          const Icon(Icons.north_east_rounded, color: kTintaSuave, size: 16),
        ]),
      ),
    );
  }
}
