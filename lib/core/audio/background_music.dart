import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../features/musica/almacen_musica.dart';
import '../../features/musica/catalogo_musica.dart';
import '../providers/settings_provider.dart';

/// Música de fondo mientras se navega por la app.
///
/// Suena el álbum que el usuario pone en el tocadiscos de Perfil > Música
/// (`features/musica/`); de fábrica, el que diga el catálogo en uso (ver
/// [CatalogoMusica]). En esta rama solo la variante Seda tiene tocadiscos: las
/// demás pasan [kSoloLaDeSiempre] y suenan con `main.mp3`, como siempre.
///
/// Cómo suena:
///  - Entra con un fundido de [_fundidoEntrada] al empezar cada pista y se
///    va con uno de [_fundidoSalida] antes de acabar, así que ni aparece ni
///    desaparece de golpe.
///  - Las pistas de un álbum van seguidas, con un respiro entre ellas (cada
///    álbum dice cuánto). Las de un álbum que se baraja (el de Seda), en un
///    orden nuevo en cada entrada y en cada vuelta al álbum.
///    Al acabar el álbum descansa [_descansoMin]-[_descansoMax] segundos y
///    vuelve a empezar: sonando sin pausa cansa.
///  - Los ruidos son la excepción: una pista en bucle, sin pausas.
///  - Se calla en los modos interactivos (ver [SilencesBackgroundMusic]) y en
///    segundo plano, y vuelve al salir de ellos.
///  - Una pista remota que aún no está en el móvil se salta; si no hay
///    ninguna del álbum, suena la de siempre hasta que llegue.
///
/// El volumen, el álbum y el silencio los manda el usuario desde Perfil.
class BackgroundMusic extends ChangeNotifier with WidgetsBindingObserver {
  /// [audio] a `false` deja toda la lógica en pie pero no crea reproductor.
  /// Lo usan los tests: sin plugin nativo, construir un `AudioPlayer` lanza un
  /// error asíncrono que no se puede capturar desde aquí. Lo que se prueba son
  /// las decisiones (cuándo callar y cuándo volver), no que suene.
  ///
  /// [catalogo] son los discos que se pueden poner y el de fábrica; si cambia
  /// (en la APK de variantes, al pasar de una a otra con la pastilla), lo que
  /// suena cambia con él. Sin él, el catálogo entero de siempre.
  ///
  /// [azar] es para los tests (una semilla fija) del álbum que se baraja.
  BackgroundMusic(
    this._settings, {
    bool audio = true,
    AlmacenMusica? almacen,
    ValueListenable<CatalogoMusica>? catalogo,
    math.Random? azar,
  })  : _audioActivado = audio,
        _almacen = almacen,
        _catalogo = catalogo,
        _azar = azar ?? math.Random(),
        _albumId = _settings.musicAlbum {
    _albumPuesto = album.id;
    _ordenar();
  }

  final SettingsProvider _settings;
  final bool _audioActivado;
  final ValueListenable<CatalogoMusica>? _catalogo;
  final math.Random _azar;

  /// Los discos que se pueden poner ahora mismo.
  CatalogoMusica get catalogo => _catalogo?.value ?? kCatalogoDeSiempre;

  /// De dónde salen las pistas descargadas y los ruidos. Sin él (tests), solo
  /// suenan las que vienen en la APK.
  final AlmacenMusica? _almacen;

  /// Álbum elegido en ajustes (`null` = el de fábrica del catálogo).
  String? _albumId;

  /// El álbum que resultó la última vez de juntar [_albumId] con el catálogo.
  /// Si al cambiar uno u otro sale otro distinto, se cambia de disco.
  late String _albumPuesto;

  /// Lugar, dentro de [_orden], de la pista que toca (o que está sonando).
  int _indice = 0;

  /// En qué orden suenan las pistas de [album]: lugar → índice en `pistas`.
  /// Seguidas, salvo en un álbum que se baraja.
  List<int> _orden = const [];

  /// Lo que está sonando de verdad. Puede no ser [_albumId]: si del elegido no
  /// hay nada en el móvil todavía, suena la de siempre.
  AlbumMusica? _albumSonando;
  int _indiceSonando = 0;

  PlayerState _estadoPlayer = PlayerState.stopped;
  bool _enDescanso = false;

  final ValueNotifier<double> _progreso = ValueNotifier(0);

  static const Duration _fundidoEntrada = Duration(seconds: 3);
  static const Duration _fundidoSalida = Duration(seconds: 5);

