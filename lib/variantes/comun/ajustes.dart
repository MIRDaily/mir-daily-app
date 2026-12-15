import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/build_info.dart';
import '../../core/config/app_config.dart';
import '../../core/models/models.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/daily_provider.dart';
import '../../core/providers/progress_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/responsive/adaptive_modal.dart';
import '../../core/services/api_service.dart';
import '../../core/services/avisos_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../features/onboarding/screens/onboarding_screen.dart';
import '../../features/profile/screens/avisos_screen.dart';
import '../../features/profile/screens/creditos_screen.dart';
import '../../features/profile/widgets/privacy_sheet.dart';
import '../../features/profile/widgets/profile_card.dart';
import '../../features/profile/widgets/profile_card_fields.dart';
import '../../features/profile/widgets/profile_editor_sheet.dart';
import '../../features/quiz/widgets/pack_style_selector.dart';
import '../../features/tutorial/ajustes_tutoriales.dart';
import '../../features/tutorial/tutoriales_controller.dart';
import '../../shared/sticker/sticker.dart';
import '../d_seda/bienvenida_seda.dart';
import 'destinos.dart';
import 'selector_variantes.dart';
import 'variante.dart';

// Los ajustes y la cuenta, una sola vez para las tres variantes. Cada variante los PINTA a su
// manera (filas de pegatina, cristal o índice de periódico) y el buscador de la C los encuentra;
// lo que hace cada uno es lo mismo que en el Perfil de la app de siempre, con las mismas hojas.

enum GrupoAjuste { cuenta, preferencias, jugabilidad, sonido, pruebas }

extension GrupoAjusteX on GrupoAjuste {
  String get titulo => switch (this) {
        GrupoAjuste.cuenta => 'Cuenta',
        GrupoAjuste.preferencias => 'Preferencias',
        GrupoAjuste.jugabilidad => 'Jugabilidad',
        GrupoAjuste.sonido => 'Sonido y música',
        GrupoAjuste.pruebas => 'Pruebas de desarrollo',
      };
}

/// Una fila de ajustes: qué es, cómo se ve su estado y qué hace al tocarla.
class EntradaAjuste {
  final String id;
  final GrupoAjuste grupo;
  final String titulo;
  final String? subtitulo;
  final IconData icono;
  final Color color;

  /// Si la fila es un interruptor, su valor (y [alCambiar]).
  final bool? interruptor;
  final ValueChanged<bool>? alCambiar;

  /// Un número en globo (las no leídas del Inbox).
  final int globo;
  final VoidCallback alTocar;
  final List<String> claves;

  const EntradaAjuste({
    required this.id,
    required this.grupo,
    required this.titulo,
    required this.icono,
    required this.color,
    required this.alTocar,
    this.subtitulo,
    this.interruptor,
    this.alCambiar,
    this.globo = 0,
    this.claves = const [],
  });
}

String nombreEstiloSobre(PackOpeningStyle estilo) => switch (estilo) {
      PackOpeningStyle.tear => 'Rasgar',
      PackOpeningStyle.burst => 'Apretar',
      PackOpeningStyle.twist => 'Retorcer',
    };

String _comoSeAbre(PackOpeningStyle estilo) => switch (estilo) {
      PackOpeningStyle.tear =>
        'Desliza el dedo por la costura de arriba, donde pasa la tijera. El sobre se abre y la tapa sale volando.',
      PackOpeningStyle.burst =>
        'Mantén el dedo apretando el sobre. Se hincha, tiembla cada vez más y revienta en dos con confeti.',
      PackOpeningStyle.twist =>
        'Gira el dedo alrededor del sobre, en cualquier sentido. Se retuerce como un caramelo hasta romperse por el cuello.',
    };

