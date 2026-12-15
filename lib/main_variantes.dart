// Punto de entrada de la APK «MIRDaily variantes» (rama variantes-navegacion).
//
//   flutter build apk --release --target-platform android-arm64 -t lib/main_variantes.dart --flavor todas --dart-define=BUILD_LABEL=VARIANTES
//
// Con `--flavor cartera`, `orbita` u `hoy` sale una app de una sola variante («Cartera», «Órbita»,
// «Hoy»), para tener las tres instaladas a la vez y compararlas.
//
// Es la app de siempre —los mismos servicios, providers, login, carga, onboarding y daily, contra
// producción— con otro armazón detrás de StartupGate: el de las tres variantes de navegación
// (lib/variantes/). lib/main.dart sigue construyendo la app normal.
//
// El arranque repite el de main.dart a propósito, línea a línea: así main.dart no ha tenido que
// cambiar más que para aceptar el armazón.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:provider/provider.dart';

import 'core/build_info.dart';
import 'core/config/app_config.dart';
import 'core/diseno/cabecera_compacta.dart';
import 'core/diseno/medguess_alternativo.dart';
import 'core/diseno/selector_mazos_nuevo.dart';
import 'core/diseno/orden_nuevo.dart';
import 'core/responsive/orientation_lock.dart';
import 'core/services/api_service.dart';
import 'core/services/app_warmup.dart';
import 'core/services/auth_service.dart';
import 'core/services/ia_service.dart';
import 'core/services/notification_service.dart';
import 'core/theme/system_ui.dart';
import 'features/resumenes/resumenes_api.dart';
import 'features/resumenes/resumenes_ia.dart';
import 'features/onboarding/screens/onboarding_screen.dart';
import 'features/splash/loading_screen.dart';
import 'features/versus/services/versus_links.dart';
import 'main.dart';
import 'variantes/comun/armazon_variantes.dart';
import 'variantes/comun/variante.dart';
import 'variantes/d_seda/bienvenida_seda.dart';
import 'variantes/d_seda/carga_seda.dart';
import 'variantes/d_seda/estilo_cabecera_seda.dart';
import 'variantes/d_seda/medguess/medguess_seda.dart';
import 'variantes/d_seda/musica_seda.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(OrientationLock.apply());
  await BuildInfo.load();
  try {
    await FlutterDisplayMode.setHighRefreshRate();
  } catch (_) {}
  SystemUi.apply();
  SystemUi.applyStyle();
  StatusBarKeeper().start();
  unawaited(LoadingScreenImages.precache());

  final authService = AuthService();
  final apiService = ApiService(authService);
  final iaService = IaService(
    token: apiService.validToken,
    baseUrl: AppConfig.apiBaseUrl,
    client: apiService.clienteConSesion,
  );
  final resumenesApi = ResumenesApi(
    token: apiService.validToken,
    baseUrl: AppConfig.apiBaseUrl,
    client: apiService.clienteConSesion,
  );
  final resumenesIa = ResumenesIa(iaService);

  final notifications = NotificationService();
  unawaited(notifications.init().then((_) => notifications.rescheduleIfEnabled()));
  unawaited(VersusLinks.instance.start());

  // Compilada con el sabor de una variante (`--flavor cartera|orbita|hoy`), la app es solo esa.
  // Si no (`--flavor todas`), la última usada (la A la primera vez), leída antes del primer
  // fotograma para que abra directamente en el daily de esa variante, sin un salto.
  final fija = varianteDeSabor(appFlavor);
  final variante = fija != null ? VarianteActual(fija, true) : await VarianteActual.cargar();

  // La música propia de la D (assets/audio/seda/, solo en los sabores `seda` y `todas`) y su
  // tocadiscos. Fuera de la D, o sin temas en las carpetas, suena lo de siempre.
  final musicaSeda = await MusicaSeda.cargar(variante);

  // La cabecera de las herramientas de Studio de la D (la compacta o la de siempre), leída antes del
  // primer fotograma: la elige su Perfil, pero las herramientas se abren aquí, en el Navigator raíz.
  final cabeceraSeda = EstiloCabeceraSeda();
  await cabeceraSeda.cargar();

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider<VarianteActual>.value(value: variante),
      ChangeNotifierProvider<EstiloCabeceraSeda>.value(value: cabeceraSeda),
    ],
    // El orden nuevo de las pantallas de Studio (core/diseno/orden_nuevo.dart), su cabecera compacta
    // (core/diseno/cabecera_compacta.dart), el MedGuess para el móvil
    // (core/diseno/medguess_alternativo.dart) y el selector de mazos de la web
    // (core/diseno/selector_mazos_nuevo.dart), solo en la D. En `todas` siguen a la pastilla; el
    // `child` no se reconstruye, solo lo que lee cada interruptor.
    child: ListenableBuilder(
      listenable: Listenable.merge([variante, cabeceraSeda]),
      builder: (context, app) => OrdenNuevo(
        activo: variante.valor == Variante.d,
        child: CabeceraCompacta(
          activo: variante.valor == Variante.d && cabeceraSeda.compacta,
          child: MedGuessAlternativo(
            pantalla: variante.valor == Variante.d ? medGuessSeda : null,
            child: SelectorMazosNuevo(activo: variante.valor == Variante.d, child: app!),
          ),
        ),
      ),
      child: MIRDailyApp(
        authService: authService,
        apiService: apiService,
        iaService: iaService,
        resumenesApi: resumenesApi,
        resumenesIa: resumenesIa,
        armazon: armazonVariantes,
        pantallaCarga: pantallaCargaVariantes,
        onboarding: onboardingVariantes,
        temaDeCarga: musicaSeda.temaDeCarga,
        catalogoMusica: musicaSeda.catalogo,
      ),
    ),
  ));
}

/// La pantalla de carga: la de la D tiene la suya; las demás, la de siempre.
Widget pantallaCargaVariantes(BuildContext context, {required AppWarmup warmup, required VoidCallback onContinue}) {
  if (context.read<VarianteActual>().valor == Variante.d) return CargaSeda(warmup: warmup, onContinue: onContinue);
  return LoadingScreen(warmup: warmup, onContinue: onContinue);
}

/// El onboarding de una cuenta nueva: la D tiene su bienvenida; las demás, el de siempre.
Widget onboardingVariantes(BuildContext context, {required VoidCallback onFinished, required VoidCallback onSkip}) {
  if (context.read<VarianteActual>().valor == Variante.d) return BienvenidaSeda(onFinished: onFinished, onSkip: onSkip);
  return OnboardingScreen(onFinished: onFinished, onSkip: onSkip);
}

/// El armazón de las variantes, para `MIRDailyApp(armazon: …)`.
Widget armazonVariantes(BuildContext context, {required bool justOnboarded}) =>
    ArmazonVariantes(justOnboarded: justOnboarded);
