import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/build_info.dart';
import 'core/responsive/orientation_lock.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/system_ui.dart';
import 'core/audio/background_music.dart';
import 'core/providers/quiz_provider.dart';
import 'core/providers/saved_questions_provider.dart';
import 'core/providers/settings_provider.dart';
import 'core/providers/user_provider.dart';
import 'core/providers/auth_provider.dart';
import 'core/providers/daily_provider.dart';
import 'core/providers/progress_provider.dart';
import 'core/config/app_config.dart';
import 'core/services/api_service.dart';
import 'core/services/ia_service.dart';
import 'core/services/app_warmup.dart';
import 'core/services/auth_service.dart';
import 'core/services/avisos_service.dart';
import 'core/services/carpetas.dart';
import 'core/services/creditos_ia_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/reportes_api.dart';
import 'core/services/tutoriales_api.dart';
import 'features/musica/almacen_musica.dart';
import 'features/musica/catalogo_musica.dart';
import 'features/resumenes/resumenes_api.dart';
import 'features/resumenes/resumenes_ia.dart';
import 'features/focus/providers/focus_provider.dart';
import 'features/navigation/main_navigation.dart';
import 'features/progress/celebracion_logros.dart';
import 'features/tutorial/tutorial_overlay.dart';
import 'features/tutorial/tutoriales_controller.dart';
import 'features/splash/intro_music.dart';
import 'core/services/mapas_api.dart';
import 'features/versus/services/versus_links.dart';
import 'features/onboarding/screens/onboarding_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/splash/loading_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Orientación: el móvil va bloqueado a vertical (la app es de una columna);
  // la tablet permite las 4, con el horizontal como uso principal. Sin await:
  // no debe retrasar el primer frame.
  unawaited(OrientationLock.apply());

  // Sello del build (debug / builds de prueba). Rápido, un canal de plataforma.
  await BuildInfo.load();

  // Refresco alto: en Android muchos móviles capan las apps a 60 Hz por
  // defecto; pedimos el modo de mayor refresco disponible (90/120/144 Hz).
  // En iOS (ProMotion) y emuladores es no-op; por eso va en try/catch.
  try {
    await FlutterDisplayMode.setHighRefreshRate();
  } catch (_) {}

  // Sin barra de estado (reloj, batería, notificaciones): la app se ve limpia
  // y la barra de navegación se queda. El modo focus tiene la suya, más
  // agresiva, y al salir vuelve a esta.
  SystemUi.apply();
  SystemUi.applyStyle();
  // El modo manual no se repone solo: si el usuario baja las notificaciones o
  // cambia de app, la barra vuelve y hay que esconderla otra vez.
  StatusBarKeeper().start();

  // Las células y el logo de la pantalla de carga se van decodificando ya, en
  // paralelo al arranque: para cuando la pantalla aparezca (después de
  // restaurar la sesión) ya están listas y entran de una, en vez de ir
  // apareciendo a trompicones. Sin await: no debe retrasar el primer frame.
  unawaited(LoadingScreenImages.precache());

  final authService = AuthService();
  final apiService = ApiService(authService);
  // IA (mapas, flashcards y resúmenes): comparte la sesión con ApiService para
  // que el JWT se renueve en un único sitio.
  final iaService = IaService(
    token: apiService.validToken,
    baseUrl: AppConfig.apiBaseUrl,
    client: apiService.clienteConSesion,
  );
  // Resúmenes activos: comparte la sesión con ApiService (JWT renovado en un único sitio).
  final resumenesApi = ResumenesApi(
    token: apiService.validToken,
    baseUrl: AppConfig.apiBaseUrl,
    client: apiService.clienteConSesion,
  );
  // Generación de resúmenes con IA (usa la capa de IA de la fase 0).
  final resumenesIa = ResumenesIa(iaService);

  // Notificaciones locales: inicializa y reprograma el recordatorio del daily
  // si el usuario lo tenía activado (no bloquea el arranque si falla).
  final notifications = NotificationService();
  unawaited(notifications.init().then((_) => notifications.rescheduleIfEnabled()));

  // Enlaces a una sala de Versus (el QR de otro móvil, o el mensaje de
  // WhatsApp). Se escucha desde el arranque porque el enlace puede ser justo lo
  // que ha abierto la app, y entonces llega antes que ninguna pantalla.
  unawaited(VersusLinks.instance.start());

  runApp(MIRDailyApp(
    authService: authService,
    apiService: apiService,
    iaService: iaService,
    resumenesApi: resumenesApi,
    resumenesIa: resumenesIa,
  ));
}

