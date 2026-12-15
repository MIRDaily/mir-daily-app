import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../features/versus/models/versus_models.dart';
import '../graficas_tablero.dart' show kAciertoTablero, kAciertoSuaveTablero, kFalloTablero, kFalloSuaveTablero;
import '../tema_seda.dart';

// Las piezas que comparten la pestaña, la sala, la partida y el podio del Versus renovado de la D.

/// Acierto y fallo: los mismos que el daily renovado y el tablero (azul y teja, validados para
/// daltonismo; verde y rojo no lo pasan).
const Color kAciertoVersus = kAciertoTablero;
const Color kAciertoSuaveVersus = kAciertoSuaveTablero;
const Color kFalloVersus = kFalloTablero;
const Color kFalloSuaveVersus = kFalloSuaveTablero;

/// Oro, plata y bronce (los del podio del daily renovado).
Color medallaVersus(int puesto) => switch (puesto) {
      1 => const Color(0xFFD9A93B),
      2 => const Color(0xFFA9B0B8),
      _ => const Color(0xFFC98B5E),
    };

/// Las letras de las opciones.
String letraVersus(int i) => i < 5 ? 'ABCDE'[i] : '${i + 1}';

/// Un código de sala dentro de un texto pegado: el enlace del QR, el de WhatsApp o el código a secas.
String? pinEnTexto(String? texto) {
  if (texto == null) return null;
  final t = texto.trim().toUpperCase();
  final enlace = RegExp(r'VERSUS/([A-Z0-9]{6})(?![A-Z0-9])').firstMatch(t);
  if (enlace != null) return enlace.group(1);
  final suelto = RegExp(r'^[A-Z0-9]{6}$').firstMatch(t.replaceAll(RegExp(r'\s'), ''));
  return suelto?.group(0);
}

// =============================================================================
// Avatar
// =============================================================================

/// El avatar de un jugador: su imagen en un círculo y, si no carga, su inicial sobre coral suave.
/// Con [aro], un anillo alrededor (el tuyo, el del anfitrión). Apagado, en gris: sin conexión, caído.
class AvatarVersusSeda extends StatelessWidget {
  const AvatarVersusSeda({
    super.key,
    required this.avatarId,
    required this.nombre,
    this.lado = 40,
    this.apagado = false,
    this.aro,
    this.grosorAro = 2,
  });

  AvatarVersusSeda.de(VersusPlayer j, {super.key, this.lado = 40, bool? apagado, this.aro, this.grosorAro = 2})
      : avatarId = j.avatarId,
        nombre = j.nickname,
        apagado = apagado ?? j.away;

  final int avatarId;
  final String nombre;
  final double lado;
  final bool apagado;
  final Color? aro;
  final double grosorAro;

  @override
  Widget build(BuildContext context) {
    final inicial = Container(
      color: kAcentoSuaveSeda,
      alignment: Alignment.center,
      child: Text(
        nombre.isEmpty ? '?' : nombre.characters.first.toUpperCase(),
        style: TextStyle(color: kAcentoProfundoSeda, fontWeight: FontWeight.w600, fontSize: lado * 0.42),
      ),
    );
    Widget cara = ClipOval(
      child: SizedBox(
        width: lado,
        height: lado,
        child: Image.network(
          AppConfig.avatarUrl(avatarId),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          loadingBuilder: (context, child, progreso) => progreso == null ? child : inicial,
          errorBuilder: (_, __, ___) => inicial,
        ),
      ),
    );
    if (apagado) {
      cara = Opacity(
        opacity: 0.5,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.33, 0.59, 0.11, 0, 0, //
            0.33, 0.59, 0.11, 0, 0, //
            0.33, 0.59, 0.11, 0, 0, //
            0, 0, 0, 1, 0,
          ]),
          child: cara,
        ),
      );
    }
    if (aro == null) return SizedBox(width: lado, height: lado, child: cara);
    return Container(
      width: lado + grosorAro * 4,
      height: lado + grosorAro * 4,
      padding: EdgeInsets.all(grosorAro),
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: aro!, width: grosorAro)),
      child: Container(
        padding: EdgeInsets.all(grosorAro * 0.5),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: kSuperficieSeda),
        child: cara,
      ),
    );
  }
}

// =============================================================================
// Ruta y diálogos
// =============================================================================

