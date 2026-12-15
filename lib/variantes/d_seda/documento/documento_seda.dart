// «Del documento a…» (solo la D): se sube un documento UNA vez y se elige qué sacar de él —mapa mental,
// flashcards, resumen activo, una cosa o varias—, con los ajustes de cada una en su tarjeta y los comunes
// (carpeta, qué parte, nombre) para todas. Idea de la web: src/components/studio/ia/DocumentoIAHub.tsx.
//
// El servidor solo deja una generación a la vez por usuario, así que «Crear» las lanza EN COLA: cada una
// empieza cuando termina la anterior. Como en el resto de la app, nada se revisa antes de guardar: al
// final, cada resultado con lo suyo (abrir el mapa, estudiar, revisar las dudosas) y «Reintentar» si algo
// falló. Si lo que falla es el guardado, se reintenta sin volver a generar (ni a cobrar).
//
// La lógica de documento, índice, «tema a tema», carpeta, reloj y «Cancelar» es la de CrearIaBase; aquí
// solo cambia la cara (la de la D: papel, superficies blancas sin trazo, coral, muelles) y la cola.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:provider/provider.dart';

import '../../../core/models/creditos_ia.dart';
import '../../../core/models/flashcards.dart' show nombreNivel;
import '../../../core/models/ia.dart';
import '../../../core/models/ia_crear.dart';
import '../../../core/models/models.dart' show FlashDeck;
import '../../../core/models/resumen.dart';
import '../../../core/models/resumen_ia.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/carpetas.dart';
import '../../../core/services/creditos_ia_service.dart';
import '../../../core/services/ia_service.dart';
import '../../../core/services/mapas_api.dart';
import '../../../features/flashcards/crear_flashcards_ia_screen.dart' show DudosaGuardada, RevisarDudosasScreen;
import '../../../features/flashcards/flashcard_deck_screen.dart';
import '../../../features/flashcards/widgets/flashcards_ui.dart' show kLevelColor;
import '../../../features/mapas/mapa_screen.dart';
import '../../../features/resumenes/resumen_detail_screen.dart';
import '../../../features/resumenes/resumenes_api.dart';
import '../../../features/resumenes/resumenes_guardado.dart' show tandasDeGuardado;
import '../../../features/resumenes/resumenes_ia.dart';
import '../../../features/resumenes/widgets/ajustes_estudio_resumen.dart' show estudiarResumenes;
import '../../../shared/ia/crear/crear_base.dart';
import '../../../shared/ia/crear/escenas_crear.dart';
import '../../../shared/ia/crear/kit_crear.dart';
import '../../../shared/ia/crear/progreso_ia.dart';
import '../../../shared/ia/crear/selector_parte.dart';
import '../../../shared/ia/destino_carpeta.dart' show elegirCarpeta;
import '../../../shared/ia/precio_ia.dart';
import '../tema_seda.dart';
import 'arte_documento_seda.dart';

/// Lo que se puede sacar de un documento.
enum QueCrear { mapa, flashcards, resumen }

extension on QueCrear {
  HerramientaIa get h => switch (this) {
        QueCrear.mapa => HerramientaIa.mapa,
        QueCrear.flashcards => HerramientaIa.flashcards,
        QueCrear.resumen => HerramientaIa.resumen,
      };
  IaArea get area => switch (this) {
        QueCrear.mapa => IaArea.mapas,
        QueCrear.flashcards => IaArea.flashcards,
        QueCrear.resumen => IaArea.resumenes,
      };
  String get titulo => switch (this) {
        QueCrear.mapa => 'Mapa mental',
        QueCrear.flashcards => 'Flashcards',
        QueCrear.resumen => 'Resumen activo',
      };
  String get breve => switch (this) {
        QueCrear.mapa => 'Las ramas del documento, por bloques.',
        QueCrear.flashcards => 'Pregunta y respuesta, de fácil a demencial.',
        QueCrear.resumen => 'Párrafos con los datos clave tapados.',
      };
  List<FaseIa> fases(bool tablas) => switch (this) {
        QueCrear.mapa => tablas ? const [FaseIa.leyendo, FaseIa.estructura, FaseIa.tablas, FaseIa.ordenando] : const [FaseIa.leyendo, FaseIa.estructura, FaseIa.ordenando],
        QueCrear.flashcards => const [FaseIa.leyendo, FaseIa.tarjetas, FaseIa.ordenando],
        QueCrear.resumen => const [FaseIa.leyendo, FaseIa.parrafos, FaseIa.ordenando],
      };
}

enum _EnCola { espera, creando, hecho, fallo, cancelada }

/// Lo que dejó cada herramienta.
class _Hecho {
  final String linea;
  final List<({String id, String titulo})> mapas;
  final List<({String id, String nombre, int creadas})> grupos;
  final List<DudosaGuardada> dudosas;
  final GrupoResumen? resumen;
  const _Hecho(this.linea, {this.mapas = const [], this.grupos = const [], this.dudosas = const [], this.resumen});
}

class _Cancelado implements Exception {}

class DocumentoSedaScreen extends StatefulWidget {
  /// Un documento ya leído (se empieza eligiendo qué crear).
  final DocumentoLeido? inicial;
  const DocumentoSedaScreen({super.key, this.inicial});

  @override
  State<DocumentoSedaScreen> createState() => _DocumentoSedaState();
}

class _DocumentoSedaState extends CrearIaBase<DocumentoSedaScreen> {
  @override
  IaArea get area => IaArea.mapas;
  @override
  HerramientaIa get herramienta => HerramientaIa.mapa;
  @override
  DocumentoLeido? get inicial => widget.inicial;

  final Map<QueCrear, EstadoCrearIa?> _estados = {};
  bool _estadosListos = false;
  final Set<QueCrear> _elegidas = {};

  // Ajustes de cada una.
  String _modoMapa = 'esquema';
  bool _tablas = false;
  String _comoMapas = 'temas';
  String _densFlash = 'normal';
  List<int> _niveles = [1, 2, 3, 4];
  Densidad _densRes = Densidad.normal;

  // La cola.
  List<QueCrear> _cola = [];
  final Map<QueCrear, _EnCola> _enCola = {};
  final Map<QueCrear, String> _errores = {};
  final Map<QueCrear, _Hecho> _hechos = {};
  QueCrear? _actual;
  bool _parar = false;
  bool _guardando = false;

  // Lo generado, para reintentar el guardado sin volver a generar.
  final Map<QueCrear, Map<String, dynamic>> _datos = {};
  ResumenGenerado? _resumenGenerado;
  final List<({String id, String titulo})> _mapasCreados = [];
  final Map<String, ({String id, String nombre, int creadas})> _gruposCreados = {};
  final List<DudosaGuardada> _dudosas = [];
  GrupoResumen? _grupoResumen;

  @override
  void initState() {
    super.initState();
    _cargarEstados();
  }

