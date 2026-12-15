import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/audio/background_music.dart';
import '../../../core/build_info.dart';
import '../../../core/models/models.dart';
import '../../../core/models/progreso_semana.dart' show numeroEs;
import '../../../core/responsive/adaptive_modal.dart';
import '../../../features/musica/musica_screen.dart';
import '../../../features/profile/screens/avisos_screen.dart';
import '../../../features/profile/screens/creditos_screen.dart';
import '../../comun/ajustes.dart';
import '../../comun/destinos.dart' show rectDe;
import '../../comun/escaparate_premium.dart';
import '../estilo_cabecera_seda.dart';
import '../estilo_daily_seda.dart';
import '../versus/estilo_versus_seda.dart';
import '../estilo_panel_seda.dart';
import '../estilo_studio_seda.dart';
import '../ruta_seda.dart';
import '../tema_seda.dart';
import 'estilo_perfil_seda.dart';

// Lo que comparten los dos Perfil nuevos de la D (Retrato y Capas): los ajustes ordenados a su
// manera, las filas, el interruptor, los indicadores ondulados del nivel, la tira de actividad, la
// banda PRO, el botón de salir y la entrada escalonada. Lo que HACE cada ajuste es lo de siempre
// (`comun/ajustes.dart`, que no se toca): aquí solo cambia cómo se ve y dónde está.

// =============================================================================
// Los ajustes, agrupados para los Perfil nuevos
// =============================================================================

/// Un ajuste ya listo para pintar. [alTocar] recibe el contexto de su fila: lo que abre crece desde
/// ella.
class AjustePerfil {
  const AjustePerfil({
    required this.id,
    required this.titulo,
    required this.icono,
    required this.alTocar,
    this.detalle,
    this.interruptor,
    this.alCambiar,
    this.globo = 0,
    this.claves = const [],
  });

  final String id;
  final String titulo;
  final String? detalle;
  final IconData icono;
  final bool? interruptor;
  final ValueChanged<bool>? alCambiar;
  final int globo;
  final void Function(BuildContext fila) alTocar;
  final List<String> claves;

  /// Todo lo que lo nombra, sin tildes y en minúsculas: lo que mira el buscador de Capas.
  String get indice => sinTildes([titulo, detalle ?? '', ...claves].join(' '));
}

class GrupoPerfil {
  const GrupoPerfil(this.titulo, this.ajustes);

  final String titulo;
  final List<AjustePerfil> ajustes;
}

/// Minúsculas y sin tildes, para buscar sin tener que acertar con ellas.
String sinTildes(String s) {
  const de = 'áàäâéèëêíìïîóòöôúùüûñ';
  const a = 'aaaaeeeeiiiioooouuuun';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = de.indexOf(c);
    b.write(i < 0 ? c : a[i]);
  }
  return b.toString();
}

