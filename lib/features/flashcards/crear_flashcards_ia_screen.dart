// «Nuevas flashcards» con IA desde un documento. Puerto de la web: src/components/flashcards/ia/CrearFlashcardsIA.tsx.
//
// Diferencia con la web (decidida con el usuario, 04/12/2026): en el móvil NO hay vista previa antes de
// guardar. Lo generado se guarda directamente en su grupo (nuevo, uno por tema o uno que ya existe) y al
// final un resumen ofrece «Revisar las dudosas»: solo las que la IA marcó, para quitarlas o corregirlas.
// Motivo: una vista previa en memoria se pierde si Android cierra la app en segundo plano.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/creditos_ia.dart';
import '../../core/models/ia.dart';
import '../../core/models/ia_crear.dart';
import '../../core/models/models.dart' show FlashDeck;
import '../../core/services/api_service.dart';
import '../../core/services/creditos_ia_service.dart';
import '../../core/services/ia_service.dart';
import '../../shared/ia/crear/crear_base.dart';
import '../../shared/ia/crear/escenas_crear.dart';
import '../../shared/ia/crear/kit_crear.dart';
import '../../shared/ia/crear/selector_parte.dart' show fmtNum;
import '../../shared/sticker/sticker.dart';
import 'flashcard_deck_screen.dart';
import 'widgets/flashcards_ui.dart' show kLevelColor;
import '../../core/models/flashcards.dart' show nombreNivel;

class CrearFlashcardsIaScreen extends StatefulWidget {
  /// Un documento ya leído (desde «Hacer también las flashcards» de un mapa).
  final DocumentoLeido? inicial;
  const CrearFlashcardsIaScreen({super.key, this.inicial});

  @override
  State<CrearFlashcardsIaScreen> createState() => _CrearFlashcardsIaScreenState();
}

/// Una tarjeta guardada que la IA marcó como dudosa.
class DudosaGuardada {
  final TarjetaIa tarjeta;
  final String deckId;
  final String grupo;
  final int itemId;
  final String flashcardId;
  const DudosaGuardada({required this.tarjeta, required this.deckId, required this.grupo, required this.itemId, required this.flashcardId});
}

typedef _Grupo = ({String id, String nombre, int creadas, int repetidas, int total});

class _CrearFlashcardsIaScreenState extends CrearIaBase<CrearFlashcardsIaScreen> {
  @override
  IaArea get area => IaArea.flashcards;
  @override
  HerramientaIa get herramienta => HerramientaIa.flashcards;
  @override
  DocumentoLeido? get inicial => widget.inicial;

  String densidad = 'normal';
  List<int> niveles = [1, 2, 3, 4];

  /// Dónde se guardan: nuevo | porTema | existente.
  String destino = 'nuevo';
  FlashDeck? existente;
  List<FlashDeck>? grupos;

  /// Lo generado (aún sin guardar del todo) y lo que ya se guardó, para reintentar sin duplicar.
  List<TarjetaIa>? pendientes;
  final Map<String, _Grupo> _hechos = {};
  final List<DudosaGuardada> dudosas = [];
  ({int hecho, int total})? progresoGuardado;
  bool guardando = false;

  @override
  void initState() {
    super.initState();
    if (widget.inicial?.temasLibro != null) destino = 'porTema';
    _cargarGrupos();
  }

  Future<void> _cargarGrupos() async {
    try {
      final g = await context.read<ApiService>().getFlashDecks();
      if (mounted) setState(() => grupos = g);
    } catch (_) {}
  }

  String get destinoEfectivo => destino == 'porTema' && !porTemas ? 'nuevo' : destino;

  int? get precio {
    if (extraido == null) return null;
    final tarifa = context.read<CreditosIa>().tarifa;
    final env = envioLibro;
    if (env != null) {
      final l = caracteresLibro(env.secciones, env.temas);
      return precioIa(tarifa, clave: claveFlashcards('documento'), caracteres: l.caracteres, llamadas: l.llamadas, densidad: densidad);
    }
    return precioIa(tarifa, clave: claveFlashcards('documento'), caracteres: caracteresDocumento(eleccion?.elegidas ?? const []), densidad: densidad);
  }

  int tarjetasCon(String d) {
    final n = niveles.isEmpty ? 1 : niveles.length;
    final env = envioLibro;
    if (env != null) return charsPorTema(env).fold(0, (s, c) => s + tarjetasAprox(c, d, n));
    return tarjetasAprox(caracteres, d, n);
  }

