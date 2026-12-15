import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../core/config/app_config.dart';
import 'catalogo_musica.dart';
import 'ruido.dart';

/// Dónde está cada pista en el móvil, y la descarga de las que faltan.
///
/// No hace nada hasta que se le pide: al arrancar la app no toca el disco ni
/// la red. Las descargas van de una en una, la primera pista del álbum antes
/// que el resto, para que suene en cuanto llega en vez de esperar al álbum
/// entero. Lo descargado vive en el directorio de soporte de la app (el
/// sistema no lo borra por su cuenta) y se puede borrar desde la pantalla.
class AlmacenMusica extends ChangeNotifier {
  AlmacenMusica({
    http.Client? cliente,
    Future<Directory> Function()? directorio,
    String? baseUrl,
  })  : _cliente = cliente,
        _directorio = directorio ?? getApplicationSupportDirectory,
        _baseUrl = baseUrl ?? AppConfig.musicaBaseUrl;

  http.Client? _cliente;
  final Future<Directory> Function() _directorio;
  final String _baseUrl;

  Directory? _raiz;

  /// Ficheros que se sabe que están completos en disco (ruta del catálogo).
  final Set<String> _enDisco = {};

  /// Álbumes cuyo disco ya se ha mirado: hasta entonces su estado no se sabe.
  final Set<String> _comprobados = {};

  final List<_Tarea> _cola = [];
  _Tarea? _enCurso;
  int _recibidosEnCurso = 0;
  bool _trabajando = false;

  /// Sube con cada «borrar todo»: la descarga que estuviera a medias lo ve y
  /// se abandona.
  int _generacion = 0;

  final Map<String, String> _errores = {};
  final Map<String, Completer<bool>> _primeraLista = {};
  final Map<TipoRuido, Future<String?>> _generando = {};

  DateTime _ultimoAviso = DateTime.fromMillisecondsSinceEpoch(0);

  Future<Directory> _carpeta() async {
    final r = _raiz;
    if (r != null) return r;
    final base = await _directorio();
    final dir = Directory('${base.path}${Platform.pathSeparator}musica');
    await dir.create(recursive: true);
    return _raiz = dir;
  }

  Future<File> _fichero(String relativo) async {
    final dir = await _carpeta();
    final partes = relativo.split('/');
    return File([dir.path, ...partes].join(Platform.pathSeparator));
  }

  // ---- Consultas -----------------------------------------------------------

  /// Mira en disco qué pistas de [album] están ya. Barato: un `stat` por pista.
  Future<void> comprobar(AlbumMusica album) async {
    if (await _comprobar(album)) notifyListeners();
  }

  /// Como [comprobar] para varios, con un solo aviso al final.
  Future<void> comprobarTodo(Iterable<AlbumMusica> albumes) async {
    var cambio = false;
    for (final a in albumes) {
      cambio = await _comprobar(a) || cambio;
    }
    if (cambio) notifyListeners();
  }

  Future<bool> _comprobar(AlbumMusica album) async {
    // Siempre asíncrono, aunque el álbum no tenga nada que mirar: quien lo
    // llame desde un `initState` no puede recibir el aviso en pleno build.
    await Future<void>.value();
    var cambio = !_comprobados.contains(album.id);
    for (final p in album.pistas) {
      final archivo = p.archivo;
      if (archivo == null) continue;
      final existe = await (await _fichero(archivo)).exists();
      if (existe != _enDisco.contains(archivo)) {
        cambio = true;
        existe ? _enDisco.add(archivo) : _enDisco.remove(archivo);
      }
    }
    _comprobados.add(album.id);
    return cambio;
  }

  /// Ruta local de una pista que no viene en la APK, o `null` si aún no está.
  ///
  /// El ruido se genera aquí si hace falta: es rápido y no necesita red.
  Future<String?> rutaLocal(PistaMusica p) async {
    final archivo = p.archivo;
    if (archivo != null) {
      final f = await _fichero(archivo);
      if (await f.exists()) {
        if (_enDisco.add(archivo)) notifyListeners();
        return f.path;
      }
      if (_enDisco.remove(archivo)) notifyListeners();
      return null;
    }
    final ruido = p.ruido;
    if (ruido != null) return _generando[ruido] ??= _generarRuido(ruido);
    return null;
  }

