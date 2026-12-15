import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/models/models.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/services/api_service.dart';
import '../../features/splash/loading_screen.dart' show LoadingScreenImages;
import 'carga_seda.dart' show AuroraSeda;
import 'piezas_bienvenida.dart';
import 'tema_seda.dart';

// Mismas reglas que la web y el backend (las del onboarding de siempre).
final RegExp _regexUsuario = RegExp(r'^[a-z0-9._]{3,20}$');
final RegExp _regexNombre = RegExp(r'^[A-Za-z0-9 ]{2,16}$');

enum _Paso { bienvenida, nombre, avatar, objetivo, momento }

enum _Usuario { vacio, invalido, comprobando, libre, cogido, error }

/// La bienvenida (onboarding) de la variante D · Seda. Solo la usa la D: el resto de variantes y la
/// app oficial siguen con `OnboardingScreen`.
///
/// Recoge y envía lo mismo que el de siempre, por los mismos endpoints: nombre visible, usuario
/// (con su comprobación de disponibilidad), avatar, objetivo, curso, especialidad y universidad.
/// Cambia cómo se cuenta:
///  - arranca donde lo deja la pantalla de carga de la D: la misma aurora y el mismo logo;
///  - una pregunta por pantalla, con los textos al grano;
///  - arriba de cada paso, el carné de MIRDaily se va rellenando con cada respuesta (es el hilo de
///    toda la bienvenida) y en la celebración se queda en el centro, con un estallido coral;
///  - los pasos se cruzan deslizando y desenfocando, el progreso se llena con un muelle, y cada
///    elección da un toque háptico;
///  - nada cambia de tamaño al escribir o al llegar los catálogos: lo que falta sale en gris, en su
///    sitio.
///
/// [edicion] es para rehacer el perfil desde Perfil («Rehacer el perfil entero»): el mismo
/// recorrido, con los datos de la cuenta ya puestos; guarda en vez de crear y la salida dice
/// «Cerrar».
class BienvenidaSeda extends StatefulWidget {
  const BienvenidaSeda({super.key, required this.onFinished, required this.onSkip, this.edicion = false});

  final VoidCallback onFinished;
  final VoidCallback onSkip;
  final bool edicion;

  @override
  State<BienvenidaSeda> createState() => _BienvenidaSedaState();
}

class _BienvenidaSedaState extends State<BienvenidaSeda> with TickerProviderStateMixin {
  ApiService get _api => context.read<ApiService>();

  _Paso _paso = _Paso.bienvenida;
  bool _adelante = true;

  late final AnimationController _aurora = AnimationController(vsync: this, duration: const Duration(seconds: 14));
  late final AnimationController _flota = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  late final AnimationController _entrada = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  late final AnimationController _fiesta = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  final TextEditingController _nombre = TextEditingController();
  final TextEditingController _usuario = TextEditingController();
  final TextEditingController _uniPropia = TextEditingController();
  late final PageController _avatares;

  int _avatarId = 1;
  String? _objetivo;
  int? _curso; // 0 = ya médico, 1..6 = curso, null = sin indicar
  MirSpecialty? _especialidad;
  University? _universidad;
  bool _uniEscrita = false;

  _Usuario _estadoUsuario = _Usuario.vacio;
  Timer? _espera;

  List<University> _universidades = const [];
  List<MirSpecialty> _especialidades = const [];
  String? _uniGuardada;
  String? _especialidadGuardada;

  bool _enviando = false;
  bool _celebrando = false;
  String? _error;

  static const List<(String, String, String, IconData)> _objetivos = [
    ('prepare_mir', 'Preparar el MIR', 'Voy a por la plaza.', Icons.school_rounded),
    ('reinforce_degree', 'Reforzar la carrera', 'Fijar lo importante del grado.', Icons.trending_up_rounded),
    ('explore', 'Explorar', 'Curiosear y aprender.', Icons.explore_rounded),
  ];