  String? get falta {
    if (extraido == null) return null;
    if (niveles.isEmpty) return 'Marca al menos un nivel de dificultad.';
    final f = faltaComun;
    if (f != null) return f;
    if (!suficiente(precio)) return 'No te llegan los créditos para esto.';
    if (destinoEfectivo == 'existente' && existente == null) return 'Elige el grupo donde guardarlas.';
    if (destinoEfectivo != 'existente' && tituloCtrl.text.trim().isEmpty) return 'Falta el nombre.';
    return null;
  }

  bool get puedeGenerar => extraido != null && falta == null;

  void _alternarNivel(int n) => setState(() => niveles = niveles.contains(n) ? (niveles.where((x) => x != n).toList()) : ([...niveles, n]..sort()));

  Future<void> generar() async {
    final x = extraido;
    if (x == null || !puedeGenerar) return;
    final env = envioLibro;
    final g = empezar(precio);
    final cuerpo = <String, dynamic>{
      'titulo': tituloCtrl.text.trim(),
      'niveles': niveles,
      'densidad': densidad,
      'paginas': paginasElegidas < 1 ? 1 : paginasElegidas,
      if (x.unidad == 'diapositiva') 'unidad': 'diapositiva',
      'secciones': (env?.secciones ?? eleccion?.elegidas ?? const <Seccion>[]).map((s) => s.toJson()).toList(),
      if (env != null) 'temas': [for (final t in env.temas) {'titulo': t.titulo, 'desde': t.desde, 'hasta': t.hasta}],
      ...?g.cobro?.toJson(),
    };
    try {
      final datos = await ia.post(IaArea.flashcards, cuerpo: cuerpo, onEvento: alEvento(g));
      if (!mounted || !identical(gen, g)) return;
      creditos.refrescar();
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
      _hechos.clear();
      dudosas.clear();
      pendientes = tarjetas;
      await _guardar();
    } catch (err) {
      creditos.refrescar();
      fallo(g, err, 'No se pudieron generar las flashcards');
    }
  }

  /// Crea un grupo; si el nombre ya existe, prueba «(2)», «(3)»…
  Future<String> _crearGrupo(ApiService api, String base) async {
    final nombre = nombreDeGrupo(base);
    for (var n = 1; n <= 6; n++) {
      final intento = n == 1 ? nombre : '${nombre.length > 74 ? nombre.substring(0, 74) : nombre} ($n)';
      try {
        return await api.crearGrupoFlash(intento);
      } on ApiException catch (e) {
        if (!e.message.toLowerCase().contains('ya existe') || n == 6) rethrow;
      }
    }
    throw const ApiException(500, 'No se pudo crear el grupo');
  }