  /// Fundido corto al entrar o salir de un modo interactivo: ahí la música
  /// tiene que quitarse de en medio rápido, pero sin dar un corte.
  static const Duration _fundidoCorte = Duration(milliseconds: 1200);

  static const int _descansoMin = 30;
  static const int _descansoMax = 60;

  /// Cada cuánto se recalcula el volumen mientras hay un fundido en curso.
  static const Duration _pasoFundido = Duration(milliseconds: 80);

  /// Techo absoluto del volumen, por encima del ajuste del usuario.
  ///
  /// Es música de fondo: tiene que quedar por debajo del umbral en el que uno
  /// deja de leer para escucharla. El deslizador del usuario se aplica SOBRE
  /// este techo, así que su 100% sigue siendo discreto. Al 35% de fábrica la
  /// amplitud real es 0,0875 — unos 12 dB por debajo de lo que sonaba antes.
  static const double _techo = 0.25;

  /// Recorrido del fundido en decibelios.
  ///
  /// A 45 dB, el arranque del fundido es inaudible y el final es el volumen
  /// completo, con el cambio repartido de forma pareja al oído.
  static const double _rangoDb = 45;

  AudioPlayer? _player;

  StreamSubscription<Duration>? _posicion;
  StreamSubscription<void>? _finDeVuelta;
  StreamSubscription<PlayerState>? _estados;
  Timer? _descanso;
  Timer? _fundido;

  /// Cuántos motivos hay ahora mismo para estar callada. Es un contador y no
  /// un booleano porque pueden solaparse: un simulacro que abre encima la hoja
  /// de un mazo, por ejemplo. La música vuelve cuando se cierran todos.
  int _silencios = 0;

  bool _enFondo = false;
  bool _arrancada = false;
  bool _muerto = false;

  /// Lo que [_sincronizar] dejó decidido la última vez. Sirve para distinguir
  /// "ha cambiado si debe sonar" de "solo ha cambiado el volumen".
  bool _estabaSonando = false;

  /// Cuántas veces se ha arrancado la reproducción desde cero. Para los tests:
  /// mover el volumen NO puede incrementarlo.
  @visibleForTesting
  int reproduccionesIniciadas = 0;

  /// Avance del fundido, 0..1. NO es el volumen: es la posición dentro del
  /// recorrido, y la amplitud sale de pasarla por [_amplitud].
  double _fade = 0;

  /// Duración del tema, en cuanto el reproductor la sabe. Hace falta para
  /// empezar el fundido de salida antes de que termine.
  Duration? _duracion;

  bool _saliendo = false;

  /// Si debería estar sonando: el usuario la quiere y nada la calla.
  bool get _deberiaSonar =>
      _settings.backgroundMusic &&
      _settings.backgroundMusicVolume > 0 &&
      _silencios == 0 &&
      !_enFondo &&
      !_muerto;

  /// Para los tests y para la pantalla de ajustes.
  @visibleForTesting
  int get silencios => _silencios;

  @visibleForTesting
  bool get sonando => _arrancada && _deberiaSonar;

  // ---- Para la pantalla del tocadiscos -------------------------------------

  /// El álbum elegido.
  AlbumMusica get album => catalogo.porId(_albumId);

  /// Lo que suena (o sonará) ahora mismo.
  AlbumMusica get albumSonando => _albumSonando ?? album;

  PistaMusica? get pistaSonando {
    final a = albumSonando;
    if (a.pistas.isEmpty) return null;
    return a.pistas[_pistaEn(a, _indiceSonando.clamp(0, a.pistas.length - 1))];
  }

  /// Qué número hace en la vuelta la pista que suena, desde 1.
  int get numeroSonando => _indiceSonando + 1;

  /// Si sale sonido ahora mismo: ni callada, ni en un descanso entre vueltas.
  bool get suenaAhora =>
      _estabaSonando && !_enDescanso && _estadoPlayer == PlayerState.playing;

  /// Si está entre una pista y la siguiente (o descansando al acabar).
  bool get enDescanso => _estabaSonando && _enDescanso;

  /// Avance de la pista, 0..1. Aparte del resto para que la aguja pueda
  /// seguirlo sin reconstruir la pantalla entera.
  ValueListenable<double> get progreso => _progreso;

  /// Amplitud que se le pediría al reproductor con el fundido a [avance].
  /// Para los tests: es lo que de verdad se oye.
  @visibleForTesting
  double volumenPara(double avance) =>
      (_techo *
              _settings.backgroundMusicVolume *
              albumSonando.ganancia *
              _amplitud(avance))
          .clamp(0.0, 1.0);