/// Cómo se entra en una sala: la sala aparece y crece un poco hasta su sitio (el «fade through» de
/// Material). Sin desenfoques: es un cambio de lugar, no abrir una herramienta.
class RutaSalaSeda<T> extends PageRouteBuilder<T> {
  RutaSalaSeda({required WidgetBuilder builder})
      : super(
          transitionDuration: const Duration(milliseconds: 460),
          reverseTransitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (context, _, __) => builder(context),
          transitionsBuilder: (context, entra, sale, hijo) {
            final crece = CurvedAnimation(parent: entra, curve: kCurvaSeda, reverseCurve: Curves.easeInCubic);
            return FadeTransition(
              opacity: CurvedAnimation(parent: entra, curve: const Interval(0, 0.55, curve: Curves.easeOut)),
              child: ScaleTransition(scale: Tween<double>(begin: 0.94, end: 1).animate(crece), child: hijo),
            );
          },
        );
}

/// «¿Salir de la sala?», con las mismas palabras que la sala de siempre.
Future<bool> confirmarSalirSala(BuildContext context, {required bool cierraSala}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (dialogo) => AlertDialog(
      backgroundColor: kSuperficieSeda,
      surfaceTintColor: kSuperficieSeda,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      title: const Text('¿Salir de la sala?', style: TextStyle(color: kTintaSeda, fontWeight: FontWeight.w600)),
      content: Text(
        cierraSala
            ? 'Eres el anfitrión: al salir se cierra la sala para todos.'
            : 'La partida sigue sin ti. Puedes volver con el mismo código mientras la sala siga abierta.',
        style: const TextStyle(color: kGrisSeda, height: 1.45),
      ),
      actions: [
        TextButton(
          key: const ValueKey('versus.seda.seguir'),
          onPressed: () => Navigator.pop(dialogo, false),
          style: TextButton.styleFrom(foregroundColor: kTintaSeda),
          child: const Text('Seguir', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
        TextButton(
          key: const ValueKey('versus.seda.confirmarSalir'),
          onPressed: () => Navigator.pop(dialogo, true),
          style: TextButton.styleFrom(foregroundColor: const Color(0xFFC9503F)),
          child: const Text('Salir'),
        ),
      ],
    ),
  );
  return r ?? false;
}

// =============================================================================
// Botones y marcas pequeñas
// =============================================================================

/// Un botón redondo de icono (cerrar, copiar, compartir): blanco, con su sombra y su muelle.
class BotonRedondoSeda extends StatelessWidget {
  const BotonRedondoSeda({super.key, required this.icono, required this.onTap, this.lado = 42, this.color = kTintaSeda, this.fondo});

  final IconData icono;
  final VoidCallback? onTap;
  final double lado;
  final Color color;
  final Color? fondo;

  @override
  Widget build(BuildContext context) => Pulsable(
        onTap: onTap,
        escala: 0.9,
        child: Container(
          width: lado,
          height: lado,
          decoration: BoxDecoration(color: fondo ?? kSuperficieSeda, shape: BoxShape.circle, boxShadow: fondo == null ? sombraSeda(0.7) : null),
          child: Icon(icono, size: lado * 0.48, color: color),
        ),
      );
}

/// El punto de «en vivo»: late mientras el canal está conectado; en gris, «Conectando».
class PuntoEnVivoSeda extends StatefulWidget {
  const PuntoEnVivoSeda({super.key, required this.conectado});

  final bool conectado;

  @override
  State<PuntoEnVivoSeda> createState() => _PuntoEnVivoSedaState();
}

class _PuntoEnVivoSedaState extends State<PuntoEnVivoSeda> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.conectado ? kAciertoVersus : kGrisClaroSeda;
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 6, 11, 6),
      decoration: BoxDecoration(color: kSuperficieSeda, borderRadius: BorderRadius.circular(99), boxShadow: sombraSeda(0.6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 14,
          height: 14,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(painter: _Latido(color: color, t: widget.conectado ? _c.value : 0)),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          widget.conectado ? 'En vivo' : 'Conectando',
          style: const TextStyle(color: kGrisSeda, fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ]),
    );
  }
}

class _Latido extends CustomPainter {
  _Latido({required this.color, required this.t});

  final Color color;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    if (t > 0) {
      canvas.drawCircle(c, 3.5 + 3.5 * t, Paint()..color = color.withValues(alpha: 0.35 * (1 - t)));
    }
    canvas.drawCircle(c, 3.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Latido old) => old.t != t || old.color != color;
}

/// Vuelve a pintarse cada [cada]: para las cuentas atrás en texto (los segundos que quedan).
class ConRelojSeda extends StatefulWidget {
  const ConRelojSeda({super.key, required this.builder, this.cada = const Duration(milliseconds: 250)});

  final WidgetBuilder builder;
  final Duration cada;

  @override
  State<ConRelojSeda> createState() => _ConRelojSedaState();
}