/// Los ajustes de la cuenta en los grupos de los Perfil nuevos: Cuenta, Diseño (todo lo que cambia
/// cómo se ve la D), Preferencias, Sonido y Pruebas. Lo de [fuera] no sale (el Retrato lo tiene en
/// botones propios). Llamar desde un `build`: escucha lo que cambia las filas.
List<GrupoPerfil> gruposPerfilSeda(BuildContext context, {Set<String> fuera = const {}}) {
  final entradas = {for (final e in entradasAjustes(context)) e.id: e};
  final disco = context.select<BackgroundMusic?, String?>((m) => m?.album.titulo);
  final studio = context.watch<EstiloStudioSeda?>();
  final cabecera = context.watch<EstiloCabeceraSeda?>();
  final panel = context.watch<EstiloPanelSeda?>();
  final daily = context.watch<EstiloDailySeda?>();
  final versus = context.watch<EstiloVersusSeda?>();
  final perfil = context.watch<EstiloPerfilSeda?>();

  AjustePerfil? de(
    String id, {
    String? titulo,
    String? detalle,
    IconData? icono,
    void Function(BuildContext fila)? alTocar,
  }) {
    final e = entradas[id];
    if (e == null || fuera.contains(id)) return null;
    return AjustePerfil(
      id: id,
      titulo: titulo ?? e.titulo,
      detalle: detalle ?? e.subtitulo,
      icono: icono ?? e.icono,
      interruptor: e.interruptor,
      alCambiar: e.alCambiar,
      globo: e.globo,
      alTocar: alTocar ?? (_) => e.alTocar(),
      claves: [e.titulo, ...e.claves],
    );
  }

  AjustePerfil? interruptor(String id, String titulo, IconData icono, bool? valor, ValueChanged<bool>? poner, List<String> claves) {
    if (valor == null || poner == null || fuera.contains(id)) return null;
    return AjustePerfil(
      id: id,
      titulo: titulo,
      detalle: valor ? 'Activado' : 'Apagado',
      icono: icono,
      interruptor: valor,
      alCambiar: poner,
      alTocar: (_) => poner(!valor),
      claves: claves,
    );
  }

  String? encendido(String id, String si, String no) {
    final v = entradas[id]?.interruptor;
    return v == null ? null : (v ? si : no);
  }

  final inbox = entradas['inbox']?.globo ?? 0;
  final musica = entradas['musica']?.interruptor ?? false;

  final grupos = [
    GrupoPerfil('Cuenta', [
      de('avatar', titulo: 'Cambiar avatar', detalle: 'Elige tu imagen', icono: Icons.account_circle_outlined),
      de('datos', titulo: 'Editar tus datos', detalle: 'Nombre, bio y estudios', icono: Icons.edit_outlined),
      de('rehacer', titulo: 'Rehacer el perfil', detalle: 'Repite el alta', icono: Icons.restart_alt_rounded),
      de('creditos', detalle: 'Saldo y movimientos', icono: Icons.bolt_outlined, alTocar: (fila) => abrirEnSeda(fila, const CreditosScreen(), desde: rectDe(fila), radio: 0)),
      de('inbox', detalle: inbox > 0 ? (inbox == 1 ? '1 sin leer' : '$inbox sin leer') : 'Mensajes y avisos', icono: Icons.inbox_outlined, alTocar: (fila) => abrirEnSeda(fila, const AvisosScreen(), desde: rectDe(fila), radio: 0)),
      de('privacidad', detalle: 'Datos y borrar cuenta', icono: Icons.shield_outlined),
      de('ayuda', titulo: 'Ayuda', detalle: 'Preguntas frecuentes', icono: Icons.help_outline_rounded),
    ].nonNulls.toList()),
    GrupoPerfil('Diseño', [
      de('navegacion', icono: Icons.dashboard_customize_outlined),
      if (perfil != null && !fuera.contains('estilo_perfil'))
        AjustePerfil(
          id: 'estilo_perfil',
          titulo: 'Estilo del perfil',
          detalle: perfil.estilo.nombre,
          icono: Icons.palette_outlined,
          alTocar: (fila) => abrirSelectorPerfil(fila, perfil),
          claves: const ['perfil', 'estilo', 'retrato', 'capas', 'diseño'],
        ),
      interruptor('estilo_studio', 'Studio con pegatina', Icons.style_outlined, studio?.pegatina, studio?.ponerPegatina,
          const ['studio', 'pegatina', 'estilo']),
      interruptor('estilo_cabecera', 'Cabecera compacta', Icons.vertical_align_top_rounded, cabecera?.compacta,
          cabecera?.ponerCompacta, const ['cabecera', 'compacta', 'titulo', 'barra', 'herramientas', 'studio']),
      interruptor('estilo_panel', 'Panel en tablero', Icons.space_dashboard_outlined, panel?.tablero, panel?.ponerTablero,
          const ['panel', 'tablero', 'estadisticas']),
      interruptor('estilo_daily', 'Daily renovado', Icons.mail_outline_rounded, daily?.renovado, daily?.ponerRenovado,
          const ['daily', 'cartas', 'quiz']),
      interruptor('estilo_versus', 'Versus renovado', Icons.bolt_outlined, versus?.renovado, versus?.ponerRenovado,
          const ['versus', 'sala', 'partida', 'multijugador']),
    ].nonNulls.toList()),
    GrupoPerfil('Preferencias', [
      de('notificaciones', detalle: 'Recordatorio del daily', icono: Icons.notifications_none_rounded),
      de('tutoriales', detalle: encendido('tutoriales', 'Activados', 'Apagados'), icono: Icons.school_outlined),
      de('sobre', icono: Icons.auto_awesome_outlined),
      de('novedades', icono: Icons.new_releases_outlined),
    ].nonNulls.toList()),
    GrupoPerfil('Sonido', [
      // Solo en la D: la música se elige en el tocadiscos (el interruptor sigue en la fila).
      de('musica',
          titulo: 'Música',
          detalle: musica ? (disco ?? 'Activada') : 'Apagada',
          icono: Icons.album_outlined,
          alTocar: (fila) => abrirEnSeda(fila, const MusicaScreen(), desde: rectDe(fila), radio: 0)),
      de('musica_carga', titulo: 'Música al abrir', detalle: encendido('musica_carga', 'Activada', 'Apagada'), icono: Icons.music_note_outlined),
    ].nonNulls.toList()),
    GrupoPerfil('Pruebas', [
      de('simular', titulo: 'Simular metas', detalle: 'Ver las celebraciones', icono: Icons.celebration_outlined),
    ].nonNulls.toList()),
  ];
  return grupos.where((g) => g.ajustes.isNotEmpty).toList();
}