  /// Arranca el servicio. Se llama al entrar en la app, no antes: en la
  /// pantalla de carga manda la intro y no deben pisarse.
  Future<void> start() async {
    if (_arrancada || _muerto) return;
    _arrancada = true;
    try {
      // Tras un cierre de sesión se vuelve a pasar por aquí: quitar antes de
      // poner, para no acabar escuchando dos veces.
      _settings.removeListener(_ajustesCambiaron);
      _settings.addListener(_ajustesCambiaron);
      _catalogo?.removeListener(_ajustesCambiaron);
      _catalogo?.addListener(_ajustesCambiaron);
      WidgetsBinding.instance.removeObserver(this);
      WidgetsBinding.instance.addObserver(this);

      // Los ajustes se leen de disco después de construir el servicio: el
      // álbum guardado puede haber llegado entretanto.
      _albumId = _settings.musicAlbum;
      if (album.id != _albumPuesto) {
        _albumPuesto = album.id;
        _indice = 0;
        _ordenar();
      }

      if (_audioActivado && _player == null) {
        final p = _player = AudioPlayer();
        await p.setAudioContext(_contextoAmbiente);
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setVolume(0);

        p.onDurationChanged.listen((d) => _duracion = d);
        _posicion = p.onPositionChanged.listen(_vigilarFinal);
        _finDeVuelta = p.onPlayerComplete.listen((_) => _pistaAcabada());
        _estados = p.onPlayerStateChanged.listen((e) {
          if (e == _estadoPlayer) return;
          _estadoPlayer = e;
          notifyListeners();
        });
      }

      _estabaSonando = _deberiaSonar;
      if (_estabaSonando) await _empezarVuelta();
    } catch (e) {
      debugPrint('BackgroundMusic: no se pudo arrancar ($e)');
    }
  }

  /// Cierra la sesión de música: para y deja el servicio listo para volver a
  /// arrancar cuando se entre de nuevo.
  ///
  /// Se llama al cerrar sesión. Sin esto, la música de fondo seguía sonando
  /// por encima de la pantalla de login y de la de carga de la siguiente
  /// cuenta, pisando a la intro.
  void stopForNewSession() {
    if (_muerto || !_arrancada) return;
    _cancelarTemporizadores();
    _peticion++;
    _fade = 0;
    _arrancada = false;
    _estabaSonando = false;
    _enDescanso = false;
    _indice = 0;
    // Una entrada nueva: el álbum que se baraja, en otro orden.
    _ordenar();
    // Las pantallas de la sesión anterior ya no existen: sus motivos para
    // callar, tampoco.
    _silencios = 0;
    _player?.stop().catchError((_) {});
  }

  // ---- Motivos para callarse -----------------------------------------------

  /// Entra un modo interactivo. Lo llama [SilencesBackgroundMusic].
  void pushSilence() {
    _silencios++;
    if (_silencios == 1) _sincronizar();
  }

