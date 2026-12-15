/* ════════════════════════════════════════════════════════════════════════
   "Guardar en mazo", disponible desde cualquier sitio donde se vea una
   pregunta: durante el daily y su revisión, durante un simulacro y en el
   repaso de uno guardado.

   El popup es el mismo de la web (`src/components/simulacro/SaveToDeckButton.tsx`):
   una tarjeta flotante que enseña TODOS los mazos y, en cada uno, si la
   pregunta ya está dentro. Tocar un mazo la guarda; tocar uno donde ya está,
   la quita. Se puede guardar en varios sin cerrar, y el aviso de lo que ha
   pasado sale dentro del propio popup en vez de en un mensaje de abajo.

   Con el selector nuevo encendido (core/diseno/selector_mazos_nuevo.dart, hoy
   solo en la D · Seda), como la web desde el 28/11/2026: el último mazo en el
   que guardaste, arriba; la lista y lo sabido de cada pregunta salen de
   almacen_selector_mazos.dart en vez de pedirse en cada apertura; y en un
   simulacro se pregunta de una vez por todas sus preguntas ([lote]). Con
   [umbralBuscadorMazos] mazos o más, el botón «Nuevo mazo» es un campo para
   buscar o crear: filtra sin tildes ni mayúsculas y, si ningún mazo se llama
   así, ofrece crearlo con la pregunta dentro.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/diseno/selector_mazos_nuevo.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/saved_questions_provider.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/sticker/sticker.dart';
import 'almacen_selector_mazos.dart';
import 'deck_gradient.dart';

/// Abre el popup de mazos para [questionId].
///
/// [lote]: las demás preguntas de la pantalla (las de un simulacro). Con el
/// selector nuevo, la primera apertura pregunta por todas de una vez; sin él
/// no se usa.
///
/// [excluirMazo]: un mazo que no se ofrece (el que se está estudiando: desde
/// ahí se guarda en OTROS). Tampoco cuenta para decir si está guardada.
///
/// Devuelve true si, al cerrarlo, la pregunta está guardada en algún mazo —
/// así el botón que lo abrió puede quedarse marcado.
Future<bool> showSaveToDeckSheet(
  BuildContext context, {
  required String questionId,
  List<String>? lote,
  String? excluirMazo,
}) async {
  final nuevo = SelectorMazosNuevo.leer(context);
  final saved = await showDialog<bool>(
    context: context,
    barrierColor: kInk.withValues(alpha: 0.35),
    builder: (_) => _SaveToDeckDialog(questionId: questionId, nuevo: nuevo, lote: lote, excluirMazo: excluirMazo),
  );
  return saved ?? false;
}

class _SaveToDeckDialog extends StatefulWidget {
  final String questionId;

  /// El selector nuevo (ver [SelectorMazosNuevo]).
  final bool nuevo;
  final List<String>? lote;
  final String? excluirMazo;

  const _SaveToDeckDialog({required this.questionId, this.nuevo = false, this.lote, this.excluirMazo});

  @override
  State<_SaveToDeckDialog> createState() => _SaveToDeckDialogState();
}

class _SaveToDeckDialogState extends State<_SaveToDeckDialog> {
  List<Deck>? _decks;
  String? _error;

  /// deckId -> itemId de la pregunta dentro de ese mazo. Si no está la clave,
  /// la pregunta no está en ese mazo.
  Map<String, String> _membership = {};
  bool _checking = true;

  /// Mazos con una operación en curso, para que cada fila tenga su propio
  /// indicador sin bloquear el resto del popup.
  final Set<String> _pending = {};

  bool _showCreate = false;
  bool _creating = false;
  final TextEditingController _nameCtrl = TextEditingController();

  /// El buscador del selector nuevo (ver [_conBuscador]).
  final TextEditingController _buscarCtrl = TextEditingController();

  ({bool ok, String text})? _feedback;
  Timer? _feedbackTimer;

  ApiService get _api => context.read<ApiService>();

  bool get _savedAnywhere => _membership.isNotEmpty;

  /// Cuenta al resto de la app si la pregunta está guardada, para que el
  /// icono siga en verde aunque su widget se reconstruya (al pulsar
  /// "Comprobar", al pasar a la revisión final...).
  void _publishSaved() {
    context
        .read<SavedQuestionsProvider>()
        .setSaved(widget.questionId, _savedAnywhere);
  }

  AlmacenSelectorMazos get _almacen => AlmacenSelectorMazos.instancia;

  @override
  void initState() {
    super.initState();
    if (widget.nuevo && _almacen.listaAlDia(_api) && _almacen.pertenenciaConocida(_api, widget.questionId)) {
      // Ya se sabe todo: se pinta en el primer fotograma, sin esqueleto ni petición. El aviso al
      // resto de la app va después, que en mitad de la construcción no se puede.
      _rellenarDesdeAlmacen();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _publishSaved();
      });
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _feedbackTimer?.cancel();
    _nameCtrl.dispose();
    _buscarCtrl.dispose();
    super.dispose();
  }

  void _say(bool ok, String text) {
    _feedbackTimer?.cancel();
    setState(() => _feedback = (ok: ok, text: text));
    _feedbackTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _feedback = null);
    });
  }

  Future<void> _load() => widget.nuevo ? _cargarNuevo() : _cargarClasico();

  /// Con el selector nuevo: pide solo lo que falta (la lista, si no está o caducó; dónde está ESTA
  /// pregunta, si no se sabe ya) y lo pinta en el orden de último uso, fijo mientras esté abierto.
  Future<void> _cargarNuevo() async {
    final api = _api;
    final almacen = _almacen;
    final pregunta = widget.questionId;
    try {
      await Future.wait([
        if (!almacen.listaAlDia(api)) almacen.cargarMazos(api),
        if (!almacen.pertenenciaConocida(api, pregunta)) _cargarPertenencia(api),
      ]);
    } catch (_) {
      // Sin los endpoints nuevos, o con un fallo: como siempre, que también pinta la lista.
      if (mounted) await _cargarClasico();
      return;
    }
    if (!mounted) return;
    setState(_rellenarDesdeAlmacen);
    _publishSaved();
    _publicarLote();
  }

  /// En un simulacro, de golpe las de todo el lote. Si el lote falla, o esta pregunta cambió con
  /// él en vuelo (y por eso no se aplicó), se pregunta solo por ella.
  Future<void> _cargarPertenencia(ApiService api) async {
    final lote = widget.lote;
    if (lote != null && lote.length > 1) {
      try {
        await _almacen.cargarLote(api, [widget.questionId, ...lote]);
      } catch (_) {}
      if (_almacen.pertenenciaConocida(api, widget.questionId)) return;
    }
    await _almacen.cargarPertenencia(api, widget.questionId);
  }

  /// La lista y la pertenencia, tal como están en el almacén ahora. Se llama al abrir: luego la
  /// lista ya no se reordena.
  void _rellenarDesdeAlmacen() {
    final mazos = [
      for (final d in _almacen.ordenados() ?? const <Deck>[])
        if (d.id != widget.excluirMazo) d,
    ];
    final ofrecidos = mazos.map((d) => d.id).toSet();
    _ultimoNumeroDeMazos = mazos.length;
    _decks = mazos;
    _membership = {
      for (final e in _almacen.pertenenciaDe(widget.questionId).entries)
        if (ofrecidos.contains(e.key)) e.key: e.value,
    };
    _error = null;
    _checking = false;
  }

  /// Lo que trajo el lote marca ya el icono de cada pregunta, sin abrirla.
  void _publicarLote() {
    final lote = widget.lote;
    if (lote == null) return;
    final guardadas = context.read<SavedQuestionsProvider>();
    for (final p in lote) {
      if (p != widget.questionId && _almacen.pertenenciaConocida(_api, p)) {
        guardadas.setSaved(p, _almacen.pertenenciaDe(p).isNotEmpty);
      }
    }
  }

  /// Lo de siempre: los mazos en el orden de la galería y en cuáles está, pedidos en cada apertura.
  Future<void> _cargarClasico() async {
    try {
      // Una sola petición: los mazos Y en cuáles está ya la pregunta. Antes
      // eran dos pasos en serie, y el segundo recorría paginando los items de
      // todos los mazos: de ahí salían las dos esperas al abrir esto.
      final res = await _api.getDecksWithSaved(widget.questionId);
      if (!mounted) return;
      // El mazo automático de fallos no admite preguntas a mano (403 en el
      // backend), así que no se ofrece.
      final propios = res.decks.where((d) => !d.isAutoManaged && d.id != widget.excluirMazo).toList();

      // La pertenencia se acota a los mazos que SÍ se ofrecen. El backend
      // contesta por todos, y el automático de fallos se rellena solo: sin
      // este filtro, cualquier pregunta fallada salía marcada como guardada
      // en un mazo que ni siquiera está en la lista.
      final ofrecidos = propios.map((d) => d.id).toSet();
      _ultimoNumeroDeMazos = propios.length;

      setState(() {
        _decks = propios;
        _membership = {
          for (final e in res.membership.entries)
            if (ofrecidos.contains(e.key)) e.key: e.value,
        };
        _error = null;
        _checking = false;
      });
      _publishSaved();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar tus mazos.';
        _checking = false;
      });
    }
  }

  Future<void> _toggle(Deck deck) async {
    if (_pending.contains(deck.id)) return;
    setState(() => _pending.add(deck.id));

    final pregunta = widget.questionId;
    final itemId = _membership[deck.id];
    try {
      if (itemId != null) {
        var fila = itemId;
        // Con el selector nuevo, guardada sin saber su fila (el servidor no la dio): se busca
        // antes de quitarla, que sin ella se quedaría en el mazo aunque dijera «Quitada».
        if (fila.isEmpty && widget.nuevo) {
          fila = (await _api.getDeckMembership(pregunta))[deck.id] ?? '';
        }
        try {
          if (fila.isNotEmpty) await _api.removeDeckItem(deck.id, fila);
        } on ApiException catch (e) {
          // Ya no estaba (se quitó en otro sitio): para el usuario, quitada igual.
          if (!(widget.nuevo && e.statusCode == 404)) rethrow;
        }
        if (widget.nuevo) _almacen.apuntarQuitada(pregunta, deck.id);
        if (!mounted) return;
        setState(() => _membership.remove(deck.id));
        _publishSaved();
        _say(true, 'Quitada de "${deck.name}"');
      } else {
        // La propia respuesta trae el id de la fila creada: sin él no se
        // podría deshacer sin cerrar y volver a abrir, y antes costaba releer
        // el mazo entero para averiguarlo.
        final creados = await _api.addDeckItems(deck.id, [pregunta]);
        final nuevo = creados[pregunta];
        if (widget.nuevo) {
          _almacen.apuntarGuardada(pregunta, deck.id, nuevo);
          // Sube arriba en la PRÓXIMA apertura: con esta abierta no se mueve nada.
          _almacen.marcarUsado(deck.id);
        }
        if (!mounted) return;
        setState(() {
          if (nuevo != null) {
            _membership[deck.id] = nuevo;
          } else if (widget.nuevo) {
            _membership[deck.id] = '';
          }
        });
        _publishSaved();
        _say(true, 'Guardada en "${deck.name}"');
      }
    } catch (e) {
      if (!mounted) return;
      // Con el selector nuevo la lista puede venir de hace unos minutos: un 404 es que el mazo se
      // borró en otro sitio. Se dice así y sale de la lista.
      if (widget.nuevo && e is ApiException && e.statusCode == 404) {
        _almacen.quitarMazo(deck.id);
        setState(() {
          _decks = _decks?.where((d) => d.id != deck.id).toList();
          _membership.remove(deck.id);
        });
        _publishSaved();
        _say(false, '"${deck.name}" ya no existe');
        return;
      }
      _say(false, e is ApiException ? e.message : 'No se pudo actualizar.');
    } finally {
      if (mounted) setState(() => _pending.remove(deck.id));
    }
  }

  Future<void> _create() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 3) {
      _say(false, 'El nombre necesita al menos 3 letras.');
      return;
    }
    setState(() => _creating = true);
    if (widget.nuevo) return _crearNuevo(name);
    try {
      await _api.createDeck(name);
      final res = await _api.getDecksWithSaved(widget.questionId);
      if (!mounted) return;
      final propios = res.decks.where((d) => !d.isAutoManaged).toList();
      final creado = propios.where((d) => d.name == name).firstOrNull;
      setState(() {
        _decks = propios;
        _showCreate = false;
        _creating = false;
      });
      _nameCtrl.clear();
      if (creado != null) {
        // Recién creado: se guarda dentro directamente, que es a lo que venía.
        await _toggle(creado);
      } else {
        _say(true, 'Mazo "$name" creado');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      _say(false, e is ApiException ? e.message : 'No se pudo crear el mazo.');
    }
  }

  /// Con el selector nuevo, el mazo creado entra arriba sin volver a pedir la lista, y la pregunta
  /// se guarda dentro, que es a lo que venía.
  Future<void> _crearNuevo(String name) async {
    try {
      var creado = await _api.crearMazo(name);
      if (creado == null) {
        // La respuesta no trajo el mazo: se pide la lista y se busca por el nombre.
        _almacen.caducar();
        await _almacen.cargarMazos(_api);
        creado = _almacen.ordenados()?.where((d) => d.name == name).firstOrNull;
      } else {
        _almacen.anadirCreado(creado);
      }
      if (!mounted) return;
      final mazo = creado;
      _buscarCtrl.clear();
      FocusScope.of(context).unfocus();
      setState(() {
        if (mazo != null) _decks = [mazo, ...?_decks?.where((d) => d.id != mazo.id)];
        _showCreate = false;
        _creating = false;
      });
      _nameCtrl.clear();
      if (mazo != null) {
        await _toggle(mazo);
      } else {
        _say(true, 'Mazo "$name" creado');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      _say(false, e is ApiException ? e.message : 'No se pudo crear el mazo.');
    }
  }

  /// Crea un mazo con lo escrito en el buscador y guarda la pregunta dentro.
  Future<void> _crearDesdeBusqueda() async {
    final name = _buscarCtrl.text.trim();
    if (name.length < 3 || _creating) return;
    setState(() => _creating = true);
    await _crearNuevo(name);
  }

  /// Con el selector nuevo y muchos mazos, el botón «Nuevo mazo» se vuelve un campo para buscar o
  /// crear. Mientras cargan cuenta los de la última vez, para que el campo no aparezca de golpe; y
  /// si ya hay algo escrito, no se quita aunque un mazo desaparezca.
  /// Lo que mide la lista con todos los mazos (filas de 44 y huecos de 6, como [_DeckRow]).
  double get _altoListaCompleta {
    final n = _decks?.length ?? _ultimoNumeroDeMazos ?? 0;
    return n == 0 ? 0 : n * 44.0 + (n - 1) * 6.0;
  }

  bool get _conBuscador =>
      widget.nuevo &&
      (_buscarCtrl.text.isNotEmpty || (_decks?.length ?? _ultimoNumeroDeMazos ?? 0) >= umbralBuscadorMazos);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 40),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: kInk, width: 2),
          boxShadow: inkShadow(6),
        ),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'GUARDAR EN MAZO',
                    style: TextStyle(
                      color: kMuted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.4,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.pop(context, _savedAnywhere),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close_rounded,
                        size: 20, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_showCreate)
              _createForm()
            else if (_conBuscador)
              _buscador()
            else
              _createButton(),
            const SizedBox(height: 10),
            // Sin `AnimatedSize` aquí: dentro de este `Flexible` deja de
            // ajustarse al contenido y estira la tarjeta a toda la pantalla.
            // El esqueleto ya hace que el popup abra con su tamaño.
            Flexible(
              // Buscando, la tarjeta guarda el alto que tenía con todos los mazos: si se encogiera
              // con cada letra, se recolocaría en el centro y el campo saltaría bajo el dedo. Con el
              // teclado abierto manda el sitio que queda (el mínimo nunca pasa del máximo).
              child: _conBuscador
                  ? ConstrainedBox(
                      constraints: BoxConstraints(minHeight: _altoListaCompleta),
                      child: _deckList(),
                    )
                  : _deckList(),
            ),
            if (_feedback != null) ...[
              const SizedBox(height: 10),
              _feedbackBanner(_feedback!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _createButton() {
    return GestureDetector(
      onTap: () => setState(() => _showCreate = true),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: kHairline,
            width: 2,
            strokeAlign: BorderSide.strokeAlignInside,
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_rounded, size: 17, color: AppColors.textSecondary),
            SizedBox(width: 6),
            Text(
              'NUEVO MAZO',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _createForm() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kHairline, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'CREAR MAZO',
                  style: TextStyle(
                    color: kMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() {
                  _showCreate = false;
                  _nameCtrl.clear();
                }),
                child: const Icon(Icons.close_rounded,
                    size: 16, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: kHairline, width: 2),
                  ),
                  child: Center(
                    child: TextField(
                      controller: _nameCtrl,
                      autofocus: true,
                      inputFormatters: [
                        if (widget.nuevo) LengthLimitingTextInputFormatter(maxNombreMazo),
                      ],
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _create(),
                      style: const TextStyle(
                        color: kInk,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: 'Nombre del mazo...',
                        hintStyle: TextStyle(
                          color: AppColors.textLight,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _creating ? null : _create,
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: kInk, width: 2),
                  ),
                  child: _creating
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.2, color: Colors.white),
                        )
                      : const Icon(Icons.keyboard_return_rounded,
                          size: 17, color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// El campo de buscar o crear. Sin teclado al abrir: lo normal es tocar uno de los de arriba, y el
  /// teclado taparía media lista. Al guardar, lo escrito se queda, para guardar en varios seguidos.
  Widget _buscador() {
    final hayTexto = _buscarCtrl.text.isNotEmpty;
    return Container(
      height: 40,
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kHairline, width: 2),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: const ValueKey('buscar-mazo'),
              controller: _buscarCtrl,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              inputFormatters: [LengthLimitingTextInputFormatter(maxNombreMazo)],
              onChanged: (_) => setState(() {}),
              // Intro crea solo si no hay ningún mazo que se llame así: nunca guarda en uno sin tocarlo.
              onSubmitted: (_) {
                final decks = _decks ?? const <Deck>[];
                final texto = _buscarCtrl.text.trim();
                if (filtrarMazos(decks, texto).isEmpty && texto.length >= 3 && !hayMazoLlamado(decks, texto)) {
                  _crearDesdeBusqueda();
                }
              },
              style: const TextStyle(color: kInk, fontSize: 13.5, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'Busca o crea un mazo…',
                hintStyle: TextStyle(color: AppColors.textLight, fontSize: 13.5, fontWeight: FontWeight.w500),
              ),
            ),
          ),
          if (hayTexto)
            GestureDetector(
              onTap: () => setState(_buscarCtrl.clear),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Icon(Icons.cancel_rounded, size: 17, color: AppColors.textLight),
              ),
            )
          else
            const SizedBox(width: 10),
        ],
      ),
    );
  }

  /// La última fila al buscar algo que no existe: crearlo, con la pregunta dentro.
  Widget _filaCrear(String texto) {
    return GestureDetector(
      key: const ValueKey('crear-mazo'),
      onTap: _creating ? null : _crearDesdeBusqueda,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kHairline, width: 2),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 22,
              height: 22,
              child: Icon(Icons.add_rounded, size: 20, color: AppColors.primaryDark),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Crear «$texto»',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
            ),
            const SizedBox(width: 8),
            if (_creating)
              const SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
              )
            else
              const Text(
                'CREAR',
                style: TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _deckList() {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Text(
          _error!,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
      );
    }

    final decks = _decks;
    if (decks == null) {
      // Esqueleto con la forma de la lista, no un puntito girando: así el
      // popup abre ya con su tamaño en vez de salir como una pestaña y
      // estirarse de golpe cuando llegan los mazos. Se usan tantas filas como
      // mazos tenía la última vez, así que a partir de la segunda apertura ni
      // se mueve.
      return _DeckListSkeleton(filas: _ultimoNumeroDeMazos ?? 3);
    }

    if (decks.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18, horizontal: 6),
        child: Text(
          'Aún no tienes mazos propios. Crea el primero aquí arriba.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
      );
    }

    // Con el buscador, lo que coincide (en el mismo orden de último uso) y, si ningún mazo se llama
    // así, la fila de crearlo. Con una o dos letras solo se busca: un nombre necesita tres.
    final texto = _conBuscador ? _buscarCtrl.text.trim() : '';
    final visibles = filtrarMazos(decks, texto);
    final crear = texto.length >= 3 && !hayMazoLlamado(decks, texto);
    if (visibles.isEmpty && !crear) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
        child: Text(
          'Ningún mazo con «$texto».',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const BouncingScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: visibles.length + (crear ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (context, i) {
        if (i == visibles.length) return _filaCrear(texto);
        final deck = visibles[i];
        return _DeckRow(
          deck: deck,
          saved: _membership.containsKey(deck.id),
          // Mientras se comprueba, la fila no promete nada: enseñar "GUARDAR"
          // antes de saberlo haría creer que no está cuando quizá sí.
          checking: _checking,
          busy: _pending.contains(deck.id),
          onTap: () => _toggle(deck),
        );
      },
    );
  }

  Widget _feedbackBanner(({bool ok, String text}) f) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: f.ok ? const Color(0xFFEEF7EE) : const Color(0xFFFFF0EE),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            f.ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            size: 15,
            color: f.ok ? AppColors.successDark : AppColors.error,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              f.text,
              style: TextStyle(
                color: f.ok ? AppColors.successDark : AppColors.error,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cuántos mazos propios tenía el usuario la última vez que se abrió la hoja.
///
/// Solo sirve para dibujar el esqueleto de carga con el número de filas que
/// probablemente hagan falta: con esto, a partir de la segunda apertura el
/// popup ya no cambia de alto al llegar los datos. No es una caché de datos,
/// no se usa para pintar nada real.
int? _ultimoNumeroDeMazos;

/// La silueta de la lista mientras cargan los mazos.
///
/// Late despacio en vez de girar: un `CircularProgressIndicator` en una caja
/// de 26px hacía que el popup abriera diminuto y pegara un estirón.
class _DeckListSkeleton extends StatefulWidget {
  const _DeckListSkeleton({required this.filas});

  final int filas;

  @override
  State<_DeckListSkeleton> createState() => _DeckListSkeletonState();
}

class _DeckListSkeletonState extends State<_DeckListSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _latido = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _latido.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _latido,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_latido.value);
        return Column(
          children: [
            for (var i = 0; i < widget.filas; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              Opacity(
                // Las de abajo laten un pelín por detrás: da sensación de
                // lista que llega, no de bloque parpadeando entero.
                opacity: 0.45 + 0.25 * (i.isEven ? t : 1 - t),
                child: Container(
                  // Mismo alto que una fila real: 9 de padding arriba y abajo,
                  // 2 de borde y 22 de la muestra de color.
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: kHairline, width: 2),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: kHairline,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(
                            color: kHairline,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      Container(
                        width: 46,
                        height: 10,
                        decoration: BoxDecoration(
                          color: kHairline,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _DeckRow extends StatelessWidget {
  final Deck deck;
  final bool saved;
  final bool checking;
  final bool busy;
  final VoidCallback onTap;

  const _DeckRow({
    required this.deck,
    required this.saved,
    required this.checking,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: checking ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: saved ? const Color(0xFFEEF7EE) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: saved ? AppColors.success : kHairline,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            // La muestra de color de su portada: lo reconoces por lo mismo que
            // en la galería.
            DeckGradientSwatch(id: deck.bannerGradient ?? '', size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                deck.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: saved ? AppColors.successDark : kInk,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (busy || checking)
              const SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppColors.primary),
              )
            else ...[
              Text(
                saved ? 'QUITAR' : 'GUARDAR',
                style: TextStyle(
                  color: saved ? AppColors.successDark : AppColors.textSecondary,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(width: 5),
              Icon(
                saved
                    ? Icons.check_circle_rounded
                    : Icons.add_circle_outline_rounded,
                size: 17,
                color: saved ? AppColors.successDark : AppColors.textSecondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Botón de "guardar en mazo" para la cabecera de una pregunta.
///
/// No guarda estado propio: si la pregunta está en algún mazo lo dice
/// [SavedQuestionsProvider]. Cuando lo guardaba aquí dentro, la marca verde
/// se perdía en cuanto Flutter reconstruía el widget — al pulsar "Comprobar"
/// o al pasar a la revisión final del simulacro.
class SaveToDeckButton extends StatelessWidget {
  final String? questionId;

  /// Las demás preguntas de la pantalla (las de un simulacro): con el selector
  /// nuevo, la primera apertura pregunta por todas de una vez. Ver
  /// [showSaveToDeckSheet].
  final List<String>? lote;

  /// Un mazo que no se ofrece (el que se está estudiando). Ver
  /// [showSaveToDeckSheet].
  final String? excluirMazo;

  /// Color del icono, para que encaje con la cabecera donde se coloque.
  final Color color;
  final double size;

  const SaveToDeckButton({
    super.key,
    required this.questionId,
    this.lote,
    this.excluirMazo,
    this.color = AppColors.textSecondary,
    this.size = 22,
  });

  @override
  Widget build(BuildContext context) {
    final id = questionId;
    if (id == null || id.isEmpty) return const SizedBox.shrink();

    // Por pregunta, así que tampoco se arrastra a la siguiente.
    final saved = context.watch<SavedQuestionsProvider>().isSaved(id);

    return IconButton(
      onPressed: () => showSaveToDeckSheet(context, questionId: id, lote: lote, excluirMazo: excluirMazo),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      tooltip: excluirMazo == null ? 'Guardar en un mazo' : 'Guardar en otro mazo',
      icon: Icon(
        saved ? Icons.bookmark_added_rounded : Icons.bookmark_add_outlined,
        size: size,
        color: saved ? AppColors.successDark : color,
      ),
    );
  }
}
