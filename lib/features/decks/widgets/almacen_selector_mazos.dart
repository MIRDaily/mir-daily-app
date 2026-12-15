/* ════════════════════════════════════════════════════════════════════════
   Lo que el selector nuevo de «guardar en un mazo» tiene en memoria
   (core/diseno/selector_mazos_nuevo.dart; hoy solo en la D · Seda).

   Es el puerto de deckPickerStore.ts, savedQuestionsStore.ts y
   membershipBatch.ts de la web (28/11/2026), compartido por todos los
   selectores de la app: el del daily, el del simulacro y los de sus
   resultados.

   · La lista de mazos se pide UNA vez y vale 10 minutos para todas las
     preguntas. Si varios la piden a la vez, comparten la petición. Se usa
     GET /api/studio/decks (la de la galería) y no el /decks/selector ligero
     de la web porque esta trae el color de cada mazo, que la app pinta en
     cada fila, y su fecha de último guardado, que es lo que ordena.
   · De cada pregunta solo se pide en qué mazos está (GET /decks/membership),
     y lo que llega vale 10 minutos: volver a abrir una pregunta ya vista no
     pide nada.
   · En un simulacro, la primera apertura pregunta por todas sus preguntas de
     una vez (POST /decks/membership/batch): las demás aperturas no piden
     nada.

   Se vuelve a pedir todo a los 10 minutos, al entrar o salir de Mazos (donde
   se crean, borran y renombran mazos y se quitan preguntas: decks_screen y
   deck_detail_screen llaman a [caducar]), si un guardado da 404 y al cambiar
   de cuenta, que además lo vacía.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/models/models.dart';
import '../../../core/services/api_service.dart';

/// Cuándo se usó [mazo] por última vez: su último guardado o, si nunca se guardó nada, su
/// creación (así uno recién creado sale arriba la primera vez que vas a llenarlo). Si [local] trae
/// algo más reciente (lo guardado desde aquí, que el servidor aún no ha devuelto), vale eso.
DateTime? ultimoUsoDe(Deck mazo, [DateTime? local]) {
  final servidor = mazo.lastSavedAt ?? mazo.createdAt;
  if (local == null) return servidor;
  if (servidor == null) return local;
  return local.isAfter(servidor) ? local : servidor;
}

/// El orden del selector, el mismo que el del servidor (`utils/selectorMazos.js` del backend): el
/// usado más recientemente primero; a igualdad, el orden en que venían (el de la galería); lo que no
/// tiene fecha, al final.
List<Deck> ordenarPorUltimoUso(List<Deck> mazos, {Map<String, DateTime> usoLocal = const {}}) {
  int ms(Deck d) => ultimoUsoDe(d, usoLocal[d.id])?.millisecondsSinceEpoch ?? 0;
  final conIndice = [for (var i = 0; i < mazos.length; i++) (i: i, d: mazos[i], ms: ms(mazos[i]))];
  // `sort` de Dart no es estable: el índice desempata.
  conIndice.sort((a, b) => b.ms != a.ms ? b.ms.compareTo(a.ms) : a.i.compareTo(b.i));
  return [for (final e in conIndice) e.d];
}

final RegExp _idNumerico = RegExp(r'^\d+$');

/// Desde cuántos mazos el selector nuevo cambia el botón «Nuevo mazo» por un campo para buscar o
/// crear. Con menos, buscar sobra (el que quieres ya está a la vista) y el campo solo ocupa sitio.
const int umbralBuscadorMazos = 8;

/// Tope del nombre que se escribe en el selector nuevo (al buscar o al crear). El backend no pone
/// ninguno; este es el de la app, para que no se cuele un nombre que no cabe en ninguna fila.
const int maxNombreMazo = 60;

/// Para buscar un mazo por su nombre: minúsculas, sin tildes y con los espacios juntos. Es una
/// comparación de texto, no un patrón: escriba lo que escriba, no hay nada que interpretar.
String normalizarNombreMazo(String s) {
  const de = 'áàäâéèëêíìïîóòöôúùüûñç';
  const a = 'aaaaeeeeiiiioooouuuunc';
  final b = StringBuffer();
  for (final c in s.toLowerCase().trim().split('')) {
    final i = de.indexOf(c);
    b.write(i < 0 ? c : a[i]);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ');
}

/// Los de [mazos] cuyo nombre contiene [texto] (sin tildes ni mayúsculas), en el mismo orden (el de
/// último uso). Con el texto vacío, todos.
List<Deck> filtrarMazos(List<Deck> mazos, String texto) {
  final q = normalizarNombreMazo(texto);
  if (q.isEmpty) return mazos;
  return [for (final d in mazos) if (normalizarNombreMazo(d.name).contains(q)) d];
}

/// Si ya hay un mazo que se llama [nombre] (sin tildes ni mayúsculas): entonces no se ofrece
/// crearlo, que sería un duplicado casi seguro.
bool hayMazoLlamado(List<Deck> mazos, String nombre) {
  final q = normalizarNombreMazo(nombre);
  return mazos.any((d) => normalizarNombreMazo(d.name) == q);
}

class AlmacenSelectorMazos {
  AlmacenSelectorMazos._();

  /// El de la app: uno para todos los selectores.
  static final AlmacenSelectorMazos instancia = AlmacenSelectorMazos._();

  /// Lo que dura la lista, y lo que vale lo sabido de una pregunta.
  static const Duration vigencia = Duration(minutes: 10);

  /// El reloj (los tests lo adelantan).
  @visibleForTesting
  DateTime Function() ahora = DateTime.now;

  // ── La cuenta ────────────────────────────────────────────────────────────

  String? _cuenta;

  /// Si la sesión es de otra cuenta, lo que hay era de la anterior: se vacía.
  void _comprobarCuenta(ApiService api) {
    final cuenta = api.session?.userId;
    if (cuenta == _cuenta) return;
    _cuenta = cuenta;
    _vaciar();
  }

  // ── La lista de mazos ────────────────────────────────────────────────────

  List<Deck>? _mazos;
  DateTime? _cargadaEn;
  Future<List<Deck>>? _enVuelo;

  /// Sube con cada caducidad: una respuesta que llega después ya no vale.
  int _generacion = 0;

  /// Mazo -> cuándo se guardó en él desde aquí. Sube el mazo en la PRÓXIMA apertura.
  final Map<String, DateTime> _usoLocal = {};

  /// Si hay lista y tiene menos de [vigencia].
  bool listaAlDia(ApiService api) {
    _comprobarCuenta(api);
    final en = _cargadaEn;
    return _mazos != null && en != null && ahora().difference(en) < vigencia;
  }

  /// La lista, ya ordenada por último uso. Null si no se ha pedido nunca (o se vació).
  ///
  /// Quien la pinta se queda con ESTA copia mientras está abierto: lo guardado después no la
  /// reordena, para que el siguiente toque no caiga en otro mazo.
  List<Deck>? ordenados() {
    final mazos = _mazos;
    return mazos == null ? null : ordenarPorUltimoUso(mazos, usoLocal: _usoLocal);
  }

  /// Pide la lista si no está al día (una sola petición aunque la pidan varios a la vez). Sin el
  /// mazo de fallos, que no admite preguntas a mano (403).
  Future<void> cargarMazos(ApiService api) {
    if (listaAlDia(api)) return Future.value();
    final enVuelo = _enVuelo;
    if (enVuelo != null) return enVuelo;
    final gen = _generacion;
    late final Future<List<Deck>> peticion;
    peticion = api.getDecks().then((lista) {
      final propios = lista.where((d) => !d.isAutoManaged).toList();
      if (gen == _generacion) {
        _mazos = propios;
        _cargadaEn = ahora();
      }
      return propios;
    }).whenComplete(() {
      if (identical(_enVuelo, peticion)) _enVuelo = null;
    });
    _enVuelo = peticion;
    return peticion;
  }

  /// Se acaba de guardar en [deckId]: sube en la próxima apertura (no en la que está abierta).
  void marcarUsado(String deckId) => _usoLocal[deckId] = ahora();

  /// Un mazo creado desde el selector entra arriba sin volver a pedir la lista. Si la lista aún no
  /// estaba, ya vendrá al pedirla.
  void anadirCreado(Deck mazo) {
    final mazos = _mazos;
    if (mazos == null || mazo.isAutoManaged || mazos.any((d) => d.id == mazo.id)) return;
    mazos.insert(0, mazo);
    _usoLocal[mazo.id] = mazo.createdAt ?? ahora();
  }

  /// El mazo ya no existe (un guardado dio 404): fuera de la lista, y la próxima apertura la pide.
  void quitarMazo(String deckId) {
    _mazos?.removeWhere((d) => d.id == deckId);
    for (final p in _pertenencia.values) {
      p.remove(deckId);
    }
    caducar();
  }

  // ── En qué mazos está cada pregunta ──────────────────────────────────────

  /// Pregunta -> (mazo -> id de la fila dentro del mazo). Un id vacío: está, pero no se sabe la
  /// fila (se pide al ir a quitarla).
  final Map<String, Map<String, String>> _pertenencia = {};

  /// Pregunta -> cuándo llegó del servidor la respuesta entera.
  final Map<String, DateTime> _confirmadaEn = {};

  /// Pregunta -> nº de cambios. Un lote en vuelo lo apunta al salir y, si al volver ha cambiado
  /// (se guardó o quitó mientras tanto), no pisa esa pregunta con lo que trae, que ya es viejo.
  final Map<String, int> _version = {};

  /// Sube al vaciarlo todo (cambio de cuenta): lo que estuviera en vuelo ya no vale.
  int _generacionPertenencia = 0;

  /// Pregunta -> el lote en vuelo que la trae.
  final Map<String, Future<void>> _lotesEnVuelo = {};

  String _huella(String pregunta) => '$_generacionPertenencia:${_version[pregunta] ?? 0}';

  void _cambio(String pregunta) => _version[pregunta] = (_version[pregunta] ?? 0) + 1;

  void _fijar(String pregunta, Map<String, String> mazos) {
    _pertenencia[pregunta] = Map.of(mazos);
    _confirmadaEn[pregunta] = ahora();
    _cambio(pregunta);
  }

  /// Si se sabe, por el servidor y hace menos de [vigencia], en qué mazos está. Lo guardado o
  /// quitado después desde aquí ya está apuntado encima, así que sigue siendo cierto.
  bool pertenenciaConocida(ApiService api, String pregunta) {
    _comprobarCuenta(api);
    final en = _confirmadaEn[pregunta];
    return en != null && ahora().difference(en) < vigencia;
  }

  /// Lo sabido de [pregunta] (vacío si no se sabe nada).
  Map<String, String> pertenenciaDe(String pregunta) => Map.unmodifiable(_pertenencia[pregunta] ?? const {});

  /// Pregunta al servidor en qué mazos está [pregunta], y lo da por sabido.
  Future<void> cargarPertenencia(ApiService api, String pregunta) async {
    _comprobarCuenta(api);
    final huella = _huella(pregunta);
    final mazos = await api.getDeckMembership(pregunta);
    if (_huella(pregunta) == huella) _fijar(pregunta, mazos);
  }

  /// Se asegura de que se sabe en qué mazos está cada una de [preguntas]: pide en lote las que no
  /// se saben (troceando por encima de [ApiService.maxPreguntasPorLote]) y espera a los lotes en
  /// vuelo que ya traen otras. Si falla, lanza: quien llama puede preguntar por una sola.
  Future<void> cargarLote(ApiService api, List<String> preguntas) async {
    _comprobarCuenta(api);
    // Un id que no es un número tumbaría el lote entero (400): esas van solas.
    final pendientes = preguntas.toSet().where((p) => _idNumerico.hasMatch(p) && !pertenenciaConocida(api, p));
    final esperar = <Future<void>>{};
    final pedir = <String>[];
    for (final p in pendientes) {
      final enVuelo = _lotesEnVuelo[p];
      if (enVuelo != null) {
        esperar.add(enVuelo);
      } else {
        pedir.add(p);
      }
    }
    for (var i = 0; i < pedir.length; i += ApiService.maxPreguntasPorLote) {
      final trozo = pedir.sublist(i, math.min(i + ApiService.maxPreguntasPorLote, pedir.length));
      final huellas = {for (final p in trozo) p: _huella(p)};
      late final Future<void> lote;
      lote = api.getDeckMembershipBatch(trozo).then((r) {
        for (final p in trozo) {
          // Las que no están en ningún mazo no vienen: se saben vacías.
          if (_huella(p) == huellas[p]) _fijar(p, r[p] ?? const {});
        }
      }).whenComplete(() {
        for (final p in trozo) {
          if (identical(_lotesEnVuelo[p], lote)) _lotesEnVuelo.remove(p);
        }
      });
      for (final p in trozo) {
        _lotesEnVuelo[p] = lote;
      }
      esperar.add(lote);
    }
    await Future.wait(esperar);
  }

  /// [pregunta] se acaba de guardar en [deckId] ([itemId] puede faltar si el servidor no lo dio).
  void apuntarGuardada(String pregunta, String deckId, String? itemId) {
    (_pertenencia[pregunta] ??= {})[deckId] = itemId ?? '';
    _cambio(pregunta);
  }

  /// [pregunta] se acaba de quitar de [deckId].
  void apuntarQuitada(String pregunta, String deckId) {
    _pertenencia[pregunta]?.remove(deckId);
    _cambio(pregunta);
  }

  // ── Caducar y vaciar ─────────────────────────────────────────────────────

  /// La próxima apertura vuelve a pedir la lista y la pertenencia. Lo que hay se sigue usando
  /// mientras tanto. Lo llaman Mazos y el detalle de un mazo al entrar y al salir.
  void caducar() {
    _generacion++;
    _enVuelo = null;
    _cargadaEn = null;
    _confirmadaEn.clear();
  }

  void _vaciar() {
    caducar();
    _mazos = null;
    _usoLocal.clear();
    _generacionPertenencia++;
    _pertenencia.clear();
    _lotesEnVuelo.clear();
  }

  /// Como recién arrancada la app (para los tests).
  @visibleForTesting
  void reiniciar() {
    _cuenta = null;
    _vaciar();
    _version.clear();
    ahora = DateTime.now;
  }
}