  Future<void> _cargarEstados() async {
    final r = await Future.wait([for (final q in QueCrear.values) ia.estado(q.area)]);
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < QueCrear.values.length; i++) {
        _estados[QueCrear.values[i]] = r[i] == null ? null : EstadoCrearIa.fromJson(r[i]!);
      }
      _estadosListos = true;
      // Con una sola disponible, ya elegida.
      final disp = _disponibles;
      if (disp.length == 1) _elegidas.add(disp.first);
    });
  }

  List<QueCrear> get _disponibles => [for (final q in QueCrear.values) if (_estados[q] != null) q];
  bool get _conTablas => (_estados[QueCrear.mapa]?.tablas ?? false) && _tablas;

  // ---- Precios -------------------------------------------------------------------------------------

  int? _precio(QueCrear q) {
    if (extraido == null) return null;
    final t = context.read<CreditosIa>().tarifa;
    final c = caracteresCobro;
    final chars = c.caracteres;
    final llamadas = c.llamadas;
    return switch (q) {
      QueCrear.mapa => precioIa(t, clave: claveMapa(_modoMapa, _conTablas), caracteres: chars, llamadas: llamadas),
      QueCrear.flashcards => precioIa(t, clave: claveFlashcards('documento'), caracteres: chars, llamadas: llamadas, densidad: _densFlash),
      QueCrear.resumen => precioIa(t, clave: claveResumenes('resumen'), caracteres: chars, llamadas: llamadas, densidad: _densRes.id),
    };
  }

  int? get _total {
    var s = 0;
    for (final q in _elegidas) {
      final p = _precio(q);
      if (p == null) return null;
      s += p;
    }
    return s;
  }

  String? get _falta {
    if (extraido == null) return null;
    if (_elegidas.isEmpty) return 'Elige qué quieres crear.';
    if (_elegidas.contains(QueCrear.flashcards) && _niveles.isEmpty) return 'Marca al menos un nivel de las flashcards.';
    final f = faltaComun;
    if (f != null) return f;
    if (!suficiente(_total)) return 'No te llegan los créditos para todo lo elegido.';
    if (tituloCtrl.text.trim().isEmpty) return 'Falta el nombre.';
    return null;
  }

  String get _textoBoton {
    final l = [for (final q in QueCrear.values) if (_elegidas.contains(q)) q];
    if (l.isEmpty) return 'Elige qué crear';
    if (l.length == 3) return 'Crear las tres';
    String n(QueCrear q) => switch (q) {
          QueCrear.mapa => 'mapa',
          QueCrear.flashcards => 'flashcards',
          QueCrear.resumen => 'resumen',
        };
    return l.length == 1 ? 'Crear ${n(l.first)}' : 'Crear ${n(l.first)} y ${n(l.last)}';
  }

  // ---- La cola -------------------------------------------------------------------------------------

  Future<void> _crear() async {
    if (_falta != null) return;
    VibraSeda.golpe();
    _cola = [for (final q in QueCrear.values) if (_elegidas.contains(q)) q];
    _enCola
      ..clear()
      ..addAll({for (final q in _cola) q: _EnCola.espera});
    _errores.clear();
    _hechos.clear();
    _datos.clear();
    _resumenGenerado = null;
    _mapasCreados.clear();
    _gruposCreados.clear();
    _dudosas.clear();
    _grupoResumen = null;
    info = null;
    await _correr(_cola);
  }

  Future<void> _correr(List<QueCrear> lista) async {
    _parar = false;
    for (final q in lista) {
      if (_parar || !mounted) break;
      setState(() {
        _actual = q;
        _enCola[q] = _EnCola.creando;
        _errores.remove(q);
      });
      try {
        final h = await _hacer(q);
        if (!mounted) return;
        setState(() {
          _hechos[q] = h;
          _enCola[q] = _EnCola.hecho;
        });
        VibraSeda.toque();
      } on _Cancelado {
        if (!mounted) return;
        setState(() => _enCola[q] = _EnCola.cancelada);
        break;
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _enCola[q] = _EnCola.fallo;
          _errores[q] = mensajeErrorIa(e, 'No se pudo crear.');
        });
      }
    }
    pararReloj();
    if (!mounted) return;
    setState(() {
      for (final q in _cola) {
        if (_enCola[q] == _EnCola.espera || _enCola[q] == _EnCola.creando) _enCola[q] = _EnCola.cancelada;
      }
      _actual = null;
      gen = null;
      _guardando = false;
      fase = FaseCrear.hecho;
    });
    creditos.refrescar();
    if (_hechos.isNotEmpty) VibraSeda.bien();
  }

  Future<_Hecho> _hacer(QueCrear q) async {
    final generado = q == QueCrear.resumen ? _resumenGenerado != null : _datos[q] != null;
    if (!generado) {
      final g = empezar(_precio(q));
      try {
        switch (q) {
          case QueCrear.mapa:
            _datos[q] = await ia.post(IaArea.mapas, cuerpo: {..._comun(g.cobro), 'modo': _modoMapa, if (_conTablas) 'tablas': true}, onEvento: alEvento(g));
          case QueCrear.flashcards:
            _datos[q] = await ia.post(IaArea.flashcards, cuerpo: {..._comun(g.cobro), 'niveles': _niveles, 'densidad': _densFlash}, onEvento: alEvento(g));
          case QueCrear.resumen:
            final x = extraido!;
            final env = envioLibro;
            _resumenGenerado = await context.read<ResumenesIa>().generar(
              titulo: tituloCtrl.text.trim(),
              modo: ModoResumen.resumen,
              niveles: const [1, 2, 3, 4],
              densidad: _densRes,
              secciones: env?.secciones ?? eleccion?.elegidas ?? const [],
              paginas: math.max(1, paginasElegidas),
              unidad: x.unidad == 'diapositiva' ? 'diapositiva' : null,
              temas: env?.temas,
              cobro: g.cobro,
              onEvento: alEvento(g),
            );
        }
      } finally {
        creditos.refrescar();
      }
      if (!identical(gen, g)) throw _Cancelado();
    } else if (mounted) {
      setState(() => fase = FaseCrear.generando);
    }
    if (mounted) setState(() => _guardando = true);
    try {
      return switch (q) {
        QueCrear.mapa => await _guardarMapas(),
        QueCrear.flashcards => await _guardarFlashcards(),
        QueCrear.resumen => await _guardarResumen(),
      };
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Map<String, dynamic> _comun(CobroIa? cobro) {
    final x = extraido!;
    final env = envioLibro;
    return {
      'titulo': tituloCtrl.text.trim(),
      'paginas': math.max(1, paginasElegidas),
      if (x.unidad == 'diapositiva') 'unidad': 'diapositiva',
      'secciones': (env?.secciones ?? eleccion?.elegidas ?? const <Seccion>[]).map((s) => s.toJson()).toList(),
      if (env != null) 'temas': [for (final t in env.temas) {'titulo': t.titulo, 'desde': t.desde, 'hasta': t.hasta}],
      ...?cobro?.toJson(),
    };
  }

  Future<_Hecho> _guardarMapas() async {
    final datos = _datos[QueCrear.mapa]!;
    final api = context.read<MapasApi>();
    final fuente = {
      if (hash != null) 'hash': hash,
      if (nombre != null) 'nombre': nombre!.length > 160 ? nombre!.substring(0, 160) : nombre,
      'modo': _modoMapa,
      if (extraido?.unidad == 'diapositiva') 'unidad': 'diapositiva',
    };
    Map<String, dynamic> conFuente(Object? doc) => {...(doc is Map ? Map<String, dynamic>.from(doc) : <String, dynamic>{}), if (hash != null) 'fuente': fuente};
    int nodosDe(Object? st, Object? doc) => st is Map && st['nodos'] is int ? st['nodos'] as int : nodosDeDoc(doc);
    var nodos = 0;
    final temas = datos['temas'];
    if (temas is List) {
      final lista = [
        for (final t in temas)
          if (t is Map && t['doc'] is Map) (titulo: '${t['titulo'] ?? 'Tema'}', doc: Map<String, dynamic>.from(t['doc'] as Map), nodos: nodosDe(t['stats'], t['doc'])),
      ];
      nodos = lista.fold(0, (n, t) => n + t.nodos);
      if (_comoMapas == 'uno') {
        if (_mapasCreados.isEmpty) {
          final titulo = '${datos['titulo'] ?? tituloCtrl.text.trim()}';
          _mapasCreados.add((id: await api.crear(titulo, conFuente(unirTemas(titulo, [for (final t in lista) (titulo: t.titulo, doc: t.doc)]))), titulo: titulo));
        }
      } else {
        for (final t in lista) {
          if (_mapasCreados.any((c) => c.titulo == t.titulo)) continue;
          _mapasCreados.add((id: await api.crear(t.titulo, conFuente(t.doc)), titulo: t.titulo));
        }
      }
    } else {
      nodos = nodosDe(datos['stats'], datos['doc']);
      if (_mapasCreados.isEmpty) {
        final titulo = '${datos['titulo'] ?? tituloCtrl.text.trim()}';
        _mapasCreados.add((id: await api.crear(titulo, conFuente(datos['doc'])), titulo: titulo));
      }
    }
    await archivar('mapa', _mapasCreados);
    final n = _mapasCreados.length;
    return _Hecho('${n == 1 ? 'Un mapa' : '$n mapas'} · ${fmtNum(nodos)} nodos', mapas: List.of(_mapasCreados));
  }

  /// Crea un grupo; si el nombre ya existe, prueba «(2)», «(3)»…
  Future<String> _nuevoGrupo(Future<String> Function(String) crear, String base) async {
    final nombre = nombreDeGrupo(base);
    for (var n = 1; n <= 6; n++) {
      final intento = n == 1 ? nombre : '${nombre.length > 74 ? nombre.substring(0, 74) : nombre} ($n)';
      try {
        return await crear(intento);
      } catch (e) {
        if (!'$e'.toLowerCase().contains('existe') || n == 6) rethrow;
      }
    }
    throw const ApiException(500, 'No se pudo crear el grupo');
  }

  Future<_Hecho> _guardarFlashcards() async {
    final datos = _datos[QueCrear.flashcards]!;
    final api = context.read<ApiService>();
    final List<TarjetaIa> tarjetas;
    if (datos['temas'] is List) {
      tarjetas = [
        for (final t in datos['temas'] as List)
          if (t is Map)
            for (final c in sanitizeTarjetas(t['tarjetas'])) c.conGrupo('${t['titulo'] ?? 'Tema ${(t['i'] is int ? t['i'] as int : 0) + 1}'}'),
      ];
    } else {
      tarjetas = sanitizeTarjetas(datos['tarjetas']);
    }
    if (tarjetas.isEmpty) throw const IaException('La IA no devolvió tarjetas válidas. Prueba con otra parte del documento.');
    final lotes = <String, List<TarjetaIa>>{};
    for (final t in tarjetas) {
      lotes.putIfAbsent(porTemas ? (t.grupo ?? t.tema) : tituloCtrl.text.trim(), () => []).add(t);
    }
    final nuevos = <({String id, String titulo})>[];
    for (final e in lotes.entries) {
      if (_gruposCreados.containsKey(e.key)) continue;
      final id = await _nuevoGrupo(api.crearGrupoFlash, e.key);
      nuevos.add((id: id, titulo: e.key));
      final r = await api.guardarTarjetasBulk(id, paraGuardar(e.value, nombre: nombre, unidad: extraido?.unidad == 'diapositiva' ? 'diapositiva' : 'pagina'));
      _gruposCreados[e.key] = (id: id, nombre: nombreDeGrupo(e.key), creadas: r.creadas);
      final porFrente = {for (final c in r.tarjetas) claveTarjeta(c.front): c};
      for (final t in e.value.where((t) => t.dudosa)) {
        final c = porFrente[claveTarjeta(t.pregunta)];
        final item = c == null ? null : int.tryParse(c.itemId);
        if (c != null && item != null) _dudosas.add(DudosaGuardada(tarjeta: t, deckId: id, grupo: e.key, itemId: item, flashcardId: c.flashcardId));
      }
    }
    if (nuevos.isNotEmpty) await archivar('flashcards', nuevos);
    final creadas = _gruposCreados.values.fold<int>(0, (n, g) => n + g.creadas);
    final grupos = _gruposCreados.length;
    return _Hecho(
      '${fmtNum(creadas)} ${creadas == 1 ? 'flashcard' : 'flashcards'}${grupos > 1 ? ' en $grupos grupos' : ''}',
      grupos: _gruposCreados.values.toList(),
      dudosas: List.of(_dudosas),
    );
  }

  Future<_Hecho> _guardarResumen() async {
    final g = _resumenGenerado!;
    final api = context.read<ResumenesApi>();
    final lista = g.esLibro ? g.temas.expand((t) => t.parrafos).toList() : g.parrafos;
    if (lista.isEmpty) throw const IaException('La IA no devolvió párrafos válidos. Prueba con otra parte del documento.');
    if (_grupoResumen == null) {
      final id = await _nuevoGrupo((n) async => (_grupoResumen = await api.crearGrupo(n)).id, tituloCtrl.text.trim());
      await archivar('resumenes', [(id: id, titulo: tituloCtrl.text.trim())]);
    }
    ParrafoNuevo aNuevo(ParrafoBorrador p) => ParrafoNuevo(
          texto: p.texto,
          huecos: p.huecos,
          tema: p.tema.isNotEmpty ? p.tema : null,
          modo: ModoResumen.resumen,
          origen: (p.ia == null && nombre == null)
              ? null
              : OrigenGuardado(
                  name: nombre,
                  page: p.ia?.pagina ?? p.ia?.diapositiva,
                  unit: p.ia?.diapositiva != null ? 'diapositiva' : (p.ia?.pagina != null ? 'pagina' : null),
                  fragmento: p.ia?.fragmento,
                ),
        );
    final r = await api.anadirParrafosIA(_grupoResumen!.id, tandasDeGuardado(lista, aNuevo, g.fuentes, const {}));
    return _Hecho('${fmtNum(r.creados)} ${r.creados == 1 ? 'párrafo' : 'párrafos'}', resumen: _grupoResumen);
  }

  /// «Cancelar»: corta la que va y deja sin empezar las demás.
  Future<void> _cancelarCola() async {
    _parar = true;
    await cancelar();
    if (!mounted) return;
    if (gen != null) {
      _parar = false; // eligió «Seguir»
      return;
    }
    setState(() {
      for (final q in _cola) {
        if (_enCola[q] == _EnCola.espera || _enCola[q] == _EnCola.creando) _enCola[q] = _EnCola.cancelada;
      }
      _actual = null;
      fase = FaseCrear.hecho;
    });
  }

  Future<void> _reintentar(QueCrear q) async {
    VibraSeda.tic();
    await _correr([q]);
  }

  // ---- Pantalla ------------------------------------------------------------------------------------

  ({String titulo, String sub}) get _cabecera => switch (fase) {
        FaseCrear.elegir || FaseCrear.leyendo => (titulo: 'Sube un documento', sub: 'Y decide qué sacar de él.'),
        FaseCrear.ajustes => (titulo: '¿Qué hacemos con él?', sub: 'Elige una cosa o varias.'),
        FaseCrear.generando => (
            titulo: 'Creando…',
            sub: _actual == null ? '' : '${_cola.indexOf(_actual!) + 1} de ${_cola.length} · ${_actual!.titulo}',
          ),
        FaseCrear.hecho => (titulo: _hechos.isEmpty ? 'No se creó nada' : 'Listo', sub: _resumenHecho()),
      };

  String _resumenHecho() {
    final partes = [for (final q in _cola) if (_hechos[q] != null) _hechos[q]!.linea.toLowerCase()];
    return partes.isEmpty ? 'Puedes volver a intentarlo.' : partes.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final enCurso = fase == FaseCrear.generando;
    final c = _cabecera;
    return PopScope(
      canPop: !enCurso,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho && enCurso) _cancelarCola();
      },
      child: Scaffold(
        backgroundColor: kFondoSeda,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    switchInCurve: kCurvaSeda,
                    layoutBuilder: _arribaIzquierda,
                    transitionBuilder: (w, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(position: Tween(begin: const Offset(0, 0.15), end: Offset.zero).animate(a), child: w),
                    ),
                    child: Column(
                      key: ValueKey(c.titulo),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.titulo, style: const TextStyle(color: kTintaSeda, fontSize: 27, fontWeight: FontWeight.w700, letterSpacing: -0.7, height: 1.1)),
                        if (c.sub.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(c.sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kGrisSeda, fontSize: 14, height: 1.3)),
                        ],
                      ],
                    ),
                  ),
                ),
                if (!enCurso) ...[
                  const SizedBox(width: 12),
                  Pulsable(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: kSuperficieSeda, shape: BoxShape.circle, boxShadow: sombraSeda()),
                      child: const Icon(Icons.close_rounded, color: kTintaSeda, size: 20),
                    ),
                  ),
                ],
              ]),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 380),
                switchInCurve: kCurvaSeda,
                transitionBuilder: (w, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(a), child: w),
                ),
                child: KeyedSubtree(key: ValueKey(fase == FaseCrear.leyendo ? FaseCrear.elegir : fase), child: _cuerpo()),
              ),
            ),
            ?_pie(),
          ]),
        ),
      ),
    );
  }

  Widget _cuerpo() {
    if (!estadoListo || !_estadosListos) return const Center(child: CircularProgressIndicator(color: kAcentoSeda, strokeWidth: 2.4));
    if (_disponibles.isEmpty) {
      final c = context.watch<CreditosIa>();
      final sinPlan = c.activo && c.saldo != null && !c.saldo!.puedeUsar;
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Text(
            sinPlan ? 'Necesitas un plan con IA para crear desde un documento.' : 'La IA no está disponible para tu cuenta de momento.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: kGrisSeda, fontSize: 15, height: 1.5),
          ),
        ),
      );
    }
    return switch (fase) {
      FaseCrear.elegir || FaseCrear.leyendo => _elegir(),
      FaseCrear.ajustes => _ajustes(),
      FaseCrear.generando => _generando(),
      FaseCrear.hecho => _hecho(),
    };
  }

  Widget? _pie() {
    if (fase != FaseCrear.ajustes || extraido == null || _disponibles.isEmpty) {
      if (fase == FaseCrear.hecho) {
        return _Pie(child: BotonSeda(texto: 'Hecho', icono: Icons.check_rounded, onTap: () => Navigator.of(context).pop(true)));
      }
      return null;
    }
    final c = context.watch<CreditosIa>();
    final falta = _falta;
    return _Pie(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeInOutCubic,
          alignment: Alignment.bottomCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            layoutBuilder: _arribaIzquierda,
            child: c.activo && _elegidas.isNotEmpty && !nadaElegido
                ? Padding(
                    key: ValueKey(_total),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: PrecioIa(linea: lineaPrecio(_total, c.saldo)),
                  )
                : const SizedBox(key: ValueKey('sin'), width: double.infinity),
          ),
        ),
        BotonSeda(texto: _textoBoton, icono: Icons.auto_awesome_rounded, onTap: falta == null ? _crear : null),
        if (falta != null && _elegidas.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(falta, textAlign: TextAlign.center, style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ],
      ]),
    );
  }

  // ---- 1. Elegir el documento --------------------------------------------------------------------

  Widget _elegir() {
    final leyendo = fase == FaseCrear.leyendo;
    final p = progresoLectura;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
      if (error != null) _AvisoSeda(error!),
      Pulsable(
        onTap: leyendo ? null : elegirDocumento,
        child: SuperficieSeda(
          radio: 28,
          padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
          child: Column(children: [
            SizedBox(width: 150, height: 130, child: ArteDocumentoSeda(leyendo: leyendo)),
            const SizedBox(height: 18),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Text(
                leyendo ? 'Leyendo ${nombre ?? ''}' : 'Toca para elegir un archivo',
                key: ValueKey(leyendo),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kTintaSeda, fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.2),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              leyendo ? (p != null && p.total > 1 ? 'Página ${p.hecho} de ${p.total}' : 'Un momento…') : 'PDF con texto, Word o PowerPoint',
              textAlign: TextAlign.center,
              style: const TextStyle(color: kGrisSeda, fontSize: 13.5),
            ),
            if (leyendo && p != null && p.total > 1) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: p.hecho / p.total),
                  duration: const Duration(milliseconds: 300),
                  builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 5, color: kAcentoSeda, backgroundColor: kAcentoSuaveSeda),
                ),
              ),
            ],
          ]),
        ),
      ),
      const SizedBox(height: 18),
      const _Paso(n: 1, texto: 'Se lee en tu móvil: el archivo no se sube, solo viaja el texto.'),
      _Paso(n: 2, texto: 'Eliges qué sacar: ${[for (final q in _disponibles) q.titulo.toLowerCase()].join(', ')}.'),
      const _Paso(n: 3, texto: 'Se crea todo seguido y se guarda en su carpeta.'),
    ]);
  }

  // ---- 2. Qué crear ----------------------------------------------------------------------------------

  Widget _ajustes() {
    final x = extraido;
    if (x == null) return const SizedBox.shrink();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 24), children: [
      if (error != null) _AvisoSeda(error!),
      if (info != null) _AvisoSeda(info!, bien: true),
      _FichaDocumento(nombre: nombre ?? 'Documento', datos: datosDocumento, onCambiar: widget.inicial == null ? cambiarDocumento : null),
      ..._libro(),
      const RotuloSeda('Qué crear', arriba: 20),
      for (final (i, q) in QueCrear.values.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: EntraSuave(retardoMs: 60 * i, child: _tarjeta(q)),
        ),
      const RotuloSeda('Para todo', arriba: 14),
      GrupoSeda(filas: [
        if (arbol != null && arbol!.isNotEmpty)
          FilaSeda(
            icono: carpeta.subjectId == null ? Icons.inbox_rounded : Icons.folder_rounded,
            color: kAcentoSeda,
            titulo: 'Dónde se guarda',
            detalle: '${nombreCarpeta(arbol, carpeta, corto: true)}${carpetaElegida == null && carpeta.subjectId != null ? ' · sugerida' : ''}',
            onTap: _elegirCarpeta,
          ),
        FilaSeda(icono: Icons.checklist_rounded, color: const Color(0xFF7FB3D5), titulo: 'Qué parte usar', detalle: resumenParte, onTap: _elegirParte),
        FilaSeda(icono: Icons.edit_rounded, color: const Color(0xFF8BA888), titulo: 'Nombre', detalle: tituloCtrl.text.trim().isEmpty ? 'Sin nombre' : tituloCtrl.text.trim(), onTap: _editarNombre),
      ]),
      ...avisosTamano(),
    ]);
  }

  List<Widget> _libro() {
    final x = extraido!;
    final e = estado;
    return [
      if (ofrecerLibro && !porTemas && documentoGrande && e != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: SuperficieSeda(
            color: const Color(0xFFFFF6DC),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Es largo: ${fmtNum(x.caracteres)} caracteres y de una vez caben ${fmtNum(e.maxChars)}.',
                  style: const TextStyle(color: kTintaSeda, fontSize: 14, fontWeight: FontWeight.w600, height: 1.35)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _Pildora(texto: cargandoIndice ? 'Sacando el índice…' : 'Tema a tema', oscura: true, onTap: cargandoIndice ? null : activarTemas),
                _Pildora(texto: 'Solo una parte', onTap: _elegirParte),
              ]),
            ]),
          ),
        ),
      if (ofrecerLibro && !porTemas && !documentoGrande)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _Pildora(texto: cargandoIndice ? 'Sacando el índice…' : '¿Trae varios temas? Tema a tema', icono: Icons.library_books_rounded, onTap: cargandoIndice ? null : activarTemas),
          ),
        ),
      if (porTemas)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            Expanded(child: _Pildora(texto: 'Tema a tema · ${fmtNum(temasLibro!.length)} temas', icono: Icons.library_books_rounded, onTap: _elegirParte)),
            const SizedBox(width: 8),
            _Pildora(texto: 'Quitar', onTap: desactivarTemas),
          ]),
        ),
    ];
  }

  Widget _tarjeta(QueCrear q) {
    final disponible = _estados[q] != null;
    final elegida = _elegidas.contains(q);
    final t = TemaCrear.de(q.h);
    final precio = context.watch<CreditosIa>().activo && disponible && !nadaElegido ? _precio(q) : null;
    final cr = precio == null ? '' : ' · ≈${fmtNum(precio)} ${precio == 1 ? 'crédito' : 'créditos'}';
    return _TarjetaQue(
      que: q,
      tema: t,
      elegida: elegida,
      disponible: disponible,
      onTap: () {
        VibraSeda.tic();
        setState(() => elegida ? _elegidas.remove(q) : _elegidas.add(q));
      },
      ajustes: switch (q) {
        QueCrear.mapa => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Segmentos(
              tema: t,
              opciones: const ['Esquemático', 'Con más contenido'],
              elegida: _modoMapa == 'esquema' ? 0 : 1,
              onCambio: (i) => setState(() => _modoMapa = i == 0 ? 'esquema' : 'detalle'),
            ),
            _Dato(tema: t, texto: '≈${fmtNum(envioLibro != null ? nodosLibro(charsPorTema(envioLibro!), _modoMapa) : nodosAprox(caracteres, _modoMapa))} nodos$cr'),
            if (_estados[q]?.tablas ?? false) _Interruptor(tema: t, texto: 'Tablas comparativas', valor: _tablas, onCambio: (v) => setState(() => _tablas = v)),
            if (porTemas) ...[
              const SizedBox(height: 10),
              _Segmentos(
                tema: t,
                opciones: const ['Un mapa por tema', 'Uno grande'],
                elegida: _comoMapas == 'temas' ? 0 : 1,
                onCambio: (i) => setState(() => _comoMapas = i == 0 ? 'temas' : 'uno'),
              ),
            ],
          ]),
        QueCrear.flashcards => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Segmentos(
              tema: t,
              opciones: const ['Pocas', 'Normal', 'Muchas'],
              elegida: const ['pocas', 'normal', 'muchas'].indexOf(_densFlash),
              onCambio: (i) => setState(() => _densFlash = const ['pocas', 'normal', 'muchas'][i]),
            ),
            _Dato(
              tema: t,
              texto: '≈${fmtNum(envioLibro != null ? charsPorTema(envioLibro!).fold(0, (s, c) => s + tarjetasAprox(c, _densFlash, math.max(1, _niveles.length))) : tarjetasAprox(caracteres, _densFlash, math.max(1, _niveles.length)))} tarjetas'
                  '${porTemas ? ' · un grupo por tema' : ''}$cr',
            ),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final n in _estados[q]?.niveles ?? const [1, 2, 3, 4])
                _Nivel(
                  texto: nombreNivel(n),
                  color: kLevelColor[n]?.color ?? kGrisSeda,
                  activo: _niveles.contains(n),
                  onTap: () => setState(() => _niveles = _niveles.contains(n) ? _niveles.where((x) => x != n).toList() : ([..._niveles, n]..sort())),
                ),
            ]),
          ]),
        QueCrear.resumen => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Segmentos(
              tema: t,
              opciones: const ['Pocos párrafos', 'Normal', 'Muchos'],
              elegida: Densidad.values.indexOf(_densRes),
              onCambio: (i) => setState(() => _densRes = Densidad.values[i]),
            ),
            _Dato(tema: t, texto: 'Condensa cada apartado; huecos de los cuatro niveles$cr'),
          ]),
      },
    );
  }

  Future<void> _elegirCarpeta() async {
    final a = arbol;
    if (a == null) return;
    final s = sugerencia;
    final c = await elegirCarpeta(context, arbol: a, valor: carpeta, sugerida: s?.carpeta, candidatas: s?.candidatas ?? const []);
    if (c != null && mounted) setState(() => carpetaElegida = c);
  }

  Future<void> _elegirParte() async {
    final x = extraido;
    if (x == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kFondoSeda,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setHoja) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: kGrisClaroSeda, borderRadius: BorderRadius.circular(99)))),
              const SizedBox(height: 14),
              const Text('Qué parte usar', style: TextStyle(color: kTintaSeda, fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(resumenParte, style: const TextStyle(color: kGrisSeda, fontSize: 13)),
              const SizedBox(height: 12),
              SelectorParte(
                secciones: x.secciones,
                indice: indice,
                sel: sel,
                unidad: x.unidad,
                herramienta: HerramientaIa.mapa,
                onChange: (n) {
                  elegir(n);
                  setHoja(() {});
                },
              ),
              const SizedBox(height: 12),
              BotonSeda(texto: 'Listo', onTap: () => Navigator.pop(ctx)),
            ]),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _editarNombre() async {
    final ctrl = TextEditingController(text: tituloCtrl.text);
    final v = await showDialog<String>(
      context: context,
      builder: (dctx) => AlertDialog(
        backgroundColor: kSuperficieSeda,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Nombre', style: TextStyle(color: kTintaSeda, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(helperText: 'El del mapa y el de los grupos nuevos', counterText: ''),
          onSubmitted: (s) => Navigator.pop(dctx, s),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('Cancelar', style: TextStyle(color: kGrisSeda, fontFamily: 'Lexend'))),
          TextButton(onPressed: () => Navigator.pop(dctx, ctrl.text), child: const Text('Guardar', style: TextStyle(color: kAcentoProfundoSeda, fontWeight: FontWeight.w700, fontFamily: 'Lexend'))),
        ],
      ),
    );
    if (v != null && v.trim().isNotEmpty && mounted) setState(() => tituloCtrl.text = v.trim());
  }

  // ---- 3. La cola en marcha ----------------------------------------------------------------------

  Widget _generando() {
    final q = _actual;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 24), children: [
      _ColaSeda(cola: _cola, estado: _enCola, hechos: _hechos, errores: _errores, guardando: _guardando ? q : null),
      const SizedBox(height: 16),
      if (q != null)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 380),
          switchInCurve: kCurvaSeda,
          child: KeyedSubtree(
            key: ValueKey(q),
            child: _guardando
                ? SuperficieSeda(
                    child: Row(children: [
                      SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: TemaCrear.de(q.h).accD)),
                      const SizedBox(width: 14),
                      Text('Guardando ${q == QueCrear.mapa ? 'el mapa' : q == QueCrear.flashcards ? 'las flashcards' : 'el resumen'}…',
                          style: const TextStyle(color: kTintaSeda, fontSize: 15, fontWeight: FontWeight.w600)),
                    ]),
                  )
                : ProgresoIa(
                    herramienta: q.h,
                    suave: true,
                    avisoSalir: false,
                    fases: q.fases(q == QueCrear.mapa && _conTablas && !porTemas),
                    fase: faseIa,
                    lineas: lineas,
                    segundos: segundos,
                    estimado: segundosAprox(caracteres, libro: porTemas).max,
                    temas: progresoTemas.isEmpty ? null : progresoTemas,
                  ),
          ),
        ),
      const SizedBox(height: 12),
      Center(
        child: TextButton.icon(
          onPressed: cancelando ? null : _cancelarCola,
          icon: const Icon(Icons.close_rounded, color: kGrisSeda, size: 18),
          label: Text(
            cancelando ? 'Cancelando…' : (_cola.length > 1 ? 'Cancelar lo que queda' : 'Cancelar'),
            style: const TextStyle(color: kGrisSeda, fontWeight: FontWeight.w600, fontFamily: 'Lexend'),
          ),
        ),
      ),
      const Text('Puedes dejar el móvil quieto, pero no salgas de esta pantalla hasta que termine.',
          textAlign: TextAlign.center, style: TextStyle(color: kGrisClaroSeda, fontSize: 12, height: 1.4)),
    ]);
  }

  // ---- 4. Lo que ha salido -----------------------------------------------------------------------

  Widget _hecho() {
    return ListView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 24), children: [
      if (_hechos.isNotEmpty) const Center(child: _Celebra()),
      if (info != null) _AvisoSeda(info!, bien: true),
      for (final (i, q) in _cola.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: EntraSuave(retardoMs: 120 + 90 * i, child: _resultado(q)),
        ),
    ]);
  }

  Widget _resultado(QueCrear q) {
    final t = TemaCrear.de(q.h);
    final h = _hechos[q];
    final estado = _enCola[q] ?? _EnCola.cancelada;
    final acciones = <Widget>[];
    if (h != null) {
      switch (q) {
        case QueCrear.mapa:
          for (final m in h.mapas.take(h.mapas.length > 3 ? 2 : 3)) {
            acciones.add(_Pildora(texto: h.mapas.length == 1 ? 'Abrir el mapa' : m.titulo, icono: Icons.account_tree_rounded, tema: t, onTap: () => _ir(MapaScreen(mapaId: m.id, titulo: m.titulo))));
          }
          if (h.mapas.length > 3) acciones.add(_Pildora(texto: '+${h.mapas.length - 2} en Mapas', tema: t, onTap: null));
        case QueCrear.flashcards:
          if (h.grupos.length == 1) {
            final g = h.grupos.first;
            acciones.add(_Pildora(texto: 'Estudiar', icono: Icons.play_arrow_rounded, tema: t, onTap: () => _ir(FlashcardDeckScreen(deck: FlashDeck(id: g.id, name: g.nombre, totalCards: g.creadas), autoStudy: true))));
          }
          if (_dudosas.isNotEmpty) {
            acciones.add(_Pildora(
              texto: 'Revisar ${_dudosas.length} ${_dudosas.length == 1 ? 'dudosa' : 'dudosas'}',
              icono: Icons.help_outline_rounded,
              tema: t,
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RevisarDudosasScreen(dudosas: _dudosas)));
                if (mounted) setState(() {});
              },
            ));
          }
        case QueCrear.resumen:
          final g = h.resumen;
          if (g != null) {
            acciones.add(_Pildora(texto: 'Estudiar', icono: Icons.play_arrow_rounded, tema: t, onTap: () => estudiarResumenes(context, grupoId: g.id, grupoName: g.name)));
            acciones.add(_Pildora(texto: 'Ver', icono: Icons.visibility_rounded, tema: t, onTap: () => _ir(ResumenDetailScreen(grupo: g))));
          }
      }
    } else {
      acciones.add(_Pildora(
        texto: estado == _EnCola.fallo ? 'Reintentar' : 'Crear ahora',
        icono: Icons.refresh_rounded,
        tema: t,
        onTap: () => _reintentar(q),
      ));
    }
    return SuperficieSeda(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: h != null ? t.acc : t.soft, borderRadius: BorderRadius.circular(13)),
            child: Icon(h != null ? TemaCrear.de(q.h).icono : (estado == _EnCola.fallo ? Icons.error_outline_rounded : Icons.remove_rounded),
                color: h != null ? Colors.white : t.accD, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(q.titulo, style: const TextStyle(color: kTintaSeda, fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                h?.linea ?? (estado == _EnCola.fallo ? (_errores[q] ?? 'No se pudo crear.') : 'No se llegó a crear.'),
                style: TextStyle(color: h == null && estado == _EnCola.fallo ? kAcentoProfundoSeda : kGrisSeda, fontSize: 13, height: 1.35),
              ),
            ]),
          ),
          if (h != null) Icon(Icons.check_circle_rounded, color: t.accD, size: 22),
        ]),
        if (h != null && carpeta.subjectId != null) ...[
          const SizedBox(height: 8),
          Text('En ${nombreCarpeta(arbol, carpeta, corto: true)}', style: const TextStyle(color: kGrisClaroSeda, fontSize: 12)),
        ],
        if (acciones.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: acciones),
        ],
      ]),
    );
  }

  void _ir(Widget pantalla) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => pantalla));
}

