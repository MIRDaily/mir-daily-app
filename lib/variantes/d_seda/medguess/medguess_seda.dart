// El MedGuess de la D · Seda, pensado para el móvil (10/12/2026).
//
// Por qué se rehízo: en el móvil la pantalla de siempre no cabía (la tarjeta del término, un tablero
// de 6×5 casillas de hasta 56 px y la lista de pistas pedían scroll, con el teclado fijo debajo) y
// no se entendía: el tablero parece un Wordle, pero aquí la posición no importa. Cada letra del
// intento que esté en el término lo destapa allí donde aparezca.
//
// Así que la pantalla cuenta eso, de arriba abajo:
//  - Lo que se busca: el término, grande, con sus huecos hundidos. Cada letra que se destapa sale
//    de su hueco justo cuando se voltea, abajo, la letra del intento que la destapa.
//  - Los seis intentos en dos filas de tres (lo probado y lo que queda, de un vistazo) y la pista
//    abierta; antes del primer intento, en su sitio, cómo se juega en una frase.
//  - Al alcance del pulgar, una bandeja con la fila donde se escribe, una línea que dice qué hacer
//    o qué ha pasado («2 letras nuevas en el término») y el teclado, que sabe qué letras están.
//  - Al terminar, la bandeja se convierte en el resultado: sello, intentos y cuenta atrás.
//  - «?» arriba abre las reglas enteras, con un ejemplo.
//
// La partida es la de siempre: mismo servidor, mismo `MedGuessController`, mismas reglas. Se monta
// en lugar de la de siempre con `MedGuessAlternativo` (core/diseno), que solo pone la D.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/medguess.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/medguess_api.dart';
import '../../../features/medguess/medguess_controller.dart';
import '../../../features/tutorial/voz_mascota.dart';
import '../tema_seda.dart';
import 'piezas_medguess_seda.dart';

/// Para `MedGuessAlternativo(pantalla: …)` (main_variantes.dart).
Widget medGuessSeda(BuildContext context, MedGuessApi? api) => MedGuessSeda(api: api);

class MedGuessSeda extends StatefulWidget {
  const MedGuessSeda({super.key, this.api});

  /// Para los tests: si no se pasa, se usa la API real con la sesión de la app.
  final MedGuessApi? api;

  @override
  State<MedGuessSeda> createState() => _MedGuessSedaState();
}

class _MedGuessSedaState extends State<MedGuessSeda> {
  late final MedGuessController _c;
  final List<Timer> _timers = [];

  /// El intento que se está volteando. Mientras tanto la partida se ve como estaba antes de él
  /// (los intentos, el teclado y lo que queda) y no se puede escribir.
  IntentoMedGuess? _revelando;

  /// Lo que ese intento destapa en el término, y cuándo (ver `destapadasPorIntento`).
  Map<String, int> _destapadas = const {};
  int _ciclo = 0;

  /// Lo que pasa al acabar de voltear el último intento: la ola del término resuelto, las letras
  /// que no se destaparon (las del término al perder; las de los sinónimos, siempre) y el sello del
  /// resultado. Abriendo una partida ya terminada, nada.
  bool _ola = false;
  bool _falladas = false;
  bool _finalAnimado = false;

  /// La pista que se ve (null: la última) y si se acaba de abrir.
  int? _pista;
  bool _pistaNueva = false;

  /// Lo que dejó el último intento («2 letras nuevas…»), hasta que se empieza a escribir otro.
  String? _resumen;

  @override
  void initState() {
    super.initState();
    final api = widget.api ?? _apiReal(context.read<ApiService>());
    _c = MedGuessController(api)..cargar();
  }