  /// Guarda lo generado en su grupo (o grupos) y archiva los nuevos en su carpeta.
  Future<void> _guardar() async {
    final tarjetas = pendientes;
    if (tarjetas == null) return;
    final api = context.read<ApiService>();
    setState(() {
      guardando = true;
      error = null;
      progresoGuardado = (hecho: 0, total: tarjetas.length);
    });
    final d = destinoEfectivo;
    final lotes = <({String nombre, String? deckId, List<TarjetaIa> tarjetas})>[];
    if (d == 'existente') {
      lotes.add((nombre: existente!.name, deckId: existente!.id, tarjetas: tarjetas));
    } else if (d == 'porTema') {
      final m = <String, List<TarjetaIa>>{};
      for (final t in tarjetas) {
        m.putIfAbsent(t.grupo ?? t.tema, () => []).add(t);
      }
      m.forEach((k, v) => lotes.add((nombre: k, deckId: null, tarjetas: v)));
    } else {
      lotes.add((nombre: tituloCtrl.text.trim(), deckId: null, tarjetas: tarjetas));
    }
    final fuente = (nombre: nombre, unidad: extraido?.unidad == 'diapositiva' ? 'diapositiva' : 'pagina');
    var hecho = _hechos.values.fold<int>(0, (n, g) => n + g.total);
    try {
      final nuevos = <({String id, String titulo})>[];
      for (final l in lotes) {
        if (_hechos.containsKey(l.nombre)) continue; // ya guardado en un intento anterior
        final id = l.deckId ?? await _crearGrupo(api, l.nombre);
        if (l.deckId == null) nuevos.add((id: id, titulo: l.nombre));
        final base = hecho;
        final r = await api.guardarTarjetasBulk(
          id,
          paraGuardar(l.tarjetas, nombre: fuente.nombre, unidad: fuente.unidad),
          onProgreso: (h, _) {
            if (mounted) setState(() => progresoGuardado = (hecho: base + h, total: tarjetas.length));
          },
        );
        hecho += l.tarjetas.length;
        _hechos[l.nombre] = (id: id, nombre: l.deckId != null ? l.nombre : nombreDeGrupo(l.nombre), creadas: r.creadas, repetidas: r.repetidas, total: l.tarjetas.length);
        final porFrente = {for (final c in r.tarjetas) claveTarjeta(c.front): c};
        for (final t in l.tarjetas.where((t) => t.dudosa)) {
          final c = porFrente[claveTarjeta(t.pregunta)];
          final item = c == null ? null : int.tryParse(c.itemId);
          if (c != null && item != null) dudosas.add(DudosaGuardada(tarjeta: t, deckId: id, grupo: l.nombre, itemId: item, flashcardId: c.flashcardId));
        }
      }
      // Los grupos nuevos, a su carpeta (uno por tema: cada uno a su tema dentro de la asignatura).
      if (nuevos.isNotEmpty) await archivar('flashcards', nuevos);
      pararReloj();
      if (!mounted) return;
      setState(() {
        pendientes = null;
        guardando = false;
        gen = null;
        fase = FaseCrear.hecho;
      });
    } catch (e) {
      pararReloj();
      if (!mounted) return;
      setState(() {
        guardando = false;
        gen = null;
        fase = FaseCrear.ajustes;
        error = 'Las flashcards se generaron, pero no se pudieron guardar${e is ApiException ? ' (${e.message})' : ''}. Vuelve a intentarlo: no se cobra otra vez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nd = noDisponible();
    final titulo = switch (fase) {
      FaseCrear.generando => guardando ? 'Guardando tus flashcards…' : 'Creando tus flashcards…',
      FaseCrear.hecho => '¡Listo!',
      _ => 'Nuevas flashcards',
    };
    final subtitulo = fase == FaseCrear.generando || fase == FaseCrear.hecho ? (nombre ?? '') : 'De fácil a demencial, por temas: tú eliges cuántas.';
    if (nd != null) return marco(titulo: titulo, subtitulo: subtitulo, cuerpo: [nd]);
    return marco(
      titulo: titulo,
      subtitulo: subtitulo,
      cuerpo: switch (fase) {
        FaseCrear.elegir || FaseCrear.leyendo => [bloqueElegir()],
        FaseCrear.ajustes => _ajustes(),
        FaseCrear.generando => guardando
            ? [_Guardando(p: progresoGuardado)]
            : bloqueGenerando(fases: const [FaseIa.leyendo, FaseIa.tarjetas, FaseIa.ordenando], estimado: segundosAprox(caracteres, libro: porTemas).max),
        FaseCrear.hecho => _hecho(),
      },
      pie: switch (fase) {
        FaseCrear.ajustes when pendientes != null => _pieBoton(guardando ? 'Guardando…' : 'Volver a intentar guardar', Icons.save_rounded, guardando ? null : _guardar),
        FaseCrear.ajustes when extraido != null => PieCrear(
            herramienta: herramienta,
            precio: lineaDePrecio(precio),
            boton: porTemas ? 'Generar los temas' : 'Generar flashcards',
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
    final dens = (estado?.densidades ?? const ['pocas', 'normal', 'muchas']).where(kDensidadesFlash.containsKey).toList();
    final d = destinoEfectivo;
    return [
      ...bloqueLibro(),
      EntraSuave(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TituloBloque(n: 1, texto: '¿Cuántas tarjetas?', nota: nadaElegido ? null : '≈${fmtNum(tarjetasCon(densidad))} tarjetas'),
            Opciones(children: [
              for (var i = 0; i < dens.length; i++)
                OpcionAnimada(
                  herramienta: herramienta,
                  activa: densidad == dens[i],
                  onElegir: () => setState(() => densidad = dens[i]),
                  titulo: kDensidadesFlash[dens[i]]!.titulo,
                  descripcion: kDensidadesFlash[dens[i]]!.descripcion,
                  dato: '≈${fmtNum(tarjetasCon(dens[i]))}',
                  escena: (t) => EscenaMonton(n: const [2, 4, 6][i < 3 ? i : 1], t: t),
                ),
            ]),
            const SizedBox(height: 16),
            const Row(children: [
              Text('Dificultad', style: TextStyle(color: kInk, fontSize: 13, fontWeight: FontWeight.w900)),
              SizedBox(width: 8),
              Expanded(
                child: Text('Puedes marcar varias', textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: kMuted, fontSize: 11.5)),
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final n in estado?.niveles ?? const [1, 2, 3, 4])
                Tooltip(
                  message: kDescripcionNivel[n] ?? '',
                  child: PastillaCrear(
                    herramienta: herramienta,
                    texto: nombreNivel(n),
                    activa: niveles.contains(n),
                    punto: kLevelColor[n]?.color,
                    onTap: () => _alternarNivel(n),
                  ),
                ),
            ]),
            const SizedBox(height: 6),
            Text(
              niveles.isEmpty ? 'Marca al menos un nivel.' : 'Empezarás por las fáciles: cada nivel se abre al dominar el anterior.',
              style: TextStyle(color: niveles.isEmpty ? kRojoCrear : kMuted, fontSize: 11.5, fontWeight: niveles.isEmpty ? FontWeight.w800 : FontWeight.w500),
            ),
          ]),
        ),
      ),
      if (d != 'existente')
        bloqueCarpeta(2,
            nota: d == 'porTema' && carpeta.subjectId != null && carpeta.topicId == null ? 'Cada grupo irá a su tema dentro de la asignatura (o a «General» si no encaja).' : null),
      EntraSuave(
        retardoMs: 160,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TituloBloque(n: d != 'existente' && arbol != null && arbol!.isNotEmpty ? 3 : 2, texto: 'Detalles', nota: 'Toca para cambiar'),
          Detalles(children: [
            filaQueParte(),
            FilaDetalle(
              herramienta: herramienta,
              icono: Icons.inventory_2_rounded,
              etiqueta: 'Dónde guardarlas',
              valor: switch (d) {
                'porTema' => 'Un grupo por tema (${fmtNum(envioLibro?.temas.length ?? 0)})',
                'existente' => existente == null ? 'Elige un grupo' : 'En «${existente!.name}»',
                _ => 'En un grupo nuevo',
              },
              abierta: filaAbierta == 'destino',
              onAlternar: () => alternarFila('destino'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 6, children: [
                  PastillaCrear(herramienta: herramienta, texto: 'Grupo nuevo', activa: d == 'nuevo', onTap: () => setState(() => destino = 'nuevo')),
                  if (porTemas) PastillaCrear(herramienta: herramienta, texto: 'Uno por tema', activa: d == 'porTema', onTap: () => setState(() => destino = 'porTema')),
                  PastillaCrear(herramienta: herramienta, texto: 'Uno que ya tengo', activa: d == 'existente', onTap: () => setState(() => destino = 'existente')),
                ]),
                if (d == 'existente') ...[
                  const SizedBox(height: 10),
                  if (grupos == null)
                    const Text('Cargando tus grupos…', style: TextStyle(color: kMuted, fontSize: 12))
                  else if (grupos!.isEmpty)
                    const Text('Aún no tienes grupos de flashcards.', style: TextStyle(color: kMuted, fontSize: 12))
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView(shrinkWrap: true, children: [
                        for (final g in grupos!)
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setState(() => existente = g),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                              child: Row(children: [
                                Icon(existente?.id == g.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 18, color: existente?.id == g.id ? kInk : kMuted),
                                const SizedBox(width: 8),
                                Expanded(child: Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk, fontSize: 13, fontWeight: FontWeight.w700))),
                                Text('${g.totalCards} tarjetas', style: const TextStyle(color: kMuted, fontSize: 11.5)),
                              ]),
                            ),
                          ),
                      ]),
                    ),
                ],
              ]),
            ),
            if (d != 'existente') filaTitulo(etiqueta: d == 'porTema' ? 'Nombre del documento' : 'Nombre del grupo', max: 80),
          ]),
          ...avisosTamano(),
        ]),
      ),
    ];
  }

  Widget _pieBoton(String texto, IconData icono, VoidCallback? onTap) => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kInk, width: 2))),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        child: SafeArea(top: false, child: StickerButton(label: texto, icon: icono, color: TemaCrear.de(herramienta).boton, expand: true, onPressed: onTap)),
      );

  List<Widget> _hecho() {
    final hechos = _hechos.values.toList();
    final creadas = hechos.fold<int>(0, (n, g) => n + g.creadas);
    final repetidas = hechos.fold<int>(0, (n, g) => n + g.repetidas);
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
                  Text('$creadas ${creadas == 1 ? 'flashcard guardada' : 'flashcards guardadas'}', style: const TextStyle(color: kInk, fontSize: 17, fontWeight: FontWeight.w900)),
                  if (repetidas > 0)
                    Text('$repetidas ya ${repetidas == 1 ? 'estaba' : 'estaban'} en el grupo y no se ${repetidas == 1 ? 'ha' : 'han'} repetido.',
                        style: const TextStyle(color: kMuted, fontSize: 12.5)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            for (var i = 0; i < hechos.length; i++)
              EntraSuave(
                retardoMs: 120 + 60 * (i > 8 ? 8 : i),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _abrirGrupo(hechos[i], estudiar: false),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                    child: Row(children: [
                      Icon(Icons.style_rounded, size: 17, color: t.accD),
                      const SizedBox(width: 8),
                      Expanded(child: Text(hechos[i].nombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk, fontSize: 13.5, fontWeight: FontWeight.w800))),
                      Text('${hechos[i].creadas} nuevas', style: const TextStyle(color: kMuted, fontSize: 11.5)),
                      const Icon(Icons.chevron_right_rounded, color: kMuted, size: 20),
                    ]),
                  ),
                ),
              ),
            if (dudosas.isNotEmpty) ...[
              const SizedBox(height: 10),
              EntraSuave(
                retardoMs: 300,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  decoration: BoxDecoration(color: const Color(0xFFFFF6DC), borderRadius: BorderRadius.circular(14), border: Border.all(color: kInk, width: 2)),
                  child: Row(children: [
                    const Icon(Icons.help_outline_rounded, color: Color(0xFFB07A1E)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('${dudosas.length} ${dudosas.length == 1 ? 'dudosa' : 'dudosas'}: la IA no está segura de dónde sale el dato.',
                          style: const TextStyle(color: kInk, fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.3)),
                    ),
                    TextButton(onPressed: _revisar, style: TextButton.styleFrom(foregroundColor: t.accD), child: const Text('Revisar', style: TextStyle(fontWeight: FontWeight.w900, fontFamily: 'Lexend'))),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ),
    ];
  }

  Widget _pieHecho() {
    final hechos = _hechos.values.toList();
    return Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kInk, width: 2))),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (hechos.length == 1)
            StickerButton(label: 'Empezar a estudiar', icon: Icons.play_arrow_rounded, color: TemaCrear.de(herramienta).boton, expand: true, onPressed: () => _abrirGrupo(hechos.first, estudiar: true)),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Cerrar', style: TextStyle(color: kInk, fontWeight: FontWeight.w800, fontFamily: 'Lexend'))),
        ]),
      ),
    );
  }

  void _abrirGrupo(_Grupo g, {required bool estudiar}) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => FlashcardDeckScreen(deck: FlashDeck(id: g.id, name: g.nombre, totalCards: g.creadas), autoStudy: estudiar),
      ));

  Future<void> _revisar() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RevisarDudosasScreen(dudosas: dudosas)));
    if (mounted) setState(() {});
  }
}

