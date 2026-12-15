import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/models/models.dart' show SimSubject;
import '../../../core/services/api_service.dart';
import '../../../features/versus/models/versus_models.dart';
import '../../../features/versus/providers/versus_room_controller.dart';
import '../../../features/versus/services/versus_api.dart';
import '../tema_seda.dart';
import 'piezas_versus_seda.dart';

// La sala de espera del Versus renovado de la D. Las mismas reglas que la de siempre
// (`VersusRoomScreen` + `VersusStartPanel`):
//  - el modo, las vidas, las asignaturas y cuántas preguntas se eligen aquí (no al crear la sala),
//    sin modo preseleccionado; se anuncian al resto con `publishDraft` (es decorativo: lo que cuenta
//    es lo que viaja en `/start`);
//  - hacen falta dos jugadores, un modo y alguna asignatura; se dice QUÉ falta;
//  - el fondo de preguntas por asignatura (`/pool`) se pide una vez y avisa si la partida va a ser
//    más corta de lo pedido;
//  - se cuentan los que ESTÁN (los sin conexión, aparte).
// Lo que cambia es la forma: el código en una tarjeta que se da la vuelta para enseñar el QR, los
// jugadores que entran con un muelle (y un tic en la mano), y el botón de empezar siempre a la vista.

class LobbyVersusSeda extends StatefulWidget {
  const LobbyVersusSeda({
    super.key,
    required this.controlador,
    required this.sala,
    required this.jugadores,
    required this.anfitrion,
    required this.alCerrar,
  });

  final VersusRoomController controlador;
  final VersusRoom sala;
  final List<VersusPlayer> jugadores;
  final bool anfitrion;
  final VoidCallback alCerrar;

  @override
  State<LobbyVersusSeda> createState() => _LobbyVersusSedaState();
}

class _LobbyVersusSedaState extends State<LobbyVersusSeda> {
  static const List<int> _cuantas = [5, 10, 15, 20];

  List<SimSubject> _asignaturas = const [];
  final Set<int> _marcadas = {};
  int _cuenta = 10;

  /// Sin preseleccionar a propósito: elegir modo es una decisión, no un valor que se acepta sin mirar.
  String? _modo;
  int _vidas = 1;
  bool _cargando = false;
  bool _cargado = false;
  bool _empezando = false;
  String? _error;

  /// Preguntas de cada asignatura. Una pregunta es de una sola, así que el fondo de una selección es
  /// la suma de las suyas.
  Map<int, int>? _fondo;

  /// No se pudo contar (sin `/pool`): se dice cuántas se piden, sin «contando» para siempre.
  bool _sinFondo = false;

  /// Quién estaba ya, para dar un tic al entrar alguien nuevo (la primera plantilla solo se guarda).
  Set<String>? _vistos;

  @override
  void initState() {
    super.initState();
    if (widget.anfitrion) _cargarAsignaturas();
  }

  @override
  void didUpdateWidget(covariant LobbyVersusSeda old) {
    super.didUpdateWidget(old);
    // Le han pasado el rol de anfitrión: ahora le toca configurar.
    if (widget.anfitrion && !_cargado && !_cargando) _cargarAsignaturas();
  }

  Future<void> _cargarAsignaturas() async {
    _cargando = true;
    try {
      final api = context.read<ApiService>();
      final lista = await api.getSimulacroSubjects();
      if (!mounted) return;
      setState(() {
        _asignaturas = lista;
        _cargando = false;
        _cargado = true;
      });
      // Que falle solo quita los recuentos; configurar la partida sigue yendo.
      try {
        final fondo = await VersusApi(api).pool(lista.map((s) => s.id).toList());
        if (mounted) setState(() => _fondo = fondo);
      } catch (_) {
        if (mounted) setState(() => _sinFondo = true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _cargado = true;
        if (_asignaturas.isEmpty) _error = 'No se pudieron cargar las asignaturas.';
      });
    }
  }

  /// Cambia la configuración y la anuncia al resto, que si no espera sin saber a qué va a jugar.
  void _cambiar(VoidCallback aplicar) {
    VibraSeda.tic();
    setState(aplicar);
    widget.controlador.publishDraft(VersusLobbyDraft(
      mode: _modo,
      lives: _vidas,
      count: _cuenta,
      // Van los NOMBRES: el resto no tiene por qué haber cargado el catálogo.
      subjects: _asignaturas.where((s) => _marcadas.contains(s.id)).map((s) => s.name).toList(),
    ));
  }

  int? get _disponibles => _fondo == null ? null : _marcadas.fold<int>(0, (t, id) => t + (_fondo![id] ?? 0));

  /// Las que se jugarán: el servidor coge las que hay y se calla.
  int get _seJugaran => _disponibles == null ? _cuenta : math.min(_cuenta, _disponibles!);