/// Todas las filas, en el orden del Perfil de siempre. Con [escuchar] (en un `build`) la fila se
/// redibuja al cambiar su estado; el buscador de la C las pide una vez, sin escuchar.
List<EntradaAjuste> entradasAjustes(BuildContext context, {bool escuchar = true}) {
  final ajustes = Provider.of<SettingsProvider>(context, listen: escuchar);
  final variante = Provider.of<VarianteActual?>(context, listen: escuchar);
  Tutoriales? tutoriales;
  try {
    tutoriales = Provider.of<Tutoriales?>(context, listen: escuchar);
  } on ProviderNotFoundException {
    tutoriales = null;
  }
  int noLeidas = 0;
  try {
    noLeidas = Provider.of<Avisos?>(context, listen: escuchar)?.noLeidas ?? 0;
  } on ProviderNotFoundException {
    noLeidas = 0;
  }

  return [
    EntradaAjuste(
      id: 'avatar',
      grupo: GrupoAjuste.cuenta,
      titulo: 'Editar avatar',
      subtitulo: 'Cambia tu imagen',
      icono: Icons.edit_outlined,
      color: Colors.teal,
      claves: const ['foto', 'imagen'],
      alTocar: () => abrirSelectorAvatar(context),
    ),
    EntradaAjuste(
      id: 'datos',
      grupo: GrupoAjuste.cuenta,
      titulo: 'Editar tus datos',
      subtitulo: 'Usuario, bio, objetivo, curso, universidad…',
      icono: Icons.badge_outlined,
      color: AppColors.primary,
      claves: const ['usuario', 'bio', 'universidad', 'curso', 'nombre'],
      alTocar: () => abrirEditorDatos(context),
    ),
    EntradaAjuste(
      id: 'rehacer',
      grupo: GrupoAjuste.cuenta,
      titulo: 'Rehacer el perfil entero',
      subtitulo: 'Vuelve a pasar por el alta',
      icono: Icons.assignment_ind_outlined,
      color: AppColors.slate,
      claves: const ['onboarding', 'alta'],
      alTocar: () => abrirRehacerPerfil(context),
    ),
    EntradaAjuste(
      id: 'creditos',
      grupo: GrupoAjuste.cuenta,
      titulo: 'Créditos de IA',
      subtitulo: 'Saldo, qué gasta y movimientos',
      icono: Icons.bolt_rounded,
      color: const Color(0xFFC9A227),
      claves: const ['saldo', 'ia', 'creditos'],
      alTocar: () => abrirPantalla(context, const CreditosScreen()),
    ),
    EntradaAjuste(
      id: 'inbox',
      grupo: GrupoAjuste.cuenta,
      titulo: 'Inbox',
      subtitulo: 'Mensajes y avisos',
      icono: Icons.inbox_rounded,
      color: Colors.blueAccent,
      globo: noLeidas,
      claves: const ['avisos', 'mensajes', 'notificaciones', 'bandeja'],
      alTocar: () => abrirPantalla(context, const AvisosScreen()),
    ),
    EntradaAjuste(
      id: 'ayuda',
      grupo: GrupoAjuste.cuenta,
      titulo: 'Ayuda (FAQ)',
      icono: Icons.help_outline_rounded,
      color: Colors.purpleAccent,
      claves: const ['faq', 'preguntas', 'soporte'],
      alTocar: () => abrirAyuda(context),
    ),
    EntradaAjuste(
      id: 'notificaciones',
      grupo: GrupoAjuste.preferencias,
      titulo: 'Notificaciones',
      subtitulo: 'Recordatorio del daily',
      icono: Icons.notifications_outlined,
      color: Colors.orange,
      claves: const ['recordatorio', 'aviso', 'hora'],
      alTocar: () => abrirNotificaciones(context),
    ),
    EntradaAjuste(
      id: 'privacidad',
      grupo: GrupoAjuste.preferencias,
      titulo: 'Privacidad',
      subtitulo: 'Textos legales y eliminar cuenta',
      icono: Icons.privacy_tip_outlined,
      color: Colors.indigo,
      claves: const ['legal', 'eliminar', 'borrar cuenta', 'datos'],
      alTocar: () => openPrivacySheet(context),
    ),
    // «Barra de navegación» de la app de siempre: aquí no hay barra; lo que se elige es la variante.
    EntradaAjuste(
      id: 'navegacion',
      grupo: GrupoAjuste.preferencias,
      titulo: 'Navegación',
      subtitulo: variante == null
          ? 'Variantes A · B · C'
          : 'Variante ${variante.valor.letra} · ${variante.valor.nombre}${variante.fija ? ' (app aparte)' : ''}',
      icono: Icons.dashboard_customize_outlined,
      color: AppColors.primaryDark,
      claves: const ['variante', 'barra', 'cartera', 'orbita', 'hoy'],
      alTocar: () => abrirSelectorVariantes(context),
    ),
    if (tutoriales != null)
      EntradaAjuste(
        id: 'tutoriales',
        grupo: GrupoAjuste.preferencias,
        titulo: 'Tutoriales',
        subtitulo: tutoriales.activos ? 'La mascota te enseña cada pantalla' : 'Apagados',
        icono: Icons.school_outlined,
        color: const Color(0xFFD68C7F),
        interruptor: tutoriales.activos,
        alCambiar: tutoriales.setActivos,
        claves: const ['mascota', 'ayuda', 'guia'],
        alTocar: () => abrirAjustesTutoriales(context),
      ),
    EntradaAjuste(
      id: 'novedades',
      grupo: GrupoAjuste.preferencias,
      titulo: 'Novedades',
      subtitulo: 'Versión ${BuildInfo.label}',
      icono: Icons.new_releases_outlined,
      color: AppColors.secondary,
      claves: const ['version', 'build'],
      alTocar: () => abrirNovedades(context),
    ),
    EntradaAjuste(
      id: 'sobre',
      grupo: GrupoAjuste.jugabilidad,
      titulo: 'Apertura del sobre',
      subtitulo: nombreEstiloSobre(ajustes.packOpeningStyle),
      icono: Icons.auto_awesome_rounded,
      color: AppColors.primaryDark,
      claves: const ['rasgar', 'apretar', 'retorcer', 'sobre', 'animacion'],
      alTocar: () => abrirAperturaSobre(context),
    ),
    EntradaAjuste(
      id: 'musica',
      grupo: GrupoAjuste.sonido,
      titulo: 'Música de fondo',
      subtitulo: ajustes.backgroundMusic ? 'Suena al navegar; se calla al responder' : 'Apagada',
      icono: Icons.graphic_eq_rounded,
      color: const Color(0xFF6B8EB8),
      interruptor: ajustes.backgroundMusic,
      alCambiar: ajustes.setBackgroundMusic,
      claves: const ['sonido', 'volumen', 'musica'],
      alTocar: () => ajustes.setBackgroundMusic(!ajustes.backgroundMusic),
    ),
    EntradaAjuste(
      id: 'musica_carga',
      grupo: GrupoAjuste.sonido,
      titulo: 'Música de la pantalla de carga',
      subtitulo: ajustes.introMusic ? 'Suena la musiquilla al abrir la app' : 'Apagada',
      icono: Icons.music_note_outlined,
      color: const Color(0xFF8E6BB8),
      interruptor: ajustes.introMusic,
      alCambiar: ajustes.setIntroMusic,
      claves: const ['intro', 'sonido', 'musica'],
      alTocar: () => ajustes.setIntroMusic(!ajustes.introMusic),
    ),
    if (BuildInfo.visible)
      EntradaAjuste(
        id: 'simular',
        grupo: GrupoAjuste.pruebas,
        titulo: 'Simular metas cumplidas',
        subtitulo: 'Ver las animaciones sin conseguirlas',
        icono: Icons.celebration_outlined,
        color: AppColors.gold,
        claves: const ['celebracion', 'logros', 'nivel'],
        alTocar: () => abrirSimuladorLogros(context),
      ),
  ];
}