// =============================================================================
// Hojas
// =============================================================================

/// Una hoja de la D con lo que viene de la app tal cual (el carné, el progreso), con su tema.
void hojaPerfilSeda(BuildContext context, PerfilVivo vivo, Widget hijo) {
  final tema = Theme.of(context).copyWith(scaffoldBackgroundColor: const Color(0xFFFAF6F4));
  showAdaptiveModal<void>(
    context: context,
    dialogMaxWidth: 520,
    backgroundColor: kFondoSeda,
    builder: (_) => ChangeNotifierProvider<PerfilVivo>.value(
      value: vivo,
      child: Theme(
        data: tema,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 36, height: 4, decoration: BoxDecoration(color: kLineaSeda, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 16),
              hijo,
            ]),
          ),
        ),
      ),
    ),
  );
}

// =============================================================================
// Movimiento
// =============================================================================

/// Un bloque que entra subiendo un poco y apareciendo, escalonado por [orden]. Como el título de
/// las páginas de la D: si se construye sin verse (la tira precarga las secciones), ya está en su
/// sitio; así nada llega a medias al deslizar. Se ve al entrar en el Perfil recién elegido.
class AparicionSeda extends StatefulWidget {
  const AparicionSeda({super.key, required this.orden, required this.child, this.desplazamiento = 16});

  final int orden;
  final double desplazamiento;
  final Widget child;

  @override
  State<AparicionSeda> createState() => _AparicionSedaState();
}

class _AparicionSedaState extends State<AparicionSeda> with SingleTickerProviderStateMixin {
  static const int _paso = 55;
  static const int _dura = 620;
  late final int _retraso = _paso * math.min(widget.orden, 8);
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: _dura + _retraso));
  late final Animation<double> _v = CurvedAnimation(
    parent: _c,
    curve: Interval(_retraso / (_dura + _retraso), 1),
  );
  bool _decidido = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decidido) return;
    _decidido = true;
    if (TickerMode.valuesOf(context).enabled && !MediaQuery.disableAnimationsOf(context)) {
      _c.forward();
    } else {
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _v,
      child: widget.child,
      builder: (context, hijo) {
        final t = _v.value;
        if (t >= 1) return hijo!;
        return Opacity(
          opacity: Curves.easeOut.transform(t),
          child: Transform.translate(offset: Offset(0, widget.desplazamiento * (1 - kCurvaSeda.transform(t))), child: hijo),
        );
      },
    );
  }
}

/// Una cifra que cuenta hasta su valor (y de un valor al siguiente al recargar).
class CifraSeda extends StatelessWidget {
  const CifraSeda(this.valor, {super.key, required this.estilo});