  bool get _hayGente => widget.jugadores.length >= 2;
  bool get _listo => _modo != null && _marcadas.isNotEmpty;

  Future<void> _empezar() async {
    final modo = _modo;
    if (modo == null || _marcadas.isEmpty || _empezando) return;
    VibraSeda.golpe();
    setState(() {
      _empezando = true;
      _error = null;
    });
    try {
      await widget.controlador.startGame(
        subjectIds: _marcadas.toList(),
        topicIds: const [],
        count: _cuenta,
        mode: modo,
        lives: _vidas,
      );
      // No se baja el estado al ir bien: la sala pasa a la partida y esto desaparece.
    } catch (e) {
      if (!mounted) return;
      VibraSeda.mal();
      setState(() {
        _empezando = false;
        _error = e is VersusException ? e.message : 'No se pudo empezar la partida.';
      });
    }
  }

  void _quizaTic() {
    final ids = {for (final j in widget.jugadores) j.id};
    final antes = _vistos;
    _vistos = ids;
    if (antes == null) return;
    final nuevos = ids.difference(antes)..remove(widget.controlador.playerId);
    if (nuevos.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => VibraSeda.tic());
  }

  @override
  Widget build(BuildContext context) {
    _quizaTic();
    final c = widget.controlador;
    final pad = MediaQuery.paddingOf(context);
    final ancho = MediaQuery.sizeOf(context).width;
    final lateral = ancho > kAnchoPaginaSeda + 40 ? (ancho - kAnchoPaginaSeda) / 2 : 20.0;
    final anfitrion = widget.anfitrion;

    final lista = ListView(
      key: const ValueKey('versus.seda.lobby'),
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(lateral, pad.top + 70, lateral, anfitrion ? 150 + pad.bottom : 40 + pad.bottom),
      children: [
        EntraSeda(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text(
              'Sala de espera',
              style: TextStyle(color: kTintaSeda, fontSize: 32, fontWeight: FontWeight.w600, letterSpacing: -1.2, height: 1.05),
            ),
            const SizedBox(height: 6),
            Text(
              anfitrion ? 'Comparte el código. Cuando estéis, empieza.' : 'Empieza el anfitrión cuando estéis.',
              style: const TextStyle(color: kGrisSeda, fontSize: 15, height: 1.35),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        // Se llegó a la sala sin poder entrar (empezada, llena…): decirlo evita esperar en balde.
        if (c.playerId == null && c.joinError != null) ...[
          _Banda(texto: c.joinError!),
          const SizedBox(height: 14),
        ],
        EntraSeda(orden: 1, child: _TarjetaSala(pin: widget.sala.pin)),
        const SizedBox(height: 22),
        EntraSeda(
          orden: 2,
          child: _Jugadores(
            jugadores: widget.jugadores,
            yo: c.playerId,
            soyAnfitrion: anfitrion,
            maximo: widget.sala.config.maxPlayers,
          ),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 380),
          switchInCurve: kCurvaSeda,
          child: anfitrion
              ? KeyedSubtree(key: const ValueKey('anfitrion'), child: _configuracion())
              : KeyedSubtree(key: const ValueKey('invitado'), child: Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: _EsperaInvitado(borrador: c.lobbyDraft),
                )),
        ),
        if (!anfitrion && c.error != null) ...[
          const SizedBox(height: 14),
          Text(c.error!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFC9503F), fontSize: 13)),
        ],
      ],
    );

    return Stack(fit: StackFit.expand, children: [
      lista,
      // Arriba: salir y el punto de «en vivo», sobre un velo que deja ver lo que pasa por debajo.
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        child: ClipRect(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              color: kFondoSeda.withValues(alpha: 0.78),
              padding: EdgeInsets.fromLTRB(lateral - 4, pad.top + 10, lateral, 10),
              child: Row(children: [
                BotonRedondoSeda(key: const ValueKey('versus.seda.cerrar'), icono: Icons.close_rounded, onTap: widget.alCerrar),
                const Spacer(),
                PuntoEnVivoSeda(conectado: c.connected),
              ]),
            ),
          ),
        ),
      ),
      if (anfitrion)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _BarraEmpezar(
            lateral: lateral,
            texto: _empezando
                ? 'Empezando'
                : !_hayGente
                    ? 'Falta gente para empezar'
                    : _modo == null
                        ? 'Elige un modo'
                        : _marcadas.isEmpty
                            ? 'Elige alguna asignatura'
                            : 'Empezar partida',
            detalle: _error ?? (_listo && _hayGente ? '$_seJugaran preguntas · ${VersusMode.labelOf(_modo)}' : null),
            esError: _error != null,
            ocupado: _empezando,
            onTap: _hayGente && _listo && !_empezando ? _empezar : null,
          ),
        ),
    ]);
  }

  Widget _configuracion() {
    final disponibles = _disponibles;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const RotuloSeda('Modo'),
      for (final (i, m) in const [
        (VersusMode.classic, Icons.bolt_rounded, 'Acertar y ser rápido. Gana quien más puntúa.'),
        (VersusMode.mirRank, Icons.trending_up_rounded, 'Como el MIR: +3 acertar, −1 fallar. Sin premio a la velocidad.'),
        (VersusMode.survival, Icons.favorite_rounded, 'Quien falla pierde una vida. El último en pie gana.'),
      ].indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _TarjetaModo(
            key: ValueKey('versus.seda.modo.${m.$1}'),
            orden: i,
            icono: m.$2,
            titulo: VersusMode.labelOf(m.$1),
            regla: m.$3,
            elegido: _modo == m.$1,
            onTap: () => _cambiar(() => _modo = m.$1),
          ),
        ),
      AnimatedSize(
        duration: const Duration(milliseconds: 320),
        curve: kCurvaSeda,
        alignment: Alignment.topCenter,
        child: _modo != VersusMode.survival
            ? const SizedBox(width: double.infinity)
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const RotuloSeda('Vidas', arriba: 14),
                _ElegirVidas(valor: _vidas, alCambiar: (n) => _cambiar(() => _vidas = n)),
              ]),
      ),
      const RotuloSeda('Asignaturas'),
      if (_cargando || (!_cargado && _asignaturas.isEmpty))
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2))),
        )
      else
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (_asignaturas.length > 1)
            _Ficha(
              key: const ValueKey('versus.seda.asig.todas'),
              texto: 'Todas',
              elegida: _asignaturas.where((s) => (_fondo?[s.id] ?? 1) > 0).every((s) => _marcadas.contains(s.id)),
              onTap: () => _cambiar(() {
                final validas = _asignaturas.where((s) => (_fondo?[s.id] ?? 1) > 0).map((s) => s.id);
                if (validas.every(_marcadas.contains)) {
                  _marcadas.clear();
                } else {
                  _marcadas.addAll(validas);
                }
              }),
            ),
          for (final s in _asignaturas)
            _Ficha(
              key: ValueKey('versus.seda.asig.${s.id}'),
              texto: s.name,
              cifra: _fondo?[s.id],
              elegida: _marcadas.contains(s.id),
              onTap: _fondo?[s.id] == 0
                  ? null
                  : () => _cambiar(() => _marcadas.contains(s.id) ? _marcadas.remove(s.id) : _marcadas.add(s.id)),
            ),
        ]),
      const RotuloSeda('Preguntas'),
      _Segmentos(
        valores: _cuantas,
        valor: _cuenta,
        alCambiar: (n) => _cambiar(() => _cuenta = n),
      ),
      const SizedBox(height: 10),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: Text(
          key: ValueKey('$disponibles-$_cuenta-${_marcadas.length}'),
          _marcadas.isEmpty
              ? 'Marca alguna asignatura para ver cuántas hay.'
              : disponibles == null
                  ? (_sinFondo ? 'Se jugarán hasta $_cuenta, al azar.' : 'Contando las preguntas disponibles.')
                  : disponibles < _cuenta
                      ? 'Solo hay $disponibles con esta selección: la partida será de $_seJugaran.'
                      : 'Hay $disponibles disponibles: se jugarán $_seJugaran, al azar.',
          style: TextStyle(
            color: disponibles != null && _marcadas.isNotEmpty && disponibles < _cuenta ? kFalloVersus : kGrisSeda,
            fontSize: 12.5,
            height: 1.4,
          ),
        ),
      ),
    ]);
  }
}