  static MedGuessApi _apiReal(ApiService sesion) =>
      MedGuessApi(token: sesion.validToken, baseUrl: AppConfig.apiBaseUrl, client: sesion.clienteConSesion);

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _c.dispose();
    super.dispose();
  }

  void _despues(int ms, VoidCallback f) {
    _timers.add(Timer(Duration(milliseconds: ms), () {
      if (mounted) f();
    }));
  }

  bool get _puedeTeclear => _revelando == null && _c.puedeTeclear;

  void _teclear(String l) {
    if (!_puedeTeclear || _c.actual.length >= largoIntentoMedGuess) return;
    VibraSeda.tic();
    _resumen = null;
    _c.teclear(l);
  }

  void _borrar() {
    if (!_puedeTeclear || _c.actual.isEmpty) return;
    VibraSeda.tic();
    _c.borrar();
  }

  Future<void> _enviar() async {
    if (_revelando != null) return;
    final antes = _c.estado;
    final r = await _c.enviar();
    if (!mounted || r == null) return;
    switch (r) {
      case ResultadoEnvio.noValida:
      case ResultadoEnvio.error:
        VibraSeda.mal();
      case ResultadoEnvio.revelado:
        final ahora = _c.estado;
        if (antes != null && ahora != null && ahora.intentos.isNotEmpty) _revelar(antes, ahora);
    }
  }

  void _revelar(EstadoMedGuess antes, EstadoMedGuess ahora) {
    final intento = ahora.intentos.last;
    setState(() {
      _revelando = intento;
      _ciclo++;
      _destapadas = destapadasPorIntento(antes, ahora, intento);
      _resumen = null;
      _pistaNueva = false;
    });
    // Cada casilla, al darse la vuelta: un blip (más agudo si la letra está) y, si destapa algo, un
    // toque.
    for (var i = 0; i < largoIntentoMedGuess; i++) {
      _despues(retrasoLetraMedGuess(i), () {
        final esta = intento.resultado[i] != LetraMedGuess.ausente;
        if (intento.resultado[i] == LetraMedGuess.encontrada) VibraSeda.toque();
        VozMascota.instancia.blip(esta ? 3 + i : i);
      });
    }
    _despues(msReveladoMedGuess + 380, () {
      setState(() {
        _revelando = null;
        _resumen = ahora.terminado ? null : _resumenDe(intento);
        if (ahora.pistas.length > antes.pistas.length) {
          _pista = null;
          _pistaNueva = true;
        }
        if (ahora.terminado) {
          _ola = ahora.resuelto;
          _falladas = true;
          _finalAnimado = true;
        }
      });
      if (ahora.terminado) ahora.resuelto ? VibraSeda.celebrar() : VibraSeda.golpe();
    });
  }

  static String _resumenDe(IntentoMedGuess i) {
    final nuevas = {
      for (var k = 0; k < i.palabra.length; k++)
        if (i.resultado[k] == LetraMedGuess.encontrada) i.palabra[k],
    };
    return switch (nuevas.length) {
      0 => 'Ninguna letra nueva. Prueba con otras',
      1 => '¡1 letra nueva en el término!',
      final n => '¡$n letras nuevas en el término!',
    };
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    // Se abre en el Navigator raíz, fuera del armazón de la D: el tema de la D, aquí también.
    return Theme(
      data: temaSeda(Theme.of(context)),
      child: _pantalla(pad),
    );
  }

  Widget _pantalla(EdgeInsets pad) {
    return Scaffold(
      backgroundColor: kFondoSeda,
      body: ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
          final e = _c.estado;
          return Column(
            children: [
              SizedBox(height: pad.top),
              _BarraSuperior(onAyuda: e == null ? null : () => mostrarAyudaMedGuessSeda(context)),
              Expanded(
                child: e != null
                    ? _juego(context, e)
                    : _c.cargando
                        ? const _Espera()
                        : _ErrorCarga(mensaje: _c.errorCarga, onReintentar: _c.cargar),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _juego(BuildContext context, EstadoMedGuess e) {
    final tam = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final revelando = _revelando;
    final visibles =
        revelando != null && e.intentos.isNotEmpty ? e.intentos.sublist(0, e.intentos.length - 1) : e.intentos;
    final jugando = revelando != null || !e.terminado;
    // En un móvil bajo (640 de alto) todo se aprieta un poco para que quepa sin scroll.
    final bajo = tam.height < 700;
    final lateral = tam.width > 560 ? (tam.width - 520) / 2 : 20.0;
    final lateralBandeja = tam.width > 560 ? (tam.width - 520) / 2 : 6.0;

    final centro = LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Padding(
            padding: EdgeInsets.fromLTRB(lateral, 0, lateral, bajo ? 10 : 14),
            child: Column(
              // El término, centrado en el hueco que queda; los intentos y la pista, abajo, junto
              // a la bandeja.
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox.shrink(),
                Padding(
                  padding: EdgeInsets.fromLTRB(0, bajo ? 2 : 10, 0, bajo ? 12 : 22),
                  child: Column(
                    children: [
                      if (e.categoria.isNotEmpty) ...[
                        Text(
                          e.categoria.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: kAcentoProfundoSeda,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.6,
                          ),
                        ),
                        SizedBox(height: bajo ? 10 : 14),
                      ],
                      TerminoSeda(
                        compacto: bajo,
                        estado: e,
                        jugando: jugando,
                        destapadas: _destapadas,
                        ciclo: _ciclo,
                        ola: _ola,
                        mostrarFalladas: _falladas,
                      ),
                    ],
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _RotuloIntentos(usados: visibles.length, terminado: !jugando),
                    SizedBox(height: bajo ? 6 : 8),
                    IntentosSeda(intentos: visibles, alto: bajo ? 32 : 36),
                    SizedBox(height: bajo ? 10 : 12),
                    PistaSeda(
                      estado: e,
                      indice: _pista ?? (e.pistas.length - 1),
                      ayuda: visibles.isEmpty && jugando,
                      nueva: _pistaNueva,
                      onCambiar: (i) => setState(() {
                        _pista = i;
                        _pistaNueva = false;
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final Widget bandeja;
    if (e.terminado && revelando == null) {
      bandeja = _Final(
        key: const ValueKey('final'),
        estado: e,
        animar: _finalAnimado,
        onVolver: () => Navigator.of(context).maybePop(),
      );
    } else {
      bandeja = Column(
        key: const ValueKey('jugar'),
        mainAxisSize: MainAxisSize.min,
        children: [
          _Linea(texto: _textoLinea(visibles), aviso: _c.aviso != null, destacada: _resumen != null && _c.aviso == null),
          SizedBox(height: bajo ? 6 : 10),
          EntradaSeda(
            letras: _c.actual,
            revelando: revelando,
            ciclo: _ciclo,
            sacudidas: _c.sacudidas,
            enviando: _c.enviando,
            lado: bajo ? 44 : 52,
          ),
          SizedBox(height: bajo ? 10 : 16),
          TecladoSeda(
            estados: estadoTeclasMedGuess(visibles),
            activo: _puedeTeclear,
            puedeEnviar: _puedeTeclear && _c.puedeEnviar,
            enviando: _c.enviando,
            onLetra: _teclear,
            onBorrar: _borrar,
            onEnviar: _enviar,
            alto: bajo ? 42 : 50,
          ),
        ],
      );
    }

    return Column(
      children: [
        Expanded(child: centro),
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: kBandejaMedGuess,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.fromLTRB(lateralBandeja, bajo ? 10 : 14, lateralBandeja, pad.bottom + (bajo ? 6 : 10)),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 420),
            curve: kCurvaSeda,
            alignment: Alignment.bottomCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: kCurvaSeda,
              transitionBuilder: (hijo, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(a),
                  child: hijo,
                ),
              ),
              child: bandeja,
            ),
          ),
        ),
      ],
    );
  }

  /// La línea sobre la fila: qué hacer ahora o qué ha pasado.
  String _textoLinea(List<IntentoMedGuess> visibles) {
    if (_c.aviso != null) return _c.aviso!;
    if (_c.enviando) return 'Comprobando…';
    if (_revelando != null) return 'Destapando…';
    if (_resumen != null && _c.actual.isEmpty) return _resumen!;
    if (_c.actual.length == largoIntentoMedGuess) return 'Pulsa Enviar para probarla';
    return visibles.isEmpty ? 'Escribe una palabra de 5 letras' : 'Prueba otra palabra de 5 letras';
  }
}

/* ════════════════════════════════════════════════════════════════════════
   Arriba
═══════════════════════════════════════════════════════════════════════════ */

class _BarraSuperior extends StatelessWidget {
  const _BarraSuperior({required this.onAyuda});

  final VoidCallback? onAyuda;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            _BotonRedondo(
              key: const ValueKey('medguess.seda.atras'),
              icono: Icons.arrow_back_rounded,
              etiqueta: 'Atrás',
              onTap: () => Navigator.of(context).maybePop(),
            ),
            const Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('MedGuess', style: TextStyle(color: kTintaSeda, fontSize: 17, fontWeight: FontWeight.w600)),
                  Text('Reto del día', style: TextStyle(color: kGrisSeda, fontSize: 12)),
                ],
              ),
            ),
            if (onAyuda != null)
              _BotonRedondo(
                key: const ValueKey('medguess.seda.ayuda'),
                icono: Icons.question_mark_rounded,
                etiqueta: 'Cómo se juega',
                onTap: onAyuda!,
              )
            else
              const SizedBox(width: 40),
          ],
        ),
      ),
    );
  }
}