  final int valor;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: valor.toDouble()),
        duration: const Duration(milliseconds: 1000),
        curve: kCurvaSeda,
        builder: (context, v, _) => Text(numeroEs(v.round()), style: estilo),
      );
}

// =============================================================================
// Los indicadores ondulados del nivel (los de Material 3: la parte hecha ondea, la que falta es una
// línea quieta, con un hueco entre las dos)
// =============================================================================

/// La onda se mueve sola, despacio; se para fuera de la vista (TickerMode) y con las animaciones
/// del sistema apagadas.
mixin _FaseOnda<T extends StatefulWidget> on SingleTickerProviderStateMixin<T> {
  late final AnimationController fase = AnimationController(vsync: this, duration: const Duration(milliseconds: 4800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      fase.stop();
    } else if (!fase.isAnimating) {
      fase.repeat();
    }
  }

  @override
  void dispose() {
    fase.dispose();
    super.dispose();
  }
}

const Color _pistaOnda = Color(0xFFF0E5E1);
const List<Color> _coralOnda = [Color(0xFFF0B7A9), Color(0xFFD9867A), Color(0xFFC0685A)];

/// El aro del nivel alrededor de [child]: se llena con un muelle al llegar y la parte hecha ondea.
class AroOndulado extends StatefulWidget {
  const AroOndulado({
    super.key,
    required this.fraccion,
    required this.lado,
    required this.child,
    this.grosor = 4,
    this.ondas = 11,
    this.amplitud = 2.2,
  });

  final double fraccion;
  final double lado;
  final double grosor;
  final int ondas;
  final double amplitud;
  final Widget child;

  @override
  State<AroOndulado> createState() => _AroOnduladoState();
}

class _AroOnduladoState extends State<AroOndulado> with SingleTickerProviderStateMixin, _FaseOnda {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.lado,
      height: widget.lado,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: widget.fraccion.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 1300),
              curve: kCurvaSeda,
              builder: (context, f, _) => CustomPaint(
                painter: _PintorAro(
                  fraccion: f,
                  fase: fase,
                  grosor: widget.grosor,
                  ondas: widget.ondas,
                  amplitud: widget.amplitud,
                ),
              ),
            ),
          ),
        ),
        RepaintBoundary(child: widget.child),
      ]),
    );
  }
}

class _PintorAro extends CustomPainter {
  _PintorAro({
    required this.fraccion,
    required this.fase,
    required this.grosor,
    required this.ondas,
    required this.amplitud,
  }) : super(repaint: fase);

  final double fraccion;
  final Animation<double> fase;
  final double grosor;
  final int ondas;
  final double amplitud;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - grosor / 2 - amplitud;
    const inicio = -math.pi / 2;
    final f = fraccion.clamp(0.0, 1.0);
    final caja = Rect.fromCircle(center: c, radius: r);
    final pista = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round
      ..color = _pistaOnda;
    final hueco = (f <= 0.002 || f >= 0.998) ? 0.0 : (grosor * 2.4) / r;
    if (f < 0.998) {
      final barrido = 2 * math.pi * (1 - f) - 2 * hueco;
      if (barrido > 0) canvas.drawArc(caja, inicio + 2 * math.pi * f + hueco, barrido, false, pista);
    }
    if (f <= 0.002) return;

    final total = 2 * math.pi * f;
    final pasos = math.max(16, (total * r / 1.4).ceil());
    final ph = 2 * math.pi * fase.value;
    final camino = Path();
    for (var i = 0; i <= pasos; i++) {
      final t = inicio + total * i / pasos;
      final rr = r + amplitud * math.sin(ondas * t - ph);
      final p = c + Offset(math.cos(t), math.sin(t)) * rr;
      if (i == 0) {
        camino.moveTo(p.dx, p.dy);
      } else {
        camino.lineTo(p.dx, p.dy);
      }
    }
    final activo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = SweepGradient(
        colors: _coralOnda,
        stops: [0, f * 0.55, math.max(f, 0.01)],
        transform: const GradientRotation(inicio),
      ).createShader(caja.inflate(grosor));
    canvas.drawPath(camino, activo);
  }

  @override
  bool shouldRepaint(covariant _PintorAro old) =>
      old.fraccion != fraccion || old.grosor != grosor || old.ondas != ondas || old.amplitud != amplitud;
}