// =============================================================================
// La tarjeta de la sala (código por delante, QR por detrás)
// =============================================================================

/// Enlace para COMPARTIR (WhatsApp y demás): en https, para que quien no tenga la app abra la web.
String _enlaceSala(String pin) => 'https://mirdaily.com/versus/$pin';

/// Enlace del QR: esquema propio, porque se escanea EN PERSONA entre dos que ya tienen la app.
String _enlaceQr(String pin) => 'com.mirdaily.app://versus/$pin';

class _TarjetaSala extends StatefulWidget {
  const _TarjetaSala({required this.pin});

  final String pin;

  @override
  State<_TarjetaSala> createState() => _TarjetaSalaState();
}

class _TarjetaSalaState extends State<_TarjetaSala> with TickerProviderStateMixin {
  late final AnimationController _giro = AnimationController.unbounded(vsync: this);
  late final AnimationController _brillo = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))..repeat();
  static const SpringDescription _muelle = SpringDescription(mass: 1, stiffness: 170, damping: 20);
  bool _detras = false;
  bool _copiado = false;
  Timer? _vuelveCopiar;

  @override
  void dispose() {
    _giro.dispose();
    _brillo.dispose();
    _vuelveCopiar?.cancel();
    super.dispose();
  }

  void _voltear() {
    VibraSeda.toque();
    _detras = !_detras;
    _giro.animateWith(SpringSimulation(_muelle, _giro.value, _detras ? 1 : 0, _giro.velocity));
  }

  void _copiar() {
    Clipboard.setData(ClipboardData(text: widget.pin));
    VibraSeda.tic();
    setState(() => _copiado = true);
    _vuelveCopiar?.cancel();
    _vuelveCopiar = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copiado = false);
    });
  }

  void _compartir() {
    VibraSeda.tic();
    SharePlus.instance.share(ShareParams(
      text: 'Te reto en MIRDaily. Entra en Versus con el código ${widget.pin}\n\n${_enlaceSala(widget.pin)}',
      subject: 'Partida de MIRDaily',
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 232,
      child: AnimatedBuilder(
        animation: _giro,
        builder: (context, _) {
          final angulo = _giro.value * math.pi;
          final detras = angulo % (math.pi * 2) > math.pi / 2 && angulo % (math.pi * 2) < math.pi * 1.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0011)
              ..rotateY(angulo),
            child: detras
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: _cara(_dorso()),
                  )
                : _cara(_frente()),
          );
        },
      ),
    );
  }

  Widget _cara(Widget hijo) => Container(
        width: double.infinity,
        decoration: BoxDecoration(color: kSuperficieSeda, borderRadius: BorderRadius.circular(28), boxShadow: sombraSeda(1.2)),
        clipBehavior: Clip.antiAlias,
        child: hijo,
      );

  Widget _frente() => Stack(children: [
        // Un halo coral muy suave detrás del código.
        Positioned(
          left: -40,
          right: -40,
          top: -90,
          height: 220,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(colors: [kAcentoSeda.withValues(alpha: 0.22), kAcentoSeda.withValues(alpha: 0)]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
          child: Column(children: [
            const Text('Código de la sala', style: TextStyle(color: kGrisSeda, fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 12),
            Pulsable(
              key: const ValueKey('versus.seda.pin'),
              escala: 0.97,
              haptica: false,
              onTap: _copiar,
              child: AnimatedBuilder(
                animation: _brillo,
                builder: (context, _) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < widget.pin.length; i++) ...[
                    if (i > 0) SizedBox(width: i == 3 ? 12 : 6),
                    _Ficha6(caracter: widget.pin[i], brillo: _brilloDe(i)),
                  ],
                ]),
              ),
            ),
            const Spacer(),
            Row(children: [
              Expanded(
                child: _Accion(
                  key: const ValueKey('versus.seda.copiar'),
                  icono: _copiado ? Icons.check_rounded : Icons.copy_rounded,
                  texto: _copiado ? 'Copiado' : 'Copiar',
                  onTap: _copiar,
                ),
              ),
              Expanded(
                child: _Accion(
                  key: const ValueKey('versus.seda.compartir'),
                  icono: Icons.ios_share_rounded,
                  texto: 'Compartir',
                  onTap: _compartir,
                ),
              ),
              Expanded(
                child: _Accion(key: const ValueKey('versus.seda.qr'), icono: Icons.qr_code_rounded, texto: 'QR', onTap: _voltear),
              ),
            ]),
          ]),
        ),
      ]);

  /// Un brillo que recorre las seis fichas de izquierda a derecha, de vez en cuando.
  double _brilloDe(int i) {
    final t = _brillo.value * 1.6 - 0.3;
    final pos = i / 5;
    return math.max(0, 1 - (t - pos).abs() / 0.18);
  }

  Widget _dorso() => GestureDetector(
        key: const ValueKey('versus.seda.dorso'),
        behavior: HitTestBehavior.opaque,
        onTap: _voltear,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kLineaSeda)),
              child: QrImageView(
                data: _enlaceQr(widget.pin),
                version: QrVersions.auto,
                size: 148,
                padding: EdgeInsets.zero,
                backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.circle, color: kTintaSeda),
                dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.circle, color: kTintaSeda),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('Escanéalo', style: TextStyle(color: kTintaSeda, fontSize: 19, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                const Text('Desde Versus, en el otro móvil.', style: TextStyle(color: kGrisSeda, fontSize: 13, height: 1.35)),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    widget.pin,
                    style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: 4),
                  ),
                ),
                const SizedBox(height: 14),
                const Row(children: [
                  Icon(Icons.flip_rounded, size: 15, color: kGrisClaroSeda),
                  SizedBox(width: 5),
                  Flexible(child: Text('Toca para volver', style: TextStyle(color: kGrisSeda, fontSize: 12.5))),
                ]),
              ]),
            ),
          ]),
        ),
      );
}

