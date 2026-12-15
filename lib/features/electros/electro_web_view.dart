import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../core/theme/app_theme.dart';
import 'local_asset_server.dart';

/// Un WebView de Electros con su servidor local, aparte de la pantalla que lo enseña.
///
/// Se puede crear antes de abrir la pantalla ([precargar]): así, al entrar, la página ya está
/// cargada y pintada y se anima con la transición en vez de aparecer después. El WebView nativo
/// es del controlador, no de la vista que lo muestra, así que la pantalla puede enseñarlo de una
/// forma y luego de otra (textura → híbrida) sin recargar nada.
class SesionWeb {
  SesionWeb._(this.assetPrefix) {
    _arrancar();
  }

  final String assetPrefix;
  LocalAssetServer? _server;
  WebViewController? controller;
  bool cargada = false;
  String? error;
  bool _cerrada = false;

  /// Avisa de que ha cambiado algo: controlador listo, carga terminada o error.
  final ValueNotifier<int> cambios = ValueNotifier(0);

  /// Lo que manda la página por el canal `MirdailyElectros` ('open-simulador', 'close').
  void Function(String mensaje)? alMensaje;

  static SesionWeb? _precargada;

  /// Empieza a cargar la herramienta de [assetPrefix] para tenerla lista. Si ya hay una
  /// precargada de esa misma herramienta, no hace nada.
  static void precargar(String assetPrefix) {
    final p = _precargada;
    if (p != null && p.assetPrefix == assetPrefix && !p._cerrada) return;
    p?.cerrar();
    _precargada = SesionWeb._(assetPrefix);
  }

  /// La sesión precargada de [assetPrefix] (y deja de estar guardada) o, si no hay, una nueva.
  static SesionWeb tomar(String assetPrefix) {
    final p = _precargada;
    if (p != null && p.assetPrefix == assetPrefix && !p._cerrada) {
      _precargada = null;
      return p;
    }
    return SesionWeb._(assetPrefix);
  }

  /// Al salir de la pantalla: la sesión se guarda, ya pintada, para la próxima vez en vez de
  /// cerrarse. Así la siguiente entrada no recarga ni vuelve a montar nada. Si falló, o ya hay
  /// otra guardada, se cierra.
  static void devolver(SesionWeb s) {
    s.alMensaje = null;
    final p = _precargada;
    if (s._cerrada || s.error != null || (p != null && !p._cerrada && p != s)) {
      s.cerrar();
      return;
    }
    _precargada = s;
  }

  /// Cierra la precargada que nadie llegó a usar.
  static void soltarPrecarga() {
    _precargada?.cerrar();
    _precargada = null;
  }

  /// Con `--dart-define=WEBVIEW_DEBUG=true` el navegador incrustado se puede inspeccionar desde
  /// el PC (chrome://inspect o CDP por adb) para medir su rendimiento en el teléfono. Apagado por
  /// defecto: una compilación normal no lo expone.
  static const bool _depurable = bool.fromEnvironment('WEBVIEW_DEBUG');

  Future<void> _arrancar() async {
    if (_depurable) {
      try {
        await AndroidWebViewController.enableDebugging(true);
      } catch (_) {}
    }
    try {
      final servidor = LocalAssetServer(assetPrefix);
      final url = await servidor.start();
      if (_cerrada) {
        await servidor.stop();
        return;
      }
      _server = servidor;
      controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(AppColors.background)
        // Sin la barra de scroll nativa del WebView (la de Android, que aparece al deslizar aunque
        // la página oculte la suya por CSS).
        ..setVerticalScrollBarEnabled(false)
        ..setHorizontalScrollBarEnabled(false)
        ..addJavaScriptChannel('MirdailyElectros', onMessageReceived: (m) => alMensaje?.call(m.message))
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              cargada = true;
              _avisar();
            },
            onWebResourceError: (err) {
              if (err.isForMainFrame ?? true) {
                error = 'No se pudo cargar la herramienta.';
                cargada = true;
                _avisar();
              }
            },
          ),
        )
        ..loadRequest(Uri.parse(url));
      _avisar();
    } catch (_) {
      error = 'No se pudo iniciar la herramienta.';
      cargada = true;
      _avisar();
    }
  }

  void _avisar() {
    if (!_cerrada) cambios.value++;
  }

  void cerrar() {
    if (_cerrada) return;
    _cerrada = true;
    alMensaje = null;
    _server?.stop();
    _server = null;
    // El WebView nativo se libera con el controlador; hasta entonces, que no siga ejecutando la
    // página (animaciones, relojes).
    controller?.loadHtmlString('<html></html>').catchError((_) {});
  }
}

/// La ruta de una herramienta web de Electros. Su transición no empieza hasta que el WebView ha
/// pintado en la vista nueva que se le crea al entrar: si no, el fundido de entrada ocurría sobre
/// una textura vacía y la página aparecía de golpe al final (a velocidad normal, casi siempre).
/// [ElectroWebView] avisa con [marcarLista]; si no llega el aviso, arranca a los 800 ms igual.
class RutaElectro<T> extends MaterialPageRoute<T> {
  RutaElectro({required super.builder});

