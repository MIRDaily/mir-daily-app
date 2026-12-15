// Lo común de «Crear con IA» desde un documento (mapa y flashcards): elegir y leer el archivo EN EL
// DISPOSITIVO, «Qué parte usar», «Tema a tema» (índice del servidor), la carpeta, el reloj, la
// generación en streaming y «Cancelar». Cada pantalla pone sus opciones, su llamada y su guardado.
// Puerto de la parte compartida de CrearConIA.tsx y CrearFlashcardsIA.tsx.

import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/creditos_ia.dart';
import '../../../core/models/ia.dart';
import '../../../core/models/ia_crear.dart';
import '../../../core/services/carpetas.dart';
import '../../../core/services/creditos_ia_service.dart';
import '../../../core/services/ia_extraccion.dart';
import '../../../core/services/ia_service.dart';
import '../../../core/services/ia_stream.dart' show aplicarEvento;
import '../../../features/resumenes/resumenes_borrador.dart' show sha256Hex;
import '../../sticker/sticker.dart';
import '../destino_carpeta.dart';
import '../precio_ia.dart';
import 'kit_crear.dart';
import 'progreso_ia.dart';
import 'selector_parte.dart';

enum FaseCrear { elegir, leyendo, ajustes, generando, hecho }

/// Un documento ya leído, para pasarlo de una herramienta a otra sin volver a elegirlo.
class DocumentoLeido {
  final String nombre;
  final String hash;
  final Extraido extraido;
  final String titulo;
  final List<TemaIndice>? temasLibro;
  final Set<int> sel;
  const DocumentoLeido({required this.nombre, required this.hash, required this.extraido, required this.titulo, this.temasLibro, required this.sel});
}

abstract class CrearIaBase<T extends StatefulWidget> extends State<T> {
  IaArea get area;
  HerramientaIa get herramienta;
  DocumentoLeido? get inicial => null;

  FaseCrear fase = FaseCrear.elegir;
  EstadoCrearIa? estado;
  bool estadoListo = false;

  String? nombre;
  String? hash;
  Extraido? extraido;
  ({int hecho, int total})? progresoLectura;
  final TextEditingController tituloCtrl = TextEditingController();
  String _tituloAuto = '';

  Set<int> sel = {};
  bool selectorAbierto = false;
  String? filaAbierta;
  List<TemaIndice>? temasLibro;
  bool cargandoIndice = false;

  List<AsignaturaCatalogo>? arbol;
  Carpeta? carpetaElegida;

  String? error;
  String? info;

  int segundos = 0;
  Timer? _reloj;
  FaseIa faseIa = FaseIa.leyendo;
  List<LineaProvisional> lineas = [];
  List<TemaProgreso> progresoTemas = [];
  GeneracionIa? gen;
  bool cancelando = false;

  IaService get ia => context.read<IaService>();
  CreditosIa get creditos => context.read<CreditosIa>();

  @override
  void initState() {
    super.initState();
    final ini = inicial;
    if (ini != null) {
      nombre = ini.nombre;
      hash = ini.hash;
      extraido = ini.extraido;
      tituloCtrl.text = ini.titulo;
      _tituloAuto = ini.titulo;
      temasLibro = ini.temasLibro;
      sel = {...ini.sel};
      fase = FaseCrear.ajustes;
    }
    _cargarEstado();
    creditos.refrescar();
    _cargarArbol();
  }