  /// Sale un modo interactivo.
  void popSilence() {
    if (_silencios == 0) return;
    _silencios--;
    if (_silencios == 0) _sincronizar();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_muerto) return;
    final fondo = state != AppLifecycleState.resumed;
    if (fondo == _enFondo) return;
    _enFondo = fondo;
    // Al fondo se corta sin fundido: la pantalla ya se ha ido y nadie lo oiría.
    _sincronizar(inmediato: fondo);
  }

  /// Cambio en los ajustes o en el catálogo.
  void _ajustesCambiaron() {
    _albumId = _settings.musicAlbum;
    if (album.id != _albumPuesto) {
      _cambiarAlbum();
    } else {
      _sincronizar();
    }
    notifyListeners();
  }

  // ---- Álbum y pistas ------------------------------------------------------

  /// El usuario ha puesto otro disco: se va el que sonara (fundido corto) y
  /// entra el nuevo desde su primera pista, sin esperar ningún descanso.
  void _cambiarAlbum() {
    _albumPuesto = album.id;
    _indice = 0;
    _ordenar();
    _saltar();
  }

  /// Deja [_orden] listo para [album]: seguido, o barajado si el álbum se
  /// baraja. Con [noEmpezarPor], el orden nuevo no empieza por esa pista (al
  /// dar la vuelta al álbum, que no suene el mismo tema dos veces seguidas).
  void _ordenar({int? noEmpezarPor}) {
    final a = album;
    final orden = List<int>.generate(a.pistas.length, (i) => i);
    if (a.barajar && orden.length > 1) {
      orden.shuffle(_azar);
      if (noEmpezarPor != null && orden.first == noEmpezarPor) {
        final otro = 1 + _azar.nextInt(orden.length - 1);
        orden[0] = orden[otro];
        orden[otro] = noEmpezarPor;
      }
    }
    _orden = orden;
  }

  /// La pista (índice en `pistas`) que ocupa el lugar [lugar] de [a]. Solo el
  /// álbum puesto tiene un orden propio; los demás (el de fábrica mientras
  /// baja otro), seguidos.
  int _pistaEn(AlbumMusica a, int lugar) {
    if (a.id != album.id || _orden.length != a.pistas.length) return lugar;
    return _orden[lugar];
  }

  /// Para los tests: el orden de la vuelta en curso, en índices de `pistas`.
  @visibleForTesting
  List<int> get orden => List.unmodifiable(_orden);

  /// Pasa a la siguiente pista del álbum. En un ruido, al siguiente color.
  void siguientePista() {
    final n = album.pistas.length;
    if (n <= 1 || _muerto) return;
    final desde = albumSonando.id == album.id ? _indiceSonando : _indice;
    _indice = (desde + 1) % n;
    _saltar();
    notifyListeners();
  }

  /// Corta lo que suene y arranca la pista [_indice]. Si está callada, la deja
  /// preparada para cuando vuelva.
  void _saltar() {
    _descanso?.cancel();
    _enDescanso = false;
    _progreso.value = 0;
    if (!_arrancada || _muerto) return;
    final p = _player;

    // Por si a la vez ha cambiado otro ajuste (encenderla al elegir disco).
    final debe = _deberiaSonar;
    if (!debe) {
      _estabaSonando = false;
      _peticion++;
      _fundido?.cancel();
      _fade = 0;
      p?.stop().catchError((_) {});
      return;
    }
    _estabaSonando = true;
    if (p == null || _fade <= 0.001) {
      p?.stop().catchError((_) {});
      _empezarVuelta();
      return;
    }
    _fundirHasta(0, _fundidoCorte, alTerminar: () {
      p.stop().catchError((_) {}).whenComplete(() {
        if (_deberiaSonar) _empezarVuelta();
      });
    });
  }

  /// Fuente de la pista en el lugar [lugar] de [a], o `null` si aún no está
  /// en el móvil.
  Future<Source?> _fuente(AlbumMusica a, int lugar) async {
    final pista = a.pistas[_pistaEn(a, lugar)];
    final recurso = pista.recurso;
    if (recurso != null) return AssetSource(recurso);
    final ruta = await _almacen?.rutaLocal(pista);
    return ruta == null ? null : DeviceFileSource(ruta);
  }

  /// La primera pista que se pueda poner empezando por [_indice]. Si del
  /// álbum no hay ninguna, la de fábrica del catálogo y, si tampoco, la de
  /// siempre.
  Future<(AlbumMusica, int, Source)?> _resolver() async {
    final a = album;
    final n = a.pistas.length;
    for (var k = 0; k < n; k++) {
      final i = (_indice + k) % n;
      final f = await _fuente(a, i);
      if (f != null) return (a, i, f);
    }
    for (final otro in [catalogo.deFabrica, kAlbumDeSiempre]) {
      if (otro.id == a.id || otro.pistas.isEmpty) continue;
      final f = await _fuente(otro, 0);
      if (f != null) return (otro, 0, f);
    }
    return null;
  }

  /// ÚNICO punto que decide arrancar o parar.
  ///
  /// Compara con el estado anterior y solo actúa si ha cambiado de verdad.
  /// Sin esa comparación, cada notificación del ajuste de volumen entraba por
  /// el camino de "reanudar" y, como ya estaba sonando, relanzaba la
  /// reproducción del MP3 entero: mover el deslizador con el dedo son decenas
  /// de notificaciones por segundo y la app se quedaba clavada.
  void _sincronizar({bool inmediato = false}) {
    if (!_arrancada || _muerto) return;

    final debe = _deberiaSonar;
    if (debe == _estabaSonando) {
      // Nada que arrancar ni parar: como mucho ha cambiado el volumen.
      if (debe) _aplicarVolumen();
      return;
    }

    _estabaSonando = debe;
    if (debe) {
      _reanudar();
    } else {
      _apagarPorAhora(inmediato: inmediato);
    }
  }

  // ---- Reproducción --------------------------------------------------------

  /// Sube con cada arranque y con cada corte: una pista que se estaba
  /// resolviendo (descarga, ruido) cuando ya se pidió otra cosa no suena.
  int _peticion = 0;

  Future<void> _empezarVuelta() async {
    if (!_deberiaSonar) return;
    reproduccionesIniciadas++;
    final peticion = ++_peticion;
    _saliendo = false;
    _duracion = null;
    _enDescanso = false;
    _progreso.value = 0;
    final p = _player;
    if (p == null) {
      // Modo de test: se registra qué tocaría, sin audio.
      _albumSonando = album;
      _indiceSonando = _indice;
      return;
    }
    try {
      final r = await _resolver();
      if (r == null || peticion != _peticion || !_deberiaSonar) return;
      final (a, i, fuente) = r;
      _albumSonando = a;
      _indiceSonando = i;
      if (a.id == album.id) _indice = i;
      notifyListeners();
      await p.setReleaseMode(a.bucle ? ReleaseMode.loop : ReleaseMode.stop);
      _fade = 0;
      await p.setVolume(0);
      await p.play(fuente);
      if (peticion != _peticion) return;
      // El ruido entra más despacio: de golpe sobresalta.
      _fundirHasta(1, a.bucle ? _fundidoCorte * 2 : _fundidoEntrada);
    } catch (e) {
      debugPrint('BackgroundMusic: no se pudo reproducir ($e)');
    }
  }

  /// Empieza el fundido de salida cuando quedan [_fundidoSalida] para el final,
  /// y lleva la cuenta del avance para la aguja del tocadiscos.
  void _vigilarFinal(Duration pos) {
    final total = _duracion;
    if (total == null || total.inMilliseconds <= 0) return;
    if (!albumSonando.bucle) {
      _progreso.value =
          (pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    }
    if (_saliendo || !_deberiaSonar || albumSonando.bucle) return;
    if (total - pos <= _fundidoSalida) {
      _saliendo = true;
      _fundirHasta(0, _fundidoSalida);
    }
  }

  /// Para los tests: lo que hace el reproductor al acabar una pista.
  @visibleForTesting
  void simularFinDePista() => _pistaAcabada();

  /// Ha terminado una pista: la siguiente tras un respiro, o el descanso
  /// largo si era la última del álbum.
  void _pistaAcabada() {
    if (!_deberiaSonar) return;
    final a = albumSonando;
    final ultima = _indiceSonando >= a.pistas.length - 1;
    if (a.id == album.id) {
      _indice = ultima ? 0 : _indiceSonando + 1;
      // Vuelta nueva a un álbum que se baraja: otro orden, sin repetir seguido
      // el tema que acaba de sonar.
      if (ultima && a.barajar) _ordenar(noEmpezarPor: _pistaEn(a, _indiceSonando));
    }
    final Duration espera;
    if (ultima && a.descansoAlAcabar) {
      final segundos = _descansoMin +
          (DateTime.now().millisecondsSinceEpoch %
              (_descansoMax - _descansoMin + 1));
      espera = Duration(seconds: segundos);
    } else {
      espera = a.pausaEntrePistas;
    }
    _enDescanso = true;
    _progreso.value = 0;
    notifyListeners();
    _descanso?.cancel();
    _descanso = Timer(espera, () {
      if (_deberiaSonar) _empezarVuelta();
    });
  }

  /// Callar por un motivo temporal (modo interactivo, ajuste apagado, fondo).
  void _apagarPorAhora({bool inmediato = false}) {
    _descanso?.cancel();
    _peticion++;
    if (inmediato) {
      _cancelarTemporizadores();
      _fade = 0;
      _player?.pause().catchError((_) {});
      return;
    }
    _fundirHasta(0, _fundidoCorte, alTerminar: () {
      _player?.pause().catchError((_) {});
    });
  }

  void _reanudar() {
    final p = _player;
    if (p == null) {
      // Sin reproductor (modo de test): se recorre el mismo camino de
      // decisión, y `_empezarVuelta` no toca audio porque el player es null.
      _empezarVuelta();
      return;
    }
    switch (p.state) {
      case PlayerState.playing:
        // Ya suena (por ejemplo, se apagó y encendió el ajuste antes de que
        // terminara el fundido de bajada): solo hay que volver a subirlo.
        _fundirHasta(1, _fundidoCorte);
      case PlayerState.paused when !_enDescanso:
        // Estaba a media pista: sigue donde iba.
        p.resume().then((_) => _fundirHasta(1, _fundidoCorte)).catchError((_) {});
      case PlayerState.paused:
      case PlayerState.stopped:
      case PlayerState.completed:
      case PlayerState.disposed:
        _empezarVuelta();
    }
  }

  // ---- Fundidos ------------------------------------------------------------

  /// Lleva el multiplicador de volumen hasta [destino] en [duracion].
  void _fundirHasta(double destino, Duration duracion, {VoidCallback? alTerminar}) {
    _fundido?.cancel();
    if (_muerto) return;

    final desde = _fade;
    final pasos = (duracion.inMilliseconds / _pasoFundido.inMilliseconds).ceil();
    if (pasos <= 0) {
      _fade = destino;
      _aplicarVolumen();
      alTerminar?.call();
      return;
    }

    var paso = 0;
    _fundido = Timer.periodic(_pasoFundido, (t) {
      paso++;
      final t01 = (paso / pasos).clamp(0.0, 1.0);
      // El avance sí es lineal; la curva la pone [_amplitud], en decibelios.
      _fade = desde + (destino - desde) * t01;
      _aplicarVolumen();
      if (t01 >= 1) {
        t.cancel();
        _fade = destino;
        _aplicarVolumen();
        alTerminar?.call();
      }
    });
  }

  /// Amplitud para un avance de fundido, interpolando en decibelios.
  ///
  /// El oído percibe el volumen de forma logarítmica, así que una rampa lineal
  /// —y peor aún una cuadrática— reparte el cambio de forma muy desigual: a
  /// mitad de una rampa cuadrática vas por 0,25 de amplitud, unos −12 dB, y
  /// toda la segunda mitad concentra esos 12 dB de golpe. Se oye como un
  /// salto. Interpolando en dB, cada tramo suena como el mismo escalón.
  static double _amplitud(double avance) {
    if (avance <= 0) return 0;
    if (avance >= 1) return 1;
    return math.pow(10, (avance - 1) * _rangoDb / 20).toDouble();
  }

  void _aplicarVolumen() {
    if (_muerto) return;
    _player?.setVolume(volumenPara(_fade)).catchError((_) {});
  }

  void _cancelarTemporizadores() {
    _descanso?.cancel();
    _fundido?.cancel();
  }

  @override
  void dispose() {
    if (_muerto) {
      super.dispose();
      return;
    }
    _muerto = true;
    _cancelarTemporizadores();
    _posicion?.cancel();
    _finDeVuelta?.cancel();
    _estados?.cancel();
    _progreso.dispose();
    _settings.removeListener(_ajustesCambiaron);
    _catalogo?.removeListener(_ajustesCambiaron);
    WidgetsBinding.instance.removeObserver(this);
    _player?.stop().catchError((_) {});
    _player?.dispose().catchError((_) {});
    super.dispose();
  }
}