/// Una de las seis fichas del código.
class _Ficha6 extends StatelessWidget {
  const _Ficha6({required this.caracter, required this.brillo});

  final String caracter;
  final double brillo;

  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Color.lerp(kAcentoSuaveSeda, Colors.white, brillo * 0.8),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Color.lerp(kAcentoSeda.withValues(alpha: 0.5), kAcentoOscuroSeda, brillo)!),
        ),
        child: Transform.translate(
          offset: Offset(0, -2 * brillo),
          child: Text(caracter, style: const TextStyle(color: kTintaSeda, fontSize: 26, fontWeight: FontWeight.w600)),
        ),
      );
}

class _Accion extends StatelessWidget {
  const _Accion({super.key, required this.icono, required this.texto, required this.onTap});

  final IconData icono;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pulsable(
        onTap: onTap,
        haptica: false,
        escala: 0.92,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(color: kFondoSeda, shape: BoxShape.circle),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (h, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: h)),
              child: Icon(icono, key: ValueKey(icono), size: 20, color: kTintaSeda),
            ),
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Text(texto, key: ValueKey(texto), style: const TextStyle(color: kGrisSeda, fontSize: 12.5, fontWeight: FontWeight.w500)),
          ),
        ]),
      );
}

// =============================================================================
// Los jugadores
// =============================================================================