  final Completer<void> _lista = Completer<void>();

  void marcarLista() {
    if (!_lista.isCompleted) _lista.complete();
  }

  @override
  TickerFuture didPush() {
    final empuje = super.didPush();
    final c = controller;
    if (c != null && !_lista.isCompleted) {
      c.stop(); // queda en el primer fotograma, sin verse todavía
      _lista.future.timeout(const Duration(milliseconds: 800), onTimeout: () {}).then((_) {
        if (isActive && !c.isAnimating && c.status != AnimationStatus.completed) c.forward();
      });
    }
    return empuje;
  }
}

/// Muestra una de las herramientas de Electros (web) dentro de la app, servida
/// por un [LocalAssetServer] local. Gestiona la carga, los errores y el botón
/// atrás (primero se lo pregunta a la web; si no lo usa, cierra la pantalla).
///
/// Sin AppBar: la Academia trae su propia cabecera (con su botón de volver en
/// cada lección y en la portada), y con las dos a la vista había dos flechas
/// atrás y una quinta parte de la pantalla sin contenido.
///
/// En Android el WebView se enseña de dos formas:
///  · mientras la pantalla ENTRA, como textura de Flutter: es parte de la imagen y se anima con
///    la transición igual que cualquier otra pantalla;
///  · en cuanto la transición acaba, con composición híbrida: Android lo dibuja directamente en
///    la ventana. Por textura, medido en un OnePlus a 120 Hz, la página no perdía ni un
///    fotograma pero en pantalla 1 de cada 7 fotogramas de un lanzamiento salía repetido (Flutter
///    recogía la textura con retraso irregular) y el scroll «frenaba a tirones»; con la híbrida,
///    menos de un 1 %. Pero la híbrida no sabe animarse con la transición de entrada.
/// El cambio se tapa con una foto de la textura para que no parpadee.
class ElectroWebView extends StatefulWidget {
  const ElectroWebView({
    super.key,
    required this.title,
    required this.assetPrefix,
    this.onOpenSimulador,
  });

  final String title;

  /// Prefijo del asset de la web-app, p. ej. `assets/electros/academia`.
  final String assetPrefix;

  /// Callback opcional cuando la web pide abrir el simulador (botón final de la
  /// Academia). Permite encadenar herramientas sin salir de Electros.
  final VoidCallback? onOpenSimulador;

  @override
  State<ElectroWebView> createState() => _ElectroWebViewState();
}

class _ElectroWebViewState extends State<ElectroWebView> {
  late final SesionWeb _sesion;

  /// Ya se enseña con composición híbrida (en Android, tras la transición de entrada).
  bool _hibrida = false;

  /// Un fotograma sin WebView entre una forma y otra: el WebView nativo no puede estar en dos
  /// vistas a la vez.
  bool _cambiando = false;

  /// Foto que tapa un cambio: de la textura al pasar a híbrida, o de la pantalla al salir.
  ui.Image? _tapa;
  final GlobalKey _marco = GlobalKey();

  /// Dónde está el WebView en pantalla (para fotografiarlo al salir).
  final GlobalKey _zona = GlobalKey();

  /// Saliendo: en vez del WebView, su foto, que es lo que funde la transición de salida.
  bool _saliendo = false;

  static const MethodChannel _captura = MethodChannel('com.mirdaily.app/captura');
  Animation<double>? _entrada;

  @override
  void initState() {
    super.initState();
    _sesion = SesionWeb.tomar(widget.assetPrefix);
    _sesion.alMensaje = _alMensaje;
    _sesion.cambios.addListener(_alCambiar);
  }

  void _alCambiar() {
    if (mounted) setState(() {});
  }

  void _alMensaje(String mensaje) {
    // La página avisa de que ya ha pintado en esta vista (al volverse visible): ya puede empezar
    // la transición de entrada. Un fotograma más para que la textura lo tenga.
    if (mensaje == 'pintado') {
      final ruta = mounted ? ModalRoute.of(context) : null;
      if (ruta is RutaElectro) WidgetsBinding.instance.endOfFrame.then((_) => ruta.marcarLista());
      return;
    }
    if (mensaje == 'open-simulador') widget.onOpenSimulador?.call();
    if (mensaje == 'close' && mounted) Navigator.of(context).maybePop();
  }