// =============================================================================
// Piezas
// =============================================================================

class _Pie extends StatelessWidget {
  final Widget child;
  const _Pie({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
        decoration: const BoxDecoration(
          color: kFondoSeda,
          boxShadow: [BoxShadow(color: Color(0x0F000000), blurRadius: 18, offset: Offset(0, -6))],
        ),
        child: child,
      );
}

class _Paso extends StatelessWidget {
  final int n;
  final String texto;
  const _Paso({required this.n, required this.texto});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: kAcentoSuaveSeda, shape: BoxShape.circle),
            child: Text('$n', style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(texto, style: const TextStyle(color: kGrisSeda, fontSize: 13.5, height: 1.4))),
        ]),
      );
}

class _AvisoSeda extends StatelessWidget {
  final String texto;
  final bool bien;
  const _AvisoSeda(this.texto, {this.bien = false});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: bien ? const Color(0xFFEEF4EC) : kAcentoSuaveSeda, borderRadius: BorderRadius.circular(16)),
        child: Text(texto, style: TextStyle(color: bien ? const Color(0xFF3F5A3D) : kAcentoProfundoSeda, fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w500)),
      );
}

class _FichaDocumento extends StatelessWidget {
  final String nombre;
  final String datos;
  final VoidCallback? onCambiar;
  const _FichaDocumento({required this.nombre, required this.datos, this.onCambiar});