class _Jugadores extends StatelessWidget {
  const _Jugadores({required this.jugadores, required this.yo, required this.soyAnfitrion, required this.maximo});

  final List<VersusPlayer> jugadores;
  final String? yo;
  final bool soyAnfitrion;
  final int maximo;

  @override
  Widget build(BuildContext context) {
    // Se cuentan los que ESTÁN: «2 de 8» con uno solo delante de la pantalla hacía empezar partidas
    // con un fantasma dentro.
    final estan = jugadores.where((j) => !j.away).length;
    final fuera = jugadores.length - estan;
    final huecos = math.max(0, (maximo <= 12 ? maximo : jugadores.length + 1) - jugadores.length);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        child: Row(children: [
          const Text('En la sala', style: TextStyle(color: kTintaSeda, fontSize: 17, fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (h, a) => SlideTransition(
              position: Tween(begin: const Offset(0, 0.5), end: Offset.zero).animate(a),
              child: FadeTransition(opacity: a, child: h),
            ),
            child: Text(
              '$estan de $maximo',
              key: ValueKey('$estan-$maximo'),
              style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          if (fuera > 0) ...[
            const SizedBox(width: 6),
            Text('· $fuera sin conexión', style: const TextStyle(color: kGrisSeda, fontSize: 13)),
          ],
        ]),
      ),
      SuperficieSeda(
        padding: const EdgeInsets.fromLTRB(10, 16, 10, 12),
        radio: 24,
        child: LayoutBuilder(builder: (context, c) {
          final columnas = c.maxWidth >= 520 ? 6 : 4;
          final ancho = c.maxWidth / columnas;
          return Wrap(runSpacing: 10, children: [
            for (final j in jugadores)
              SizedBox(
                key: ValueKey('versus.seda.jugador.${j.id}'),
                width: ancho,
                child: _FichaJugador(jugador: j, soyYo: j.id == yo, anfitrion: j.id == yo && soyAnfitrion),
              ),
            for (var i = 0; i < huecos; i++) SizedBox(width: ancho, child: _Hueco(orden: i)),
          ]);
        }),
      ),
    ]);
  }
}

class _FichaJugador extends StatefulWidget {
  const _FichaJugador({required this.jugador, required this.soyYo, required this.anfitrion});

  final VersusPlayer jugador;
  final bool soyYo;
  final bool anfitrion;

  @override
  State<_FichaJugador> createState() => _FichaJugadorState();
}

class _FichaJugadorState extends State<_FichaJugador> with SingleTickerProviderStateMixin {
  late final AnimationController _entra = AnimationController.unbounded(vsync: this, value: 0);
  static const SpringDescription _muelle = SpringDescription(mass: 1, stiffness: 260, damping: 14);

  @override
  void initState() {
    super.initState();
    _entra.animateWith(SpringSimulation(_muelle, 0, 1, 0));
  }