class _BotonRedondo extends StatelessWidget {
  const _BotonRedondo({super.key, required this.icono, required this.etiqueta, required this.onTap});

  final IconData icono;
  final String etiqueta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: etiqueta,
        child: Pulsable(
          onTap: onTap,
          escala: 0.9,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: kSuperficieSeda, shape: BoxShape.circle, boxShadow: sombraSeda(0.8)),
            child: Icon(icono, size: 20, color: kTintaSeda),
          ),
        ),
      );
}

class _RotuloIntentos extends StatelessWidget {
  const _RotuloIntentos({required this.usados, required this.terminado});

  final int usados;
  final bool terminado;

  @override
  Widget build(BuildContext context) {
    final quedan = maxIntentosMedGuess - usados;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          const Text('Tus intentos', style: TextStyle(color: kGrisSeda, fontSize: 12.5, fontWeight: FontWeight.w500)),
          const Spacer(),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Text(
              terminado
                  ? '$usados de $maxIntentosMedGuess'
                  : quedan == 1
                      ? 'Queda 1'
                      : 'Quedan $quedan',
              key: ValueKey('$usados-$terminado'),
              style: TextStyle(
                color: !terminado && quedan <= 2 ? kAcentoProfundoSeda : kTintaSeda,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// La línea sobre la fila donde se escribe. Siempre del mismo alto, para que nada salte.
class _Linea extends StatelessWidget {
  const _Linea({required this.texto, required this.aviso, required this.destacada});

  final String texto;
  final bool aviso;
  final bool destacada;

  @override
  Widget build(BuildContext context) {
    final color = aviso ? kAcentoProfundoSeda : (destacada ? kTintaSeda : kGrisSeda);
    return SizedBox(
      height: 20,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: Row(
          key: ValueKey(texto),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (aviso) ...[
              const Icon(Icons.error_outline_rounded, size: 16, color: kAcentoProfundoSeda),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  texto,
                  maxLines: 1,
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: aviso || destacada ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/* ════════════════════════════════════════════════════════════════════════
   El resultado
═══════════════════════════════════════════════════════════════════════════ */

class _Final extends StatefulWidget {
  const _Final({super.key, required this.estado, required this.animar, required this.onVolver});

  final EstadoMedGuess estado;

  /// Recién terminada: el sello se dibuja. Abriendo una partida ya terminada, ya está.
  final bool animar;
  final VoidCallback onVolver;

  @override
  State<_Final> createState() => _FinalState();
}

class _FinalState extends State<_Final> with SingleTickerProviderStateMixin {
  late final AnimationController _sello =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1000), value: widget.animar ? 0 : 1);
  Timer? _minuto;

  @override
  void initState() {
    super.initState();
    if (widget.animar) _sello.forward();
    _minuto = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _minuto?.cancel();
    _sello.dispose();
    super.dispose();
  }

  /// Hasta la medianoche: el MedGuess nuevo sale con el día.
  String _cuentaAtras() {
    final ahora = relojSeda();
    final falta = DateTime(ahora.year, ahora.month, ahora.day + 1).difference(ahora);
    final h = falta.inHours;
    final m = falta.inMinutes % 60;
    return h == 0 ? 'Nuevo MedGuess en $m min' : 'Nuevo MedGuess en $h h $m min';
  }

  /// Como la web: una exclamación que no cambia si se vuelve a abrir el mismo resultado.
  String get _exclamacion {
    final e = widget.estado;
    final opciones = e.resuelto
        ? const ['Increíble', 'Perfecto', 'Dominado', 'Nivel MIR']
        : const ['Casi', 'Buen intento', 'Mañana lo clavas'];
    final semilla = '${e.intentosUsados}-${e.respuesta ?? ''}-${e.resuelto}';
    var h = 0;
    for (final u in semilla.codeUnits) {
      h = (h * 31 + u) & 0x7fffffff;
    }
    return opciones[h % opciones.length];
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.estado;
    final gano = e.resuelto;
    final usados = e.intentosUsados;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AnimatedBuilder(animation: _sello, builder: (context, _) => _Sello(t: _sello.value, gano: gano)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gano ? '¡$_exclamacion!' : 'Intentos agotados',
                      style: const TextStyle(color: kTintaSeda, fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -0.4),
                    ),
                    const SizedBox(height: 3),
                    if (gano)
                      Text(
                        usados == 1 ? 'Resuelto a la primera' : 'Resuelto en $usados de $maxIntentosMedGuess intentos',
                        style: const TextStyle(color: kGrisSeda, fontSize: 13.5),
                      )
                    else
                      Text.rich(
                        TextSpan(children: [
                          if (e.respuesta != null) ...[
                            const TextSpan(text: 'Era '),
                            TextSpan(
                              text: e.respuesta,
                              style: const TextStyle(color: kTintaSeda, fontWeight: FontWeight.w600),
                            ),
                            TextSpan(text: '. ¡$_exclamacion!'),
                          ] else
                            TextSpan(text: '¡$_exclamacion!'),
                        ]),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: kGrisSeda, fontSize: 13.5),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.schedule_rounded, size: 15, color: kGrisSeda),
              const SizedBox(width: 6),
              Text(
                _cuentaAtras(),
                style: const TextStyle(color: kGrisSeda, fontSize: 13, fontFeatures: [FontFeature.tabularFigures()]),
              ),
            ],
          ),
          const SizedBox(height: 14),
          BotonSeda(key: const ValueKey('medguess.seda.volver'), texto: 'Volver', onTap: widget.onVolver),
        ],
      ),
    );
  }
}

class _Sello extends StatelessWidget {
  const _Sello({required this.t, required this.gano});

