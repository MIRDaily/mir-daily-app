import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/providers/settings_provider.dart';

/// Qué suena en la pantalla de carga: el asset (relativo a `assets/`) y si se repite en bucle.
typedef TemaDeCarga = ({String asset, bool repetir});

/// La musiquilla de la pantalla de carga.
///
/// MOCKUP: es una prueba de cómo quedaría una intro con música, no una
/// decisión cerrada. Para quitarlo entero: borrar este fichero, las llamadas
/// desde `loading_screen.dart`, el ajuste `introMusic` de [SettingsProvider],
/// el asset `assets/audio/` y la dependencia `audioplayers`.
///
/// Cómo suena:
///  - Arranca al abrir la pantalla y se repite en bucle, con un silencio de
///    entre [_silencioMin] y [_silencioMax] segundos entre vuelta y vuelta.
///    (Salvo un tema propio con `repetir: false`, el de la variante Seda: suena
///    una vez y la pantalla se queda en silencio.)
///  - Al pulsar "Continuar" se apaga con un fundido largo ([_fundido]).
///  - Se calla sola si la app se va a segundo plano o se apaga la pantalla, y
///    vuelve al volver.
///
/// Tres cosas que no se pidieron pero no son opcionales, porque esto se abre
/// en bibliotecas, en clase y de madrugada:
///
///  - Se **mezcla** con lo que ya esté sonando (Spotify, un podcast) en vez de
///    secuestrar el audio del móvil.
///  - Respeta el **interruptor de silencio**.
///  - Se puede **silenciar** desde la propia pantalla o desde Preferencias, y
///    se recuerda entre sesiones.
class IntroMusic with WidgetsBindingObserver {
  /// [tema], si se da, decide qué suena cada vez que arranca: lo usa la variante D (Seda), que
  /// tiene su propio tema y no lo repite. Si devuelve `null`, o no se da, lo de siempre:
  /// `intro.mp3` en bucle.
  IntroMusic(this._settings, {TemaDeCarga? Function()? tema}) : _tema = tema;

  final SettingsProvider _settings;
  final TemaDeCarga? Function()? _tema;

  static const TemaDeCarga _deSiempre = (asset: 'audio/intro.mp3', repetir: true);

  /// Lo que suena en esta sesión de carga. Se decide en [start].
  TemaDeCarga _actual = _deSiempre;
  String get _asset => _actual.asset;

  /// Para los tests: qué ha decidido sonar.
  @visibleForTesting
  TemaDeCarga get temaActual => _actual;

  /// Sin repetición, la vuelta ya acabó: la pantalla se queda en silencio hasta «Continuar».
  bool _acabada = false;

  /// Silencio entre una vuelta y la siguiente.
  static const int _silencioMin = 5;
  static const int _silencioMax = 10;

  /// Cuánto tarda en apagarse al pulsar "Continuar".
  ///
  /// Largo a propósito: la animación de salida dura menos de un segundo, así
  /// que el fundido sigue sonando un rato después de que la pantalla de carga
  /// haya desaparecido. Por eso no se corta al destruirse el widget (ver
  /// [dispose]): antes duraba 1,8s pero se cortaba en seco a los 850ms.
  static const Duration _fundido = Duration(seconds: 5);

  /// Volumen al que suena. Por debajo del de una app de música a propósito:
  /// acompaña, no compite.
  static const double _volumen = 0.55;

  final AudioPlayer _player = AudioPlayer();

  StreamSubscription<void>? _finDeVuelta;
  Timer? _esperaEntreVueltas;
  Timer? _pasoDelFundido;

  bool _arrancada = false;
  bool _apagando = false;
  bool _muerto = false;

  /// En segundo plano: pausada por el ciclo de vida, no por el usuario.
  bool _enPausaPorFondo = false;

  /// Para los tests: si está callada porque la app se fue a segundo plano.
  @visibleForTesting
  bool get enPausaPorFondo => _enPausaPorFondo;

  /// Para los tests: si ya se soltó el reproductor.
  @visibleForTesting
  bool get soltado => _muerto;

  /// Si el usuario la ha silenciado. Lo escucha la pantalla para pintar el
  /// botón; el valor que manda es el de [SettingsProvider].
  final ValueNotifier<bool> silenciada = ValueNotifier<bool>(false);

  double get _volumenActual => silenciada.value ? 0 : _volumen;

  /// Arranca. Si algo falla (un códec, un permiso, un emulador sin audio) se
  /// traga el error: una intro no puede impedir entrar en la app.
  Future<void> start() async {
    // Idempotente: la pantalla de carga puede volver a montarse (rotación,
    // cierre y vuelta a entrar) y no debe arrancar una segunda reproducción
    // encima de la que ya suena.
    if (_arrancada || _muerto) return;
    _arrancada = true;
    _actual = _tema?.call() ?? _deSiempre;
    _acabada = false;
    try {
      silenciada.value = !_settings.introMusic;
      _settings.addListener(_ajusteCambiado);
      WidgetsBinding.instance.addObserver(this);

      await _player.setAudioContext(_contextoAmbiente);
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setVolume(_volumenActual);

      // El bucle se hace a mano, no con ReleaseMode.loop, porque entre vuelta
      // y vuelta tiene que haber silencio.
      _finDeVuelta = _player.onPlayerComplete.listen((_) => _programarVuelta());

      if (_muerto) return;
      await _player.play(AssetSource(_asset));
    } catch (e) {
      debugPrint('IntroMusic: no se pudo arrancar ($e)');
    }
  }

  /// El ajuste ha cambiado (desde esta pantalla o desde Preferencias).
  void _ajusteCambiado() {
    final callar = !_settings.introMusic;
    if (callar == silenciada.value) return;
    silenciada.value = callar;
    if (!_apagando) _player.setVolume(_volumenActual).catchError((_) {});
  }