  @override
  Widget build(BuildContext context) => SuperficieSeda(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        radio: 20,
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(gradient: kDegradadoCoral, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.description_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kTintaSeda, fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(datos, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kGrisSeda, fontSize: 12.5)),
            ]),
          ),
          if (onCambiar != null)
            TextButton(
              onPressed: onCambiar,
              child: const Text('Cambiar', style: TextStyle(color: kAcentoProfundoSeda, fontWeight: FontWeight.w600, fontFamily: 'Lexend')),
            ),
        ]),
      );
}

/// Una herramienta: su escena, qué es, la marca y, al elegirla, sus ajustes.
///
/// Todo sale de UNA animación de 0 (sin elegir) a 1 (elegida), con la misma curva: el borde y el brillo
/// de su color, el fondo de la escena, la marca que se rellena y los ajustes, que crecen en alto a la vez
/// que aparecen. Así la tarjeta se transforma entera en vez de saltar por partes. La escena pasa en
/// fundido del fotograma quieto al bucle, y el bucle se desvanece antes de volver a empezar.
class _TarjetaQue extends StatefulWidget {
  final QueCrear que;
  final TemaCrear tema;
  final bool elegida;
  final bool disponible;
  final VoidCallback onTap;
  final Widget ajustes;

  const _TarjetaQue({
    required this.que,
    required this.tema,
    required this.elegida,
    required this.disponible,
    required this.onTap,
    required this.ajustes,
  });