/// Lo que se monta detrás del login, la carga y el onboarding. Por defecto,
/// [MainNavigation]; la APK de variantes (`main_variantes.dart`) pasa la suya.
typedef ArmazonBuilder = Widget Function(BuildContext context, {required bool justOnboarded});

/// La pantalla de carga que se enseña tras el login. Por defecto, [LoadingScreen].
typedef PantallaCargaBuilder = Widget Function(BuildContext context, {required AppWarmup warmup, required VoidCallback onContinue});

/// El onboarding de una cuenta nueva. Por defecto, [OnboardingScreen].
typedef OnboardingBuilder = Widget Function(BuildContext context, {required VoidCallback onFinished, required VoidCallback onSkip});

class MIRDailyApp extends StatelessWidget {
  final AuthService authService;
  final ApiService apiService;
  final IaService iaService;
  final ResumenesApi resumenesApi;
  final ResumenesIa resumenesIa;

  /// `null` = la app de siempre ([MainNavigation]).
  final ArmazonBuilder? armazon;

  /// `null` = la pantalla de carga de siempre ([LoadingScreen]).
  final PantallaCargaBuilder? pantallaCarga;

  /// `null` = el onboarding de siempre ([OnboardingScreen]).
  final OnboardingBuilder? onboarding;

  /// `null` = la música de siempre. La APK de variantes lo pasa para que la D (Seda) suene con
  /// su propio tema de carga (ver `variantes/d_seda/musica_seda.dart`); devolver `null` es lo de
  /// siempre.
  final TemaDeCarga? Function()? temaDeCarga;

  /// Los discos del tocadiscos (`features/musica/`). `null` = el catálogo de siempre. La APK de
  /// variantes pasa el de Seda, que solo tiene discos con la D puesta (las demás suenan como
  /// siempre) y lleva delante el disco propio de la D.
  final ValueListenable<CatalogoMusica>? catalogoMusica;