class _ConRelojSedaState extends State<ConRelojSeda> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(widget.cada, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Lo que entra en escena: sube un poco y aparece, con un pequeño retraso según su [orden]. Lo que
/// se construye sin verse (la tira precarga las secciones) llega ya en su sitio, sin animar.
class EntraSeda extends StatefulWidget {
  const EntraSeda({super.key, required this.child, this.orden = 0, this.desde = 16});

  final Widget child;
  final int orden;
  final double desde;

  @override
  State<EntraSeda> createState() => _EntraSedaState();
}

class _EntraSedaState extends State<EntraSeda> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: 520 + widget.orden * 70));
  late final Animation<double> _v = CurvedAnimation(parent: _c, curve: Interval(math.min(0.6, widget.orden * 0.1), 1, curve: kCurvaSeda));
  bool _decidido = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decidido) return;
    _decidido = true;
    if (!TickerMode.valuesOf(context).enabled || MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _v,
        child: widget.child,
        builder: (context, hijo) => Opacity(
          opacity: _v.value.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, widget.desde * (1 - _v.value)), child: hijo),
        ),
      );
}

// =============================================================================
// Corazones
// =============================================================================

/// La silueta de un corazón dentro de [s].
Path caminoCorazon(Size s) {
  final w = s.width, h = s.height;
  return Path()
    ..moveTo(w * 0.5, h * 0.94)
    ..cubicTo(w * 0.2, h * 0.72, 0, h * 0.5, 0, h * 0.31)
    ..cubicTo(0, h * 0.13, w * 0.14, h * 0.03, w * 0.28, h * 0.03)
    ..cubicTo(w * 0.39, h * 0.03, w * 0.46, h * 0.1, w * 0.5, h * 0.19)
    ..cubicTo(w * 0.54, h * 0.1, w * 0.61, h * 0.03, w * 0.72, h * 0.03)
    ..cubicTo(w * 0.86, h * 0.03, w, h * 0.13, w, h * 0.31)
    ..cubicTo(w, h * 0.5, w * 0.8, h * 0.72, w * 0.5, h * 0.94)
    ..close();
}

/// Un corazón, lleno o vacío, y roto si [roto] > 0: las dos mitades se separan y giran a lo largo
/// de una grieta en zigzag.
class PintorCorazon extends CustomPainter {
  PintorCorazon({required this.color, this.lleno = true, this.roto = 0});

  final Color color;
  final bool lleno;
  final double roto;

  static List<Offset> _grieta(Size s) => [
        Offset(s.width * 0.5, s.height * 0.12),
        Offset(s.width * 0.43, s.height * 0.36),
        Offset(s.width * 0.57, s.height * 0.52),
        Offset(s.width * 0.45, s.height * 0.7),
        Offset(s.width * 0.5, s.height * 1.0),
      ];

  @override
  void paint(Canvas canvas, Size size) {
    final corazon = caminoCorazon(size);
    final pintura = Paint()
      ..color = color
      ..style = lleno ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = size.width * 0.09
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    if (roto <= 0) {
      canvas.drawPath(corazon, pintura);
      return;
    }
    final g = _grieta(size);
    final izquierda = Path()..moveTo(-size.width, -size.height);
    for (final p in g) {
      izquierda.lineTo(p.dx, p.dy);
    }
    izquierda
      ..lineTo(-size.width, size.height * 2)
      ..close();
    final derecha = Path()..moveTo(size.width * 2, -size.height);
    for (final p in g) {
      derecha.lineTo(p.dx, p.dy);
    }
    derecha
      ..lineTo(size.width * 2, size.height * 2)
      ..close();
    final mitades = [
      (Path.combine(PathOperation.intersect, corazon, izquierda), -1.0),
      (Path.combine(PathOperation.intersect, corazon, derecha), 1.0),
    ];
    for (final (mitad, lado) in mitades) {
      canvas.save();
      final pivote = Offset(size.width * 0.5, size.height * 0.94);
      canvas.translate(lado * roto * size.width * 0.16, roto * size.height * 0.05);
      canvas.translate(pivote.dx, pivote.dy);
      canvas.rotate(lado * roto * 0.38);
      canvas.translate(-pivote.dx, -pivote.dy);
      canvas.drawPath(mitad, pintura);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(PintorCorazon old) => old.color != color || old.lleno != lleno || old.roto != roto;
}

/// Un corazón de [lado] puntos.
class CorazonSeda extends StatelessWidget {
  const CorazonSeda({super.key, this.lado = 14, this.lleno = true, this.color = kFalloVersus, this.roto = 0});

  final double lado;
  final bool lleno;
  final Color color;
  final double roto;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: lado,
        height: lado * 0.92,
        child: CustomPaint(painter: PintorCorazon(color: lleno ? color : kGrisClaroSeda, lleno: lleno, roto: roto)),
      );
}

/// Despega un corazón roto del widget de [context] y lo deja caer por delante de todo.
void soltarCorazonSeda(BuildContext context, {double lado = 22}) {
  final overlay = Overlay.maybeOf(context);
  final caja = context.findRenderObject();
  if (overlay == null || caja is! RenderBox || !caja.hasSize) return;
  final origen = caja.localToGlobal(caja.size.center(Offset.zero));
  final alto = MediaQuery.sizeOf(context).height;
  late OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => _CorazonQueCae(desde: origen, alto: alto, lado: lado, alAcabar: () => entrada.remove()),
  );
  overlay.insert(entrada);
}