  @override
  State<_TarjetaQue> createState() => _TarjetaQueState();
}

class _TarjetaQueState extends State<_TarjetaQue> with TickerProviderStateMixin {
  late final AnimationController _sel = AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: widget.elegida ? 1 : 0);
  late final Animation<double> _v = CurvedAnimation(parent: _sel, curve: Curves.easeInOutCubic);
  late final AnimationController _escena = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));

  /// El dedo apoyado: la tarjeta se hunde un pelo.
  late final AnimationController _dedo = AnimationController(vsync: this, duration: const Duration(milliseconds: 120), reverseDuration: const Duration(milliseconds: 260));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.elegida && !sinMovimiento(context) && !_escena.isAnimating) _escena.repeat();
  }

  @override
  void didUpdateWidget(_TarjetaQue old) {
    super.didUpdateWidget(old);
    if (old.elegida == widget.elegida) return;
    if (sinMovimiento(context)) {
      _sel.value = widget.elegida ? 1 : 0;
      return;
    }
    if (widget.elegida) {
      _escena.repeat(); // desde el principio: el fotograma quieto se funde mientras la escena se monta
      _sel.forward();
    } else {
      _sel.reverse().whenComplete(() {
        if (mounted && !widget.elegida) _escena.stop();
      });
    }
  }

  @override
  void dispose() {
    _sel.dispose();
    _escena.dispose();
    _dedo.dispose();
    super.dispose();
  }

  Widget _escenaEn(double s) => switch (widget.que) {
        QueCrear.mapa => EscenaMapa(rico: false, t: s),
        QueCrear.flashcards => EscenaMonton(n: 4, t: s),
        QueCrear.resumen => EscenaParrafoOpcion(t: s),
      };

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final t = w.tema;
    final escena = RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_v, _escena]),
        builder: (_, __) {
          final v = _v.value;
          final s = _escena.value * duracionEscena;
          final envolvente = 1 - avance(s, 3.7, 0.5);
          return Stack(fit: StackFit.expand, children: [
            if (v < 1) Opacity(opacity: 1 - v, child: FittedBox(child: _escenaEn(99))),
            if (v > 0) Opacity(opacity: (v * envolvente).clamp(0.0, 1.0), child: FittedBox(child: _escenaEn(s))),
          ]);
        },
      ),
    );
    final cabecera = Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      child: Row(children: [
        AnimatedBuilder(
          animation: _v,
          builder: (_, child) => Container(
            width: 104,
            height: 66,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: Color.lerp(kFondoSeda, t.soft, _v.value), borderRadius: BorderRadius.circular(16)),
            child: child,
          ),
          child: escena,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(w.que.titulo, style: const TextStyle(color: kTintaSeda, fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2)),
            const SizedBox(height: 3),
            Text(w.disponible ? w.que.breve : 'No está disponible para tu cuenta.', style: const TextStyle(color: kGrisSeda, fontSize: 12.5, height: 1.3)),
          ]),
        ),
        const SizedBox(width: 8),
        AnimatedBuilder(animation: _v, builder: (_, __) => _Marca(v: _v.value, color: t.accD)),
      ]),
    );
    final ajustes = Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), child: w.ajustes);
    return Opacity(
      opacity: w.disponible ? 1 : 0.5,
      child: AnimatedBuilder(
        animation: Listenable.merge([_v, _dedo]),
        builder: (_, __) {
          final v = _v.value;
          final abierto = Curves.easeOut.transform(const Interval(0.3, 1).transform(v));
          return Transform.scale(
            scale: 1 - 0.018 * Curves.easeOut.transform(_dedo.value),
            child: Container(
              decoration: BoxDecoration(
                color: kSuperficieSeda,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Color.lerp(t.accD.withValues(alpha: 0), t.accD, v)!, width: 2),
                boxShadow: BoxShadow.lerpList(sombraSeda(), [BoxShadow(color: t.acc.withValues(alpha: 0.35), blurRadius: 22, offset: const Offset(0, 8))], v),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: w.disponible ? (_) => _dedo.forward() : null,
                  onTapUp: (_) => _dedo.reverse(),
                  onTapCancel: () => _dedo.reverse(),
                  onTap: w.disponible ? w.onTap : null,
                  child: cabecera,
                ),
                if (v > 0)
                  ClipRect(
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: v,
                      child: Opacity(
                        opacity: abierto,
                        child: Transform.translate(offset: Offset(0, 12 * (1 - abierto)), child: ajustes),
                      ),
                    ),
                  ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// La marca de elegida: el aro toma el color y se rellena desde el centro; luego aparece el ✓.
class _Marca extends StatelessWidget {
  final double v;
  final Color color;
  const _Marca({required this.v, required this.color});

  @override
  Widget build(BuildContext context) {
    final check = const Interval(0.45, 1, curve: Curves.easeOut).transform(v);
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Color.lerp(kGrisClaroSeda, color, v)!, width: 2)),
      child: Stack(alignment: Alignment.center, children: [
        Transform.scale(scale: v, child: Container(decoration: BoxDecoration(color: color, shape: BoxShape.circle))),
        Opacity(
          opacity: check,
          child: Transform.scale(scale: 0.7 + 0.3 * check, child: const Icon(Icons.check_rounded, size: 16, color: Colors.white)),
        ),
      ]),
    );
  }
}

/// Un control de segmentos al estilo de la D: la pastilla blanca va a la opción elegida con un muelle
/// sin rebote, y el color de cada texto sigue a la pastilla mientras se mueve (no cambia de golpe).
class _Segmentos extends StatefulWidget {
  final TemaCrear tema;
  final List<String> opciones;
  final int elegida;
  final ValueChanged<int> onCambio;
  const _Segmentos({required this.tema, required this.opciones, required this.elegida, required this.onCambio});

  @override
  State<_Segmentos> createState() => _SegmentosState();
}

class _SegmentosState extends State<_Segmentos> with SingleTickerProviderStateMixin {
  late final AnimationController _pos = AnimationController.unbounded(vsync: this, value: widget.elegida.toDouble());
  static const SpringDescription _muelle = SpringDescription(mass: 1, stiffness: 210, damping: 29);

  @override
  void didUpdateWidget(_Segmentos old) {
    super.didUpdateWidget(old);
    if (old.elegida == widget.elegida) return;
    if (sinMovimiento(context)) {
      _pos.value = widget.elegida.toDouble();
    } else {
      _pos.animateWith(SpringSimulation(_muelle, _pos.value, widget.elegida.toDouble(), _pos.velocity));
    }
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final n = w.opciones.length;
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: w.tema.soft, borderRadius: BorderRadius.circular(14)),
      child: LayoutBuilder(builder: (context, c) {
        final ancho = c.maxWidth / n;
        return AnimatedBuilder(
          animation: _pos,
          builder: (_, __) {
            final p = _pos.value.clamp(0.0, n - 1.0);
            return Stack(children: [
              Positioned(
                left: ancho * p,
                top: 0,
                bottom: 0,
                width: ancho,
                child: Container(
                  decoration: BoxDecoration(
                    color: kSuperficieSeda,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: [BoxShadow(color: w.tema.accD.withValues(alpha: 0.18), blurRadius: 8, offset: const Offset(0, 2))],
                  ),
                ),
              ),
              Row(children: [
                for (var i = 0; i < n; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (i == w.elegida) return;
                        VibraSeda.tic();
                        w.onCambio(i);
                      },
                      child: Center(
                        child: Text(
                          w.opciones[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Color.lerp(kGrisSeda, w.tema.ink, (1 - (p - i).abs()).clamp(0.0, 1.0)),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Lexend',
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
            ]);
          },
        );
      }),
    );
  }
}

class _Dato extends StatelessWidget {
  final TemaCrear tema;
  final String texto;
  const _Dato({required this.tema, required this.texto});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          layoutBuilder: _arribaIzquierda,
          child: Text(texto, key: ValueKey(texto), style: TextStyle(color: tema.ink, fontSize: 12.5, fontWeight: FontWeight.w500)),
        ),
      );
}

class _Interruptor extends StatelessWidget {
  final TemaCrear tema;
  final String texto;
  final bool valor;
  final ValueChanged<bool> onCambio;
  const _Interruptor({required this.tema, required this.texto, required this.valor, required this.onCambio});

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          VibraSeda.tic();
          onCambio(!valor);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 0, 0),
          child: Row(children: [
            Expanded(child: Text(texto, style: const TextStyle(color: kTintaSeda, fontSize: 13.5, fontWeight: FontWeight.w500))),
            TweenAnimationBuilder<double>(
              tween: Tween(end: valor ? 1 : 0),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeInOutCubic,
              builder: (_, v, __) => Container(
                width: 44,
                height: 26,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Color.lerp(kLineaSeda, tema.accD, v), borderRadius: BorderRadius.circular(99)),
                child: Align(
                  alignment: Alignment(-1 + 2 * v, 0),
                  child: Container(width: 20, height: 20, decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: sombraSeda(0.8))),
                ),
              ),
            ),
          ]),
        ),
      );
}

