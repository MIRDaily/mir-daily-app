// «Nuevo mapa mental» con IA desde un documento. Puerto de la web: src/components/mapas/ia/CrearConIA.tsx.
// Elegir archivo → leerlo en el móvil → ajustes (detalle, tablas, carpeta, qué parte, título) → generar en
// streaming → guardar el mapa VALIDADO del final (nunca el borrador) y archivarlo en su carpeta.
// Tema a tema: un mapa por tema (cada uno a su tema dentro de la asignatura) o uno grande con cada tema
// plegado. Si el guardado falla, lo generado se conserva y se puede volver a intentar sin pagar otra vez.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/creditos_ia.dart';
import '../../core/models/ia.dart';
import '../../core/models/ia_crear.dart';
import '../../core/services/creditos_ia_service.dart';
import '../../core/services/ia_service.dart';
import '../../core/services/ia_stream.dart' show arbolLibro;
import '../../core/services/mapas_api.dart';
import '../../shared/ia/crear/crear_base.dart';
import '../../shared/ia/crear/escenas_crear.dart';
import '../../shared/ia/crear/kit_crear.dart';
import '../../shared/ia/crear/selector_parte.dart' show fmtNum;
import '../../shared/sticker/sticker.dart';
import '../flashcards/crear_flashcards_ia_screen.dart';
import 'mapa_screen.dart';

class CrearMapaIaScreen extends StatefulWidget {
  /// Un documento ya leído (se empieza en los ajustes, sin elegir el archivo).
  final DocumentoLeido? inicial;
  const CrearMapaIaScreen({super.key, this.inicial});

  @override
  State<CrearMapaIaScreen> createState() => _CrearMapaIaScreenState();
}

typedef _Creado = ({String id, String titulo, int nodos});

class _CrearMapaIaScreenState extends CrearIaBase<CrearMapaIaScreen> {
  @override
  IaArea get area => IaArea.mapas;
  @override
  HerramientaIa get herramienta => HerramientaIa.mapa;
  @override
  DocumentoLeido? get inicial => widget.inicial;

  String modo = 'esquema';
  bool tablas = false;
  String guardarComo = 'temas'; // temas | uno

  List<_Creado> creados = [];
  List<({String titulo, String motivo})> fallidos = [];

  /// Lo generado que no se pudo guardar: se reintenta sin volver a generar (ni pagar).
  Map<String, dynamic>? pendiente;
  bool guardando = false;

  bool get conTablas => (estado?.tablas ?? false) && tablas;

  int? get precio {
    if (extraido == null) return null;
    final tarifa = context.read<CreditosIa>().tarifa;
    final clave = claveMapa(modo, conTablas);
    final env = envioLibro;
    if (env != null) {
      final l = caracteresLibro(env.secciones, env.temas);
      return precioIa(tarifa, clave: clave, caracteres: l.caracteres, llamadas: l.llamadas);
    }
    return precioIa(tarifa, clave: clave, caracteres: caracteresDocumento(eleccion?.elegidas ?? const []));
  }

  int nodosCon(String m) => envioLibro != null ? nodosLibro(charsPorTema(envioLibro!), m) : nodosAprox(caracteres, m);

  String? get falta {
    final f = faltaComun;
    if (f != null) return f;
    if (extraido != null && !suficiente(precio)) return 'No te llegan los créditos para esto.';
    if (tituloCtrl.text.trim().isEmpty) return 'Falta el título.';
    return null;
  }

  bool get puedeGenerar => extraido != null && falta == null;

  Future<void> generar() async {
    final x = extraido;
    if (x == null || !puedeGenerar) return;
    final env = envioLibro;
    final g = empezar(precio);
    final cuerpo = <String, dynamic>{
      'titulo': tituloCtrl.text.trim(),
      'modo': modo,
      'paginas': paginasElegidas < 1 ? 1 : paginasElegidas,
      if (conTablas) 'tablas': true,
      if (x.unidad == 'diapositiva') 'unidad': 'diapositiva',
      'secciones': (env?.secciones ?? eleccion?.elegidas ?? const <Seccion>[]).map((s) => s.toJson()).toList(),
      if (env != null) 'temas': [for (final t in env.temas) {'titulo': t.titulo, 'desde': t.desde, 'hasta': t.hasta}],
      ...?g.cobro?.toJson(),
    };
    try {
      final datos = await ia.post(IaArea.mapas, cuerpo: cuerpo, onEvento: alEvento(g));
      if (!mounted || !identical(gen, g)) return;
      creditos.refrescar();
      creados = [];
      pendiente = datos;
      await _guardar();
    } catch (err) {
      creditos.refrescar();
      fallo(g, err, 'No se pudo generar el mapa');
    }
  }