class _Guardando extends StatelessWidget {
  final ({int hecho, int total})? p;
  const _Guardando({this.p});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 80),
        child: Column(children: [
          const CircularProgressIndicator(color: kInk),
          const SizedBox(height: 16),
          Text(p == null ? 'Guardando…' : 'Guardando ${fmtNum(p!.hecho)} de ${fmtNum(p!.total)}…', style: const TextStyle(color: kMuted, fontSize: 14, fontWeight: FontWeight.w700)),
        ]),
      );
}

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

// ---- Revisar las dudosas ------------------------------------------------------------------------------

/// Solo las tarjetas que la IA marcó como dudosas: con el trozo del documento de donde dice que salen,
/// para quitarlas, corregirlas o darlas por buenas. Ya están guardadas: cada acción va al servidor.
class RevisarDudosasScreen extends StatefulWidget {
  final List<DudosaGuardada> dudosas;
  const RevisarDudosasScreen({super.key, required this.dudosas});

  @override
  State<RevisarDudosasScreen> createState() => _RevisarDudosasScreenState();
}

class _RevisarDudosasScreenState extends State<RevisarDudosasScreen> {
  final Set<int> _ocupadas = {};

  ApiService get _api => context.read<ApiService>();

  void _quitarDeLista(DudosaGuardada d) => setState(() => widget.dudosas.remove(d));