  /// Por si la ruta no llega a completar nunca una animación de entrada (o no la tiene).
  Timer? _porSiAcaso;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ojo: en el primer momento la animación de la ruta puede no estar aún (nula). Tomarlo como
    // «entrada terminada» pasaba a híbrida nada más abrir, y el fundido nunca usaba la textura.
    final animacion = ModalRoute.of(context)?.animation;
    if (animacion != null && animacion != _entrada) {
      _entrada?.removeStatusListener(_alMoverseLaEntrada);
      _entrada = animacion;
      animacion.addStatusListener(_alMoverseLaEntrada);
      if (animacion.status == AnimationStatus.completed && animacion.value >= 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _pasarAHibrida());
      }
    }
    _porSiAcaso ??= Timer(const Duration(milliseconds: 1500), _pasarAHibrida);
  }

  void _alMoverseLaEntrada(AnimationStatus estado) {
    if (estado == AnimationStatus.completed) _pasarAHibrida();
  }

  bool get _esAndroid => _sesion.controller?.platform is AndroidWebViewController;

  /// Tras la entrada: foto de la textura encima, un fotograma sin WebView, la híbrida debajo y,
  /// cuando ya ha pintado, fuera la foto.
  Future<void> _pasarAHibrida() async {
    if (_hibrida || _cambiando || !mounted) return;
    // Nunca a mitad de la entrada: el temporizador de seguridad solo actúa si la ruta está quieta.
    final a = _entrada;
    if (a != null && a.status != AnimationStatus.completed) return;
    if (!_esAndroid || _sesion.error != null) return;
    ui.Image? foto;
    try {
      final caja = _marco.currentContext?.findRenderObject();
      if (caja is RenderRepaintBoundary) {
        foto = caja.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
      }
    } catch (_) {}
    setState(() {
      _tapa = foto;
      _cambiando = true;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    setState(() {
      _cambiando = false;
      _hibrida = true;
    });
    final reloj = Stopwatch()..start();
    for (var i = 0; i < 8 || reloj.elapsedMilliseconds < 120; i++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    final vieja = _tapa;
    setState(() => _tapa = null);
    vieja?.dispose();
  }

  @override
  void dispose() {
    _porSiAcaso?.cancel();
    _entrada?.removeStatusListener(_alMoverseLaEntrada);
    _sesion.cambios.removeListener(_alCambiar);
    SesionWeb.devolver(_sesion);
    _tapa?.dispose();
    super.dispose();
  }

  /// Antes de salir: la vista híbrida no se funde con la transición y Flutter no puede
  /// fotografiarla, así que se pide la foto a Android (PixelCopy, en MainActivity.kt), se pone en
  /// su sitio y se quita el WebView. La transición de salida funde la foto. Si algo falla, se sale
  /// sin más.
  Future<void> _prepararSalida() async {
    if (!_hibrida || !_esAndroid || !mounted) return;
    final caja = _zona.currentContext?.findRenderObject();
    if (caja is! RenderBox || !caja.hasSize) return;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final o = caja.localToGlobal(Offset.zero) * dpr;
    final t = caja.size * dpr;
    try {
      final r = await _captura.invokeMapMethod<String, dynamic>('ventana', {
        'x': o.dx.round(),
        'y': o.dy.round(),
        'w': t.width.round(),
        'h': t.height.round(),
      }).timeout(const Duration(milliseconds: 400));
      if (r == null || !mounted) return;
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
          r['px'] as Uint8List, r['w'] as int, r['h'] as int, ui.PixelFormat.rgba8888, completer.complete);
      final foto = await completer.future.timeout(const Duration(milliseconds: 300));
      if (!mounted) return;
      setState(() {
        _tapa?.dispose();
        _tapa = foto;
        _saliendo = true;
      });
      await WidgetsBinding.instance.endOfFrame;
    } catch (_) {}
  }

  Future<bool> _handleBack() async {
    final c = _sesion.controller;
    if (c == null) return true;
    // La Academia no usa el historial: si hay una lección abierta, `academiaVolver` vuelve al mapa.
    try {
      final r = await c.runJavaScriptReturningResult('window.academiaVolver ? window.academiaVolver() : false');
      if (r == true || r.toString() == 'true') return false;
    } catch (_) {}
    if (await c.canGoBack()) {
      await c.goBack();
      return false;
    }
    return true;
  }

  Widget _vista(WebViewController c) {
    final plataforma = c.platform;
    if (_hibrida && plataforma is AndroidWebViewController) {
      return WebViewWidget.fromPlatformCreationParams(
        key: const ValueKey('hibrida'),
        params: AndroidWebViewWidgetCreationParams(controller: plataforma, displayWithHybridComposition: true),
      );
    }
    return RepaintBoundary(key: _marco, child: WebViewWidget(controller: c));
  }

  @override
  Widget build(BuildContext context) {
    final c = _sesion.controller;
    final error = _sesion.error;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _handleBack()) {
          await _prepararSalida();
          nav.pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Stack(
            children: [
              if (c != null && error == null && !_cambiando && !_saliendo)
                Positioned.fill(child: KeyedSubtree(key: _zona, child: _vista(c))),
              if (_tapa != null) Positioned.fill(child: RawImage(image: _tapa, fit: BoxFit.fill)),
              if (error != null) _ErrorView(message: error),
              if (!_sesion.cargada && error == null)
                Container(
                  color: AppColors.background,
                  alignment: Alignment.center,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppColors.primary),
                      SizedBox(height: 16),
                      Text(
                        'Preparando el electro…',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, color: AppColors.textLight, size: 40),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 15),
            ),
            const SizedBox(height: 18),
            // Sin AppBar, este es el único camino de vuelta en pantalla.
            TextButton.icon(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Volver'),
            ),
          ],
        ),
      ),
    );
  }
}