  @override
  void dispose() {
    _reloj?.cancel();
    tituloCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarEstado() async {
    final e = await ia.estado(area);
    if (!mounted) return;
    setState(() {
      estadoListo = true;
      estado = e == null ? null : EstadoCrearIa.fromJson(e);
    });
  }

  Future<void> _cargarArbol() async {
    try {
      final a = await context.read<CarpetasApi>().arbol();
      if (mounted) setState(() => arbol = a);
    } catch (_) {
      // Sin catálogo no se ofrece carpeta: queda en «Sin clasificar».
    }
  }

  // ---- Documento -----------------------------------------------------------------------------------

  int get topeLectura {
    final e = estado;
    if (e == null) return 200000;
    final a = e.maxChars * 4;
    final b = e.maxCharsLibro ?? 0;
    return a > b ? a : b;
  }

  Future<void> elegirDocumento() async {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['pdf', 'docx', 'pptx']);
    if (files.isEmpty) return;
    final f = files.first;
    final bytes = await f.readAsBytes();
    if (bytes.isEmpty || !mounted) return;
    setState(() {
      nombre = f.name;
      hash = sha256Hex(bytes);
      extraido = null;
      error = null;
      progresoLectura = null;
      fase = FaseCrear.leyendo;
    });
    try {
      final x = await extraerDocumento(
        bytes: bytes,
        nombre: f.name,
        maxChars: topeLectura,
        onProgreso: (h, t) {
          if (mounted) setState(() => progresoLectura = (hecho: h, total: t));
        },
      );
      if (!mounted) return;
      final e = estado;
      final cabe = e == null || cabeEntero(x, e);
      setState(() {
        extraido = x;
        tituloCtrl.text = x.titulo;
        _tituloAuto = x.titulo;
        temasLibro = null;
        sel = cabe ? {for (var i = 0; i < x.secciones.length; i++) i} : <int>{};
        selectorAbierto = !cabe;
        filaAbierta = null;
        fase = FaseCrear.ajustes;
      });
    } on ExtractException catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.message;
        fase = FaseCrear.elegir;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        error = 'No se pudo leer el archivo.';
        fase = FaseCrear.elegir;
      });
    }
  }

  void cambiarDocumento() => setState(() {
        extraido = null;
        nombre = null;
        hash = null;
        temasLibro = null;
        error = null;
        info = null;
        fase = FaseCrear.elegir;
      });

  // ---- Índice, selección y tema a tema ------------------------------------------------------------

  // Cachés. Todo esto se lee varias veces en cada pintado, y con un documento largo es caro: la
  // sugerencia de carpeta compara cada línea del índice con los ~225 temas del catálogo (cientos de ms)
  // y el precio limpia el texto entero con varias regex. Sin caché, cada toque congelaba la pantalla
  // y las animaciones saltaban. Se rehace solo si cambia el documento, la selección (`sel` se sustituye
  // siempre por un conjunto nuevo, nunca se toca por dentro), los temas, el catálogo o el título.
  Extraido? _cDoc;
  List<TemaIndice>? _cTemas;
  Set<int>? _cSel;
  List<EntradaIndice> _cIndiceLocal = const [];
  List<EntradaIndice> _cIndice = const [];
  Seleccion? _cEleccion;
  EnvioLibro? _cEnvio;
  ({int caracteres, int llamadas})? _cCobro;

  void _alDia() {
    final x = extraido;
    final docCambia = !identical(_cDoc, x);
    final temasCambian = !identical(_cTemas, temasLibro);
    if (docCambia) _cIndiceLocal = x == null ? const [] : indiceLocal(x);
    if (docCambia || temasCambian) _cIndice = x == null ? const [] : (temasLibro != null ? entradasDeTemas(temasLibro!, x.secciones) : _cIndiceLocal);
    if (docCambia || temasCambian || !identical(_cSel, sel)) {
      _cEleccion = x == null ? null : resumenSeleccion(x.secciones, sel);
      _cEnvio = x != null && temasLibro != null ? temasParaEnviar(x.secciones, sel, temasLibro!) : null;
      _cCobro = null;
    }
    _cDoc = x;
    _cTemas = temasLibro;
    _cSel = sel;
  }

  List<EntradaIndice> get indiceLocalDoc {
    _alDia();
    return _cIndiceLocal;
  }

  List<EntradaIndice> get indice {
    _alDia();
    return _cIndice;
  }

  bool get porTemas => temasLibro != null;
  Seleccion? get eleccion {
    _alDia();
    return _cEleccion;
  }

  EnvioLibro? get envioLibro {
    _alDia();
    return _cEnvio;
  }

  /// Lo que el servidor procesa y cobra de lo marcado (caracteres saneados y llamadas), para el precio.
  ({int caracteres, int llamadas}) get caracteresCobro {
    _alDia();
    final env = _cEnvio;
    return _cCobro ??= env != null
        ? caracteresLibro(env.secciones, env.temas)
        : (caracteres: caracteresDocumento(_cEleccion?.elegidas ?? const []), llamadas: 1);
  }
  bool get todoElegido => extraido != null && sel.length == extraido!.secciones.length;

  int get caracteres => envioLibro?.caracteres ?? eleccion?.caracteres ?? 0;
  int get paginasElegidas {
    final x = extraido;
    if (x == null) return 0;
    final env = envioLibro;
    if (env != null) return resumenSeleccion(env.secciones, {for (var i = 0; i < env.secciones.length; i++) i}).paginas;
    return todoElegido ? x.paginas : (eleccion?.paginas ?? 0);
  }

  bool get documentoGrande {
    final x = extraido;
    final e = estado;
    return x != null && e != null && (x.caracteres > e.maxChars || x.paginas > e.maxPaginas);
  }

  /// Tema a tema se ofrece en un documento largo o con varios temas detectados (por marcadores o
  /// títulos; la lista de páginas de un PDF sin índice no cuenta como «varios temas»).
  bool get ofrecerLibro =>
      (estado?.libro ?? false) &&
      extraido != null &&
      (documentoGrande || indiceLocalDoc.where((e) => e.nivel == 1 && !e.key.startsWith('inicio') && !e.key.startsWith('p')).length >= 2);

  int get maxCharsUsado => porTemas ? (estado?.maxCharsLibro ?? estado?.maxChars ?? 0) : (estado?.maxChars ?? 0);
  int get maxPaginasUsado => porTemas ? (estado?.maxPaginasLibro ?? estado?.maxPaginas ?? 0) : (estado?.maxPaginas ?? 0);
  bool get nadaElegido => extraido != null && caracteres < 200;
  bool get excedeTexto => caracteres > maxCharsUsado;
  bool get excedePaginas => paginasElegidas > maxPaginasUsado;
  bool get excedeTemas => envioLibro != null && envioLibro!.temas.length > (estado?.maxTemas ?? 40);

  /// Lo que falta para poder generar (común); null si nada.
  String? get faltaComun {
    if (extraido == null) return null;
    if (nadaElegido) return 'Marca al menos una parte del documento.';
    if (excedeTexto || excedePaginas || excedeTemas) return 'Lo marcado es demasiado grande: desmarca alguna parte.';
    if (cargandoIndice) return 'Sacando el índice…';
    return null;
  }

  /// Marcar a mano: si el título no se ha tocado y queda un único tema entero, el título es el suyo.
  void elegir(Set<int> nuevo) {
    setState(() => sel = nuevo);
    final x = extraido;
    if (x == null || porTemas || tituloCtrl.text != _tituloAuto) return;
    final unico = indice.where((e) => e.nivel == 1 && estadoEntrada(e, nuevo) != EstadoEntrada.nada).toList();
    final propuesto = unico.length == 1 && estadoEntrada(unico.first, nuevo) == EstadoEntrada.todo && unico.first.hasta - unico.first.desde + 1 == nuevo.length
        ? unico.first.titulo
        : x.titulo;
    _tituloAuto = propuesto;
    tituloCtrl.text = propuesto;
  }

  Future<void> activarTemas() async {
    final x = extraido;
    if (x == null) return;
    setState(() {
      error = null;
      cargandoIndice = true;
    });
    try {
      final temas = await ia.indice(area, titulo: tituloCtrl.text.trim().isEmpty ? x.titulo : tituloCtrl.text.trim(), secciones: x.secciones, cobro: creditos.nuevaGeneracion(0).cobro);
      if (!mounted) return;
      if (temas.isEmpty) throw const IaException('La IA no encontró temas en este documento. Elige una parte a mano.');
      setState(() {
        temasLibro = temas;
        sel = {for (final t in temas) for (var i = t.desde; i <= t.hasta; i++) i};
        selectorAbierto = true;
        filaAbierta = null;
        if (tituloCtrl.text == _tituloAuto) {
          tituloCtrl.text = x.titulo;
          _tituloAuto = x.titulo;
        }
      });
    } catch (e) {
      if (mounted) setState(() => error = mensajeErrorIa(e, 'No se pudo sacar el índice'));
    } finally {
      if (mounted) setState(() => cargandoIndice = false);
      creditos.refrescar();
    }
  }

  void desactivarTemas() {
    final x = extraido;
    if (x == null) return;
    final e = estado;
    setState(() {
      temasLibro = null;
      sel = e == null || cabeEntero(x, e) ? {for (var i = 0; i < x.secciones.length; i++) i} : <int>{};
    });
  }

  String get resumenParte {
    final x = extraido;
    if (x == null) return '';
    final env = envioLibro;
    if (env != null) return '${fmtNum(env.temas.length)} de ${fmtNum(temasLibro?.length ?? 0)} temas · ${fmtNum(caracteres)} caracteres';
    if (todoElegido) return 'Todo el documento · ${fmtNum(caracteres)} caracteres';
    if (sel.isEmpty) return 'Nada marcado';
    return '${fmtNum(eleccion?.elegidas.length ?? 0)} de ${fmtNum(x.secciones.length)} ${x.unidad == 'diapositiva' ? 'diapositivas' : 'secciones'} · ${fmtNum(caracteres)} caracteres';
  }

  String get datosDocumento {
    final x = extraido;
    if (x == null) return '';
    final u = x.unidad == 'diapositiva' ? 'diapositiva' : 'página';
    return '${fmtNum(x.paginas)} $u${x.paginas == 1 ? '' : 's'} · ${fmtNum(x.caracteres)} caracteres${x.tablas > 0 ? ' · ${x.tablas} ${x.tablas == 1 ? 'tabla' : 'tablas'}' : ''}';
  }

  // ---- Carpeta -------------------------------------------------------------------------------------

  List<AsignaturaCatalogo>? _cArbol;
  String? _cTitulo;
  List<EntradaIndice>? _cIndiceSug;
  Sugerencia? _cSugerencia;

  Sugerencia? get sugerencia {
    final a = arbol;
    if (a == null || a.isEmpty || extraido == null) return null;
    final titulo = tituloCtrl.text.trim().isNotEmpty ? tituloCtrl.text.trim() : extraido!.titulo;
    final idx = indice;
    if (!identical(_cArbol, a) || _cTitulo != titulo || !identical(_cIndiceSug, idx)) {
      _cArbol = a;
      _cTitulo = titulo;
      _cIndiceSug = idx;
      _cSugerencia = sugerirCarpeta(a, textosDocumento(titulo, [idx.map((e) => e.titulo).toList()]));
    }
    return _cSugerencia;
  }

  Carpeta get carpeta => carpetaElegida ?? sugerencia?.carpeta ?? Carpeta.sinClasificar;
  String get origenCarpeta => carpetaElegida == null ? 'sugerencia' : 'usuario';

  /// La carpeta de cada cosa creada: tema a tema, cada una a su tema dentro de la asignatura elegida.
  Carpeta carpetaPara(String titulo, {required bool varias}) {
    final a = arbol;
    if (a == null || !varias) return carpeta;
    return carpetaDeParte(a, baseParaPartes(carpeta, sugerida: origenCarpeta == 'sugerencia'), titulo);
  }

  /// Archiva lo creado. Un fallo aquí no tumba nada: lo creado ya está (queda en «Sin clasificar»).
  Future<void> archivar(String tipo, List<({String id, String titulo})> hechos) async {
    if (arbol == null || hechos.isEmpty) return;
    final grupos = <String, ({Carpeta c, List<String> ids})>{};
    for (final h in hechos) {
      final c = carpetaPara(h.titulo, varias: hechos.length > 1);
      final k = '${c.subjectId}-${c.topicId}';
      grupos.putIfAbsent(k, () => (c: c, ids: <String>[])).ids.add(h.id);
    }
    final api = context.read<CarpetasApi>();
    for (final g in grupos.values) {
      if (g.c.subjectId == null) continue;
      try {
        await api.mover(tipo, g.ids, g.c, origen: origenCarpeta);
      } catch (_) {}
    }
  }

  // ---- Generación ----------------------------------------------------------------------------------

  /// Empieza una generación: su cobro, el reloj y la vista provisional a cero.
  GeneracionIa empezar(int? precio) {
    final g = creditos.nuevaGeneracion(precio);
    _reloj?.cancel();
    setState(() {
      gen = g;
      error = null;
      info = null;
      segundos = 0;
      faseIa = FaseIa.leyendo;
      lineas = [];
      progresoTemas = [];
      fase = FaseCrear.generando;
    });
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => segundos++);
    });
    return g;
  }

  void pararReloj() => _reloj?.cancel();

  /// Lo que llega por el streaming, solo mientras esta generación siga siendo la actual.
  void Function(EventoIa) alEvento(GeneracionIa g) => (ev) {
        if (ev is EventoReserva) g.anotar(ev);
        if (!mounted || !identical(gen, g)) return;
        setState(() {
          switch (ev) {
            case EventoFase(:final fase):
              faseIa = fase;
            case EventoRama() || EventoReinicio():
              lineas = aplicarEvento(lineas, ev);
            case EventoTemas(:final temas):
              progresoTemas = [for (final t in temas) TemaProgreso(t.titulo)];
            case EventoTema(:final i, :final estado):
              if (i >= 0 && i < progresoTemas.length) {
                progresoTemas = [
                  for (var k = 0; k < progresoTemas.length; k++)
                    k == i ? progresoTemas[k].con(switch (estado) { EstadoTema.empieza => 'empieza', EstadoTema.listo => 'listo', EstadoTema.fallo => 'fallo' }) : progresoTemas[k],
                ];
              }
            default:
              break;
          }
        });
      };

  /// La generación falló: de vuelta a los ajustes con el motivo.
  void fallo(GeneracionIa g, Object err, String porDefecto) {
    pararReloj();
    if (!mounted || !identical(gen, g)) return;
    setState(() {
      error = mensajeErrorIa(err, porDefecto);
      fase = FaseCrear.ajustes;
      gen = null;
    });
  }

  /// «Cancelar»: avisa al servidor ANTES de dar la generación por perdida (cuenta como cancelación del
  /// usuario y devuelve lo que toque) y vuelve a los ajustes. La respuesta, si llega, se descarta.
  Future<void> cancelar() async {
    final g = gen;
    if (g == null || cancelando) return;
    final c = creditos;
    final aviso = c.activo ? avisoAntesDeCancelar(g, c.saldo, c.tarifa) : null;
    if (aviso != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dctx) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: Text(aviso),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dctx, false), child: const Text('Seguir')),
            TextButton(onPressed: () => Navigator.pop(dctx, true), child: const Text('Cancelar')),
          ],
        ),
      );
      if (ok != true || !mounted || !identical(gen, g)) return;
    }
    setState(() => cancelando = true);
    PrevisionCancelacion? prevision;
    if (c.activo && g.cobro != null && g.usageId != null) {
      try {
        prevision = await c.api.cancelar(g.usageId!);
      } catch (_) {}
    }
    pararReloj();
    if (!mounted) return;
    setState(() {
      gen = null;
      cancelando = false;
      fase = FaseCrear.ajustes;
      error = null;
      info = g.cobro != null ? mensajeCancelacion(prevision, g) : 'Generación cancelada.';
    });
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) creditos.refrescar();
    });
  }

  // ---- Piezas de la pantalla -----------------------------------------------------------------------

  /// El marco: cabecera, cuerpo con scroll y pie. Durante la generación, atrás pregunta si cancelar.
  Widget marco({required String titulo, required String subtitulo, required List<Widget> cuerpo, Widget? pie}) {
    final enCurso = fase == FaseCrear.generando;
    return PopScope(
      canPop: !enCurso,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho && enCurso) cancelar();
      },
      child: Scaffold(
        backgroundColor: kFondoCrear,
        body: Column(children: [
          Material(
            color: Colors.transparent,
            child: SafeArea(
              bottom: false,
              child: CabeceraCrear(
                herramienta: herramienta,
                titulo: titulo,
                subtitulo: subtitulo,
                iconoVivo: enCurso,
                documento: fase == FaseCrear.ajustes && extraido != null && nombre != null ? (nombre: nombre!, datos: datosDocumento) : null,
                onCambiarDocumento: fase == FaseCrear.ajustes && inicial == null ? cambiarDocumento : null,
                onCerrar: enCurso ? null : () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
              if (error != null) AvisoError(error!),
              if (info != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(info!, style: const TextStyle(color: Color(0xFF5E7F5B), fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ...cuerpo,
            ]),
          ),
          ?pie,
        ]),
      ),
    );
  }

  /// La IA no está para esta cuenta (sin plan, apagada…) o aún no se sabe.
  Widget? noDisponible() {
    if (!estadoListo) return const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator(color: kInk)));
    if (estado != null) return null;
    final c = context.watch<CreditosIa>();
    final sinPlan = c.activo && c.saldo != null && !c.saldo!.puedeUsar;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 40, 12, 0),
      child: Text(
        sinPlan ? 'Necesitas un plan con IA para usar esta función.' : 'La IA no está disponible para tu cuenta de momento.',
        textAlign: TextAlign.center,
        style: const TextStyle(color: kMuted, fontSize: 14, height: 1.5),
      ),
    );
  }

  Widget bloqueElegir() {
    final t = TemaCrear.de(herramienta);
    final leyendo = fase == FaseCrear.leyendo;
    final e = estado;
    final p = progresoLectura;
    return EntraSuave(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GestureDetector(
          onTap: leyendo ? null : elegirDocumento,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: leyendo ? t.accD : const Color(0x4D7D8A96), width: 2),
            ),
            child: Column(children: [
              if (leyendo) _Respira(child: Icon(Icons.description_rounded, size: 42, color: t.accD)) else Icon(Icons.upload_file_rounded, size: 42, color: t.accD),
              const SizedBox(height: 10),
              Text(leyendo ? 'Leyendo ${nombre ?? ''}…' : 'Elige un archivo', textAlign: TextAlign.center, style: const TextStyle(color: kInk, fontSize: 15, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(
                leyendo
                    ? (p != null && p.total > 1 ? 'Página ${p.hecho} de ${p.total}' : 'Un momento…')
                    : 'PDF con texto, Word (.docx) o PowerPoint (.pptx)',
                textAlign: TextAlign.center,
                style: const TextStyle(color: kMuted, fontSize: 12.5),
              ),
              if (leyendo && p != null && p.total > 1) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(value: p.hecho / p.total, minHeight: 6, color: t.accD, backgroundColor: t.soft),
                ),
              ],
            ]),
          ),
        ),
        if (e != null) ...[
          const SizedBox(height: 14),
          Text(
            'Máximo ${fmtNum(e.maxChars)} caracteres de texto (unas ${(e.maxChars / 3000).round()} páginas de apuntes) y ${e.maxPaginas} páginas; '
            '${e.libro ? 'si es más largo, podrás hacerlo tema a tema o elegir una parte.' : 'si es más largo, podrás elegir una parte.'}',
            style: const TextStyle(color: kMuted, fontSize: 12, height: 1.4),
          ),
        ],
        const SizedBox(height: 8),
        const Text('El archivo se lee en tu móvil: solo viaja el texto.', style: TextStyle(color: kMuted, fontSize: 12)),
      ]),
    );
  }

  /// Avisos del documento, la pregunta del documento largo y el estado de «tema a tema».
  List<Widget> bloqueLibro() {
    final x = extraido!;
    final e = estado!;
    final t = TemaCrear.de(herramienta);
    return [
      for (final a in x.avisos)
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(a, style: const TextStyle(color: Color(0xFFB07A1E), fontSize: 12, fontWeight: FontWeight.w600))),
      if (ofrecerLibro && !porTemas && documentoGrande)
        EntraSuave(
          child: Container(
            margin: const EdgeInsets.only(bottom: 18),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(color: const Color(0xFFFFF6DC), borderRadius: BorderRadius.circular(16), border: Border.all(color: kInk, width: 2)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.auto_stories_rounded, color: Color(0xFFB07A1E), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Es largo: ${fmtNum(x.caracteres)} caracteres y en uno caben ${fmtNum(e.maxChars)}. ¿Cómo lo hacemos?',
                      style: const TextStyle(color: kInk, fontSize: 13, fontWeight: FontWeight.w700, height: 1.35)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    _BotonPildora(texto: cargandoIndice ? 'Sacando el índice…' : 'Tema a tema', oscuro: true, onTap: cargandoIndice ? null : activarTemas),
                    _BotonPildora(texto: 'Solo una parte', onTap: () => setState(() {
                      filaAbierta = null;
                      selectorAbierto = true;
                    })),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      if (ofrecerLibro && !porTemas && !documentoGrande)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: InkWell(
            onTap: cargandoIndice ? null : activarTemas,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                cargandoIndice ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: t.accD)) : Icon(Icons.library_books_rounded, size: 18, color: t.accD),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(cargandoIndice ? 'Sacando el índice…' : '¿Trae varios temas? Hacerlo tema a tema',
                      style: TextStyle(color: t.accD, fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ]),
            ),
          ),
        ),
      if (porTemas)
        EntraSuave(
          child: Container(
            margin: const EdgeInsets.only(bottom: 18),
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: t.acc, width: 2)),
            child: Row(children: [
              Icon(Icons.library_books_rounded, color: t.accD, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text('Tema a tema · ${fmtNum(temasLibro!.length)} temas encontrados', style: const TextStyle(color: kInk, fontSize: 13, fontWeight: FontWeight.w800))),
              TextButton(onPressed: desactivarTemas, style: TextButton.styleFrom(foregroundColor: kMuted), child: const Text('Quitar', style: TextStyle(fontWeight: FontWeight.w800, fontFamily: 'Lexend'))),
            ]),
          ),
        ),
    ];
  }

  Widget bloqueCarpeta(int n, {String? nota}) {
    final a = arbol;
    if (a == null || a.isEmpty) return const SizedBox.shrink();
    final s = sugerencia;
    return EntraSuave(
      retardoMs: 80,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TituloBloque(n: n, texto: 'Dónde se guarda'),
          DestinoCarpeta(arbol: a, valor: carpeta, sugerida: s?.carpeta, candidatas: s?.candidatas ?? const [], onChanged: (c) => setState(() => carpetaElegida = c)),
          if (nota != null) ...[
            const SizedBox(height: 6),
            Text(nota, style: const TextStyle(color: kMuted, fontSize: 11.5, height: 1.35)),
          ],
        ]),
      ),
    );
  }

  void alternarFila(String id) => setState(() {
        selectorAbierto = false;
        filaAbierta = filaAbierta == id ? null : id;
      });

  Widget filaQueParte({bool primera = true}) => FilaDetalle(
        herramienta: herramienta,
        icono: Icons.checklist_rounded,
        etiqueta: 'Qué parte usar',
        valor: resumenParte,
        abierta: selectorAbierto,
        onAlternar: () => setState(() {
          filaAbierta = null;
          selectorAbierto = !selectorAbierto;
        }),
        child: SelectorParte(
          secciones: extraido!.secciones,
          indice: indice,
          sel: sel,
          onChange: elegir,
          unidad: extraido!.unidad,
          herramienta: herramienta,
        ),
      );

  Widget filaTitulo({required String etiqueta, int max = 120}) => FilaDetalle(
        herramienta: herramienta,
        icono: Icons.edit_rounded,
        etiqueta: etiqueta,
        valor: tituloCtrl.text.trim().isEmpty ? 'Sin título' : tituloCtrl.text.trim(),
        abierta: filaAbierta == 'titulo',
        onAlternar: () => alternarFila('titulo'),
        child: TextField(
          controller: tituloCtrl,
          maxLength: max,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: kFondoCrear,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kBordeSuave, width: 2)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kBordeSuave, width: 2)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: TemaCrear.de(herramienta).acc, width: 2)),
          ),
          style: const TextStyle(color: kInk, fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
      );

  /// Los avisos de tamaño bajo los detalles.
  List<Widget> avisosTamano() => [
        if (nadaElegido) _avisoRojo('Marca al menos una parte del documento.'),
        if (excedeTexto) _avisoRojo('Lo marcado tiene ${fmtNum(caracteres)} caracteres: el máximo ${porTemas ? 'tema a tema' : 'de una vez'} es ${fmtNum(maxCharsUsado)}. Desmarca alguna parte.'),
        if (excedePaginas) _avisoRojo('Lo marcado tiene más de $maxPaginasUsado páginas. Desmarca alguna parte.'),
        if (excedeTemas) _avisoRojo('Como mucho ${estado?.maxTemas ?? 40} temas de una vez. Desmarca alguno.'),
      ];

  Widget _avisoRojo(String t) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(t, style: const TextStyle(color: kRojoCrear, fontSize: 12.5, fontWeight: FontWeight.w800)),
      );

  /// El precio, si hay créditos encendidos.
  Widget? lineaDePrecio(int? precio) {
    final c = context.watch<CreditosIa>();
    if (!c.activo || nadaElegido) return null;
    return PrecioIa(linea: lineaPrecio(precio, c.saldo));
  }

  bool suficiente(int? precio) {
    final c = context.read<CreditosIa>();
    return !c.activo || lineaPrecio(precio, c.saldo).suficiente;
  }

  /// La pantalla de generación con «Cancelar».
  List<Widget> bloqueGenerando({required List<FaseIa> fases, required int estimado, List<RamaProvisional>? arbolLibro}) => [
        ProgresoIa(
          herramienta: herramienta,
          fases: fases,
          fase: faseIa,
          lineas: lineas,
          segundos: segundos,
          estimado: estimado,
          arbol: arbolLibro,
          temas: progresoTemas.isEmpty ? null : progresoTemas,
          detalle: progresoTemas.isEmpty
              ? null
              : 'Temas: ${progresoTemas.where((p) => p.estado == 'listo').length} de ${progresoTemas.length} listos'
                  '${progresoTemas.any((p) => p.estado == 'fallo') ? ' · ${progresoTemas.where((p) => p.estado == 'fallo').length} no salieron' : ''}',
        ),
        const SizedBox(height: 10),
        Center(
          child: TextButton.icon(
            onPressed: cancelando ? null : cancelar,
            icon: const Icon(Icons.close_rounded, color: kMuted),
            label: Text(cancelando ? 'Cancelando…' : 'Cancelar', style: const TextStyle(color: kMuted, fontWeight: FontWeight.w800, fontFamily: 'Lexend')),
          ),
        ),
      ];
}

class _BotonPildora extends StatelessWidget {
  final String texto;
  final bool oscuro;
  final VoidCallback? onTap;
  const _BotonPildora({required this.texto, this.oscuro = false, this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.6 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: oscuro ? kInk : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: kInk, width: 2)),
            child: Text(texto, style: TextStyle(color: oscuro ? Colors.white : kInk, fontSize: 12.5, fontWeight: FontWeight.w800)),
          ),
        ),
      );
}

/// El icono del documento respira mientras se lee (animate-pulse).
class _Respira extends StatefulWidget {
  final Widget child;
  const _Respira({required this.child});
  @override
  State<_Respira> createState() => _RespiraState();
}

class _RespiraState extends State<_Respira> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: Tween(begin: 1.0, end: 0.45).animate(_c), child: widget.child);
}