  /// Guarda lo generado: el árbol validado de cada mapa, con el hash y el nombre del archivo.
  Future<void> _guardar() async {
    final datos = pendiente;
    if (datos == null) return;
    setState(() {
      guardando = true;
      error = null;
    });
    final api = context.read<MapasApi>();
    final fuente = {
      if (hash != null) 'hash': hash,
      if (nombre != null) 'nombre': nombre!.length > 160 ? nombre!.substring(0, 160) : nombre,
      'modo': modo,
      if (extraido?.unidad == 'diapositiva') 'unidad': 'diapositiva',
    };
    Map<String, dynamic> conFuente(Object? doc) => {...(doc is Map ? Map<String, dynamic>.from(doc) : <String, dynamic>{}), if (hash != null) 'fuente': fuente};
    int nodosDe(Object? st, Object? doc) => st is Map && st['nodos'] is int ? st['nodos'] as int : nodosDeDoc(doc);
    try {
      final hechos = <_Creado>[];
      final temas = datos['temas'];
      if (temas is List) {
        final lista = [
          for (final t in temas)
            if (t is Map && t['doc'] is Map) (titulo: '${t['titulo'] ?? 'Tema'}', doc: Map<String, dynamic>.from(t['doc'] as Map), nodos: nodosDe(t['stats'], t['doc'])),
        ];
        if (guardarComo == 'uno') {
          final titulo = '${datos['titulo'] ?? tituloCtrl.text.trim()}';
          final id = await api.crear(titulo, conFuente(unirTemas(titulo, [for (final t in lista) (titulo: t.titulo, doc: t.doc)])));
          hechos.add((id: id, titulo: titulo, nodos: lista.fold(0, (n, t) => n + t.nodos)));
        } else {
          for (final t in lista) {
            final ya = creados.where((c) => c.titulo == t.titulo).firstOrNull;
            // Al reintentar, lo que ya se guardó no se duplica.
            hechos.add(ya ?? (id: await api.crear(t.titulo, conFuente(t.doc)), titulo: t.titulo, nodos: t.nodos));
            creados = [...hechos];
          }
        }
        fallidos = [
          for (final f in (datos['fallidos'] is List ? datos['fallidos'] as List : const []))
            if (f is Map) (titulo: '${f['titulo'] ?? ''}', motivo: '${f['motivo'] ?? ''}'),
        ];
      } else {
        final titulo = '${datos['titulo'] ?? tituloCtrl.text.trim()}';
        final id = await api.crear(titulo, conFuente(datos['doc']));
        hechos.add((id: id, titulo: titulo, nodos: nodosDe(datos['stats'], datos['doc'])));
        fallidos = [];
      }
      await archivar('mapa', [for (final h in hechos) (id: h.id, titulo: h.titulo)]);
      pararReloj();
      if (!mounted) return;
      setState(() {
        creados = hechos;
        pendiente = null;
        guardando = false;
        gen = null;
        fase = FaseCrear.hecho;
      });
    } catch (_) {
      pararReloj();
      if (!mounted) return;
      setState(() {
        guardando = false;
        gen = null;
        fase = FaseCrear.ajustes;
        error = 'El mapa se generó, pero no se pudo guardar. Comprueba la conexión y vuelve a intentarlo: no se cobra otra vez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nd = noDisponible();
    final titulo = switch (fase) {
      FaseCrear.generando => porTemas ? 'Creando tus mapas…' : 'Creando tu mapa…',
      FaseCrear.hecho => '¡Listo!',
      _ => 'Nuevo mapa mental',
    };
    final subtitulo = fase == FaseCrear.generando || fase == FaseCrear.hecho ? (nombre ?? '') : 'La IA lo organiza por bloques: tú eliges cuánto detalle.';
    if (nd != null) return marco(titulo: titulo, subtitulo: subtitulo, cuerpo: [nd]);

    return marco(
      titulo: titulo,
      subtitulo: subtitulo,
      cuerpo: switch (fase) {
        FaseCrear.elegir || FaseCrear.leyendo => [bloqueElegir()],
        FaseCrear.ajustes => _ajustes(),
        FaseCrear.generando => guardando
            ? [const _Guardando(texto: 'Guardando el mapa…')]
            : bloqueGenerando(
                fases: conTablas && !porTemas ? const [FaseIa.leyendo, FaseIa.estructura, FaseIa.tablas, FaseIa.ordenando] : const [FaseIa.leyendo, FaseIa.estructura, FaseIa.ordenando],
                estimado: segundosAprox(caracteres, libro: porTemas).max,
                arbolLibro: porTemas ? arbolLibro(lineas, [for (final t in progresoTemas) t.titulo]) : null,
              ),
        FaseCrear.hecho => _hecho(),
      },
      pie: switch (fase) {
        FaseCrear.ajustes when pendiente != null => _pieReintento(),
        FaseCrear.ajustes when extraido != null => PieCrear(
            herramienta: herramienta,
            precio: lineaDePrecio(precio),
            boton: porTemas ? 'Generar los temas' : 'Generar mapa',
            onGenerar: generar,
            puede: puedeGenerar,
            falta: falta,
          ),
        FaseCrear.hecho => _pieHecho(),
        _ => null,
      },
    );
  }

  List<Widget> _ajustes() {
    if (extraido == null) return const [];
    final seg = segundosAprox(caracteres, libro: porTemas);
    return [
      ...bloqueLibro(),
      EntraSuave(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TituloBloque(n: 1, texto: '¿Cuánto detalle?', nota: nadaElegido ? null : '≈${fmtNum(nodosCon(modo))} nodos · ${seg.min}–${seg.max} s'),
            Opciones(children: [
              OpcionAnimada(
                herramienta: herramienta,
                activa: modo == 'esquema',
                onElegir: () => setState(() => modo = 'esquema'),
                titulo: 'Esquemático',
                descripcion: 'Un dato clave por rama. Para repasar rápido.',
                dato: '≈${fmtNum(nodosCon('esquema'))} nodos',
                escena: (t) => EscenaMapa(rico: false, t: t),
              ),
              OpcionAnimada(
                herramienta: herramienta,
                activa: modo == 'detalle',
                onElegir: () => setState(() => modo = 'detalle'),
                titulo: 'Con más contenido',
                descripcion: 'Cifras, criterios y fármacos en cada rama.',
                dato: '≈${fmtNum(nodosCon('detalle'))} nodos',
                escena: (t) => EscenaMapa(rico: true, t: t),
              ),
            ]),
            if (estado?.tablas ?? false)
              LineaInterruptor(
                herramienta: herramienta,
                activo: tablas,
                onCambiar: (v) => setState(() => tablas = v),
                etiqueta: 'Añadir tablas comparativas',
                info: 'La IA prepara tablas de diagnóstico diferencial, criterios con puntos y clasificaciones.'
                    '${extraido!.tablas > 0 ? ' Las ${extraido!.tablas} tablas de tu documento se leen igual, actives esto o no.' : ''}',
              ),
          ]),
        ),
      ),
      bloqueCarpeta(2,
          nota: porTemas && guardarComo != 'uno' && carpeta.subjectId != null && carpeta.topicId == null
              ? 'Cada tema irá a su carpeta dentro de la asignatura (o a «General» si no encaja con ninguno).'
              : null),
      EntraSuave(
        retardoMs: 160,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TituloBloque(n: arbol != null && arbol!.isNotEmpty ? 3 : 2, texto: 'Detalles', nota: 'Toca para cambiar'),
          Detalles(children: [
            filaQueParte(),
            if (porTemas)
              FilaDetalle(
                herramienta: herramienta,
                icono: Icons.library_books_rounded,
                etiqueta: 'Cómo guardarlo',
                valor: guardarComo == 'uno' ? 'Un mapa grande, con cada tema plegado' : 'Un mapa por tema (${fmtNum(envioLibro?.temas.length ?? 0)})',
                abierta: filaAbierta == 'guardar',
                onAlternar: () => alternarFila('guardar'),
                child: Wrap(spacing: 8, runSpacing: 6, children: [
                  PastillaCrear(herramienta: herramienta, texto: 'Un mapa por tema', activa: guardarComo == 'temas', onTap: () => setState(() => guardarComo = 'temas')),
                  PastillaCrear(herramienta: herramienta, texto: 'Un mapa grande', activa: guardarComo == 'uno', onTap: () => setState(() => guardarComo = 'uno')),
                ]),
              ),
            filaTitulo(etiqueta: porTemas && guardarComo != 'uno' ? 'Nombre del documento' : 'Título del mapa'),
          ]),
          ...avisosTamano(),
        ]),
      ),
    ];
  }

  Widget _pieReintento() => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kInk, width: 2))),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        child: SafeArea(
          top: false,
          child: StickerButton(
            label: guardando ? 'Guardando…' : 'Volver a intentar guardar',
            icon: Icons.save_rounded,
            color: TemaCrear.de(herramienta).boton,
            expand: true,
            onPressed: guardando ? null : _guardar,
          ),
        ),
      );

  List<Widget> _hecho() {
    final total = creados.fold<int>(0, (n, c) => n + c.nodos);
    final t = TemaCrear.de(herramienta);
    return [
      EntraSuave(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kInk, width: 2), boxShadow: inkShadow(4)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const _Celebra(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    creados.length == 1 && porTemas && guardarComo == 'uno'
                        ? 'Mapa creado con ${fmtNum(progresoTemas.length - fallidos.length)} temas'
                        : creados.length == 1
                            ? 'Mapa creado'
                            : '${fmtNum(creados.length)} mapas creados',
                    style: const TextStyle(color: kInk, fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                  Text('${fmtNum(total)} nodos', style: const TextStyle(color: kMuted, fontSize: 13, fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            for (var i = 0; i < creados.length; i++)
              EntraSuave(
                retardoMs: 120 + 60 * (i > 8 ? 8 : i),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _abrir(creados[i]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                    child: Row(children: [
                      Icon(Icons.account_tree_rounded, size: 17, color: t.accD),
                      const SizedBox(width: 8),
                      Expanded(child: Text(creados[i].titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk, fontSize: 13.5, fontWeight: FontWeight.w800))),
                      Text('${fmtNum(creados[i].nodos)} nodos', style: const TextStyle(color: kMuted, fontSize: 11.5)),
                      const Icon(Icons.chevron_right_rounded, color: kMuted, size: 20),
                    ]),
                  ),
                ),
              ),
            if (fallidos.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFFAEAED), borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('No salieron ${fallidos.length == 1 ? 'este tema' : 'estos ${fallidos.length} temas'}:', style: const TextStyle(color: kRojoCrear, fontSize: 12.5, fontWeight: FontWeight.w900)),
                  for (final f in fallidos) Text('· ${f.titulo}: ${f.motivo}', style: const TextStyle(color: kRojoCrear, fontSize: 12.5)),
                  const SizedBox(height: 4),
                  const Text('Puedes generarlos aparte: vuelve a elegir el archivo y marca solo ese tema.', style: TextStyle(color: kRojoCrear, fontSize: 12)),
                ]),
              ),
            const SizedBox(height: 10),
            const Text('Cada nodo lleva la página de donde sale. En la web, la revisión guiada te lleva a lo dudoso y puedes editarlo entero.',
                style: TextStyle(color: kMuted, fontSize: 12, height: 1.4)),
          ]),
        ),
      ),
    ];
  }

  Widget _pieHecho() => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kInk, width: 2))),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (creados.length == 1) ...[
              StickerButton(label: 'Abrir el mapa', icon: Icons.account_tree_rounded, color: TemaCrear.de(herramienta).boton, expand: true, onPressed: () => _abrir(creados.first)),
              const SizedBox(height: 10),
            ],
            if (extraido != null && nombre != null && hash != null) ...[
              BotonSecundarioCrear(
                texto: porTemas ? 'Hacer también las flashcards de estos temas' : 'Hacer también las flashcards',
                icono: Icons.style_rounded,
                colorIcono: TemaCrear.de(HerramientaIa.flashcards).accD,
                onPressed: _aFlashcards,
              ),
              const SizedBox(height: 4),
            ],
            TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Cerrar', style: TextStyle(color: kInk, fontWeight: FontWeight.w800, fontFamily: 'Lexend'))),
          ]),
        ),
      );

  void _abrir(_Creado c) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MapaScreen(mapaId: c.id, titulo: c.titulo)));

  /// El mismo documento ya leído, con los mismos temas y partes marcados, a las flashcards.
  void _aFlashcards() => Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => CrearFlashcardsIaScreen(
          inicial: DocumentoLeido(nombre: nombre!, hash: hash!, extraido: extraido!, titulo: tituloCtrl.text.trim(), temasLibro: temasLibro, sel: sel),
        ),
      ));
}

class _Guardando extends StatelessWidget {
  final String texto;
  const _Guardando({required this.texto});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 80),
        child: Column(children: [
          const CircularProgressIndicator(color: kInk),
          const SizedBox(height: 16),
          Text(texto, style: const TextStyle(color: kMuted, fontSize: 14, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// La mascota celebrando: entra con un salto.
class _Celebra extends StatelessWidget {
  const _Celebra();
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: sinMovimiento(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.elasticOut,
        builder: (_, v, child) => Transform.scale(scale: 0.4 + 0.6 * v, child: child),
        child: Image.asset('assets/mascota/celebracion.png', width: 64, height: 64, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(width: 64, height: 64)),
      );
}