  Future<String?> _generarRuido(TipoRuido tipo) async {
    try {
      final f = await _fichero(archivoRuido(tipo));
      if (await f.exists()) return f.path;
      final bytes = await Isolate.run(() => generarRuidoWav(tipo));
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.part');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(f.path);
      return f.path;
    } catch (e) {
      debugPrint('AlmacenMusica: no se pudo generar el ruido ($e)');
      return null;
    } finally {
      // Lo siguiente vuelve a mirar el disco; si falló, lo reintenta.
      _generando.remove(tipo);
    }
  }

  EstadoAlbum estado(AlbumMusica album) {
    if (!album.tienePistas) return const EstadoAlbum(FaseAlbum.proximamente);
    if (album.vieneDeSerie) return const EstadoAlbum(FaseAlbum.lista);

    final remotas = album.pistas.where((p) => p.esRemota).toList();
    final listas = remotas.where((p) => _enDisco.contains(p.archivo)).length;
    final descargando = _enCurso?.album == album.id ||
        _cola.any((t) => t.album == album.id);

    if (descargando) {
      final total = album.bytesRemotos;
      var hecho = remotas
          .where((p) => _enDisco.contains(p.archivo))
          .fold<int>(0, (s, p) => s + p.bytes);
      if (_enCurso?.album == album.id) hecho += _recibidosEnCurso;
      return EstadoAlbum(
        FaseAlbum.descargando,
        progreso: total > 0 ? (hecho / total).clamp(0.0, 1.0) : 0,
        algunaLista: listas > 0,
      );
    }
    final error = _errores[album.id];
    if (error != null) {
      return EstadoAlbum(FaseAlbum.error, error: error, algunaLista: listas > 0);
    }
    if (!_comprobados.contains(album.id)) {
      return EstadoAlbum(FaseAlbum.sinComprobar, algunaLista: listas > 0);
    }
    if (listas == remotas.length) return const EstadoAlbum(FaseAlbum.lista);
    if (listas > 0) {
      return const EstadoAlbum(FaseAlbum.parcial, algunaLista: true);
    }
    return const EstadoAlbum(FaseAlbum.sinDescargar);
  }

  /// Lo que ocupa la música en el móvil, en bytes.
  Future<int> bytesEnDisco() async {
    final dir = await _carpeta();
    var total = 0;
    try {
      await for (final e in dir.list(recursive: true)) {
        if (e is File) total += await e.length();
      }
    } catch (_) {}
    return total;
  }

  // ---- Descargas -----------------------------------------------------------

  /// Pide las pistas que le faltan a [album]. Se completa con `true` en cuanto
  /// la primera está en disco (ya se puede poner), y el resto sigue bajando.
  /// Con `false` si ha fallado antes de tener ninguna.
  Future<bool> descargar(AlbumMusica album) async {
    await comprobar(album);
    final faltan = album.pistas
        .where((p) => p.esRemota && !_enDisco.contains(p.archivo))
        .toList();
    if (faltan.isEmpty) return album.tienePistas;

    _errores.remove(album.id);
    final yaHay = album.pistas.any((p) => p.esRemota && _enDisco.contains(p.archivo));

    // Lo último que se pide va primero: es lo que el usuario está esperando.
    _cola.removeWhere((t) => t.album == album.id);
    final nuevas = [
      for (final p in faltan)
        if (_enCurso?.pista.archivo != p.archivo) _Tarea(album.id, p),
    ];
    _cola.insertAll(0, nuevas);

    final listo = yaHay
        ? (Completer<bool>()..complete(true))
        : (_primeraLista[album.id] ??= Completer<bool>());
    notifyListeners();
    unawaited(_trabajar());
    return listo.future;
  }