  @override
  void dispose() {
    _entra.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final j = widget.jugador;
    final debajo = widget.soyYo ? 'Tú' : (j.away ? 'sin conexión' : null);
    return AnimatedBuilder(
      animation: _entra,
      builder: (context, hijo) => Transform.scale(scale: _entra.value.clamp(0.0, 1.3), child: hijo),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Stack(clipBehavior: Clip.none, children: [
          AvatarVersusSeda.de(j, lado: 52, aro: widget.soyYo ? kAcentoSeda : null),
          if (widget.anfitrion)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(gradient: kDegradadoCoral, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                child: const Icon(Icons.workspace_premium_rounded, size: 12, color: Colors.white),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              j.nickname,
              maxLines: 1,
              style: TextStyle(color: j.away ? kGrisSeda : kTintaSeda, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        ),
        SizedBox(
          height: 16,
          child: debajo == null
              ? null
              : Text(debajo, style: TextStyle(color: widget.soyYo ? kAcentoProfundoSeda : kGrisSeda, fontSize: 11, fontWeight: FontWeight.w500)),
        ),
      ]),
    );
  }
}

/// Un sitio libre: un círculo de trazos que respira.
class _Hueco extends StatefulWidget {
  const _Hueco({required this.orden});

  final int orden;

  @override
  State<_Hueco> createState() => _HuecoState();
}

class _HuecoState extends State<_Hueco> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final v = 0.5 + 0.5 * math.sin((_c.value + widget.orden * 0.12) * math.pi * 2);
            return SizedBox(
              width: 56,
              height: 56,
              child: CustomPaint(painter: _PintorHuecoSala(opacidad: 0.45 + 0.35 * v)),
            );
          },
        ),
        const SizedBox(height: 22),
      ]);
}

class _PintorHuecoSala extends CustomPainter {
  _PintorHuecoSala({required this.opacidad});

  final double opacidad;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    final trazo = Paint()
      ..color = kGrisClaroSeda.withValues(alpha: opacidad)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    const n = 16;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), i * math.pi * 2 / n, math.pi / n, false, trazo);
    }
  }

  @override
  bool shouldRepaint(_PintorHuecoSala old) => old.opacidad != opacidad;
}

// =============================================================================
// La configuración (anfitrión)
// =============================================================================

class _TarjetaModo extends StatelessWidget {
  const _TarjetaModo({
    super.key,
    required this.orden,
    required this.icono,
    required this.titulo,
    required this.regla,
    required this.elegido,
    required this.onTap,
  });

  final int orden;
  final IconData icono;
  final String titulo;
  final String regla;
  final bool elegido;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pulsable(
        onTap: onTap,
        haptica: false,
        escala: 0.98,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: kCurvaSeda,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: elegido ? kAcentoSuaveSeda : kSuperficieSeda,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: elegido ? kAcentoOscuroSeda : Colors.transparent, width: 1.6),
            boxShadow: elegido
                ? [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 6))]
                : sombraSeda(0.7),
          ),
          child: Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: elegido ? kDegradadoCoral : null,
                color: elegido ? null : kAcentoSuaveSeda,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icono, color: elegido ? Colors.white : kAcentoProfundoSeda, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titulo, style: const TextStyle(color: kTintaSeda, fontSize: 15.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(regla, style: const TextStyle(color: kGrisSeda, fontSize: 13, height: 1.35)),
              ]),
            ),
            const SizedBox(width: 8),
            AnimatedScale(
              duration: const Duration(milliseconds: 320),
              curve: Curves.elasticOut,
              scale: elegido ? 1 : 0,
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(color: kAcentoProfundoSeda, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
              ),
            ),
          ]),
        ),
      );
}

/// Las vidas de Guardia: cinco corazones; tocar el tercero son tres vidas.
class _ElegirVidas extends StatelessWidget {
  const _ElegirVidas({required this.valor, required this.alCambiar});

  final int valor;
  final ValueChanged<int> alCambiar;

  @override
  Widget build(BuildContext context) => SuperficieSeda(
        padding: const EdgeInsets.fromLTRB(10, 12, 18, 12),
        radio: 22,
        child: Row(children: [
          for (var i = 1; i <= 5; i++)
            GestureDetector(
              key: ValueKey('versus.seda.vidas.$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () => alCambiar(i),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: i <= valor ? 1 : 0),
                    duration: Duration(milliseconds: 380 + i * 40),
                    curve: Curves.elasticOut,
                    builder: (context, v, _) => Transform.scale(
                      scale: 0.82 + 0.18 * v,
                      child: CorazonSeda(lado: 24, lleno: v > 0.5),
                    ),
                  ),
                ),
              ),
            ),
          const Spacer(),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              valor == 1 ? 'Muerte súbita' : '$valor vidas',
              key: ValueKey(valor),
              style: const TextStyle(color: kTintaSeda, fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
        ]),
      );
}

/// Una ficha de asignatura (con cuántas preguntas tiene) o «Todas».
class _Ficha extends StatelessWidget {
  const _Ficha({super.key, required this.texto, required this.elegida, required this.onTap, this.cifra});