class _Nivel extends StatelessWidget {
  final String texto;
  final Color color;
  final bool activo;
  final VoidCallback onTap;
  const _Nivel({required this.texto, required this.color, required this.activo, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () {
          VibraSeda.tic();
          onTap();
        },
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: activo ? 1 : 0),
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeInOutCubic,
          builder: (_, v, __) => Container(
            padding: const EdgeInsets.fromLTRB(8, 6, 11, 6),
            decoration: BoxDecoration(
              color: Color.lerp(kSuperficieSeda, color.withValues(alpha: 0.12), v),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: Color.lerp(kLineaSeda, color.withValues(alpha: 0.5), v)!),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: Color.lerp(kGrisClaroSeda, color, v), shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(texto, style: TextStyle(color: Color.lerp(kGrisSeda, kTintaSeda, v), fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

/// Una píldora que se pulsa (acciones del resultado y opciones de «tema a tema»).
class _Pildora extends StatelessWidget {
  final String texto;
  final IconData? icono;
  final VoidCallback? onTap;
  final bool oscura;
  final TemaCrear? tema;
  const _Pildora({required this.texto, this.icono, this.onTap, this.oscura = false, this.tema});

  @override
  Widget build(BuildContext context) {
    final fondo = oscura ? kTintaSeda : (tema?.soft ?? kSuperficieSeda);
    final tinta = oscura ? Colors.white : (tema?.ink ?? kTintaSeda);
    return Pulsable(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null && !oscura && tema == null ? 0.6 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: fondo,
            borderRadius: BorderRadius.circular(99),
            boxShadow: tema == null && !oscura ? sombraSeda(0.6) : null,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icono != null) ...[Icon(icono, size: 17, color: tinta), const SizedBox(width: 6)],
            Flexible(child: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: tinta, fontSize: 13.5, fontWeight: FontWeight.w600))),
          ]),
        ),
      ),
    );
  }
}