/// Calla la música de fondo mientras la pantalla esté montada.
///
/// Se pone en las pantallas donde el usuario está respondiendo: el daily, el
/// runner del simulacro, una sala de Versus y el estudio de mazos y
/// flashcards. En los menús, la biblioteca, Premium y Perfil sigue sonando.
///
/// Es un contador, no un interruptor: si se solapan dos motivos, la música no
/// vuelve hasta que se cierran los dos.
mixin SilencesBackgroundMusic<T extends StatefulWidget> on State<T> {
  BackgroundMusic? _musica;

  @override
  void initState() {
    super.initState();
    // En el frame siguiente: en initState el árbol aún no está listo para
    // buscar el provider en algunas rutas.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _musica = context.read<BackgroundMusic?>();
      _musica?.pushSilence();
    });
  }

  @override
  void dispose() {
    _musica?.popSilence();
    _musica = null;
    super.dispose();
  }
}

/// Sonar sin apropiarse del audio del móvil: se mezcla con lo que ya suene y
/// respeta el interruptor de silencio.
final AudioContext _contextoAmbiente = AudioContext(
  android: const AudioContextAndroid(
    isSpeakerphoneOn: false,
    stayAwake: false,
    contentType: AndroidContentType.music,
    usageType: AndroidUsageType.media,
    audioFocus: AndroidAudioFocus.none,
  ),
  iOS: AudioContextIOS(
    category: AVAudioSessionCategory.ambient,
    options: const {},
  ),
);