/// La barra del nivel: la parte hecha ondea; al final de la que falta, el punto de parada.
class BarraOndulada extends StatefulWidget {
  const BarraOndulada({super.key, required this.fraccion, this.grosor = 4, this.amplitud = 2.6, this.onda = 22});

  final double fraccion;
  final double grosor;
  final double amplitud;
  final double onda;

  @override
  State<BarraOndulada> createState() => _BarraOnduladaState();
}

class _BarraOnduladaState extends State<BarraOndulada> with SingleTickerProviderStateMixin, _FaseOnda {
  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: widget.grosor + widget.amplitud * 2 + 4,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: widget.fraccion.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 1300),
          curve: kCurvaSeda,
          builder: (context, f, _) => CustomPaint(
            painter: _PintorBarra(fraccion: f, fase: fase, grosor: widget.grosor, amplitud: widget.amplitud, onda: widget.onda),
          ),
        ),
      ),
    );
  }
}

class _PintorBarra extends CustomPainter {
  _PintorBarra({required this.fraccion, required this.fase, required this.grosor, required this.amplitud, required this.onda})
      : super(repaint: fase);

  final double fraccion;
  final Animation<double> fase;
  final double grosor;
  final double amplitud;
  final double onda;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final medio = size.height / 2;
    final f = fraccion.clamp(0.0, 1.0);
    final x = w * f;
    final lleno = f >= 0.998;
    final hueco = (f > 0.002 && !lleno) ? grosor * 2 : 0.0;
    final punta = grosor / 2;

    final linea = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round;

    if (!lleno) {
      // Lo que falta, quieto, y el punto de parada al final.
      final desde = math.min(w - punta, math.max(punta, x + hueco));
      final hasta = w - grosor * 2.5;
      if (hasta > desde) canvas.drawLine(Offset(desde, medio), Offset(hasta, medio), linea..color = _pistaOnda);
      canvas.drawCircle(Offset(w - punta, medio), punta, Paint()..color = kAcentoProfundoSeda);
    }
    if (f <= 0.002) return;

    final fin = lleno ? w - punta : math.max(punta, x - hueco);
    final largo = fin - punta;
    // En una barra corta, la onda crece poco a poco (si no, la punta se ve torcida).
    final amp = amplitud * (largo / onda).clamp(0.0, 1.0);
    final ph = 2 * math.pi * fase.value;
    final camino = Path()..moveTo(punta, medio + amp * math.sin(-ph));
    for (var px = punta; px <= fin; px += 1.2) {
      camino.lineTo(px, medio + amp * math.sin(2 * math.pi * px / onda - ph));
    }
    camino.lineTo(fin, medio + amp * math.sin(2 * math.pi * fin / onda - ph));
    final activo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(colors: [Color(0xFFF0B7A9), Color(0xFFC0685A)])
          .createShader(Rect.fromLTWH(0, 0, math.max(x, 1), size.height));
    canvas.drawPath(camino, activo);
  }

  @override
  bool shouldRepaint(covariant _PintorBarra old) =>
      old.fraccion != fraccion || old.grosor != grosor || old.amplitud != amplitud || old.onda != onda;
}

// =============================================================================
// Actividad
// =============================================================================

/// Los niveles (0-4) de los últimos [n] días, del más viejo a hoy. Lo que no llega, a 0.
List<int> nivelesUltimosDias(ActivityHeatmap? h, {int n = 30}) {
  if (h == null) return List.filled(n, 0);
  final dias = [...h.days]..sort((a, b) => a.date.compareTo(b.date));
  final ult = dias.length > n ? dias.sublist(dias.length - n) : dias;
  return [for (var i = 0; i < n - ult.length; i++) 0, ...ult.map((d) => d.level.clamp(0, 4))];
}

