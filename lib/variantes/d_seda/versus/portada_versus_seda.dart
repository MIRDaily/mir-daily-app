import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/auth_provider.dart';
import '../../comun/acciones_versus.dart';
import '../tema_seda.dart';
import 'piezas_versus_seda.dart';

// La pestaña Versus renovada de la D. Hace lo mismo que la de siempre (crear sala, unirse con el
// código, escanear el QR, con `AccionesVersus`), con más vida:
//  - arriba, la arena: tu avatar frente a un hueco que espera rival, con un «VS» que respira y un
//    chispazo de vez en cuando; debajo, «Crear sala»;
//  - unirse: seis casillas (al sexto carácter se entra solo), «Pegar» para el código que llega por
//    WhatsApp y el escáner del QR;
//  - los tres modos, cada uno con su animación pequeña, para saber a qué se va a jugar.

class PortadaVersusRenovada extends StatefulWidget {
  const PortadaVersusRenovada({super.key});

  @override
  State<PortadaVersusRenovada> createState() => _PortadaVersusRenovadaState();
}

class _PortadaVersusRenovadaState extends State<PortadaVersusRenovada> with SingleTickerProviderStateMixin {
  final TextEditingController _codigo = TextEditingController();
  final FocusNode _foco = FocusNode();
  late final AnimationController _temblor = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));
  String? _errorVisto;

  /// Lo que dice «Pegar» cuando en el portapapeles no hay un código.
  String? _avisoPegar;

  @override
  void dispose() {
    _codigo.dispose();
    _foco.dispose();
    _temblor.dispose();
    super.dispose();
  }

  void _unirse(AccionesVersus versus, NavigatorState nav) {
    _foco.unfocus();
    versus.unirse(nav, _codigo.text);
  }

  Future<void> _pegar(AccionesVersus versus, NavigatorState nav) async {
    String? texto;
    try {
      texto = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } catch (_) {
      texto = null;
    }
    if (!mounted) return;
    final pin = pinEnTexto(texto);
    if (pin == null) {
      VibraSeda.mal();
      setState(() => _avisoPegar = 'No hay ningún código copiado.');
      return;
    }
    VibraSeda.tic();
    versus.limpiarError();
    setState(() {
      _avisoPegar = null;
      _codigo.value = TextEditingValue(text: pin, selection: TextSelection.collapsed(offset: pin.length));
    });
    _unirse(versus, nav);
  }

  @override
  Widget build(BuildContext context) {
    final versus = context.watch<AccionesVersus>();
    final nav = Navigator.of(context, rootNavigator: true);
    // Un error nuevo hace temblar las casillas (y vibra).
    if (versus.error != null && versus.error != _errorVisto) {
      _errorVisto = versus.error;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        VibraSeda.mal();
        _temblor.forward(from: 0);
      });
    } else if (versus.error == null) {
      _errorVisto = null;
    }
    final error = versus.error ?? _avisoPegar;

    return PaginaSeda(
      titulo: 'Versus',
      subtitulo: 'Reta a quien quieras, en directo.',
      hijos: [
        EntraSeda(
          orden: 0,
          child: SuperficieSeda(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            radio: 28,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const _Arena(),
              const SizedBox(height: 6),
              const Text('Abre una sala', style: TextStyle(color: kTintaSeda, fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -0.3)),
              const SizedBox(height: 3),
              const Text('Comparte el código y empezad.', style: TextStyle(color: kGrisSeda, fontSize: 14)),
              const SizedBox(height: 16),
              BotonSeda(
                key: const ValueKey('versus.crear'),
                texto: 'Crear sala',
                icono: Icons.add_rounded,
                ocupado: versus.creando,
                onTap: versus.ocupado ? null : () => versus.crear(nav),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        EntraSeda(
          orden: 1,
          child: SuperficieSeda(
            padding: const EdgeInsets.all(20),
            radio: 28,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Expanded(
                  child: Text(
                    'Únete con un código',
                    style: TextStyle(color: kTintaSeda, fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -0.2),
                  ),
                ),
                _Pastilla(
                  key: const ValueKey('versus.pegar'),
                  icono: Icons.content_paste_rounded,
                  texto: 'Pegar',
                  onTap: versus.ocupado ? null : () => _pegar(versus, nav),
                ),
              ]),
              const SizedBox(height: 3),
              const Text('Entras al escribir el sexto.', style: TextStyle(color: kGrisSeda, fontSize: 13.5)),
              const SizedBox(height: 16),
              AnimatedBuilder(
                animation: _temblor,
                builder: (context, child) {
                  final t = _temblor.value;
                  return Transform.translate(offset: Offset(math.sin(t * math.pi * 6) * (1 - t) * 10, 0), child: child);
                },
                child: _CasillasCodigo(
                  controlador: _codigo,
                  foco: _foco,
                  habilitado: !versus.ocupado,
                  error: error != null,
                  alCambiar: (_) {
                    versus.limpiarError();
                    if (_avisoPegar != null) setState(() => _avisoPegar = null);
                  },
                  alCompletar: () => _unirse(versus, nav),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: kCurvaSeda,
                child: error == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(error, style: const TextStyle(color: Color(0xFFC9503F), fontSize: 13)),
                      ),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: BotonSeda(
                    key: const ValueKey('versus.entrar'),
                    texto: 'Entrar',
                    claro: true,
                    ocupado: versus.uniendo,
                    onTap: versus.ocupado ? null : () => _unirse(versus, nav),
                  ),
                ),
                const SizedBox(width: 10),
                Pulsable(
                  key: const ValueKey('versus.escanear'),
                  onTap: versus.ocupado ? null : () => versus.escanear(nav),
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: kAcentoSuaveSeda,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: kAcentoSeda.withValues(alpha: 0.6)),
                    ),
                    child: const Icon(Icons.qr_code_scanner_rounded, color: kAcentoProfundoSeda, size: 24),
                  ),
                ),
              ]),
            ]),
          ),
        ),
        const RotuloSeda('Tres formas de jugar'),
        const EntraSeda(
          orden: 2,
          child: SuperficieSeda(
            padding: EdgeInsets.symmetric(vertical: 6),
            radio: 24,
            child: Column(children: [
              _FilaModo(dibujo: _DibujoModo.clasico, titulo: 'Clásico', regla: 'Acierta antes que nadie.'),
              Padding(padding: EdgeInsets.only(left: 82), child: Divider(height: 1, thickness: 0.6, color: kLineaSeda)),
              _FilaModo(dibujo: _DibujoModo.orden, titulo: 'Número de orden', regla: 'Como el MIR: +3 si aciertas, −1 si fallas.'),
              Padding(padding: EdgeInsets.only(left: 82), child: Divider(height: 1, thickness: 0.6, color: kLineaSeda)),
              _FilaModo(dibujo: _DibujoModo.guardia, titulo: 'Guardia', regla: 'Fallar cuesta una vida. Gana el último en pie.'),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Row(children: [
            Icon(Icons.info_outline_rounded, size: 16, color: kGrisClaroSeda),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'El anfitrión elige modo y asignaturas. No suma a tus estadísticas.',
                style: TextStyle(color: kGrisSeda, fontSize: 12.5, height: 1.4),
              ),
            ),
          ]),
        ),
      ],
    );
  }
}

