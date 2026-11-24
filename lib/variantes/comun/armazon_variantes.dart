import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/progress_provider.dart';
import '../../core/services/api_service.dart';
import '../../core/services/avisos_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../features/navigation/pestana_pedida.dart';
import '../../features/tutorial/tutoriales_controller.dart';
import '../../features/versus/services/versus_links.dart';
import '../a_cartera/armazon_cartera.dart';
import '../b_orbita/armazon_orbita.dart';
import '../c_hoy/armazon_hoy.dart';
import '../d_seda/armazon_seda.dart';
import 'acciones_versus.dart';
import 'secciones.dart';
import 'selector_variantes.dart';
import 'variante.dart';

/// Lo que cuelga de `StartupGate` en la APK de variantes, en lugar de `MainNavigation`.
///
/// Monta la variante elegida y se encarga de lo que tienen que cumplir las tres por igual, que es
/// lo que `MainNavigation` hacía además de pintar la barra:
///  - el atrás de Android: con un tutorial o una celebración encima no cierra la app (con el atrás
///    predictivo de Android 16, si nadie lo reclama, el sistema cierra sin preguntar); el tutorial se
///    salta, como con Escape en la web; y fuera de eso sube un nivel dentro de la variante;
///  - `pestanaPedida` (la bandeja de avisos lleva al daily, por ejemplo), traducida a cada variante;
///  - el contador de avisos al volver a la app;
///  - la pregunta de los recordatorios del daily el primer arranque;
///  - los enlaces a una sala de Versus (antes los recogía la pestaña Versus, que vivía montada al
///    lado del daily; aquí la portada de Versus puede no existir todavía).
///
/// Cambiar de variante solo cambia lo que hay debajo de este widget: los providers, la sesión y el
/// estado del daily (que vive en `DailyProvider`) son los mismos. La nueva variante se monta en el
/// daily.
class ArmazonVariantes extends StatefulWidget {
  const ArmazonVariantes({super.key, this.justOnboarded = false});

  final bool justOnboarded;

  @override
  State<ArmazonVariantes> createState() => _ArmazonVariantesState();
}

class _ArmazonVariantesState extends State<ArmazonVariantes> with SingleTickerProviderStateMixin {
  final PuertoVariante _puerto = PuertoVariante();
  late final AccionesVersus _versus;
  late final VarianteActual _variante;
  late final AnimationController _cambio;
  late Variante _mostrada;
  AppLifecycleListener? _ciclo;

  /// La entrada especial del onboarding es para la primera variante que se ve, no para las demás.
  bool _entradaUsada = false;

  @override
  void initState() {
    super.initState();
    _versus = AccionesVersus(context.read<ApiService>());
    _variante = context.read<VarianteActual>();
    _mostrada = _variante.valor;
    _variante.addListener(_alCambiarVariante);
    _cambio = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 150),
      value: 1,
    );

    pestanaPedida.addListener(_alPedirPestana);
    VersusLinks.instance.pendingPin.addListener(_alEnlaceVersus);
    _ciclo = AppLifecycleListener(
      onResume: () {
        if (mounted) context.read<Avisos?>()?.refrescar();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _alEnlaceVersus();
      _quizaPreguntarRecordatorio();
    });
  }

  @override
  void dispose() {
    _variante.removeListener(_alCambiarVariante);
    pestanaPedida.removeListener(_alPedirPestana);
    VersusLinks.instance.pendingPin.removeListener(_alEnlaceVersus);
    _ciclo?.dispose();
    _cambio.dispose();
    _versus.dispose();
    _puerto.dispose();
    super.dispose();
  }

  Future<void> _alCambiarVariante() async {
    final nueva = _variante.valor;
    if (nueva == _mostrada) return;
    // Primero se va la vieja (rápido) y luego entra la nueva: nunca hay dos variantes montadas a la
    // vez, que serían dos sobres de Flame y dos juegos de anclas del tutorial.
    await _cambio.reverse();
    if (!mounted) return;
    setState(() {
      _mostrada = _variante.valor;
      _entradaUsada = true;
    });
    await _cambio.forward();
  }

  void _alPedirPestana() {
    final p = pestanaPedida.value;
    if (p == null || !mounted) return;
    pestanaPedida.value = null;
    _puerto.irA(seccionDePestana(p));
  }

  void _alEnlaceVersus() {
    final pin = VersusLinks.instance.pendingPin.value;
    if (pin == null || !mounted || _versus.ocupado) return;
    VersusLinks.instance.consume();
    _puerto.irA(Seccion.versus);
    unawaited(_versus.unirse(Navigator.of(context), pin));
  }

  /// La misma pregunta de `MainNavigation._maybePromptNotifications`, una vez por arranque.
  Future<void> _quizaPreguntarRecordatorio() async {
    final servicio = NotificationService();
    if (await servicio.wasPrompted() || await servicio.isEnabled()) return;
    await Future.delayed(const Duration(milliseconds: 1300));
    if (!mounted) return;
    final acepta = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('¿Activar recordatorios?'),
        content: const Text(
          'Te avisaremos cada día cuando tu sobre del daily esté listo, para que no pierdas tu racha.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Ahora no')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Activar'),
          ),
        ],
      ),
    );
    if (acepta == true) {
      final ok = await servicio.enableDailyReminder(await servicio.reminderTime());
      if (mounted && !ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Activa el permiso de notificaciones desde los ajustes del sistema.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else {
      await servicio.disableDailyReminder();
    }
  }

  Widget _variantePara(Variante v) {
    final entrada = widget.justOnboarded && !_entradaUsada;
    return switch (v) {
      Variante.a => ArmazonCartera(puerto: _puerto, justOnboarded: entrada),
      Variante.b => ArmazonOrbita(puerto: _puerto, justOnboarded: entrada),
      Variante.c => ArmazonHoy(puerto: _puerto, justOnboarded: entrada),
      Variante.d => ArmazonSeda(puerto: _puerto, justOnboarded: entrada),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tutorialAbierto = context.select<Tutoriales?, bool>((t) => t?.enCurso != null);
    final celebrando = context.select<ProgressProvider?, bool>((p) => p?.celebracionLista ?? false);

    final curva = CurvedAnimation(parent: _cambio, curve: Curves.easeOutCubic, reverseCurve: Curves.easeIn);
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AccionesVersus>.value(value: _versus),
        Provider<PuertoVariante>.value(value: _puerto),
      ],
      child: ValueListenableBuilder<bool>(
        valueListenable: _puerto.enRaiz,
        builder: (context, enRaiz, child) => PopScope(
          canPop: !tutorialAbierto && !celebrando && enRaiz,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (tutorialAbierto) {
              context.read<Tutoriales?>()?.saltar();
              return;
            }
            // La celebración se cierra con su propio observador.
            if (celebrando) return;
            _puerto.atras();
          },
          child: child!,
        ),
        // Material transparente: da a todo lo que pinta el armazón (lomos, orbe, barra, pastilla) el
        // estilo de texto del tema. Sin él, el texto fuera de un Scaffold sale con el subrayado
        // amarillo de depuración.
        child: Material(
          type: MaterialType.transparency,
          child: ColoredBox(
            color: AppColors.background,
            child: Stack(
              children: [
                Positioned.fill(
                  child: FadeTransition(
                    opacity: curva,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.965, end: 1).animate(curva),
                      child: KeyedSubtree(key: ValueKey(_mostrada), child: _variantePara(_mostrada)),
                    ),
                  ),
                ),
                // En las apps de una sola variante no hay nada que cambiar.
              if (!_variante.fija) const Positioned.fill(child: PastillaVariantes()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