/// El coral de cada nivel de actividad (1-4): una sola tinta, de clara a profunda.
Color colorActividad(int nivel) => switch (nivel) {
      <= 0 => const Color(0xFFF0E7E3),
      1 => const Color(0xFFF6D3CB),
      2 => const Color(0xFFEDB2A5),
      3 => const Color(0xFFDF9282),
      _ => kAcentoProfundoSeda,
    };

/// Treinta barras, una por día: suben de izquierda a derecha cuando llegan los datos.
class TiraActividad extends StatelessWidget {
  const TiraActividad({super.key, required this.niveles, this.alto = 34});

  final List<int> niveles;
  final double alto;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(Object.hashAll(niveles)),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      builder: (context, v, _) => CustomPaint(
        size: Size(double.infinity, alto),
        painter: _PintorTira(niveles, v),
      ),
    );
  }
}

class _PintorTira extends CustomPainter {
  const _PintorTira(this.niveles, this.v);

  final List<int> niveles;
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    final n = niveles.length;
    if (n == 0) return;
    const hueco = 3.0;
    final ancho = (size.width - hueco * (n - 1)) / n;
    final h = size.height;
    for (var i = 0; i < n; i++) {
      final ini = i / n * 0.55;
      final p = kCurvaSeda.transform(((v - ini) / 0.45).clamp(0.0, 1.0));
      final nivel = niveles[i];
      final x = i * (ancho + hueco);
      if (nivel <= 0) {
        // Un día sin actividad: un punto apagado.
        canvas.drawCircle(Offset(x + ancho / 2, h - ancho / 2), ancho * 0.32 * (0.4 + 0.6 * p), Paint()..color = colorActividad(0));
        continue;
      }
      final alto = ancho + (h - ancho) * (nivel / 4) * p;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, h - alto, ancho, alto), Radius.circular(ancho / 2)),
        Paint()..color = colorActividad(nivel),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PintorTira old) => old.v != v || !identical(old.niveles, niveles);
}

// =============================================================================
// Filas de ajustes
// =============================================================================

/// Cómo lleva el icono una fila: en su pastilla coral (Retrato) o suelto, en gris (Capas).
enum AspectoFila { tonal, linea }

/// El icono en su pastilla de tono coral.
class IconoTonalSeda extends StatelessWidget {
  const IconoTonalSeda(this.icono, {super.key, this.lado = 38});

  final IconData icono;
  final double lado;

  @override
  Widget build(BuildContext context) => Container(
        width: lado,
        height: lado,
        decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(lado * 0.34)),
        child: Icon(icono, size: lado * 0.52, color: kAcentoProfundoSeda),
      );
}

/// El interruptor de Material 3 con los colores de la D: coral y con su marca cuando está activo;
/// hueco y con el pulgar pequeño cuando no.
class InterruptorSeda extends StatelessWidget {
  const InterruptorSeda({super.key, required this.valor, required this.alCambiar});

  final bool valor;
  final ValueChanged<bool> alCambiar;

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: valor,
      onChanged: (v) {
        HapticFeedback.selectionClick();
        alCambiar(v);
      },
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      thumbIcon: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? const Icon(Icons.check_rounded, size: 16, color: kAcentoProfundoSeda) : null,
      ),
      activeThumbColor: Colors.white,
      activeTrackColor: kAcentoOscuroSeda,
      inactiveThumbColor: const Color(0xFFA59E99),
      inactiveTrackColor: const Color(0xFFF6F0ED),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.transparent : const Color(0xFFD3C9C5),
      ),
      trackOutlineWidth: const WidgetStatePropertyAll(1.4),
    );
  }
}

/// Una fila de ajuste. Al tocarla, una onda de tinta coral nace donde está el dedo y la llena (la
/// salpicadura de Material, en la tinta de la marca).
class FilaPerfilSeda extends StatefulWidget {
  const FilaPerfilSeda({super.key, required this.ajuste, this.aspecto = AspectoFila.tonal});