/// Una pastilla pequeña con icono y texto (Pegar).
class _Pastilla extends StatelessWidget {
  const _Pastilla({super.key, required this.icono, required this.texto, required this.onTap});

  final IconData icono;
  final String texto;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pulsable(
        onTap: onTap,
        escala: 0.92,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
          decoration: BoxDecoration(color: kFondoSeda, borderRadius: BorderRadius.circular(99), border: Border.all(color: kLineaSeda)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icono, size: 15, color: kAcentoProfundoSeda),
            const SizedBox(width: 5),
            Text(texto, style: const TextStyle(color: kTintaSeda, fontSize: 13, fontWeight: FontWeight.w500)),
          ]),
        ),
      );
}

// =============================================================================
// La arena
// =============================================================================

/// Tu avatar frente a un hueco que espera rival. El «VS» respira, los dos flotan a destiempo y, de
/// vez en cuando, salta un chispazo entre ellos.
class _Arena extends StatefulWidget {
  const _Arena();

  @override
  State<_Arena> createState() => _ArenaState();
}

class _ArenaState extends State<_Arena> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final perfil = context.select<AuthProvider, (int?, String?)>((a) => (a.profile?.avatarId, a.profile?.username));
    return SizedBox(
      height: 150,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final flotaA = math.sin(t * math.pi * 2) * 3;
          final flotaB = math.sin(t * math.pi * 2 + math.pi) * 3;
          // El latido del VS y el chispazo, a mitad de vuelta.
          final golpe = math.max(0.0, 1 - ((t - 0.5).abs() / 0.09));
          return CustomPaint(
            painter: _PintorArena(t: t, chispa: golpe),
            child: Row(children: [
              Expanded(
                child: Transform.translate(
                  offset: Offset(0, flotaA),
                  child: Center(
                    child: perfil.$1 == null
                        ? Container(
                            width: 72,
                            height: 72,
                            decoration: const BoxDecoration(color: kAcentoSuaveSeda, shape: BoxShape.circle),
                            child: const Icon(Icons.person_rounded, color: kAcentoProfundoSeda, size: 36),
                          )
                        : AvatarVersusSeda(avatarId: perfil.$1!, nombre: perfil.$2 ?? 'Tú', lado: 64, aro: kAcentoSeda, grosorAro: 2.5),
                  ),
                ),
              ),
              Transform.scale(
                scale: 1 + 0.12 * Curves.easeOut.transform(golpe),
                child: ShaderMask(
                  shaderCallback: (r) => kDegradadoCoral.createShader(r),
                  child: const Text(
                    'VS',
                    style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -1, fontStyle: FontStyle.italic),
                  ),
                ),
              ),
              Expanded(
                child: Transform.translate(
                  offset: Offset(0, flotaB),
                  child: Center(child: _HuecoRival(giro: t)),
                ),
              ),
            ]),
          );
        },
      ),
    );
  }
}