  final double t;
  final bool gano;

  @override
  Widget build(BuildContext context) {
    final crece = Curves.elasticOut.transform((t / 0.75).clamp(0.0, 1.0));
    final trazo = Curves.easeOutCubic.transform(((t - 0.3) / 0.6).clamp(0.0, 1.0));
    return SizedBox(
      width: 58,
      height: 58,
      child: Transform.scale(
        scale: 0.4 + 0.6 * crece,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: gano ? kDegradadoCoral : null,
            color: gano ? null : kHuecoMedGuess,
            boxShadow: gano
                ? [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6))]
                : null,
          ),
          child: gano
              ? CustomPaint(painter: _Marca(trazo))
              : Opacity(opacity: trazo, child: const Icon(Icons.nightlight_round, color: kGrisSeda, size: 24)),
        ),
      ),
    );
  }
}

class _Marca extends CustomPainter {
  _Marca(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final s = size.shortestSide;
    final camino = Path()
      ..moveTo(s * 0.29, s * 0.52)
      ..lineTo(s * 0.44, s * 0.66)
      ..lineTo(s * 0.72, s * 0.37);
    final metrica = camino.computeMetrics().first;
    canvas.drawPath(
      metrica.extractPath(0, metrica.length * math.min(1, t)),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Marca old) => old.t != t;
}

/* ════════════════════════════════════════════════════════════════════════
   Cargando y error
═══════════════════════════════════════════════════════════════════════════ */

/// Mientras carga, nada; a partir de 450 ms, un indicador discreto (como el resto de la D).
class _Espera extends StatefulWidget {
  const _Espera();