  static const List<(int, String)> _cursos = [(1, '1º'), (2, '2º'), (3, '3º'), (4, '4º'), (5, '5º'), (6, '6º'), (0, 'Ya soy médico')];

  List<int> get _catalogo => AppConfig.avatarCatalog;

  @override
  void initState() {
    super.initState();
    final perfil = context.read<AuthProvider>().profile;
    _avatarId = perfil?.avatarId ?? 1;
    if (!_catalogo.contains(_avatarId)) _avatarId = _catalogo.first;
    final nombre = perfil?.displayName;
    if (nombre != null && nombre.isNotEmpty) {
      // El alta pone el prefijo del email: se limpia para que valga como nombre visible.
      final limpio = nombre.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      _nombre.text = limpio.length > 16 ? limpio.substring(0, 16) : limpio;
    }
    _nombre.addListener(() => setState(() {}));
    _curso = perfil?.medicalYear;
    _objetivo = perfil?.mainGoal;
    _uniGuardada = perfil?.university;
    _especialidadGuardada = perfil?.mirSpecialty;
    final usuario = perfil?.username;
    if (usuario != null && usuario.isNotEmpty) {
      _usuario.text = usuario;
      WidgetsBinding.instance.addPostFrameCallback((_) => _usuarioCambia(usuario));
    }
    _avatares = PageController(viewportFraction: 0.3, initialPage: _catalogo.indexOf(_avatarId));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _cargarCatalogos();
      _precargar();
    });
    _entrada.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _aurora.stop();
      _flota.stop();
    } else {
      if (!_aurora.isAnimating) _aurora.repeat();
      if (!_flota.isAnimating) _flota.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _aurora.dispose();
    _flota.dispose();
    _entrada.dispose();
    _fiesta.dispose();
    _espera?.cancel();
    _nombre.dispose();
    _usuario.dispose();
    _uniPropia.dispose();
    _avatares.dispose();
    super.dispose();
  }

  /// Los avatares, mientras se lee la bienvenida: al llegar a su paso ya están decodificados y no
  /// compiten con la transición.
  Future<void> _precargar() async {
    if (!mounted) return;
    await Future.wait([
      // Un avatar que no llegue (sin red) no rompe nada: su sitio enseña la silueta.
      for (final id in _catalogo) precacheImage(NetworkImage(AppConfig.avatarUrl(id)), context, onError: (_, __) {}),
    ]);
  }

  Future<void> _cargarCatalogos() async {
    try {
      final r = await Future.wait([_api.getUniversities(), _api.getMirSpecialties()]);
      if (!mounted) return;
      setState(() {
        _universidades = r[0] as List<University>;
        _especialidades = r[1] as List<MirSpecialty>;
        // Casar por nombre lo que ya tenía el perfil.
        _especialidad ??= _especialidades.where((s) => s.name == _especialidadGuardada).firstOrNull;
        if (_universidad == null && !_uniEscrita && _uniGuardada != null) {
          final u = _universidades.where((u) => u.name == _uniGuardada).firstOrNull;
          if (u != null) {
            _universidad = u;
          } else {
            _uniEscrita = true;
            _uniPropia.text = _uniGuardada!;
          }
        }
      });
    } catch (_) {
      // Sin catálogos, la especialidad y la universidad se quedan sin elegir; lo demás sigue.
    }
  }

  // ---- Usuario: formato y disponibilidad (con espera, como el de siempre) ----

  void _usuarioCambia(String crudo) {
    final v = crudo.toLowerCase().trim();
    if (v != crudo) {
      _usuario.value = TextEditingValue(text: v, selection: TextSelection.collapsed(offset: v.length));
    }
    _espera?.cancel();
    if (!_regexUsuario.hasMatch(v)) {
      setState(() => _estadoUsuario = v.isEmpty ? _Usuario.vacio : _Usuario.invalido);
      return;
    }
    setState(() => _estadoUsuario = _Usuario.comprobando);
    _espera = Timer(const Duration(milliseconds: 400), () async {
      try {
        final libre = await _api.checkUsername(v);
        if (!mounted || _usuario.text.trim() != v) return;
        setState(() => _estadoUsuario = libre ? _Usuario.libre : _Usuario.cogido);
        if (libre) HapticFeedback.selectionClick();
      } catch (_) {
        if (mounted) setState(() => _estadoUsuario = _Usuario.error);
      }
    });
  }

  bool get _nombreValido => _regexNombre.hasMatch(_nombre.text.trim());

  bool get _puedeSeguir => switch (_paso) {
        _Paso.bienvenida => true,
        _Paso.nombre => _nombreValido && _estadoUsuario == _Usuario.libre,
        _Paso.avatar => true,
        _Paso.objetivo => _objetivo != null,
        _Paso.momento => !_uniEscrita || _uniPropia.text.trim().isEmpty || _uniPropia.text.trim().length >= 2,
      };

  // ---- Navegación ----

  _Paso get _primero => _Paso.bienvenida;

  void _ir(_Paso p) {
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    setState(() {
      _adelante = p.index > _paso.index;
      _paso = p;
      _error = null;
    });
  }

  void _seguir() {
    if (!_puedeSeguir) return;
    if (_paso == _Paso.momento) {
      _enviar();
    } else {
      _ir(_Paso.values[_paso.index + 1]);
    }
  }

  void _atras() {
    if (_paso.index > _primero.index) _ir(_Paso.values[_paso.index - 1]);
  }

  Future<void> _enviar() async {
    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    setState(() {
      _enviando = true;
      _error = null;
    });
    final auth = context.read<AuthProvider>();
    try {
      if (_avatarId != (auth.profile?.avatarId ?? 1)) await _api.updateAvatar(_avatarId);
      final propia = _uniPropia.text.trim();
      await _api.submitOnboarding(
        displayName: _nombre.text.replaceAll(RegExp(r'\s+'), ' ').trim(),
        username: _usuario.text.toLowerCase().trim(),
        medicalYear: _curso,
        mirSpecialtyId: _especialidad?.id,
        mainGoal: _objetivo,
        universityId: _uniEscrita ? null : _universidad?.id,
        customUniversity: _uniEscrita ? (propia.isEmpty ? null : propia) : null,
        // Como en el de siempre: los perfiles públicos aún no existen.
        profilePublic: false,
      );
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _enviando = false;
        _celebrando = true;
      });
      _fiesta.forward(from: 0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _error = e is ApiException ? e.message : 'No se pudo guardar. Inténtalo de nuevo.';
      });
    }
  }

  /// Tras la celebración: se marca hecho (aunque la recarga del perfil tarde) y se entra.
  Future<void> _terminar() async {
    final auth = context.read<AuthProvider>();
    auth.markOnboardingDone();
    await auth.refreshProfile();
    if (mounted) widget.onFinished();
  }

  // ---- Lo que se ve ----

  String? get _textoObjetivo => _objetivos.where((o) => o.$1 == _objetivo).map((o) => o.$2).firstOrNull;

  String? get _textoCurso => switch (_curso) {
        null => null,
        0 => 'Médico',
        final c => '$cº de Medicina',
      };

  String get _nombreLimpio => _nombre.text.replaceAll(RegExp(r'\s+'), ' ').trim();

  CarneVivo _carne({bool grande = false}) => CarneVivo(
        nombre: _nombreLimpio,
        usuario: _usuario.text.trim(),
        avatarId: _avatarId,
        objetivo: _textoObjetivo,
        curso: _textoCurso,
        grande: grande,
      );

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: temaSeda(Theme.of(context)),
      child: PopScope(
        // En el primer paso, atrás hace lo de siempre (cerrar); después, retrocede un paso.
        canPop: !_celebrando && !_enviando && _paso == _primero,
        onPopInvokedWithResult: (hecho, _) {
          if (hecho || _celebrando || _enviando) return;
          if (_paso.index > _primero.index) _atras();
        },
        child: Scaffold(
          backgroundColor: kFondoSeda,
          body: Stack(children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _fiesta,
                  builder: (_, __) => CustomPaint(painter: AuroraSeda(_aurora, brillo: _celebrando ? _fiesta.value : 0)),
                ),
              ),
            ),
            Positioned.fill(
              child: SafeArea(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 650),
                  switchInCurve: kCurvaSeda,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (h, a) => FadeTransition(opacity: a, child: h),
                  child: _celebrando
                      ? KeyedSubtree(key: const ValueKey('fiesta'), child: _celebracion())
                      : _paso == _Paso.bienvenida
                          ? KeyedSubtree(key: const ValueKey('bienvenida'), child: _bienvenida())
                          : KeyedSubtree(key: const ValueKey('pasos'), child: _pasos()),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Bienvenida
  // ---------------------------------------------------------------------------

  Widget _bienvenida() {
    final ancho = MediaQuery.sizeOf(context).width;
    final lado = math.min(ancho * 0.62, 300.0);
    const titulo = TextStyle(fontSize: 34, height: 1.12, fontWeight: FontWeight.w700, letterSpacing: -1.1, color: kTintaSeda);
    final entrada = CurvedAnimation(parent: _entrada, curve: Curves.linear);
    return Column(children: [
      Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 6, 10, 0),
          child: EnlaceSeda(texto: widget.edicion ? 'Cerrar' : 'Más tarde', onTap: widget.onSkip),
        ),
      ),
      const Spacer(flex: 2),
      // El logo, flotando sobre su halo: el mismo que en la carga.
      AnimatedBuilder(
        animation: _flota,
        builder: (context, hijo) =>
            Transform.translate(offset: Offset(0, -6 + 12 * Curves.easeInOutSine.transform(_flota.value)), child: hijo),
        child: Stack(alignment: Alignment.center, children: [
          Container(
            width: lado * 0.95,
            height: lado * 0.95,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [kAcentoSeda.withValues(alpha: 0.32), kAcentoSeda.withValues(alpha: 0)]),
            ),
          ),
          Image(image: const AssetImage(LoadingScreenImages.logo), width: lado, fit: BoxFit.contain),
        ]),
      ),
      const Spacer(flex: 2),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FraseEntrante(texto: 'Por médicos,', progreso: entrada, estilo: titulo, desde: 0.0, hasta: 0.45),
          FraseEntrante(
            texto: 'para médicos.',
            progreso: entrada,
            estilo: titulo.copyWith(color: kAcentoProfundoSeda),
            desde: 0.18,
            hasta: 0.65,
          ),
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: TrazoAMano(
              progreso: CurvedAnimation(parent: _entrada, curve: const Interval(0.5, 0.85)),
              ancho: 190,
            ),
          ),
          const SizedBox(height: 14),
          FadeTransition(
            opacity: CurvedAnimation(parent: _entrada, curve: const Interval(0.55, 0.9, curve: Curves.easeOut)),
            child: const Text(
              'Te dejamos el perfil listo en un minuto.',
              style: TextStyle(fontSize: 16, height: 1.4, color: kGrisSeda),
            ),
          ),
        ]),
      ),
      const Spacer(flex: 3),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
        child: FadeTransition(
          opacity: CurvedAnimation(parent: _entrada, curve: const Interval(0.62, 1, curve: Curves.easeOut)),
          child: BotonSeda(texto: 'Empezar', icono: Icons.arrow_forward_rounded, onTap: _seguir),
        ),
      ),
    ]);
  }

  // ---------------------------------------------------------------------------
  // Los pasos con carné
  // ---------------------------------------------------------------------------

  Widget _pasos() {
    final indice = _paso.index - _Paso.nombre.index;
    final reducido = MediaQuery.disableAnimationsOf(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 10, 0),
        child: Row(children: [
          AnimatedOpacity(
            opacity: _paso.index > _primero.index ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: IgnorePointer(
              ignoring: _paso.index <= _primero.index,
              child: BotonRedondoSeda(icono: Icons.arrow_back_rounded, etiqueta: 'Atrás', onTap: _atras),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: ProgresoBienvenida(actual: indice, total: 4)),
          const SizedBox(width: 4),
          EnlaceSeda(texto: widget.edicion ? 'Cerrar' : 'Más tarde', onTap: _enviando ? null : widget.onSkip),
        ]),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(22, 16, 22, 0), child: _carne()),
      const SizedBox(height: 22),
      Expanded(
        child: AnimatedSwitcher(
          duration: reducido ? Duration.zero : const Duration(milliseconds: 480),
          reverseDuration: reducido ? Duration.zero : const Duration(milliseconds: 260),
          switchInCurve: kCurvaSeda,
          switchOutCurve: Curves.easeIn,
          layoutBuilder: (actual, previos) =>
              Stack(alignment: Alignment.topCenter, children: [...previos, if (actual != null) actual]),
          transitionBuilder: (hijo, a) {
            final entra = hijo.key == ValueKey(_paso);
            final lado = (_adelante ? 1.0 : -1.0) * (entra ? 1 : -1);
            return AnimatedBuilder(
              animation: a,
              child: hijo,
              builder: (_, h) {
                final v = a.value;
                final desenfoque = 6 * (1 - v);
                // El filtro va SIEMPRE en el árbol y se apaga con `enabled`: quitarlo y ponerlo
                // cambiaba el padre del paso y Flutter lo volvía a montar a media transición (el
                // carrusel llegaba a existir dos veces y un campo perdía el foco).
                return Opacity(
                  opacity: v.clamp(0.0, 1.0),
                  child: ImageFiltered(
                    enabled: desenfoque > 0.3,
                    imageFilter: ui.ImageFilter.blur(sigmaX: desenfoque, sigmaY: desenfoque),
                    child: Transform.translate(offset: Offset(40 * lado * (1 - v), 0), child: h),
                  ),
                );
              },
            );
          },
          child: KeyedSubtree(key: ValueKey(_paso), child: _contenidoPaso()),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 6, 22, 16),
        child: BotonSeda(
          texto: _paso == _Paso.momento ? (widget.edicion ? 'Guardar' : 'Crear mi perfil') : 'Continuar',
          icono: _paso == _Paso.momento ? Icons.check_rounded : Icons.arrow_forward_rounded,
          onTap: _puedeSeguir ? _seguir : null,
          ocupado: _enviando,
        ),
      ),
    ]);
  }

  Widget _contenidoPaso() => switch (_paso) {
        _Paso.nombre => _pasoNombre(),
        _Paso.avatar => _pasoAvatar(),
        _Paso.objetivo => _pasoObjetivo(),
        _Paso.momento => _pasoMomento(),
        _Paso.bienvenida => const SizedBox.shrink(),
      };

  Widget _pregunta(String titulo, String frase) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo, style: const TextStyle(fontSize: 27, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.8, color: kTintaSeda)),
        const SizedBox(height: 6),
        Text(frase, style: const TextStyle(fontSize: 15, height: 1.4, color: kGrisSeda)),
        const SizedBox(height: 20),
      ]);

  Widget _desplazable(List<Widget> hijos) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos),
      );

  Widget _pasoNombre() {
    final nombre = _nombre.text.trim();
    final (ayudaNombre, tonoNombre) = nombre.isEmpty || _nombreValido
        ? ('Así te verán en el ranking.', TonoAyuda.neutro)
        : ('De 2 a 16 letras o números, sin tildes.', TonoAyuda.mal);
    final (ayudaUsuario, tonoUsuario) = switch (_estadoUsuario) {
      _Usuario.vacio || _Usuario.comprobando => ('Para que te encuentren. Lo podrás cambiar luego.', TonoAyuda.neutro),
      _Usuario.invalido => ('De 3 a 20: minúsculas, números, punto o guion bajo.', TonoAyuda.mal),
      _Usuario.libre => ('Es tuyo.', TonoAyuda.bien),
      _Usuario.cogido => ('Ese ya lo tiene alguien.', TonoAyuda.mal),
      _Usuario.error => ('No se pudo comprobar. Vuelve a probar.', TonoAyuda.mal),
    };
    return _desplazable([
      _pregunta('¿Cómo te llamamos?', 'Tu nombre y tu usuario.'),
      CampoSeda(
        etiqueta: 'Nombre visible',
        controlador: _nombre,
        pista: 'Ej. Ana G.',
        mayusculas: TextCapitalization.words,
        formateadores: [LengthLimitingTextInputFormatter(16)],
      ),
      AyudaSeda(texto: ayudaNombre, tono: tonoNombre),
      CampoSeda(
        etiqueta: 'Usuario',
        controlador: _usuario,
        prefijo: '@',
        pista: 'anagarcia',
        onChanged: _usuarioCambia,
        accion: TextInputAction.done,
        alEnviar: _seguir,
        formateadores: [LengthLimitingTextInputFormatter(20)],
        final_: EstadoCampo(
          estado: switch (_estadoUsuario) {
            _Usuario.comprobando => 'comprobando',
            _Usuario.libre => 'libre',
            _Usuario.cogido => 'cogido',
            _ => null,
          },
        ),
      ),
      AyudaSeda(texto: ayudaUsuario, tono: tonoUsuario),
    ]);
  }

  Widget _pasoAvatar() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: _pregunta('Elige tu avatar', 'Desliza; el del centro es el tuyo.')),
      SizedBox(
        height: 150,
        child: PageView.builder(
          controller: _avatares,
          itemCount: _catalogo.length,
          onPageChanged: (i) {
            HapticFeedback.selectionClick();
            setState(() => _avatarId = _catalogo[i]);
          },
          itemBuilder: (context, i) => AnimatedBuilder(
            animation: _avatares,
            builder: (context, _) {
              final pagina = _avatares.hasClients && _avatares.position.haveDimensions
                  ? (_avatares.page ?? _avatares.initialPage.toDouble())
                  : _avatares.initialPage.toDouble();
              final d = (pagina - i).abs().clamp(0.0, 1.0);
              final escala = 1 - 0.36 * d;
              return Center(
                child: Opacity(
                  opacity: 1 - 0.55 * d,
                  child: Transform.scale(
                    scale: escala,
                    child: GestureDetector(
                      onTap: () => _avatares.animateToPage(i, duration: const Duration(milliseconds: 420), curve: kCurvaSeda),
                      child: Semantics(
                        button: true,
                        selected: _catalogo[i] == _avatarId,
                        label: 'Avatar ${i + 1}',
                        child: AvatarSeda(id: _catalogo[i], lado: 112, anillo: d < 0.5),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ]);
  }

  Widget _pasoObjetivo() => _desplazable([
        _pregunta('¿Qué te trae por aquí?', 'Adaptamos lo que ves a lo que buscas.'),
        for (final (valor, titulo, frase, icono) in _objetivos)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OpcionSeda(
              titulo: titulo,
              frase: frase,
              icono: icono,
              elegida: _objetivo == valor,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _objetivo = valor);
              },
            ),
          ),
      ]);

  Widget _pasoMomento() => _desplazable([
        _pregunta('Tu momento', 'Todo opcional; lo puedes cambiar luego.'),
        const Text('Curso', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: kGrisSeda)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (valor, texto) in _cursos)
            PastillaSeda(
              texto: texto,
              elegida: _curso == valor,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _curso = _curso == valor ? null : valor);
              },
            ),
        ]),
        const SizedBox(height: 22),
        FilaEleccionSeda(
          rotulo: 'Especialidad que te atrae',
          valor: _especialidad?.name,
          icono: Icons.medical_services_rounded,
          onTap: _elegirEspecialidad,
        ),
        const SizedBox(height: 10),
        if (_uniEscrita) ...[
          CampoSeda(
            etiqueta: 'Tu universidad',
            controlador: _uniPropia,
            pista: 'Escribe su nombre',
            mayusculas: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            accion: TextInputAction.done,
            formateadores: [LengthLimitingTextInputFormatter(100)],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: EnlaceSeda(
              texto: 'Elegir de la lista',
              color: kAcentoProfundoSeda,
              onTap: () => setState(() {
                _uniEscrita = false;
                _uniPropia.clear();
              }),
            ),
          ),
        ] else
          FilaEleccionSeda(
            rotulo: 'Universidad',
            valor: _universidad?.name,
            icono: Icons.account_balance_rounded,
            onTap: _elegirUniversidad,
          ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          Text(_error!, style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 13.5, fontWeight: FontWeight.w500)),
        ],
      ]);

  Future<void> _elegirEspecialidad() async {
    final r = await elegirEnHojaSeda<MirSpecialty>(
      context,
      titulo: 'Especialidad',
      opciones: _especialidades,
      nombre: (s) => s.name,
      actual: _especialidad,
    );
    if (r == null || !mounted) return;
    setState(() => _especialidad = r.quitar ? null : (r.valor ?? _especialidad));
  }

  Future<void> _elegirUniversidad() async {
    final r = await elegirEnHojaSeda<University>(
      context,
      titulo: 'Universidad',
      opciones: _universidades,
      nombre: (u) => u.name,
      actual: _universidad,
      otro: 'No está en la lista',
    );
    if (r == null || !mounted) return;
    setState(() {
      if (r.otro) {
        _uniEscrita = true;
        _universidad = null;
      } else {
        _universidad = r.quitar ? null : (r.valor ?? _universidad);
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Celebración
  // ---------------------------------------------------------------------------

  Widget _celebracion() {
    final primero = _nombreLimpio.split(' ').first;
    final extras = [
      if (_especialidad != null) _especialidad!.name,
      if (_uniEscrita ? _uniPropia.text.trim().isNotEmpty : _universidad != null)
        _uniEscrita ? _uniPropia.text.trim() : _universidad!.name,
    ];
    final carne = CurvedAnimation(parent: _fiesta, curve: const Interval(0, 0.6, curve: Curves.elasticOut));
    final textos = CurvedAnimation(parent: _fiesta, curve: const Interval(0.25, 0.75, curve: Curves.easeOut));
    return Column(children: [
      const Spacer(flex: 3),
      SizedBox(
        height: 250,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(child: Estallido(progreso: _fiesta)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: AnimatedBuilder(
              animation: carne,
              builder: (_, h) => Transform.scale(scale: 0.7 + 0.3 * carne.value, child: h),
              child: _carne(grande: true),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 8),
      FadeTransition(
        opacity: textos,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(textos),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(children: [
              Text(
                widget.edicion ? 'Perfil al día' : '¡Listo, $primero!',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.9, color: kTintaSeda),
              ),
              const SizedBox(height: 8),
              Text(
                widget.edicion ? 'Tus cambios ya están guardados.' : 'Tu primer daily te espera.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: kGrisSeda),
              ),
              if (extras.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                  for (final e in extras)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: kSuperficieSeda, borderRadius: BorderRadius.circular(99), boxShadow: sombraSeda(0.6)),
                      child: Text(e, style: const TextStyle(fontSize: 12.5, color: kTintaSeda, fontWeight: FontWeight.w500)),
                    ),
                ]),
              ],
            ]),
          ),
        ),
      ),
      const Spacer(flex: 4),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
        child: FadeTransition(
          opacity: textos,
          child: BotonSeda(
            texto: widget.edicion ? 'Volver' : 'Entrar',
            icono: Icons.arrow_forward_rounded,
            onTap: _terminar,
          ),
        ),
      ),
    ]);
  }
}