/// El rival que aún no ha llegado: un círculo de trazos que gira despacio, con una interrogación.
class _HuecoRival extends StatelessWidget {
  const _HuecoRival({required this.giro});

  final double giro;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 74,
        height: 74,
        child: CustomPaint(
          painter: _PintorHueco(giro: giro),
          child: const Center(
            child: Text('?', style: TextStyle(color: kGrisClaroSeda, fontSize: 28, fontWeight: FontWeight.w600)),
          ),
        ),
      );
}

class _PintorHueco extends CustomPainter {
  _PintorHueco({required this.giro});

  final double giro;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 2;
    canvas.drawCircle(c, r - 4, Paint()..color = kFondoSeda);
    final trazo = Paint()
      ..color = kGrisClaroSeda
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = giro * math.pi * 2 + i * math.pi * 2 / n;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, math.pi / n * 0.9, false, trazo);
    }
  }

  @override
  bool shouldRepaint(_PintorHueco old) => old.giro != giro;
}

/// El fondo de la arena: dos auroras coral que respiran a destiempo y el chispazo entre los dos.
class _PintorArena extends CustomPainter {
  _PintorArena({required this.t, required this.chispa});

  final double t;
  final double chispa;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height * 0.62;
    for (final (cx, fase) in [(0.22, 0.0), (0.78, math.pi)]) {
      final c = Offset(size.width * cx, size.height * 0.5);
      final respira = 0.85 + 0.15 * math.sin(t * math.pi * 2 + fase);
      canvas.drawCircle(
        c,
        r * respira,
        Paint()
          ..shader = RadialGradient(colors: [
            kAcentoSeda.withValues(alpha: 0.22),
            kAcentoSeda.withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: c, radius: r * respira)),
      );
    }
    if (chispa <= 0) return;
    // El chispazo: una línea quebrada de lado a lado, por detrás del VS.
    final azar = math.Random(7);
    final y = size.height * 0.5;
    final x0 = size.width * 0.3;
    final x1 = size.width * 0.7;
    final rayo = Path()..moveTo(x0, y);
    const tramos = 7;
    for (var i = 1; i < tramos; i++) {
      rayo.lineTo(x0 + (x1 - x0) * i / tramos, y + (azar.nextDouble() - 0.5) * 22);
    }
    rayo.lineTo(x1, y);
    canvas.drawPath(
      rayo,
      Paint()
        ..color = kAcentoOscuroSeda.withValues(alpha: 0.55 * chispa)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2),
    );
  }

  @override
  bool shouldRepaint(_PintorArena old) => old.t != t || old.chispa != chispa;
}