  const MIRDailyApp({
    super.key,
    required this.authService,
    required this.apiService,
    required this.iaService,
    required this.resumenesApi,
    required this.resumenesIa,
    this.armazon,
    this.pantallaCarga,
    this.onboarding,
    this.temaDeCarga,
    this.catalogoMusica,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Capa backend (sobre diario real)
        Provider<ApiService>.value(value: apiService),
        // IA (mapas, flashcards, resúmenes). Sin UI propia: la consumen las fases 2/6/7.
        Provider<IaService>.value(value: iaService),
        // Resúmenes activos (fase 1): la consumen sus pantallas.
        Provider<ResumenesApi>.value(value: resumenesApi),
        // Resúmenes con IA (fase 2): generación desde documentos.
        Provider<ResumenesIa>.value(value: resumenesIa),
        // Carpetas del material (asignatura y tema): dónde se guarda lo creado con IA.
        Provider<CarpetasApi>(
          create: (_) => CarpetasApi(token: apiService.validToken, baseUrl: AppConfig.apiBaseUrl, client: apiService.clienteConSesion),
        ),
        // Mapas mentales: directo a Supabase (tabla mind_maps), con la misma sesión.
        Provider<MapasApi>(
          create: (_) => MapasApi(
            token: apiService.validToken,
            supabaseUrl: AppConfig.supabaseUrl,
            anonKey: AppConfig.supabaseAnonKey,
            client: apiService.clienteConSesion,
          ),
        ),
        // Reportar pregunta (POST /api/reports): lo abre el botón de cada pantalla de preguntas.
        Provider<ReportesApi>(
          create: (_) => ReportesApi(token: apiService.validToken, baseUrl: AppConfig.apiBaseUrl, client: apiService.clienteConSesion),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(
            authService: authService,
            apiService: apiService,
          ),
        ),
        ChangeNotifierProvider(create: (_) => DailyProvider(apiService)),
        // Créditos de IA (saldo y tarifa compartidos). Por cuenta: al cambiar de
        // usuario se olvida el saldo y se vuelve a pedir al abrir algo con IA.
        ChangeNotifierProxyProvider<AuthProvider, CreditosIa>(
          create: (_) => CreditosIa(
            CreditosApi(token: apiService.validToken, baseUrl: AppConfig.apiBaseUrl, client: apiService.clienteConSesion),
          ),
          update: (_, auth, creditos) => creditos!
            ..setUsuario(
              auth.status == AuthStatus.authenticated ? auth.userId : null,
            ),
        ),
        // Bandeja de avisos del servidor: el contador de no leídas de la barra y del Inbox. Por cuenta,
        // como los créditos; al cambiar de cuenta también se olvida qué preguntas se habían reportado.
        ChangeNotifierProxyProvider<AuthProvider, Avisos>(
          create: (_) => Avisos(
            AvisosApi(token: apiService.validToken, baseUrl: AppConfig.apiBaseUrl, client: apiService.clienteConSesion),
          ),
          update: (_, auth, avisos) {
            final usuario = auth.status == AuthStatus.authenticated ? auth.userId : null;
            if (avisos!.usuario != usuario) Reportadas.instancia.olvidar();
            return avisos..setUsuario(usuario);
          },
        ),
        // Nivel, XP, racha y desafíos. Va detrás de AuthProvider porque se
        // enciende y se apaga con la sesión: sin sesión NO pide nada, que en
        // la web era un 401 en cada visita a la portada.
        ChangeNotifierProxyProvider<AuthProvider, ProgressProvider>(
          create: (_) => ProgressProvider(apiService),
          // Va el ID, no un booleano: la referencia de logros y la cola de
          // celebraciones son de una CUENTA, y con solo "hay sesión" el
          // provider no podía distinguir un cambio de usuario de un refresco.
          update: (_, auth, progreso) => progreso!
            ..setUsuario(
              auth.status == AuthStatus.authenticated ? auth.userId : null,
            ),
        ),
        // Tutoriales de la mascota (lo visto vive en la cuenta, como en la web). Va detrás de la sesión
        // y del progreso: es de una cuenta y espera a que se cierre cualquier celebración.
        ChangeNotifierProxyProvider2<AuthProvider, ProgressProvider, Tutoriales>(
          create: (_) => Tutoriales(
            TutorialesApi(token: apiService.validToken, baseUrl: AppConfig.apiBaseUrl, client: apiService.clienteConSesion),
          ),
          update: (_, auth, progreso, tutoriales) => tutoriales!
            ..sincronizar(
              usuario: auth.status == AuthStatus.authenticated ? auth.userId : null,
              perfil: auth.profile,
              celebrando: progreso.celebracionLista,
            ),
        ),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => SavedQuestionsProvider()),
        // Pistas descargadas y ruidos de la música de fondo. No toca disco ni
        // red hasta que se pone un álbum (ver `features/musica/`).
        ChangeNotifierProvider(create: (_) => AlmacenMusica()),
        // Música de fondo. Ver `core/audio/background_music.dart`.
        // Se declara después de SettingsProvider porque lee de él el volumen,
        // el álbum y el interruptor. No arranca sola: la enciende la entrada a
        // la app.
        ChangeNotifierProvider(
          create: (ctx) => BackgroundMusic(
            ctx.read<SettingsProvider>(),
            almacen: ctx.read<AlmacenMusica>(),
            catalogo: catalogoMusica,
          ),
        ),
        // MOCKUP de intro con música. Vive aquí y no dentro de la pantalla de
        // carga porque tiene que seguir sonando durante el onboarding: si la
        // dueña fuera la pantalla, se apagaría al salir de ella.
        Provider<IntroMusic>(
          create: (ctx) => IntroMusic(ctx.read<SettingsProvider>(), tema: temaDeCarga),
          dispose: (_, musica) => musica.dispose(),
        ),
        // Providers locales heredados de v10.6 (Studio, Premium, Perfil, Focus)
        ChangeNotifierProvider(create: (_) => QuizProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => FocusProvider()),
      ],
      child: MaterialApp(
        title: 'MIRDaily',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: StartupGate(armazon: armazon, pantallaCarga: pantallaCarga, onboarding: onboarding),
        // La celebración se monta por ENCIMA del Navigator, no dentro de una
        // pantalla: una meta se puede cumplir en cualquier sitio y no debe
        // depender de quién esté arriba en ese momento. Que no interrumpa lo
        // garantiza el permiso explícito del provider, no dónde vive.
        builder: (context, child) => BuildTag(
          child: Stack(
            textDirection: TextDirection.ltr,
            children: [
              child ?? const SizedBox(),
              const Positioned.fill(child: CelebracionLogros()),
              // El tutorial va encima de la celebración, pero nunca coinciden: espera a que se cierre.
              const Positioned.fill(child: TutorialOverlay()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sello del build en la esquina inferior izquierda, para saber qué versión
/// estás probando. Solo en debug (o si se pasó `--dart-define=BUILD_LABEL`).
class BuildTag extends StatelessWidget {
  const BuildTag({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!BuildInfo.visible) return child;
    final pad = MediaQuery.paddingOf(context);
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        child,
        Positioned(
          left: 6,
          bottom: pad.bottom + 4,
          child: IgnorePointer(
            child: Opacity(
              opacity: 0.55,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  BuildInfo.label,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontFamily: 'monospace',
                    fontFamilyFallback: ['Lexend'],
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Puerta de entrada: muestra la pantalla de carga de v10.5 (con su botón
/// Puerta de entrada. Orden del flujo:
///   login/registro → pantalla de carga ("Continuar") → onboarding → daily.
/// La pantalla de carga aparece SOLO una vez autenticado (tras iniciar sesión
/// o restaurar la sesión), no antes del login. Mientras se restaura la sesión
/// se muestra un splash mínimo.
class StartupGate extends StatefulWidget {
  const StartupGate({super.key, this.armazon, this.pantallaCarga, this.onboarding});

  /// `null` = la app de siempre ([MainNavigation]).
  final ArmazonBuilder? armazon;

  /// `null` = la pantalla de carga de siempre ([LoadingScreen]).
  final PantallaCargaBuilder? pantallaCarga;

  /// `null` = el onboarding de siempre ([OnboardingScreen]).
  final OnboardingBuilder? onboarding;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  // Se ha pasado ya la pantalla de carga de ESTA sesión autenticada.
  bool _continued = false;

  // La precarga de la sesión actual: la lanza la pantalla de carga y su
  // resultado lo aprovecha _OnboardingGate. Se tira al cerrar sesión para que
  // la siguiente entrada vuelva a cargar de cero.
  AppWarmup? _warmup;

  @override
  void initState() {
    super.initState();
    // Restaura la sesión guardada (puede resolver a autenticado o no).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthProvider>().bootstrap();
    });
  }

  @override
  void dispose() {
    _warmup?.dispose();
    super.dispose();
  }

  /// Solo tiene sentido con sesión: sin ella no hay daily que pedir.
  AppWarmup _warmupFor(BuildContext context) {
    return _warmup ??= AppWarmup(
      auth: context.read<AuthProvider>(),
      daily: context.read<DailyProvider>(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = context.watch<AuthProvider>().status;

    // Durante el cruce, las dos pantallas están a media opacidad y deja de
    // taparse lo que hay detrás: la ventana de Android, que en modo oscuro es
    // negra (ver NormalTheme en values-night/styles.xml). Sin este fondo, la
    // transición se oscurece por en medio.
    return ColoredBox(
      color: AppColors.background,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: switch (status) {
          // Restaurando sesión: splash breve (no la pantalla de carga completa,
          // para no mostrarla a quien va a acabar en el login).
          AuthStatus.unknown => const Scaffold(
              backgroundColor: AppColors.background,
              body: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            ),
          // Sin sesión: directo al login/registro (sin carga previa).
          AuthStatus.unauthenticated => _loginResettingContinue(),
          // Autenticado: primero la pantalla de carga (que es donde se carga de
          // verdad) y, al continuar, la app ya lista.
          AuthStatus.authenticated => _continued
              ? _OnboardingGate(warmup: _warmupFor(context), armazon: widget.armazon, onboarding: widget.onboarding)
              : widget.pantallaCarga?.call(
                    context,
                    warmup: _warmupFor(context),
                    onContinue: () => setState(() => _continued = true),
                  ) ??
                  LoadingScreen(
                  warmup: _warmupFor(context),
                  // La intro NO se apaga aquí: si toca onboarding, sigue
                  // sonando durante él. Quien la apaga (y quien enciende la
                  // música de fondo) es _OnboardingGate, cuando la app
                  // arranca de verdad.
                  onContinue: () => setState(() => _continued = true),
                ),
        },
      ),
    );
  }

  /// Muestra el login y, si veníamos de una sesión anterior, resetea el flag
  /// para que al volver a iniciar sesión se muestre de nuevo la carga.
  Widget _loginResettingContinue() {
    if (_continued || _warmup != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // Solo se suelta la referencia (la precarga de la sesión anterior ya no
        // vale): no se hace dispose porque la pantalla de carga saliente puede
        // seguir viva unos frames dentro del AnimatedSwitcher y aún escucharlo.
        _warmup = null;
        // MOCKUP de música: la de fondo es de la app, no del login. Se para y
        // queda lista para volver a arrancar; y la intro vuelve a estar
        // disponible, porque la siguiente cuenta pasará otra vez por la
        // pantalla de carga.
        context.read<BackgroundMusic>().stopForNewSession();
        if (_continued) setState(() => _continued = false);
      });
    }
    return const LoginScreen();
  }
}

/// Entre login y la app: si el usuario aún no completó el onboarding (y no lo
/// ha pospuesto), muestra el asistente; si no, la app normal.
class _OnboardingGate extends StatefulWidget {
  const _OnboardingGate({required this.warmup, this.armazon, this.onboarding});

  final AppWarmup warmup;
  final ArmazonBuilder? armazon;
  final OnboardingBuilder? onboarding;

  @override
  State<_OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<_OnboardingGate> {
  static const _kDeferredKey = 'onboarding.deferred';
  bool _prefsLoaded = false;
  bool _deferred = false;

  @override
  void initState() {
    super.initState();

    // Camino normal: la pantalla de carga ya leyó las prefs, así que se decide
    // aquí mismo y no llega a pintarse el spinner de más abajo.
    final warm = widget.warmup.prefs;
    if (warm != null) {
      _deferred = warm.getBool(_kDeferredKey) ?? false;
      _prefsLoaded = true;
      return;
    }

    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _deferred = p.getBool(_kDeferredKey) ?? false;
        _prefsLoaded = true;
      });
    });
  }

  Future<void> _defer() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kDeferredKey, true);
    if (mounted) setState(() => _deferred = true);
  }

  /// MOCKUP de música: apaga la intro y arranca la de fondo.
  ///
  /// Se llama desde `build`, así que se hace una sola vez y en el frame
  /// siguiente: tocar providers en mitad de un build es pedir problemas.
  bool _relevoHecho = false;

  void _relevoDeMusica() {
    if (_relevoHecho) return;
    _relevoHecho = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<IntroMusic>().fadeOutAndStop();
      context.read<BackgroundMusic>().start();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        // Esperamos a saber el estado del perfil y de las prefs.
        if (!_prefsLoaded || !auth.profileChecked) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          );
        }
        if (auth.needsOnboarding && !_deferred) {
          // La intro sigue sonando: el onboarding es la continuación de la
          // entrada, no la app todavía.
          final propio = widget.onboarding;
          if (propio != null) return propio(context, onFinished: () {}, onSkip: _defer);
          return OnboardingScreen(
            onFinished: () {}, // el cambio de perfil ya re-enruta a la app
            onSkip: _defer,
          );
        }
        // Aquí empieza la app de verdad: se apaga la intro con su fundido y
        // entra la música de fondo. Este es el único punto por el que se pasa
        // tanto si hubo onboarding como si no.
        _relevoDeMusica();
        // Entrada especial (marcada y lenta) solo si acaba de terminar el
        // onboarding en esta sesión.
        final armazon = widget.armazon;
        if (armazon != null) {
          return armazon(context, justOnboarded: auth.onboardingJustCompleted);
        }
        return MainNavigation(justOnboarded: auth.onboardingJustCompleted);
      },
    );
  }
}