class _CorazonQueCae extends StatefulWidget {
  const _CorazonQueCae({required this.desde, required this.alto, required this.lado, required this.alAcabar});

  final Offset desde;
  final double alto;
  final double lado;
  final VoidCallback alAcabar;

  @override
  State<_CorazonQueCae> createState() => _CorazonQueCaeState();
}

class _CorazonQueCaeState extends State<_CorazonQueCae> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1250));
  late final double _deriva = (math.Random().nextDouble() - 0.5) * 60;

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.alAcabar();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Stack(children: [
          AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            // Primero salta un poco hacia arriba y se rompe; luego cae con gravedad.
            final salto = math.sin(math.min(t / 0.22, 1) * math.pi) * 18;
            final caida = t < 0.22 ? 0.0 : math.pow((t - 0.22) / 0.78, 2) * (widget.alto - widget.desde.dy + 60);
            final lado = widget.lado * (1 + 0.5 * math.min(t / 0.22, 1));
            return Positioned(
              left: widget.desde.dx - lado / 2 + _deriva * t,
              top: widget.desde.dy - lado / 2 - salto + caida,
              child: Opacity(
                opacity: (1 - math.max(0, t - 0.75) / 0.25).clamp(0.0, 1.0),
                child: Transform.rotate(
                  angle: _deriva.sign * t * 0.9,
                  child: CorazonSeda(lado: lado, roto: math.min(t / 0.25, 1)),
                ),
              ),
            );
          },
        ),
        ]),
      );
}

// =============================================================================
// Avisos de la sala
// =============================================================================

/// Los avisos de presencia (quién se va, quién vuelve, quién cae), en píldoras blancas abajo. Sin
/// avisos no ocupa nada y deja pasar los toques.
class AvisosVersusSeda extends StatelessWidget {
  const AvisosVersusSeda({super.key, required this.avisos, this.abajo = 16});

  final List<VersusNotice> avisos;
  final double abajo;

  @override
  Widget build(BuildContext context) {
    if (avisos.isEmpty) return const SizedBox.shrink();
    return Positioned(
      left: 16,
      right: 16,
      bottom: abajo + MediaQuery.paddingOf(context).bottom,
      child: IgnorePointer(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final a in avisos)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _Aviso(key: ValueKey(a.id), aviso: a),
            ),
        ]),
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({super.key, required this.aviso});

  final VersusNotice aviso;

  @override
  Widget build(BuildContext context) {
    final (icono, color) = switch (aviso.kind) {
      VersusNoticeKind.back => (Icons.wifi_rounded, kAciertoVersus),
      VersusNoticeKind.away => (Icons.wifi_off_rounded, kGrisSeda),
      VersusNoticeKind.left => (Icons.logout_rounded, kGrisSeda),
      VersusNoticeKind.host => (Icons.workspace_premium_rounded, kAcentoProfundoSeda),
      VersusNoticeKind.wounded => (Icons.heart_broken_rounded, kFalloVersus),
      VersusNoticeKind.down => (Icons.close_rounded, kFalloVersus),
    };
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: kCurvaSeda,
      builder: (context, v, hijo) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: hijo),
      ),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: aviso.leaving ? 0 : 1,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
          decoration: BoxDecoration(color: kSuperficieSeda, borderRadius: BorderRadius.circular(99), boxShadow: sombraSeda(1.2)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (aviso.avatarId != null)
              AvatarVersusSeda(avatarId: aviso.avatarId!, nombre: aviso.text, lado: 26)
            else
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(icono, size: 15, color: color),
              ),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                aviso.text,
                maxLines: 2,
                style: const TextStyle(color: kTintaSeda, fontSize: 13, fontWeight: FontWeight.w500, height: 1.25),
              ),
            ),
            if (aviso.avatarId != null) ...[
              const SizedBox(width: 8),
              Icon(icono, size: 16, color: color),
            ],
          ]),
        ),
      ),
    );
  }
}