  final String texto;
  final int? cifra;
  final bool elegida;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Pulsable(
          onTap: onTap,
          haptica: false,
          escala: 0.94,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: kCurvaSeda,
            padding: EdgeInsets.fromLTRB(elegida ? 8 : 14, 8, 12, 8),
            decoration: BoxDecoration(
              color: elegida ? kAcentoSuaveSeda : kSuperficieSeda,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: elegida ? kAcentoOscuroSeda : kLineaSeda, width: elegida ? 1.4 : 1),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                child: elegida
                    ? const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(Icons.check_rounded, size: 16, color: kAcentoProfundoSeda),
                      )
                    : const SizedBox.shrink(),
              ),
              Text(texto, style: const TextStyle(color: kTintaSeda, fontSize: 13.5, fontWeight: FontWeight.w500)),
              if (cifra != null) ...[
                const SizedBox(width: 6),
                Text('$cifra', style: TextStyle(color: elegida ? kAcentoProfundoSeda : kGrisSeda, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ],
            ]),
          ),
        ),
      );
}

/// Un selector de segmentos con una pastilla coral que se desliza a la opción elegida.
class _Segmentos extends StatelessWidget {
  const _Segmentos({required this.valores, required this.valor, required this.alCambiar});

  final List<int> valores;
  final int valor;
  final ValueChanged<int> alCambiar;

  @override
  Widget build(BuildContext context) {
    final i = math.max(0, valores.indexOf(valor));
    return Container(
      height: 50,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: kSuperficieSeda, borderRadius: BorderRadius.circular(18), boxShadow: sombraSeda(0.6)),
      child: LayoutBuilder(builder: (context, c) {
        final ancho = c.maxWidth / valores.length;
        return Stack(children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 380),
            curve: kCurvaSeda,
            left: ancho * i,
            top: 0,
            bottom: 0,
            width: ancho,
            child: Container(
              decoration: BoxDecoration(
                gradient: kDegradadoCoral,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))],
              ),
            ),
          ),
          Row(children: [
            for (final v in valores)
              Expanded(
                child: GestureDetector(
                  key: ValueKey('versus.seda.cuenta.$v'),
                  behavior: HitTestBehavior.opaque,
                  onTap: v == valor ? null : () => alCambiar(v),
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 220),
                      style: TextStyle(
                        color: v == valor ? Colors.white : kTintaSeda,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Lexend',
                      ),
                      child: Text('$v'),
                    ),
                  ),
                ),
              ),
          ]),
        ]);
      }),
    );
  }
}

/// La barra de abajo del anfitrión: el botón de empezar siempre a la vista, diciendo qué falta.
class _BarraEmpezar extends StatelessWidget {
  const _BarraEmpezar({
    required this.lateral,
    required this.texto,
    required this.detalle,
    required this.esError,
    required this.ocupado,
    required this.onTap,
  });

  final double lateral;
  final String texto;
  final String? detalle;
  final bool esError;
  final bool ocupado;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ClipRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: EdgeInsets.fromLTRB(lateral, 12, lateral, 14 + MediaQuery.paddingOf(context).bottom),
            decoration: BoxDecoration(
              color: kFondoSeda.withValues(alpha: 0.82),
              border: Border(top: BorderSide(color: Colors.black.withValues(alpha: 0.05))),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Apagado, no es un botón desvaído (blanco sobre coral claro no se lee): es un aviso de
              // lo que falta, en gris; cuando está todo, el botón coral.
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: kCurvaSeda,
                transitionBuilder: (h, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween<double>(begin: 0.96, end: 1).animate(a), child: h)),
                child: onTap == null && !ocupado
                    ? Container(
                        key: const ValueKey('versus.seda.empezar'),
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: kSuperficieSeda,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: kLineaSeda),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.hourglass_empty_rounded, size: 18, color: kGrisSeda),
                          const SizedBox(width: 8),
                          Text(texto, style: const TextStyle(color: kGrisSeda, fontSize: 15, fontWeight: FontWeight.w600)),
                        ]),
                      )
                    : BotonSeda(
                        key: const ValueKey('versus.seda.empezar'),
                        texto: texto,
                        icono: Icons.play_arrow_rounded,
                        ocupado: ocupado,
                        onTap: onTap,
                      ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                child: detalle == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          detalle!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: esError ? const Color(0xFFC9503F) : kGrisSeda, fontSize: 12.5),
                        ),
                      ),
              ),
            ]),
          ),
        ),
      );
}

// =============================================================================
// La espera del invitado
// =============================================================================

/// Lo que ve quien NO es anfitrión: en vivo, lo que el anfitrión va marcando.
class _EsperaInvitado extends StatelessWidget {
  const _EsperaInvitado({required this.borrador});