  final AjustePerfil ajuste;
  final AspectoFila aspecto;

  @override
  State<FilaPerfilSeda> createState() => _FilaPerfilSedaState();
}

class _FilaPerfilSedaState extends State<FilaPerfilSeda> with TickerProviderStateMixin {
  late final AnimationController _crece = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));
  late final AnimationController _luz = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
    reverseDuration: const Duration(milliseconds: 420),
  );
  Offset _punto = Offset.zero;

  @override
  void dispose() {
    _crece.dispose();
    _luz.dispose();
    super.dispose();
  }

  void _abajo(Offset p) {
    _punto = p;
    _crece.forward(from: 0);
    _luz.forward();
  }

  void _arriba() {
    if (!_crece.isAnimating && _crece.value < 1) _crece.forward();
    _luz.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.ajuste;
    final tonal = widget.aspecto == AspectoFila.tonal;
    final Widget final_;
    if (a.interruptor != null && a.alCambiar != null) {
      final_ = InterruptorSeda(valor: a.interruptor!, alCambiar: a.alCambiar!);
    } else if (a.globo > 0) {
      final_ = GloboSeda(n: a.globo);
    } else {
      final_ = const Icon(Icons.chevron_right_rounded, color: kGrisClaroSeda, size: 22);
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => _abajo(d.localPosition),
      onTapCancel: _arriba,
      onTapUp: (_) => _arriba(),
      onTap: () {
        HapticFeedback.selectionClick();
        a.alTocar(context);
      },
      child: CustomPaint(
        painter: _PintorTinta(_crece, _luz, () => _punto),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: EdgeInsets.fromLTRB(tonal ? 14 : 18, 10, 14, 10),
            child: Row(children: [
              if (tonal)
                IconoTonalSeda(a.icono)
              else
                SizedBox(width: 24, child: Icon(a.icono, size: 22, color: const Color(0xFF6F6A65))),
              SizedBox(width: tonal ? 14 : 18),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(a.titulo, style: const TextStyle(color: kTintaSeda, fontSize: 15.5, fontWeight: FontWeight.w500, height: 1.25)),
                  if (a.detalle != null && a.detalle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(a.detalle!, maxLines: 2, style: const TextStyle(color: kGrisSeda, fontSize: 12.5, height: 1.3)),
                  ],
                ]),
              ),
              const SizedBox(width: 10),
              final_,
            ]),
          ),
        ),
      ),
    );
  }
}

class _PintorTinta extends CustomPainter {
  _PintorTinta(this.crece, this.luz, this.punto) : super(repaint: Listenable.merge([crece, luz]));

  final Animation<double> crece;
  final Animation<double> luz;
  final Offset Function() punto;

  @override
  void paint(Canvas canvas, Size size) {
    final o = luz.value;
    if (o <= 0) return;
    final p = punto();
    final lejos = [Offset.zero, Offset(size.width, 0), Offset(0, size.height), Offset(size.width, size.height)]
        .map((e) => (e - p).distance)
        .reduce(math.max);
    final r = lejos * Curves.easeOutCubic.transform(crece.value);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawCircle(p, math.max(r, 8), Paint()..color = const Color(0xFFF9E9E4).withValues(alpha: o));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PintorTinta old) => false;
}

/// Un grupo de filas en una tarjeta blanca de esquinas amplias (la forma grande de Material 3).
class TarjetaAjustesSeda extends StatelessWidget {
  const TarjetaAjustesSeda({super.key, required this.ajustes, this.aspecto = AspectoFila.tonal, this.radio = 24});

  final List<AjustePerfil> ajustes;
  final AspectoFila aspecto;
  final double radio;

  @override
  Widget build(BuildContext context) {
    final sangria = aspecto == AspectoFila.tonal ? 66.0 : 60.0;
    return Container(
      decoration: BoxDecoration(
        color: kSuperficieSeda,
        borderRadius: BorderRadius.circular(radio),
        boxShadow: sombraSeda(0.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        for (var i = 0; i < ajustes.length; i++) ...[
          FilaPerfilSeda(key: ValueKey('ajuste.${ajustes[i].id}'), ajuste: ajustes[i], aspecto: aspecto),
          if (i != ajustes.length - 1)
            Padding(
              padding: EdgeInsets.only(left: sangria),
              child: const Divider(height: 1, thickness: 0.6, color: kLineaSeda),
            ),
        ],
      ]),
    );
  }
}