  // ---- Ciclo de vida ----

  /// Apagar la pantalla o irse a otra app tiene que callarla. Sin esto seguía
  /// sonando con la tablet bloqueada, que es lo último que quieres de una app
  /// de estudio.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Un tema sin repetición que ya acabó no se toca: en Android, `resume()` sobre un
    // reproductor terminado lo vuelve a empezar, y volver de otra app lo repetiría.
    if (_muerto || _acabada) return;
    switch (state) {
      case AppLifecycleState.resumed:
        if (_enPausaPorFondo && !_apagando) {
          _enPausaPorFondo = false;
          _player.resume().catchError((_) {});
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        if (!_enPausaPorFondo) {
          _enPausaPorFondo = true;
          _esperaEntreVueltas?.cancel();
          _player.pause().catchError((_) {});
        }
    }
  }

  void _programarVuelta() {
    if (!_actual.repetir) {
      _acabada = true;
      return;
    }
    if (_muerto || _apagando || _enPausaPorFondo) return;
    final segundos = _silencioMin +
        (DateTime.now().millisecond % (_silencioMax - _silencioMin + 1));
    _esperaEntreVueltas?.cancel();
    _esperaEntreVueltas = Timer(Duration(seconds: segundos), () async {
      if (_muerto || _apagando || _enPausaPorFondo) return;
      try {
        await _player.play(AssetSource(_asset));
      } catch (_) {
        // Si la segunda vuelta falla, se queda en silencio y ya.
      }
    });
  }

  /// Silenciar / volver a oír desde la pantalla de carga. Escribe el ajuste,
  /// así que también queda cambiado en Preferencias.
  Future<void> toggleSilencio() =>
      _settings.setIntroMusic(!_settings.introMusic);

  /// Apaga con un fundido largo. Es lo que se llama al pulsar "Continuar".
  ///
  /// Baja el volumen a pasos cortos en vez de parar en seco. **No se espera a
  /// que termine**: la app entra cuando quiere, y el fundido sigue sonando por
  /// su cuenta hasta apagarse solo.
  Future<void> fadeOutAndStop() async {
    if (_apagando || _muerto) return;
    _apagando = true;
    _esperaEntreVueltas?.cancel();

    if (silenciada.value) {
      await _detener();
      return;
    }

    const paso = Duration(milliseconds: 60);
    final pasos = _fundido.inMilliseconds ~/ paso.inMilliseconds;
    var restantes = pasos;

    _pasoDelFundido = Timer.periodic(paso, (t) async {
      restantes--;
      if (_muerto || restantes <= 0) {
        t.cancel();
        await _detener();
        return;
      }
      try {
        // En decibelios, no en amplitud: el oído percibe el volumen de forma
        // logarítmica, y una rampa cuadrática reparte el cambio tan desigual
        // que se oye como un escalón. Así cada tramo suena igual de grande.
        final avance = restantes / pasos;
        await _player.setVolume(_volumen * _amplitud(avance));
      } catch (_) {
        t.cancel();
        await _detener();
      }
    });
  }

  /// Para y deja el objeto listo para volver a sonar.
  ///
  /// NO es `dispose`: si el usuario cierra sesión, vuelve al login y entra con
  /// otra cuenta, la pantalla de carga aparece de nuevo y la intro tiene que
  /// sonar otra vez. Antes esto destruía el objeto y la segunda entrada se
  /// quedaba muda.
  Future<void> _detener() async {
    _esperaEntreVueltas?.cancel();
    _pasoDelFundido?.cancel();
    await _finDeVuelta?.cancel();
    _finDeVuelta = null;
    _settings.removeListener(_ajusteCambiado);
    WidgetsBinding.instance.removeObserver(this);
    _apagando = false;
    _arrancada = false;
    _enPausaPorFondo = false;
    _acabada = false;
    try {
      await _player.stop();
    } catch (_) {}
  }

  /// Suelta el reproductor para siempre. Lo llama el provider al morir la app.
  Future<void> dispose() async {
    if (_muerto) return;
    _muerto = true;
    await _detener();
    silenciada.dispose();
    try {
      await _player.dispose();
    } catch (_) {}
  }

  /// Amplitud para un avance de fundido, interpolando en decibelios.
  ///
  /// 45 dB de recorrido: el final del fundido es inaudible y el cambio queda
  /// repartido de forma pareja al oído en vez de concentrarse en un tramo.
  static double _amplitud(double avance) {
    if (avance <= 0) return 0;
    if (avance >= 1) return 1;
    return math.pow(10, (avance - 1) * 45 / 20).toDouble();
  }
}

/// Sonar sin apropiarse del audio del móvil.
///
/// `audioFocus: none` para no cortar ni bajar la música que el usuario ya
/// tenga puesta, y categoría `ambient` en iOS, que es la que se calla con el
/// interruptor de silencio.
final AudioContext _contextoAmbiente = AudioContext(
  android: const AudioContextAndroid(
    isSpeakerphoneOn: false,
    stayAwake: false,
    contentType: AndroidContentType.music,
    usageType: AndroidUsageType.media,
    audioFocus: AndroidAudioFocus.none,
  ),
  iOS: AudioContextIOS(
    // `ambient` YA se mezcla con lo que suene y ya se calla con el interruptor
    // de silencio: son las dos cosas que se buscan aquí. No lleva
    // `mixWithOthers` explícito porque la librería lo prohíbe con esta
    // categoría (solo playback, playAndRecord y multiRoute) y tiraba un assert.
    category: AVAudioSessionCategory.ambient,
    options: const {},
  ),
);