  final VersusLobbyDraft? borrador;

  @override
  Widget build(BuildContext context) {
    final d = borrador;
    return SuperficieSeda(
      key: const ValueKey('versus.seda.espera'),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      radio: 26,
      child: Column(children: [
        const _Ondas(),
        const SizedBox(height: 14),
        const Text('Esperando al anfitrión', style: TextStyle(color: kTintaSeda, fontSize: 17, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(
          d == null ? 'Está preparando la partida.' : 'Esto es lo que lleva elegido.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: kGrisSeda, fontSize: 13.5),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 320),
          curve: kCurvaSeda,
          child: d == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: Column(children: [
                    const Divider(height: 1, thickness: 0.6, color: kLineaSeda),
                    const SizedBox(height: 16),
                    _LineaBorrador(
                      etiqueta: 'Modo',
                      valor: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(
                          switch (d.mode) {
                            VersusMode.survival => Icons.favorite_rounded,
                            VersusMode.mirRank => Icons.trending_up_rounded,
                            VersusMode.classic => Icons.bolt_rounded,
                            _ => Icons.more_horiz_rounded,
                          },
                          size: 17,
                          color: d.mode == null ? kGrisClaroSeda : kAcentoProfundoSeda,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          d.mode == null ? 'Sin elegir' : VersusMode.labelOf(d.mode),
                          style: TextStyle(color: d.mode == null ? kGrisSeda : kTintaSeda, fontSize: 14.5, fontWeight: FontWeight.w600),
                        ),
                      ]),
                      clave: d.mode ?? '-',
                    ),
                    if (d.mode == VersusMode.survival)
                      _LineaBorrador(
                        etiqueta: 'Vidas',
                        valor: Row(mainAxisSize: MainAxisSize.min, children: [
                          for (var i = 0; i < d.lives; i++)
                            const Padding(padding: EdgeInsets.only(left: 3), child: CorazonSeda(lado: 15)),
                        ]),
                        clave: '${d.lives}',
                      ),
                    _LineaBorrador(
                      etiqueta: 'Preguntas',
                      valor: Text('${d.count}', style: const TextStyle(color: kTintaSeda, fontSize: 14.5, fontWeight: FontWeight.w600)),
                      clave: '${d.count}',
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        d.subjects.isEmpty ? 'Aún sin asignaturas' : 'Asignaturas',
                        style: const TextStyle(color: kGrisSeda, fontSize: 13),
                      ),
                    ),
                    if (d.subjects.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final s in d.subjects)
                            EntraSeda(
                              key: ValueKey('asig-$s'),
                              desde: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(99)),
                                child: Text(s, style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 12.5, fontWeight: FontWeight.w500)),
                              ),
                            ),
                        ]),
                      ),
                    ],
                  ]),
                ),
        ),
      ]),
    );
  }
}

class _LineaBorrador extends StatelessWidget {
  const _LineaBorrador({required this.etiqueta, required this.valor, required this.clave});

  final String etiqueta;
  final Widget valor;
  final String clave;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Text(etiqueta, style: const TextStyle(color: kGrisSeda, fontSize: 13)),
          const Spacer(),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (h, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(a), child: h),
            ),
            child: KeyedSubtree(key: ValueKey(clave), child: valor),
          ),
        ]),
      );
}

/// Tres ondas que salen de un rayo: la espera, viva.
class _Ondas extends StatefulWidget {
  const _Ondas();

  @override
  State<_Ondas> createState() => _OndasState();
}

class _OndasState extends State<_Ondas> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 84,
        height: 84,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, hijo) => CustomPaint(painter: _PintorOndas(t: _c.value), child: hijo),
          child: Center(
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(gradient: kDegradadoCoral, shape: BoxShape.circle, boxShadow: [
                BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4)),
              ]),
              child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 24),
            ),
          ),
        ),
      );
}

class _PintorOndas extends CustomPainter {
  _PintorOndas({required this.t});

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final f = (t + i / 3) % 1.0;
      canvas.drawCircle(
        c,
        22 + 20 * f,
        Paint()
          ..color = kAcentoSeda.withValues(alpha: 0.45 * (1 - f))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorOndas old) => old.t != t;
}

/// Una banda de aviso arriba (estás mirando, no jugando).
class _Banda extends StatelessWidget {
  const _Banda({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kFalloSuaveVersus, borderRadius: BorderRadius.circular(18)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.visibility_rounded, size: 19, color: kFalloVersus),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Estás mirando, no jugando', style: TextStyle(color: kFalloVersus, fontSize: 13.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(texto, style: const TextStyle(color: kTintaSeda, fontSize: 13, height: 1.4)),
            ]),
          ),
        ]),
      );
}
