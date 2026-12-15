// La lista de mapas mentales, ordenada por carpetas (asignatura y tema), las mismas de la web y de
// la Biblioteca.
//
// - Arriba, los fijados en una tira (atajo; siguen también en su carpeta).
// - «Por asignatura»: una sección plegable por asignatura, con su icono y color, y dentro los mapas
//   por tema. «Sin clasificar», al final. «Recientes»: todos, el último tocado primero.
// - Buscar mira el título y la carpeta.
// - Cada mapa tiene su menú: fijarlo o quitarlo, y moverlo a otra carpeta (la herramienta para
//   ordenar de verdad).
//
// La lista no baja los mapas enteros (sin miniatura hasta la tanda 6 de Studio). Crear con IA desde un
// documento, también aquí (crear_mapa_ia_screen.dart); crear a mano, borrar y los estilos siguen en la web.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/diseno/orden_nuevo.dart';
import '../../core/diseno/piezas_orden.dart';
import '../../core/models/flashcards.dart' show visualAsignatura;
import '../../core/responsive/breakpoints.dart';
import '../../core/services/api_service.dart';
import '../../core/services/carpetas.dart';
import '../../core/services/haptics_service.dart';
import '../../core/services/ia_service.dart' show IaArea;
import '../../core/services/mapas_api.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/ia/crear/boton_crear_ia.dart';
import '../../shared/ia/crear/kit_crear.dart' show HerramientaIa;
import '../../shared/ia/destino_carpeta.dart' show elegirCarpeta;
import '../../shared/sticker/sticker.dart';
import '../flashcards/widgets/flashcards_ui.dart' show iconoAsignatura;
import '../resumenes/resumenes_grupo.dart' show resolveColorResumen;
import 'aperturas_mapas.dart';
import 'crear_mapa_ia_screen.dart';
import 'mapa_screen.dart';
import 'mapas_agrupar.dart';

enum _Vista { carpetas, recientes }

class MapasScreen extends StatefulWidget {
  const MapasScreen({super.key});

  @override
  State<MapasScreen> createState() => _MapasScreenState();
}

class _MapasScreenState extends State<MapasScreen> {
  List<ResumenMapa>? _mapas;
  List<AsignaturaCatalogo>? _arbol;
  String? _error;
  String _buscar = '';
  _Vista _vista = _Vista.carpetas;

  /// Las asignaturas desplegadas (null = «Sin clasificar»). Null hasta la primera carga.
  Set<int?>? _abiertas;

  /// Orden nuevo: la lista salió de lo recordado de esta sesión (sin fundido de entrada).
  bool _deRecuerdo = false;

  @override
  void initState() {
    super.initState();
    if (OrdenNuevo.leer(context)) {
      final r = RecuerdoOrden.leer<(List<ResumenMapa>, List<AsignaturaCatalogo>?, _Vista)>(context, 'mapas');
      if (r != null) {
        _mapas = r.$1;
        _arbol = r.$2;
        _vista = r.$3;
        _deRecuerdo = true;
      }
    }
    _cargar();
  }

  Future<void> _cargar() async {
    final mapasApi = context.read<MapasApi>();
    final carpetas = _carpetasApi();
    try {
      // El catálogo es solo para los nombres: si falla, la lista sale igual.
      final arbolF = carpetas?.arbol().then<List<AsignaturaCatalogo>?>((a) => a, onError: (_) => null);
      final aperturasF = AperturasMapas.leer(_cuenta());
      final abiertos = await aperturasF;
      final m = [for (final x in await mapasApi.lista()) abiertos[x.id] == null ? x : x.copiaCon(abierto: abiertos[x.id])];
      final a = await (arbolF ?? Future<List<AsignaturaCatalogo>?>.value(null));
      if (!mounted) return;
      setState(() {
        _mapas = m;
        _arbol = a ?? _arbol;
        _error = null;
        if (_abiertas == null) {
          // Con pocas asignaturas, todas abiertas; con más, solo la primera (la más reciente).
          final g = agruparPorCarpeta(m, _arbol);
          _abiertas = g.length <= 2 ? {for (final x in g) x.asignaturaId} : {if (g.isNotEmpty) g.first.asignaturaId};
        }
        // Sin carpetas en la BD, agrupar no aporta nada.
        if (m.isNotEmpty && m.every((x) => x.carpeta == null)) _vista = _Vista.recientes;
      });
      if (OrdenNuevo.leer(context)) RecuerdoOrden.guardar(context, 'mapas', (m, _arbol, _vista));
    } catch (e) {
      if (mounted) setState(() => _error = e is MapasException ? e.message : 'No se pudieron cargar los mapas');
    }
  }