/// La cola: cada cosa con su estado (en cola, creándose, hecha, fallida) y una línea que las une.
class _ColaSeda extends StatelessWidget {
  final List<QueCrear> cola;
  final Map<QueCrear, _EnCola> estado;
  final Map<QueCrear, _Hecho> hechos;
  final Map<QueCrear, String> errores;
  final QueCrear? guardando;
  const _ColaSeda({required this.cola, required this.estado, required this.hechos, required this.errores, this.guardando});

  @override
  Widget build(BuildContext context) => SuperficieSeda(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(children: [
          for (var i = 0; i < cola.length; i++)
            _FilaCola(
              que: cola[i],
              estado: estado[cola[i]] ?? _EnCola.espera,
              detalle: switch (estado[cola[i]] ?? _EnCola.espera) {
                _EnCola.espera => 'En cola',
                _EnCola.creando => guardando == cola[i] ? 'Guardando…' : 'Creando…',
                _EnCola.hecho => hechos[cola[i]]?.linea ?? 'Hecho',
                _EnCola.fallo => errores[cola[i]] ?? 'No salió',
                _EnCola.cancelada => 'Cancelado',
              },
              ultima: i == cola.length - 1,
            ),
        ]),
      );
}

class _FilaCola extends StatelessWidget {
  final QueCrear que;
  final _EnCola estado;
  final String detalle;
  final bool ultima;
  const _FilaCola({required this.que, required this.estado, required this.detalle, required this.ultima});