// =============================================================================
// PRO, salir y pie
// =============================================================================

/// La banda de PRO: oscura y cálida, con un brillo que la cruza de vez en cuando.
class BandaProSeda extends StatefulWidget {
  const BandaProSeda({super.key});

  @override
  State<BandaProSeda> createState() => _BandaProSedaState();
}

class _BandaProSedaState extends State<BandaProSeda> with SingleTickerProviderStateMixin {
  late final AnimationController _brillo = AnimationController(vsync: this, duration: const Duration(milliseconds: 5600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _brillo.stop();
    } else if (!_brillo.isAnimating) {
      _brillo.repeat();
    }
  }

  @override
  void dispose() {
    _brillo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (ctx) => Pulsable(
        key: const ValueKey('ajuste.premium'),
        onTap: () => abrirEnSeda(ctx, const EscaparatePremium(), desde: rectDe(ctx), radio: 22),
        child: Container(
          height: 74,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2A1D1A), Color(0xFF47302A)],
            ),
            boxShadow: [BoxShadow(color: const Color(0xFF2A1D1A).withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 8))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            // Un resplandor coral en la esquina, quieto.
            Positioned(
              left: -40,
              top: -50,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [kAcentoSeda.withValues(alpha: 0.38), kAcentoSeda.withValues(alpha: 0)]),
                ),
              ),
            ),
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _brillo,
                  builder: (context, _) => CustomPaint(painter: _PintorBrillo(_brillo.value)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: kDegradadoCoral,
                    boxShadow: [BoxShadow(color: kAcentoSeda.withValues(alpha: 0.35), blurRadius: 12)],
                  ),
                  child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Hazte PRO', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2)),
                    SizedBox(height: 2),
                    Text('Próximamente', style: TextStyle(color: Color(0xB3FFFFFF), fontSize: 12.5)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: Color(0x99FFFFFF), size: 22),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _PintorBrillo extends CustomPainter {
  const _PintorBrillo(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    // Cruza en el primer cuarto del ciclo; el resto, quieta.
    final p = (t / 0.24).clamp(0.0, 1.0);
    if (p <= 0 || p >= 1) return;
    final x = -size.width * 0.3 + (size.width * 1.6) * Curves.easeInOut.transform(p);
    final banda = Rect.fromLTWH(x - 60, 0, 120, size.height);
    canvas.save();
    canvas.translate(x, size.height / 2);
    canvas.rotate(0.35);
    canvas.translate(-x, -size.height / 2);
    canvas.drawRect(
      banda.inflate(40),
      Paint()
        ..shader = LinearGradient(colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0.10),
          Colors.white.withValues(alpha: 0),
        ]).createShader(banda),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PintorBrillo old) => old.t != t;
}

/// Cerrar sesión: un botón de contorno, en rojo apagado, a lo ancho.
class BotonSalirSeda extends StatelessWidget {
  const BotonSalirSeda({super.key});

  @override
  Widget build(BuildContext context) => Pulsable(
        key: const ValueKey('ajuste.cerrar_sesion'),
        onTap: () => confirmarCerrarSesion(context),
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: kSuperficieSeda,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: const Color(0xFFF1D6D1), width: 1.2),
          ),
          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.logout_rounded, size: 19, color: Color(0xFFC8504A)),
            SizedBox(width: 8),
            Text('Cerrar sesión', style: TextStyle(color: Color(0xFFC8504A), fontSize: 15, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

/// La versión, al pie.
class PieSeda extends StatelessWidget {
  const PieSeda({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text(
          'MIRDaily Seda · ${BuildInfo.label}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: kGrisClaroSeda, fontSize: 11.5),
        ),
      );
}