  @override
  State<_Espera> createState() => _EsperaState();
}

class _EsperaState extends State<_Espera> {
  bool _ver = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 450), () {
      if (mounted) setState(() => _ver = true);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: _ver
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: kAcentoOscuroSeda),
              )
            : const SizedBox.shrink(),
      );
}

class _ErrorCarga extends StatelessWidget {
  const _ErrorCarga({required this.mensaje, required this.onReintentar});

  final String? mensaje;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: kAcentoSuaveSeda, shape: BoxShape.circle),
              child: const Icon(Icons.extension_off_rounded, size: 28, color: kAcentoProfundoSeda),
            ),
            const SizedBox(height: 16),
            Text(
              mensaje ?? 'No se pudo cargar MedGuess',
              textAlign: TextAlign.center,
              style: const TextStyle(color: kTintaSeda, fontSize: 16, fontWeight: FontWeight.w500, height: 1.35),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 220,
              child: BotonSeda(texto: 'Reintentar', icono: Icons.refresh_rounded, onTap: onReintentar),
            ),
          ],
        ),
      ),
    );
  }
}

/* ════════════════════════════════════════════════════════════════════════
   Cómo se juega
═══════════════════════════════════════════════════════════════════════════ */

/// Las reglas enteras, con un ejemplo hecho con las mismas piezas que el juego.
Future<void> mostrarAyudaMedGuessSeda(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0xFF3A1F1A).withValues(alpha: 0.28),
      builder: (_) => const _HojaAyuda(),
    );