  /// El cliente de carpetas, si está en el árbol (en la app siempre; en algún test, no).
  /// `read<CarpetasApi?>` no lo encuentra: busca un proveedor del tipo nullable.
  CarpetasApi? _carpetasApi() {
    try {
      return context.read<CarpetasApi>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _aviso(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), behavior: SnackBarBehavior.floating));

  /// La cuenta con sesión, para guardar las aperturas de cada una por separado.
  String _cuenta() {
    try {
      return context.read<ApiService>().session?.userId ?? 'anon';
    } on ProviderNotFoundException {
      return 'anon';
    }
  }

  Future<void> _abrir(ResumenMapa m) async {
    // Abrir también cuenta para «Recientes» (la BD solo sabe de ediciones).
    final ahora = DateTime.now();
    _reemplazar(m.copiaCon(abierto: ahora));
    unawaited(AperturasMapas.apuntar(_cuenta(), m.id, ahora));
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MapaScreen(mapaId: m.id, titulo: m.titulo)));
    if (mounted) _cargar();
  }

  Future<void> _crearConIa() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CrearMapaIaScreen()));
    if (mounted) _cargar();
  }

  void _reemplazar(ResumenMapa nuevo) =>
      setState(() => _mapas = [for (final m in _mapas!) m.id == nuevo.id ? nuevo : m]);

  Future<void> _fijar(ResumenMapa m) async {
    HapticsService.light();
    _reemplazar(m.copiaCon(fijado: !m.fijado));
    try {
      await context.read<MapasApi>().fijar(m.id, !m.fijado);
    } catch (_) {
      if (!mounted) return;
      _reemplazar(m);
      _aviso('No se pudo ${m.fijado ? 'quitar de fijados' : 'fijar'} el mapa');
    }
  }

  Future<void> _mover(ResumenMapa m) async {
    final carpetas = _carpetasApi();
    if (carpetas == null) return;
    try {
      final arbol = _arbol ?? await carpetas.arbol();
      if (!mounted) return;
      final actual = m.carpeta ?? Carpeta.sinClasificar;
      final elegida = await elegirCarpeta(context, arbol: arbol, valor: actual);
      if (elegida == null || elegida == actual || !mounted) return;
      await carpetas.mover('mapa', [m.id], elegida);
      if (!mounted) return;
      _reemplazar(m.copiaCon(carpeta: elegida));
      setState(() => _abiertas = {...?_abiertas, elegida.subjectId});
      _aviso('Movido a ${nombreCarpeta(arbol, elegida)}');
    } catch (_) {
      if (mounted) _aviso('No se pudo mover el mapa');
    }
  }

  @override
  Widget build(BuildContext context) {
    final mapas = _mapas;
    if (OrdenNuevo.de(context)) return _pantallaOrden(mapas);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Mapas mentales')),
      body: SafeArea(
        top: false,
        child: mapas == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator(color: AppColors.primary)
                    : Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: kInk, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 14),
                          StickerButton(label: 'Reintentar', icon: Icons.refresh_rounded, onPressed: _cargar),
                        ]),
                      ),
              )
            : RefreshIndicator(
                onRefresh: _cargar,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(context.bodyGutter, 8, context.bodyGutter, 32),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: _contenido(mapas),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  /// La pantalla en el orden nuevo (core/diseno/orden_nuevo.dart): el título una vez y desde el
  /// principio (antes llegaba con los datos), el sitio de la lista mientras carga y la lista de un
  /// fundido.
  Widget _pantallaOrden(List<ResumenMapa>? mapas) {
    final Widget cuerpo;
    if (mapas != null) {
      cuerpo = _deRecuerdo ? _contenido(mapas, orden: true) : AparicionOrden(child: _contenido(mapas, orden: true));
    } else if (_error != null) {
      cuerpo = Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(children: [
          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: kInk, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          StickerButton(label: 'Reintentar', icon: Icons.refresh_rounded, onPressed: _cargar),
        ]),
      );
    } else {
      cuerpo = const EsperaOrden(alto: 360);
    }
    // Con la cabecera compacta (core/diseno/cabecera_compacta.dart), el título va en la barra.
    final enBarra = cabeceraEnBarra(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: enBarra ? barraOrden(titulo: 'Mapas mentales') : AppBar(),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _cargar,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(context.bodyGutter, 8, context.bodyGutter, 32),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    CabeceraOrden(
                      titulo: 'Mapas mentales',
                      frase: mapas != null && mapas.isEmpty
                          ? 'Crea uno desde un documento con la IA, o en la web (Studio → Mapas).'
                          : 'Míralos y retócalos aquí; créalos con la IA desde un documento o en la web.',
                      enBarra: enBarra,
                    ),
                    cuerpo,
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _contenido(List<ResumenMapa> mapas, {bool orden = false}) {
    final grupos = agruparPorCarpeta(mapas, _arbol);
    final buscando = _buscar.trim().isNotEmpty;
    final fijados = [for (final m in porActividad(mapas)) if (m.fijado) m];
    final conCarpetas = mapas.any((m) => m.carpeta != null);
    final asignaturas = grupos.where((g) => g.asignaturaId != null).length;

    Widget fila(ResumenMapa m, {bool conCarpeta = false}) => _FilaMapa(
          mapa: m,
          carpeta: conCarpeta ? carpetaDeMapa(m, _arbol) : null,
          onAbrir: () => _abrir(m),
          onFijar: () => _fijar(m),
          onMover: conCarpetas && _carpetasApi() != null ? () => _mover(m) : null,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Orden nuevo: el título y la frase ya están en la cabecera de la pantalla.
        if (!orden) ...[
        const Text('Tus mapas', style: TextStyle(color: kInk, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
        const SizedBox(height: 4),
        Text(
          mapas.isEmpty
              ? 'Crea uno desde un documento con la IA, o en la web (Studio → Mapas).'
              : '${mapas.length} ${mapas.length == 1 ? 'mapa' : 'mapas'}'
                  '${asignaturas > 0 ? ' en $asignaturas ${asignaturas == 1 ? 'asignatura' : 'asignaturas'}' : ''}'
                  '. Aquí los miras y retocas; los estilos y la edición completa, en la web.',
          style: const TextStyle(color: kMuted, fontSize: 13.5, height: 1.4),
        ),
        const SizedBox(height: 14),
        ],
        BotonCrearConIa(
          area: IaArea.mapas,
          herramienta: HerramientaIa.mapa,
          titulo: 'Crear con IA',
          subtitulo: 'Elige un PDF, Word o PowerPoint y la IA lo convierte en un mapa.',
          onAbrir: _crearConIa,
        ),
        if (mapas.isNotEmpty) ...[
          TextField(
            onChanged: (v) => setState(() => _buscar = v),
            decoration: InputDecoration(
              hintText: 'Buscar por título o asignatura',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
        if (buscando) ...[
          const SizedBox(height: 16),
          ...() {
            final r = buscarMapas(mapas, _buscar, _arbol);
            return r.isEmpty
                ? [const Padding(padding: EdgeInsets.all(24), child: Text('Ningún mapa coincide.', textAlign: TextAlign.center, style: TextStyle(color: kMuted)))]
                : [_Caja(children: [for (final m in r) fila(m, conCarpeta: true)])];
          }(),
        ] else if (mapas.isNotEmpty) ...[
          // Orden nuevo: la tira de fijados solo con la vista por carpetas. En «Recientes» los
          // fijados ya van los primeros de la lista, y la tira los repetía.
          if (fijados.isNotEmpty && !(orden && (!conCarpetas || _vista == _Vista.recientes))) ...[
            const SizedBox(height: 18),
            const SectionLabel('Fijados'),
            const SizedBox(height: 10),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: fijados.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _Fijado(
                  mapa: fijados[i],
                  carpeta: carpetaDeMapa(fijados[i], _arbol),
                  onTap: () => _abrir(fijados[i]),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (conCarpetas)
            _SelectorVista(vista: _vista, onCambiar: (v) => setState(() => _vista = v)),
          const SizedBox(height: 14),
          if (_vista == _Vista.recientes)
            _Caja(children: [for (final m in porActividad(mapas)) fila(m, conCarpeta: conCarpetas)])
          else
            for (final g in grupos) ...[
              _SeccionAsignatura(
                grupo: g,
                abierta: _abiertas?.contains(g.asignaturaId) ?? true,
                onAlternar: () => setState(() {
                  final a = {...?_abiertas};
                  a.contains(g.asignaturaId) ? a.remove(g.asignaturaId) : a.add(g.asignaturaId);
                  _abiertas = a;
                }),
                fila: fila,
              ),
              const SizedBox(height: 12),
            ],
        ],
      ],
    );
  }
}

/* ════════════════════════════════════════════════════════════════════════
   Piezas
═══════════════════════════════════════════════════════════════════════════ */

class _SelectorVista extends StatelessWidget {
  final _Vista vista;
  final ValueChanged<_Vista> onCambiar;

  const _SelectorVista({required this.vista, required this.onCambiar});

  @override
  Widget build(BuildContext context) {
    Widget opcion(_Vista v, IconData icono, String texto) {
      final sel = v == vista;
      return Expanded(
        child: Semantics(
          selected: sel,
          button: true,
          child: GestureDetector(
            onTap: () => onCambiar(v),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: sel ? kInk : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icono, size: 17, color: sel ? Colors.white : kMuted),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(texto, style: TextStyle(color: sel ? Colors.white : kMuted, fontWeight: FontWeight.w800, fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kInk, width: 1.5),
      ),
      child: Row(children: [
        opcion(_Vista.carpetas, Icons.folder_rounded, 'Por asignatura'),
        opcion(_Vista.recientes, Icons.schedule_rounded, 'Recientes'),
      ]),
    );
  }
}

/// Una caja blanca con filas separadas por una línea fina.
class _Caja extends StatelessWidget {
  final List<Widget> children;
  const _Caja({required this.children});

  @override
  Widget build(BuildContext context) {
    return StickerCard(
      radius: 18,
      depth: 4,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: kHairline, indent: 14, endIndent: 14),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SeccionAsignatura extends StatelessWidget {
  final GrupoAsignatura grupo;
  final bool abierta;
  final VoidCallback onAlternar;
  final Widget Function(ResumenMapa m, {bool conCarpeta}) fila;

  const _SeccionAsignatura({required this.grupo, required this.abierta, required this.onAlternar, required this.fila});

  @override
  Widget build(BuildContext context) {
    final sin = grupo.asignaturaId == null;
    final v = visualAsignatura(grupo.nombre);
    final color = sin ? const Color(0xFFEDEAE7) : resolveColorResumen(v.color).bg;
    final icono = sin ? Icons.inbox_rounded : iconoAsignatura(v.icon);
    // Los temas solo se rotulan si hay más de uno o si el único no es «General».
    final rotularTemas = grupo.temas.length > 1 || (grupo.temas.single.temaId != null);

    return StickerCard(
      radius: 18,
      depth: 4,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Semantics(
            button: true,
            expanded: abierta,
            label: '${grupo.nombre}, ${grupo.total} ${grupo.total == 1 ? 'mapa' : 'mapas'}',
            child: InkWell(
              onTap: onAlternar,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: kInk, width: 1.5),
                        ),
                        child: Icon(icono, color: sin ? kMuted : Colors.white, size: 21),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          grupo.nombre,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: kInk, fontSize: 16, fontWeight: FontWeight.w900),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xFFF2EFED), borderRadius: BorderRadius.circular(99)),
                        child: Text('${grupo.total}', style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 12.5)),
                      ),
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: abierta ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: const Icon(Icons.expand_more_rounded, color: kInk),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: kEaseOut,
            alignment: Alignment.topCenter,
            child: !abierta
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Divider(height: 1, thickness: 1.5, color: kInk),
                      for (final t in grupo.temas) ...[
                        if (rotularTemas)
                          Container(
                            color: const Color(0xFFFAF7F4),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                            child: Text(
                              t.nombre.toUpperCase(),
                              style: const TextStyle(color: kMuted, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                            ),
                          ),
                        for (var i = 0; i < t.mapas.length; i++) ...[
                          if (i > 0) const Divider(height: 1, thickness: 1, color: kHairline, indent: 14, endIndent: 14),
                          fila(t.mapas[i]),
                        ],
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}


class _FilaMapa extends StatelessWidget {
  final ResumenMapa mapa;
  final String? carpeta;
  final VoidCallback onAbrir;
  final VoidCallback onFijar;
  final VoidCallback? onMover;

  const _FilaMapa({required this.mapa, required this.carpeta, required this.onAbrir, required this.onFijar, required this.onMover});

  @override
  Widget build(BuildContext context) {
    final sub = [if (mapa.ejemplo) 'Ejemplo', if (carpeta != null && carpeta!.isNotEmpty) carpeta!, cuandoMapa(mapa, DateTime.now())].join(' · ');
    return InkWell(
      onTap: onAbrir,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        child: Row(
          children: [
            const Icon(Icons.account_tree_rounded, color: kAccent, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(mapa.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk, fontSize: 14.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 1),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kMuted, fontSize: 12)),
                ],
              ),
            ),
            if (mapa.fijado) const Icon(Icons.push_pin_rounded, size: 16, color: kMuted),
            PopupMenuButton<String>(
              tooltip: 'Opciones de ${mapa.titulo}',
              icon: const Icon(Icons.more_vert_rounded, color: kInk),
              onSelected: (v) => v == 'fijar' ? onFijar() : onMover?.call(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'fijar',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(mapa.fijado ? Icons.push_pin_outlined : Icons.push_pin_rounded),
                    title: Text(mapa.fijado ? 'Quitar de fijados' : 'Fijar arriba'),
                  ),
                ),
                if (onMover != null)
                  const PopupMenuItem(
                    value: 'mover',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.drive_file_move_rounded),
                      title: Text('Mover a carpeta'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Fijado extends StatelessWidget {
  final ResumenMapa mapa;
  final String carpeta;
  final VoidCallback onTap;

  const _Fijado({required this.mapa, required this.carpeta, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      child: StickerCard(
        radius: 16,
        depth: 3,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        background: tinted(kAccent, 0.14),
        onTap: onTap,
        pressDelay: const Duration(milliseconds: 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.push_pin_rounded, size: 15, color: kInk),
            const SizedBox(height: 4),
            Text(mapa.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk, fontSize: 13.5, fontWeight: FontWeight.w800, height: 1.2)),
            const Spacer(),
            Text(carpeta.isEmpty ? cuandoMapa(mapa, DateTime.now()) : carpeta, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kMuted, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}