/// Agrupadas y en orden, para pintarlas por bloques.
Map<GrupoAjuste, List<EntradaAjuste>> porGrupo(List<EntradaAjuste> entradas) {
  final m = <GrupoAjuste, List<EntradaAjuste>>{};
  for (final g in GrupoAjuste.values) {
    final del = entradas.where((e) => e.grupo == g).toList();
    if (del.isNotEmpty) m[g] = del;
  }
  return m;
}

// ===========================================================================
// Hojas (las mismas acciones que el Perfil de siempre)
// ===========================================================================

Widget imagenAvatar(int avatarId) => Image.network(
      AppConfig.avatarUrl(avatarId),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stack) => Container(
        color: AppColors.primary.withValues(alpha: 0.1),
        child: const Center(child: Icon(Icons.person, size: 40, color: AppColors.primary)),
      ),
    );

void abrirSelectorAvatar(BuildContext context) {
  final auth = context.read<AuthProvider>();
  final actual = auth.profile?.avatarId ?? 1;
  final mensajero = ScaffoldMessenger.maybeOf(context);
  showAdaptiveModal<void>(
    context: context,
    dialogMaxWidth: 480,
    builder: (hoja) => Container(
      padding: const EdgeInsets.all(24),
      height: 480,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Asa(),
          const SizedBox(height: 20),
          const Text('Elige tu avatar',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          const Text('Selecciona una imagen que te represente.',
              style: TextStyle(fontSize: 15, color: AppColors.textSecondary)),
          const SizedBox(height: 24),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: AppConfig.avatarCatalog.length,
              itemBuilder: (context, i) {
                final id = AppConfig.avatarCatalog[i];
                return GestureDetector(
                  onTap: () async {
                    Navigator.pop(hoja);
                    final ok = await auth.updateAvatar(id);
                    if (!ok) {
                      mensajero?.showSnackBar(const SnackBar(
                        content: Text('No se pudo actualizar el avatar'),
                        behavior: SnackBarBehavior.floating,
                      ));
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: actual == id
                          ? Border.all(color: AppColors.primary, width: 3)
                          : Border.all(color: Colors.grey.shade200, width: 1),
                    ),
                    child: ClipRRect(borderRadius: BorderRadius.circular(13), child: imagenAvatar(id)),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> abrirEditorDatos(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final perfil = auth.profile;
  if (perfil == null) return;
  final guardado = await showProfileEditor(context, perfil);
  if (guardado) auth.refreshProfile();
}

void abrirRehacerPerfil(BuildContext context) {
  final auth = context.read<AuthProvider>();
  final navegador = Navigator.of(context, rootNavigator: true);
  // La D rehace el perfil con su propia bienvenida (en modo edición), que entra fundiéndose.
  if (Provider.of<VarianteActual?>(context, listen: false)?.valor == Variante.d) {
    navegador.push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => BienvenidaSeda(
        edicion: true,
        onFinished: () {
          if (navegador.canPop()) navegador.pop();
          auth.refreshProfile();
        },
        onSkip: () {
          if (navegador.canPop()) navegador.pop();
        },
      ),
      transitionsBuilder: (_, a, __, hijo) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: hijo),
      ),
    ));
    return;
  }
  navegador.push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => OnboardingScreen(
      celebrateDaily: false,
      onFinished: () {
        if (navegador.canPop()) navegador.pop();
        auth.refreshProfile();
      },
      onSkip: () {
        if (navegador.canPop()) navegador.pop();
      },
    ),
  ));
}

Future<Set<CardField>?> abrirCamposCarne(BuildContext context, Set<CardField> actuales) async {
  final elegidos = await showCardFieldPicker(context, actuales);
  if (elegidos != null) await CardFieldPrefs.save(elegidos);
  return elegidos;
}

void abrirNotificaciones(BuildContext context) {
  showAdaptiveModal<void>(context: context, builder: (_) => const HojaNotificaciones());
}

void abrirAyuda(BuildContext context) {
  // En la app de siempre esta fila todavía no lleva a nada (onTap vacío). Aquí lo dice.
  _hojaSimple(
    context,
    titulo: 'Ayuda (FAQ)',
    texto: 'Las preguntas frecuentes llegan pronto. Mientras tanto, la mascota te explica cada pantalla: '
        'puedes volver a verla en Tutoriales.',
  );
}

void abrirNovedades(BuildContext context) {
  final v = context.read<VarianteActual?>()?.valor;
  _hojaSimple(
    context,
    titulo: 'Novedades',
    texto: 'Versión ${BuildInfo.label}.\n\nEsta es la app de pruebas de navegación: '
        'tres formas distintas de moverse por MIRDaily con el mismo daily de siempre. '
        '${v == null ? '' : 'Ahora mismo usas la ${v.letra} · ${v.nombre}. '}'
        '${(context.read<VarianteActual?>()?.fija ?? false) ? 'Las otras dos variantes son apps aparte.' : 'Puedes cambiar en Perfil → Navegación o con la pastilla A·B·C.'}',
  );
}

void _hojaSimple(BuildContext context, {required String titulo, required String texto}) {
  showAdaptiveModal<void>(
    context: context,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Asa(),
            const SizedBox(height: 18),
            Text(titulo, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: kInk)),
            const SizedBox(height: 8),
            Text(texto, style: const TextStyle(fontSize: 14, height: 1.45, color: AppColors.textSecondary)),
          ],
        ),
      ),
    ),
  );
}