class _HojaAyuda extends StatelessWidget {
  const _HojaAyuda();

  static const EstadoMedGuess _ejemplo = EstadoMedGuess(
    categoria: '',
    intentosUsados: 1,
    resuelto: false,
    terminado: false,
    intentos: [],
    terminos: [TerminoMedGuess('AS_A')],
    pistas: [],
    totalPistas: 0,
  );

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9, maxWidth: 560),
      decoration: const BoxDecoration(
        color: kFondoSeda,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, 10, 22, pad.bottom + 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: kLineaSeda, borderRadius: BorderRadius.circular(99)),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Cómo se juega',
              style: TextStyle(color: kTintaSeda, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -0.6),
            ),
            const SizedBox(height: 4),
            const Text('Destapa el término médico del día.', style: TextStyle(color: kGrisSeda, fontSize: 14.5)),
            const SizedBox(height: 20),
            const _Paso(
              n: 1,
              titulo: 'Escribe cualquier palabra de 5 letras',
              texto: 'No tiene que ser médica: sirve para tantear letras.',
            ),
            const _Paso(
              n: 2,
              titulo: 'Sus letras destapan el término',
              texto: 'Cada letra que esté se destapa en todos sus huecos. La posición no importa: no es un Wordle.',
              ejemplo: Row(
                children: [
                  SizedBox(
                    width: 116,
                    child: HuecoIntentoSeda(
                      numero: 1,
                      intento: IntentoMedGuess('SALUD', [
                        LetraMedGuess.encontrada,
                        LetraMedGuess.encontrada,
                        LetraMedGuess.ausente,
                        LetraMedGuess.ausente,
                        LetraMedGuess.ausente,
                      ]),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(Icons.arrow_forward_rounded, size: 18, color: kGrisClaroSeda),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(width: 150, child: TerminoSeda(estado: _ejemplo)),
                    ),
                  ),
                ],
              ),
            ),
            const _Paso(
              n: 3,
              titulo: 'Tienes 6 intentos',
              texto: 'Cada intento que no lo resuelve abre una pista. Se gana al destapar el término entero '
                  '(si tiene sinónimos, basta con uno).',
            ),
            const SizedBox(height: 4),
            const Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                _Muestra(fondo: kAcentoSeda, letra: Colors.white, texto: 'Está y la destapas'),
                _Muestra(fondo: kAcentoSuaveSeda, letra: kAcentoProfundoSeda, texto: 'Ya la tenías'),
                _Muestra(fondo: null, letra: kGrisClaroSeda, texto: 'No está'),
              ],
            ),
            const SizedBox(height: 22),
            BotonSeda(
              key: const ValueKey('medguess.seda.entendido'),
              texto: 'Entendido',
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso({required this.n, required this.titulo, required this.texto, this.ejemplo});

  final int n;
  final String titulo;
  final String texto;
  final Widget? ejemplo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: kAcentoSuaveSeda, shape: BoxShape.circle),
              child: Text(
                '$n',
                style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: const TextStyle(color: kTintaSeda, fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 3),
                  Text(texto, style: const TextStyle(color: kGrisSeda, fontSize: 13.5, height: 1.4)),
                  if (ejemplo != null) ...[const SizedBox(height: 12), ejemplo!],
                ],
              ),
            ),
          ],
        ),
      );
}

class _Muestra extends StatelessWidget {
  const _Muestra({required this.fondo, required this.letra, required this.texto});

  final Color? fondo;
  final Color letra;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fondo,
              borderRadius: BorderRadius.circular(6),
              border: fondo == null ? Border.all(color: kLineaSeda) : null,
            ),
            child: Text('A', style: TextStyle(color: letra, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 7),
          Text(texto, style: const TextStyle(color: kTintaSeda, fontSize: 13)),
        ],
      );
}