  @override
  Widget build(BuildContext context) {
    final t = TemaCrear.de(que.h);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 30,
          child: Column(children: [
            _IndicadorCola(estado: estado, tema: t),
            if (!ultima)
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 2,
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  color: estado == _EnCola.hecho ? t.acc : kLineaSeda,
                ),
              ),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 3, bottom: ultima ? 0 : 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(que.titulo,
                  style: TextStyle(color: estado == _EnCola.espera ? kGrisSeda : kTintaSeda, fontSize: 15, fontWeight: estado == _EnCola.creando ? FontWeight.w700 : FontWeight.w600)),
              const SizedBox(height: 2),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                layoutBuilder: _arribaIzquierda,
                child: Text(detalle,
                    key: ValueKey(detalle),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: estado == _EnCola.fallo ? kAcentoProfundoSeda : kGrisSeda, fontSize: 12.5)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _IndicadorCola extends StatelessWidget {
  final _EnCola estado;
  final TemaCrear tema;
  const _IndicadorCola({required this.estado, required this.tema});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 26,
        height: 26,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          transitionBuilder: (w, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: w),
          child: switch (estado) {
            _EnCola.espera => Container(
                key: const ValueKey('e'),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kLineaSeda, width: 2)),
              ),
            _EnCola.creando => Stack(key: const ValueKey('c'), alignment: Alignment.center, children: [
                Container(decoration: BoxDecoration(color: tema.soft, shape: BoxShape.circle)),
                SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4, color: tema.accD)),
              ]),
            _EnCola.hecho => Container(
                key: const ValueKey('h'),
                decoration: BoxDecoration(color: tema.accD, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
              ),
            _EnCola.fallo => Container(
                key: const ValueKey('f'),
                decoration: const BoxDecoration(color: kAcentoSuaveSeda, shape: BoxShape.circle),
                child: const Icon(Icons.priority_high_rounded, size: 16, color: kAcentoProfundoSeda),
              ),
            _EnCola.cancelada => Container(
                key: const ValueKey('x'),
                decoration: BoxDecoration(shape: BoxShape.circle, color: kLineaSeda.withValues(alpha: 0.6)),
                child: const Icon(Icons.remove_rounded, size: 16, color: kGrisSeda),
              ),
          },
        ),
      );
}

/// La mascota celebrando, con un salto.
class _Celebra extends StatelessWidget {
  const _Celebra();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: sinMovimiento(context) ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: Curves.elasticOut,
          builder: (_, v, child) => Transform.scale(scale: 0.3 + 0.7 * v, child: child),
          child: Image.asset('assets/mascota/celebracion.png', width: 96, height: 96, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(width: 96, height: 96)),
        ),
      );
}

/// Para los AnimatedSwitcher de textos: lo que entra y lo que sale, arriba a la izquierda (por defecto
/// se centran y el título bailaba).
Widget _arribaIzquierda(Widget? actual, List<Widget> previos) => Stack(
      alignment: Alignment.topLeft,
      children: [...previos, ?actual],
    );