void abrirAperturaSobre(BuildContext context) {
  final ajustes = context.read<SettingsProvider>();
  showAdaptiveModal<void>(
    context: context,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Apertura del sobre', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: kInk)),
            const SizedBox(height: 4),
            const Text(
              'Las tres acaban en las mismas cinco cartas y en el mismo quiz. Lo único que cambia es el gesto.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Consumer<SettingsProvider>(
              builder: (_, a, __) => Column(
                children: [
                  Center(child: PackStyleSelector(value: a.packOpeningStyle, onChanged: ajustes.setPackOpeningStyle)),
                  const SizedBox(height: 18),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Text(
                      _comoSeAbre(a.packOpeningStyle),
                      key: ValueKey(a.packOpeningStyle),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13.5, height: 1.45, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}

void abrirSimuladorLogros(BuildContext context) {
  final progreso = context.read<ProgressProvider>();
  const opciones = [
    (SimulacionLogro.desafio, 'Un desafío', 'Aviso arriba, se va solo a los 4,6 s', Icons.task_alt_rounded),
    (SimulacionLogro.desafiosAMontones, 'Tres desafíos de golpe', 'Para ver cómo se apilan los avisos', Icons.layers_outlined),
    (SimulacionLogro.nivel, 'Subir de nivel', 'Un peldaño: barra, insignia y chispas', Icons.trending_up_rounded),
    (SimulacionLogro.rango, 'Cambiar de rango', 'Dos peldaños encadenados, hasta Residente R1', Icons.military_tech_outlined),
    (SimulacionLogro.racha, 'Hito de racha', '30 días: la llama en su color final', Icons.local_fire_department_rounded),
    (SimulacionLogro.todo, 'Todo a la vez', 'Tarjeta primero y avisos después: el relevo', Icons.auto_awesome_rounded),
  ];
  showAdaptiveModal<void>(
    context: context,
    builder: (hoja) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Simular metas cumplidas', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: kInk)),
            const SizedBox(height: 4),
            const Text(
              'No suma XP ni toca el servidor: solo dispara la celebración para poder verla. La hoja se cierra y sale encima.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            for (final o in opciones)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: StickerCard(
                  depth: 3,
                  radius: 14,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  onTap: () {
                    Navigator.of(hoja).pop();
                    progreso.simularLogro(o.$1);
                  },
                  child: Row(children: [
                    Icon(o.$4, size: 20, color: AppColors.primaryDark),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(o.$2, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: kInk)),
                        const SizedBox(height: 1),
                        Text(o.$3, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ]),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

void confirmarCerrarSesion(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (dialogo) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      title: const Text('Cerrar sesión'),
      content: const Text('Volverás a la pantalla de inicio de sesión.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogo),
          child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
          onPressed: () async {
            Navigator.pop(dialogo);
            context.read<DailyProvider>().reset();
            await context.read<AuthProvider>().signOut();
          },
          child: const Text('Cerrar sesión'),
        ),
      ],
    ),
  );
}

class _Asa extends StatelessWidget {
  const _Asa();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
        ),
      );
}

/// El recordatorio del daily: el mismo panel que el de Perfil → Notificaciones.
class HojaNotificaciones extends StatefulWidget {
  const HojaNotificaciones({super.key});

  @override
  State<HojaNotificaciones> createState() => _HojaNotificacionesState();
}

class _HojaNotificacionesState extends State<HojaNotificaciones> {
  final _servicio = NotificationService();
  bool _cargando = true;
  bool _activo = false;
  bool _ocupado = false;
  TimeOfDay _hora = const TimeOfDay(hour: 10, minute: 0);

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final activo = await _servicio.isEnabled();
    final hora = await _servicio.reminderTime();
    if (!mounted) return;
    setState(() {
      _activo = activo;
      _hora = hora;
      _cargando = false;
    });
  }

  Future<void> _cambiar(bool valor) async {
    setState(() => _ocupado = true);
    if (valor) {
      final ok = await _servicio.enableDailyReminder(_hora);
      if (!mounted) return;
      setState(() {
        _activo = ok;
        _ocupado = false;
      });
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Activa el permiso de notificaciones para recibir el recordatorio.'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } else {
      await _servicio.disableDailyReminder();
      if (!mounted) return;
      setState(() {
        _activo = false;
        _ocupado = false;
      });
    }
  }

  Future<void> _elegirHora() async {
    final hora = await showTimePicker(context: context, initialTime: _hora, helpText: 'Hora del recordatorio');
    if (hora == null) return;
    setState(() => _hora = hora);
    if (_activo) {
      setState(() => _ocupado = true);
      await _servicio.enableDailyReminder(hora);
      if (mounted) setState(() => _ocupado = false);
    }
  }

  String _fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Asa(),
            const SizedBox(height: 18),
            const Text('Notificaciones',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
            const SizedBox(height: 4),
            const Text('Recibe un aviso diario cuando tu sobre del daily esté listo.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5)),
            const SizedBox(height: 18),
            if (_cargando)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else ...[
              // Material (y no una caja con color): los ListTile pintan sobre el Material más cercano, y
              // con una caja de color en medio no se verían sus salpicaduras.
              Material(
                color: AppColors.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: AppColors.border),
                ),
                child: Column(children: [
                  SwitchListTile(
                    value: _activo,
                    onChanged: _ocupado ? null : _cambiar,
                    activeThumbColor: AppColors.primary,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: const Text('Recordatorio del daily',
                        style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    subtitle: const Text('Un aviso cada día', style: TextStyle(color: AppColors.textSecondary)),
                  ),
                  if (_activo) ...[
                    const Divider(height: 1, color: AppColors.border),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      leading: const Icon(Icons.schedule_rounded, color: AppColors.textSecondary),
                      title: const Text('Hora del aviso',
                          style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                      trailing: Text(_fmt(_hora),
                          style: const TextStyle(
                              color: AppColors.primaryDark, fontWeight: FontWeight.w800, fontSize: 16)),
                      onTap: _ocupado ? null : _elegirHora,
                    ),
                  ],
                ]),
              ),
              const SizedBox(height: 10),
              const Text(
                'El recordatorio se programa en tu dispositivo. Puedes cambiar la hora o desactivarlo cuando quieras.',
                style: TextStyle(color: AppColors.textLight, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// El volumen de la música de fondo: se oye cambiar en directo y se guarda al soltar.
class VolumenMusica extends StatelessWidget {
  const VolumenMusica({super.key, this.claro = true});

  /// `false` para pintarlo sobre fondo oscuro (variante B).
  final bool claro;

  @override
  Widget build(BuildContext context) {
    final a = context.watch<SettingsProvider>();
    final texto = claro ? AppColors.textPrimary : Colors.white;
    final suave = claro ? AppColors.textLight : Colors.white54;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Text('Volumen de la música', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: texto)),
          const Spacer(),
          Text('${(a.backgroundMusicVolume * 100).round()}%',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: suave)),
        ]),
        Row(children: [
          Icon(Icons.volume_mute_rounded, size: 18, color: suave),
          Expanded(
            child: Slider(
              value: a.backgroundMusicVolume,
              activeColor: AppColors.primary,
              onChanged: (v) => context.read<SettingsProvider>().setBackgroundMusicVolume(v, persist: false),
              onChangeEnd: (v) => context.read<SettingsProvider>().setBackgroundMusicVolume(v),
            ),
          ),
          Icon(Icons.volume_up_rounded, size: 18, color: suave),
        ]),
      ],
    );
  }
}

// ===========================================================================
// El carné y las cifras de la cabecera del Perfil
// ===========================================================================

/// Lo que el Perfil pide al entrar (y al tirar para recargar): el perfil, el progreso y el mapa de
/// actividad (racha, récord y dailys). Lo crea la portada de Perfil de cada variante.
class PerfilVivo extends ChangeNotifier {
  PerfilVivo(this._context);

  final BuildContext _context;
  ActivityHeatmap? heatmap;
  Set<CardField> campos = CardFieldPrefs.todos;
  bool _vivo = true;

  /// Como el Perfil de siempre: lo pide tras el primer fotograma (pedirlo en plena construcción
  /// avisaría a los providers mientras se construyen).
  void cargarTrasElFotograma() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_vivo) cargar();
    });
  }

  Future<void> cargar() async {
    CardFieldPrefs.load().then((c) {
      campos = c;
      if (_vivo) notifyListeners();
    });
    _context.read<AuthProvider>().refreshProfile();
    _context.read<ProgressProvider>().refresh();
    try {
      final h = await _context.read<ApiService>().getActivityHeatmap();
      heatmap = h;
      if (_vivo) notifyListeners();
    } catch (_) {}
  }

  void ponerCampos(Set<CardField> c) {
    campos = c;
    notifyListeners();
  }

  @override
  void dispose() {
    _vivo = false;
    super.dispose();
  }
}