// =============================================================================
// Los modos
// =============================================================================

enum _DibujoModo { clasico, orden, guardia }

class _FilaModo extends StatelessWidget {
  const _FilaModo({required this.dibujo, required this.titulo, required this.regla});

  final _DibujoModo dibujo;
  final String titulo;
  final String regla;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(16)),
            child: _MiniModo(dibujo: dibujo),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo, style: const TextStyle(color: kTintaSeda, fontSize: 15.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(regla, style: const TextStyle(color: kGrisSeda, fontSize: 13, height: 1.35)),
            ]),
          ),
        ]),
      );
}

/// La animación pequeña de cada modo: un reloj que barre con un rayo (Clásico), un +3 y un −1 que
/// suben (Número de orden) y tres corazones, el último se rompe y vuelve (Guardia).
class _MiniModo extends StatefulWidget {
  const _MiniModo({required this.dibujo});

  final _DibujoModo dibujo;

  @override
  State<_MiniModo> createState() => _MiniModoState();
}

class _MiniModoState extends State<_MiniModo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          switch (widget.dibujo) {
            case _DibujoModo.clasico:
              return CustomPaint(
                painter: _PintorReloj(t: t),
                child: Center(
                  child: Transform.scale(
                    scale: 1 + 0.15 * math.max(0, 1 - (t - 0.98).abs() / 0.06),
                    child: const Icon(Icons.bolt_rounded, size: 20, color: kAcentoProfundoSeda),
                  ),
                ),
              );
            case _DibujoModo.orden:
              final mitad = t < 0.5;
              final f = mitad ? t / 0.5 : (t - 0.5) / 0.5;
              return Center(
                child: Opacity(
                  opacity: math.sin(f * math.pi).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, 8 - 16 * f),
                    child: Text(
                      mitad ? '+3' : '−1',
                      style: TextStyle(
                        color: mitad ? kAciertoVersus : kFalloVersus,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              );
            case _DibujoModo.guardia:
              // El tercero se rompe a mitad de vuelta y se recompone al final.
              final roto = t < 0.35 ? 0.0 : (t < 0.55 ? (t - 0.35) / 0.2 : (t < 0.85 ? 1.0 : 1 - (t - 0.85) / 0.15));
              return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const CorazonSeda(lado: 11),
                const SizedBox(width: 2),
                const CorazonSeda(lado: 11),
                const SizedBox(width: 2),
                Opacity(opacity: 1 - 0.5 * roto, child: CorazonSeda(lado: 11, roto: roto)),
              ]);
          }
        },
      );
}

class _PintorReloj extends CustomPainter {
  _PintorReloj({required this.t});

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * 0.32;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = kAcentoSeda.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      math.pi * 2 * (1 - t),
      false,
      Paint()
        ..color = kAcentoProfundoSeda
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_PintorReloj old) => old.t != t;
}

// =============================================================================
// Las casillas del código
// =============================================================================