  Future<void> _borrar(DudosaGuardada d) async {
    setState(() => _ocupadas.add(d.itemId));
    try {
      await _api.deleteFlashcard(deckId: d.deckId, itemId: d.itemId);
      _quitarDeLista(d);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo quitar la tarjeta'), behavior: SnackBarBehavior.floating));
    } finally {
      if (mounted) setState(() => _ocupadas.remove(d.itemId));
    }
  }

  Future<void> _editar(DudosaGuardada d) async {
    final p = TextEditingController(text: d.tarjeta.pregunta);
    final r = TextEditingController(text: d.tarjeta.respuesta);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Corregir la tarjeta'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: p, maxLines: null, decoration: const InputDecoration(labelText: 'Pregunta', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          TextField(controller: r, maxLines: null, decoration: const InputDecoration(labelText: 'Respuesta', border: OutlineInputBorder())),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(dctx, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (p.text.trim().isEmpty || r.text.trim().isEmpty) return;
    setState(() => _ocupadas.add(d.itemId));
    try {
      await _api.updateFlashcard(flashcardId: d.flashcardId, front: p.text, back: r.text);
      _quitarDeLista(d);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tarjeta corregida'), behavior: SnackBarBehavior.floating));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo guardar el cambio'), behavior: SnackBarBehavior.floating));
    } finally {
      if (mounted) setState(() => _ocupadas.remove(d.itemId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TemaCrear.de(HerramientaIa.flashcards);
    final lista = widget.dudosas;
    return Scaffold(
      backgroundColor: kFondoCrear,
      appBar: AppBar(backgroundColor: kFondoCrear, surfaceTintColor: Colors.transparent, title: const Text('Revisar las dudosas', style: TextStyle(color: kInk, fontWeight: FontWeight.w900))),
      body: lista.isEmpty
          ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('Todo revisado.', style: TextStyle(color: kMuted, fontSize: 15, fontWeight: FontWeight.w700))))
          : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
              const Text('Ya están guardadas. Quita las que no te sirvan o corrígelas; las que estén bien, dalas por buenas.',
                  style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.4)),
              const SizedBox(height: 14),
              for (final d in List.of(lista))
                AnimatedSize(
                  key: ValueKey(d.itemId),
                  duration: const Duration(milliseconds: 250),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kInk, width: 2), boxShadow: inkShadow(3)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Container(width: 10, height: 10, decoration: BoxDecoration(color: kLevelColor[d.tarjeta.nivel]?.color ?? kMuted, shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Expanded(child: Text('${d.tarjeta.tema} · ${nombreNivel(d.tarjeta.nivel)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.ink, fontSize: 11.5, fontWeight: FontWeight.w800))),
                        Text(d.grupo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kMuted, fontSize: 11)),
                      ]),
                      const SizedBox(height: 8),
                      Text(d.tarjeta.pregunta, style: const TextStyle(color: kInk, fontSize: 14, fontWeight: FontWeight.w800, height: 1.35)),
                      const SizedBox(height: 4),
                      Text(d.tarjeta.respuesta, style: const TextStyle(color: kInk, fontSize: 13.5, height: 1.35)),
                      if (d.tarjeta.ia?.fragmento != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(10)),
                          child: Text(
                            '${d.tarjeta.ia!.pagina != null ? 'Pág. ${d.tarjeta.ia!.pagina} · ' : d.tarjeta.ia!.diapositiva != null ? 'Diap. ${d.tarjeta.ia!.diapositiva} · ' : ''}«${d.tarjeta.ia!.fragmento}»',
                            style: TextStyle(color: t.ink, fontSize: 12, height: 1.35, fontStyle: FontStyle.italic),
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Wrap(alignment: WrapAlignment.end, children: [
                        if (_ocupadas.contains(d.itemId))
                          const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: kInk)))
                        else ...[
                          TextButton(onPressed: () => _borrar(d), style: TextButton.styleFrom(foregroundColor: kRojoCrear), child: const Text('Quitar', style: TextStyle(fontWeight: FontWeight.w800, fontFamily: 'Lexend'))),
                          TextButton(onPressed: () => _editar(d), style: TextButton.styleFrom(foregroundColor: t.accD), child: const Text('Corregir', style: TextStyle(fontWeight: FontWeight.w800, fontFamily: 'Lexend'))),
                          TextButton(onPressed: () => _quitarDeLista(d), style: TextButton.styleFrom(foregroundColor: kInk), child: const Text('Está bien', style: TextStyle(fontWeight: FontWeight.w800, fontFamily: 'Lexend'))),
                        ],
                      ]),
                    ]),
                  ),
                ),
            ]),
    );
  }
}