String? _estatusDe(UserProfile? p) {
  final curso = p?.medicalYear;
  if (curso == null) return null;
  if (curso == 0) return 'Médico/a';
  return '$cursoº';
}

/// El carné plastificado de siempre (`ProfileCard`) con los datos de la cuenta y sus toques: el
/// avatar lo cambia, la bio abre el editor y el engranaje elige los campos.
class CarneUsuario extends StatelessWidget {
  const CarneUsuario({super.key, required this.vivo});

  final PerfilVivo vivo;

  @override
  Widget build(BuildContext context) {
    final perfil = context.watch<AuthProvider>().profile;
    final campos = context.select<PerfilVivo?, Set<CardField>?>((v) => v?.campos) ?? vivo.campos;
    final usuario = perfil?.username;
    return ProfileCard(
      name: perfil?.fullName ?? 'Doctor/a',
      handle: (usuario != null && usuario.isNotEmpty) ? '@$usuario' : '@usuario_mir',
      avatar: imagenAvatar(perfil?.avatarId ?? 1),
      estatus: _estatusDe(perfil),
      especialidad: perfil?.mirSpecialty,
      universidad: perfil?.university,
      bio: perfil?.bio,
      campos: campos,
      seed: perfil?.id ?? 'mirdaily',
      onTapAvatar: () => abrirSelectorAvatar(context),
      onTapBio: () => abrirEditorDatos(context),
      onTapCampos: () async {
        final c = await abrirCamposCarne(context, vivo.campos);
        if (c != null) vivo.ponerCampos(c);
      },
    );
  }
}

/// Racha, récord y dailys, del mapa de actividad.
({int racha, int record, int dailys}) cifrasDe(ActivityHeatmap? h) =>
    (racha: h?.currentStreak ?? 0, record: h?.longestStreak ?? 0, dailys: h?.totalDailyDays ?? 0);