class _Mayusculas extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), ''));
}

/// Seis casillas para el código. Debajo hay un campo de texto de verdad (invisible) que recibe el
/// teclado; cada carácter que entra salta en su casilla, y al sexto se entra solo.
class _CasillasCodigo extends StatelessWidget {
  const _CasillasCodigo({
    required this.controlador,
    required this.foco,
    required this.habilitado,
    required this.error,
    required this.alCambiar,
    required this.alCompletar,
  });

  final TextEditingController controlador;
  final FocusNode foco;
  final bool habilitado;
  final bool error;
  final ValueChanged<String> alCambiar;
  final VoidCallback alCompletar;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 60,
      child: Stack(children: [
        Positioned.fill(
          child: Opacity(
            opacity: 0.01,
            child: TextField(
              key: const ValueKey('versus.codigo'),
              controller: controlador,
              focusNode: foco,
              enabled: habilitado,
              maxLength: 6,
              autocorrect: false,
              enableSuggestions: false,
              showCursor: false,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [_Mayusculas()],
              onChanged: (v) {
                VibraSeda.tic();
                alCambiar(v);
                if (v.length == 6) alCompletar();
              },
              decoration: const InputDecoration(counterText: '', border: InputBorder.none),
            ),
          ),
        ),
        IgnorePointer(
          child: ListenableBuilder(
            listenable: Listenable.merge([controlador, foco]),
            builder: (context, _) {
              final texto = controlador.text;
              return Row(children: [
                for (var i = 0; i < 6; i++) ...[
                  if (i > 0) SizedBox(width: i == 3 ? 14 : 8),
                  Expanded(
                    child: _Casilla(
                      caracter: i < texto.length ? texto[i] : null,
                      activa: foco.hasFocus && i == texto.length,
                      error: error,
                      completo: texto.length == 6,
                      orden: i,
                    ),
                  ),
                ],
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

class _Casilla extends StatelessWidget {
  const _Casilla({required this.caracter, required this.activa, required this.error, required this.completo, required this.orden});

  final String? caracter;
  final bool activa;
  final bool error;
  final bool completo;
  final int orden;

  @override
  Widget build(BuildContext context) {
    final borde = error
        ? kFalloVersus.withValues(alpha: 0.7)
        : (activa ? kAcentoOscuroSeda : (caracter != null ? kAcentoSeda : kLineaSeda));
    final casilla = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: kCurvaSeda,
      decoration: BoxDecoration(
        color: error ? kFalloSuaveVersus : (caracter != null ? kAcentoSuaveSeda : kFondoSeda),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: borde, width: activa ? 1.6 : 1.2),
      ),
      alignment: Alignment.center,
      child: caracter == null
          ? (activa ? const _Cursor() : const SizedBox.shrink())
          : TweenAnimationBuilder<double>(
              key: ValueKey(caracter),
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 380),
              curve: Curves.elasticOut,
              builder: (context, v, child) => Transform.scale(scale: v, child: child),
              child: Text(caracter!, style: const TextStyle(color: kTintaSeda, fontSize: 23, fontWeight: FontWeight.w600)),
            ),
    );
    // Completo: una ola que recorre las seis (solo al completarse; al borrar no vuelve a saltar).
    final ola = completo && !error;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: ola ? 1 : 0),
      duration: const Duration(milliseconds: 620),
      curve: Interval(orden * 0.08, math.min(1, 0.5 + orden * 0.08), curve: Curves.easeInOut),
      builder: (context, v, hijo) => Transform.translate(offset: Offset(0, ola ? -6 * math.sin(v * math.pi) : 0), child: hijo),
      child: casilla,
    );
  }
}

class _Cursor extends StatefulWidget {
  const _Cursor();

  @override
  State<_Cursor> createState() => _CursorState();
}

class _CursorState extends State<_Cursor> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _c, child: Container(width: 2, height: 24, color: kAcentoOscuroSeda));
}