  Future<void> _trabajar() async {
    if (_trabajando) return;
    _trabajando = true;
    try {
      while (_cola.isNotEmpty) {
        final tarea = _cola.removeAt(0);
        final generacion = _generacion;
        _enCurso = tarea;
        _recibidosEnCurso = 0;
        notifyListeners();
        try {
          await _bajar(tarea, generacion);
          if (generacion != _generacion) continue;
          _enDisco.add(tarea.pista.archivo!);
          _primeraLista.remove(tarea.album)?.complete(true);
        } catch (e) {
          if (generacion != _generacion) continue;
          debugPrint('AlmacenMusica: falló ${tarea.pista.archivo} ($e)');
          _errores[tarea.album] = e is _ErrorDescarga
              ? e.mensaje
              : 'Sin conexión. Toca para reintentar.';
          // Lo que quedaba de ese álbum, fuera: se reintenta a mano.
          _cola.removeWhere((t) => t.album == tarea.album);
          _primeraLista.remove(tarea.album)?.complete(false);
        } finally {
          _enCurso = null;
          _recibidosEnCurso = 0;
          notifyListeners();
        }
      }
    } finally {
      _trabajando = false;
    }
  }

  Future<void> _bajar(_Tarea tarea, int generacion) async {
    final pista = tarea.pista;
    final destino = await _fichero(pista.archivo!);
    await destino.parent.create(recursive: true);
    final parcial = File('${destino.path}.part');

    final cliente = _cliente ??= http.Client();
    final uri = Uri.parse('$_baseUrl${Uri.encodeFull(pista.archivo!)}');
    final resp = await cliente
        .send(http.Request('GET', uri))
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) {
      throw _ErrorDescarga(resp.statusCode == 404
          ? 'Este álbum aún no está en el servidor.'
          : 'El servidor no responde. Toca para reintentar.');
    }

    final sink = parcial.openWrite();
    var recibidos = 0;
    try {
      await for (final trozo in resp.stream.timeout(const Duration(seconds: 30))) {
        if (generacion != _generacion) break;
        sink.add(trozo);
        recibidos += trozo.length;
        _recibidosEnCurso = recibidos;
        final ahora = DateTime.now();
        if (ahora.difference(_ultimoAviso) > const Duration(milliseconds: 120)) {
          _ultimoAviso = ahora;
          notifyListeners();
        }
      }
    } finally {
      await sink.close();
    }

    if (generacion != _generacion) {
      await _borrarSiExiste(parcial);
      return;
    }
    if (pista.bytes > 0 && recibidos != pista.bytes) {
      await _borrarSiExiste(parcial);
      throw const _ErrorDescarga('La descarga se cortó. Toca para reintentar.');
    }
    if (await destino.exists()) await destino.delete();
    await parcial.rename(destino.path);
  }

  /// Borra toda la música descargada y generada. Lo que estuviera bajando se
  /// abandona.
  Future<void> borrarDescargas() async {
    _generacion++;
    _cola.clear();
    for (final c in _primeraLista.values) {
      if (!c.isCompleted) c.complete(false);
    }
    _primeraLista.clear();
    _errores.clear();
    _enDisco.clear();
    try {
      final dir = await _carpeta();
      if (await dir.exists()) await dir.delete(recursive: true);
      _raiz = null;
    } catch (e) {
      debugPrint('AlmacenMusica: no se pudo borrar ($e)');
    }
    notifyListeners();
  }

  static Future<void> _borrarSiExiste(File f) async {
    try {
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  @override
  void dispose() {
    _generacion++;
    _cliente?.close();
    super.dispose();
  }
}

enum FaseAlbum {
  /// Aún no tiene temas en el catálogo.
  proximamente,

  /// No se ha mirado el disco todavía.
  sinComprobar,
  sinDescargar,
  descargando,

  /// Alguna pista está y otras no (una descarga interrumpida).
  parcial,
  lista,
  error,
}

@immutable
class EstadoAlbum {
  const EstadoAlbum(
    this.fase, {
    this.progreso = 0,
    this.error,
    this.algunaLista = false,
  });

  final FaseAlbum fase;

  /// 0..1 mientras descarga.
  final double progreso;
  final String? error;

  /// Si ya hay al menos una pista en disco (se puede poner aunque baje el
  /// resto).
  final bool algunaLista;

  bool get sePuedePoner =>
      fase == FaseAlbum.lista || fase == FaseAlbum.parcial || algunaLista;
}

class _Tarea {
  _Tarea(this.album, this.pista);
  final String album;
  final PistaMusica pista;
}

class _ErrorDescarga implements Exception {
  const _ErrorDescarga(this.mensaje);
  final String mensaje;
}
