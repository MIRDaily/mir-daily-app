// Pantalla de generación de «Crear con IA». Puerto de la web: src/components/mapas/ia/ProgresoIA.tsx.
//  - una escena animada con lo que de verdad va llegando por el streaming: el árbol provisional (mapa),
//    las preguntas (flashcards) o el último párrafo (resumen), con su contador;
//  - los pasos (las fases), una barra de progreso que nunca se queda quieta y el tiempo que falta;
//  - la mascota con consejos que rotan.
// Es solo una vista: nada de lo que se pinta aquí se guarda; al terminar, lo validado la sustituye.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/models/ia.dart';
import '../../../core/services/ia_stream.dart' show arbolProvisional;
import '../../sticker/sticker.dart';
import 'escenas_crear.dart';
import 'kit_crear.dart';

const Map<FaseIa, String> _nombre = {
  FaseIa.leyendo: 'Leyendo',
  FaseIa.estructura: 'Estructura',
  FaseIa.tablas: 'Tablas',
  FaseIa.tarjetas: 'Tarjetas',
  FaseIa.parrafos: 'Párrafos',
  FaseIa.ordenando: 'Ordenando',
};
const Map<FaseIa, IconData> _icono = {
  FaseIa.leyendo: Icons.menu_book_rounded,
  FaseIa.estructura: Icons.account_tree_rounded,
  FaseIa.tablas: Icons.table_chart_rounded,
  FaseIa.tarjetas: Icons.style_rounded,
  FaseIa.parrafos: Icons.notes_rounded,
  FaseIa.ordenando: Icons.auto_fix_high_rounded,
};
const Map<FaseIa, String> _mientras = {
  FaseIa.leyendo: 'Leyendo el documento…',
  FaseIa.estructura: 'Construyendo la estructura…',
  FaseIa.tablas: 'Preparando las tablas…',
  FaseIa.tarjetas: 'Escribiendo las tarjetas…',
  FaseIa.parrafos: 'Escribiendo los párrafos…',
  FaseIa.ordenando: 'Revisando y ordenando…',
};
const Map<HerramientaIa, List<String>> _consejos = {
  HerramientaIa.mapa: [
    'Cada nodo lleva la página de donde sale: en la web, la revisión guiada te lleva a lo dudoso.',
    'Al abrir el mapa, «Ordenar» lo coloca en árbol para leerlo de un vistazo.',
    'Desde la web puedes sacar flashcards de cualquier rama del mapa.',
  ],
  HerramientaIa.flashcards: [
    'Las tarjetas salen de fácil a demencial: empieza por las fáciles y el resto se abre solo.',
    'Al terminar podrás repasar las dudosas antes de estudiar.',
    'Desde el grupo puedes editar o borrar cualquier tarjeta.',
  ],
  HerramientaIa.resumen: [
    'Los huecos se eligen por dificultad: los fáciles son los datos que más caen.',
    'Al estudiar puedes escribir la respuesta o solo destaparla.',
    'Si un párrafo no te convence, «Rehacer» lo vuelve a escribir.',
  ],
};

/// Cómo va un tema en un documento largo: espera | empieza | listo | fallo.
class TemaProgreso {
  final String titulo;
  final String estado;
  const TemaProgreso(this.titulo, [this.estado = 'espera']);
  TemaProgreso con(String e) => TemaProgreso(titulo, e);
}

class ProgresoIa extends StatelessWidget {
  final HerramientaIa herramienta;
  final List<FaseIa> fases;
  final FaseIa fase;
  final List<LineaProvisional> lineas;
  final int segundos;

  /// Segundos que suele tardar (el máximo de la estimación): da la barra y el «quedan».
  final int? estimado;

  /// Árbol ya montado (tema a tema: un bloque por tema); si no, sale de `lineas`.
  final List<RamaProvisional>? arbol;
  final List<TemaProgreso>? temas;
  final String? detalle;
  final String vacio;

  /// Sin trazos de tinta ni sombras duras (la variante Seda): superficies blancas con sombra suave y
  /// los pasos y la barra en el color de la herramienta.
  final bool suave;

  /// Sin la línea de «No salgas de esta pantalla» (quien lo use ya lo dice a su manera).
  final bool avisoSalir;

  const ProgresoIa({
    super.key,
    required this.herramienta,
    required this.fases,
    required this.fase,
    required this.lineas,
    required this.segundos,
    this.estimado,
    this.arbol,
    this.temas,
    this.detalle,
    this.vacio = 'La IA está leyendo el documento…',
    this.suave = false,
    this.avisoSalir = true,
  });

  @override
  Widget build(BuildContext context) {
    final tema = TemaCrear.de(herramienta);
    final arbolVisto = arbol ?? (herramienta == HerramientaIa.mapa ? arbolProvisional(lineas) : const <RamaProvisional>[]);
    final actual = math.max(0, fases.indexOf(fase));
    final porFase = fases.length > 1 ? actual / fases.length : 0.0;
    final e = estimado;
    final porTiempo = e == null || e <= 0
        ? 0.0
        : segundos <= e
            ? (segundos / e) * 0.9
            : 0.9 + (1 - math.exp(-(segundos - e) / 20)) * 0.08;
    final progreso = math.min(0.98, math.max(math.max(porFase, porTiempo), 0.03));
    final quedan = e == null ? null : e - segundos;
    final ramas = lineas.where((l) => l.d >= (herramienta == HerramientaIa.mapa ? 0 : 2)).length;
    final contador = lineas.isEmpty
        ? null
        : switch (herramienta) {
            HerramientaIa.flashcards => '$ramas ${ramas == 1 ? 'tarjeta' : 'tarjetas'}',
            HerramientaIa.resumen => '$ramas ${ramas == 1 ? 'párrafo' : 'párrafos'}',
            HerramientaIa.mapa => '${lineas.length} ${lineas.length == 1 ? 'rama' : 'ramas'}',
          };

    final Widget escena;
    if (lineas.isEmpty && arbolVisto.isEmpty) {
      escena = _EscenaLeyendo(texto: vacio, tema: tema);
    } else if (herramienta == HerramientaIa.flashcards) {
      escena = _EscenaTarjetas(lineas: lineas, tema: tema);
    } else if (herramienta == HerramientaIa.resumen) {
      escena = _EscenaParrafo(lineas: lineas, tema: tema);
    } else {
      escena = _EscenaArbol(arbol: arbolVisto, tema: tema);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        height: 230,
        clipBehavior: Clip.antiAlias,
        decoration: suave
            ? BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 22, offset: Offset(0, 8))],
              )
            : BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: kInk, width: 2)),
        child: Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: FondoPuntos())),
          Positioned.fill(child: AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: KeyedSubtree(key: ValueKey(escena.runtimeType), child: escena))),
          if (contador != null)
            Positioned(left: 12, bottom: 10, child: _Contador(texto: contador, color: suave ? tema.accD : kInk)),
        ]),
      ),
      const SizedBox(height: 16),
      _Pasos(fases: fases, actual: actual, tema: tema, suave: suave),
      const SizedBox(height: 14),
      _Barra(progreso: progreso, tema: tema, suave: suave),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(child: Text(_mientras[fase] ?? 'Generando…', style: const TextStyle(color: kMuted, fontSize: 11.5, fontWeight: FontWeight.w700))),
        if (quedan != null && quedan > 0)
          Text.rich(TextSpan(children: [
            const TextSpan(text: 'Quedan '),
            TextSpan(text: '~$quedan s', style: const TextStyle(color: kInk, fontWeight: FontWeight.w900)),
          ]), style: const TextStyle(color: kMuted, fontSize: 11.5, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]))
        else
          Text(quedan != null ? 'Un poco más…' : '$segundos s', style: const TextStyle(color: kMuted, fontSize: 11.5, fontWeight: FontWeight.w700)),
      ]),
      if (detalle != null) ...[
        const SizedBox(height: 4),
        Text(detalle!, style: const TextStyle(color: kInk, fontSize: 11.5, fontWeight: FontWeight.w800)),
      ],
      if (temas != null && temas!.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 4, runSpacing: 4, children: [for (var i = 0; i < temas!.length; i++) _ChipTema(n: i + 1, t: temas![i], tema: tema)]),
      ],
      const SizedBox(height: 14),
      _Consejos(lista: _consejos[herramienta]!, suave: suave),
      if (avisoSalir) ...[
        const SizedBox(height: 12),
        const Row(children: [
          Icon(Icons.info_outline_rounded, size: 15, color: kMuted),
          SizedBox(width: 6),
          Expanded(child: Text('No salgas de esta pantalla hasta que termine.', style: TextStyle(color: kMuted, fontSize: 11.5))),
        ]),
      ],
    ]);
  }
}

// ---- Contador que salta al cambiar ---------------------------------------------------------------

class _Contador extends StatelessWidget {
  final String texto;
  final Color color;
  const _Contador({required this.texto, this.color = kInk});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(texto),
        // 1 → 1,35 → 1 (.cia-cuenta): media onda de seno.
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 250),
        builder: (_, v, child) => Transform.scale(scale: 1 + 0.35 * math.sin(v * math.pi), child: child),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)),
          child: Text(texto, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
        ),
      );
}

// ---- Pasos ----------------------------------------------------------------------------------------

class _Pasos extends StatelessWidget {
  final List<FaseIa> fases;
  final int actual;
  final TemaCrear tema;
  final bool suave;
  const _Pasos({required this.fases, required this.actual, required this.tema, this.suave = false});

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < fases.length; i++)
          Expanded(
            child: Column(children: [
              SizedBox(
                height: 28,
                child: Stack(alignment: Alignment.center, children: [
                  Row(children: [
                    Expanded(child: i > 0 ? Container(height: 3, color: i <= actual ? (suave ? tema.accD : kInk) : kBordeSuave) : const SizedBox()),
                    Expanded(child: i < fases.length - 1 ? Container(height: 3, color: i + 1 <= actual ? (suave ? tema.accD : kInk) : kBordeSuave) : const SizedBox()),
                  ]),
                  _Circulo(hecha: i < actual, activa: i == actual, icono: _icono[fases[i]]!, tema: tema, suave: suave),
                ]),
              ),
              const SizedBox(height: 6),
              Text(_nombre[fases[i]]!, textAlign: TextAlign.center, style: TextStyle(color: i == actual ? kInk : kMuted, fontSize: 11, fontWeight: FontWeight.w800)),
            ]),
          ),
      ]);
}

class _Circulo extends StatefulWidget {
  final bool hecha;
  final bool activa;
  final IconData icono;
  final TemaCrear tema;
  final bool suave;
  const _Circulo({required this.hecha, required this.activa, required this.icono, required this.tema, this.suave = false});
  @override
  State<_Circulo> createState() => _CirculoState();
}

class _CirculoState extends State<_Circulo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(_Circulo old) {
    super.didUpdateWidget(old);
    _ajustar();
  }

  void _ajustar() {
    if (widget.activa && !sinMovimiento(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final on = w.hecha || w.activa;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final s = math.sin(_c.value * math.pi); // 0 → 1 → 0
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: w.hecha ? (w.suave ? w.tema.accD : kInk) : (w.activa ? w.tema.acc : Colors.white),
            border: Border.all(color: on ? (w.suave ? Colors.transparent : kInk) : kBordeSuave, width: 2),
            boxShadow: w.activa ? [BoxShadow(color: (w.suave ? w.tema.accD : kInk).withValues(alpha: 0.35 * (1 - _c.value)), spreadRadius: 7 * s)] : const [],
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(w.hecha ? Icons.check_rounded : w.icono, key: ValueKey(w.hecha), size: 15, color: on ? Colors.white : kMuted),
          ),
        );
      },
    );
  }
}

// ---- Barra con rayas que avanzan ----------------------------------------------------------------

class _Barra extends StatefulWidget {
  final double progreso;
  final TemaCrear tema;
  final bool suave;
  const _Barra({required this.progreso, required this.tema, this.suave = false});
  @override
  State<_Barra> createState() => _BarraState();
}

class _BarraState extends State<_Barra> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        height: widget.suave ? 10 : 14,
        clipBehavior: Clip.antiAlias,
        decoration: widget.suave
            ? BoxDecoration(color: widget.tema.soft, borderRadius: BorderRadius.circular(99))
            : BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: kInk, width: 2)),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: widget.progreso),
            duration: const Duration(milliseconds: 500),
            builder: (_, v, __) => FractionallySizedBox(
              widthFactor: v.clamp(0.0, 1.0),
              heightFactor: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) => CustomPaint(painter: PintorRayas(sinMovimiento(context) ? 0 : _c.value, widget.tema.acc, widget.tema.accD)),
                ),
              ),
            ),
          ),
        ),
      );
}

// ---- Temas de un documento largo ----------------------------------------------------------------

class _ChipTema extends StatelessWidget {
  final int n;
  final TemaProgreso t;
  final TemaCrear tema;
  const _ChipTema({required this.n, required this.t, required this.tema});

  @override
  Widget build(BuildContext context) {
    final espera = t.estado == 'espera';
    final chip = AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      height: 22,
      constraints: const BoxConstraints(minWidth: 26),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: espera ? const Color(0xFFD4C8BE) : kInk, width: 1.5),
        color: switch (t.estado) {
          'listo' => const Color(0xFF8BA888),
          'fallo' => const Color(0xFFD4667A),
          'empieza' => tema.acc,
          _ => Colors.white,
        },
      ),
      child: Text('$n', style: TextStyle(color: espera ? kMuted : Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
    );
    return Tooltip(message: t.titulo, child: t.estado == 'empieza' ? _Latido(child: chip) : chip);
  }
}

class _Latido extends StatefulWidget {
  final Widget child;
  const _Latido({required this.child});
  @override
  State<_Latido> createState() => _LatidoState();
}

class _LatidoState extends State<_Latido> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: Tween(begin: 1.0, end: 0.5).animate(_c), child: widget.child);
}

// ---- Mascota con consejos -----------------------------------------------------------------------

class _Consejos extends StatefulWidget {
  final List<String> lista;
  final bool suave;
  const _Consejos({required this.lista, this.suave = false});
  @override
  State<_Consejos> createState() => _ConsejosState();
}

class _ConsejosState extends State<_Consejos> with SingleTickerProviderStateMixin {
  late final AnimationController _flota = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
  Timer? _ciclo;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _ciclo = Timer.periodic(const Duration(milliseconds: 5200), (_) {
      if (mounted) setState(() => _i = (_i + 1) % widget.lista.length);
    });
  }

  @override
  void dispose() {
    _ciclo?.cancel();
    _flota.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        AnimatedBuilder(
          animation: _flota,
          builder: (_, child) => Transform.translate(offset: Offset(0, sinMovimiento(context) ? 0 : -5 * (0.5 - 0.5 * math.cos(_flota.value * 2 * math.pi))), child: child),
          child: Image.asset('assets/mascota/hablando.png', width: 60, height: 60, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(width: 60, height: 60)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16), bottomRight: Radius.circular(16), bottomLeft: Radius.circular(4)),
              border: widget.suave ? null : Border.all(color: kInk, width: 2),
              boxShadow: widget.suave ? const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))] : null,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: Text(widget.lista[_i], key: ValueKey(_i), style: const TextStyle(color: kInk, fontSize: 12, height: 1.35)),
            ),
          ),
        ),
      ]);
}

// ---- Escenas de la generación -------------------------------------------------------------------

/// Antes de que llegue nada: una hoja que se va leyendo.
class _EscenaLeyendo extends StatefulWidget {
  final String texto;
  final TemaCrear tema;
  const _EscenaLeyendo({required this.texto, required this.tema});
  @override
  State<_EscenaLeyendo> createState() => _EscenaLeyendoState();
}

class _EscenaLeyendoState extends State<_EscenaLeyendo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 74,
            height: 88,
            child: AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(painter: _PintorHoja(_c.value, widget.tema.acc))),
          ),
          const SizedBox(height: 12),
          Text(widget.texto, style: const TextStyle(color: kMuted, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ]),
      );
}

class _PintorHoja extends CustomPainter {
  final double v;
  final Color acc;
  const _PintorHoja(this.v, this.acc);

  @override
  void paint(Canvas c, Size size) {
    final k = math.min(size.width / 80, size.height / 96);
    c.scale(k);
    final hoja = RRect.fromRectAndRadius(const Rect.fromLTWH(6, 4, 68, 88), const Radius.circular(8));
    c.drawRRect(hoja, Paint()..color = Colors.white);
    c.drawRRect(hoja, Paint()
      ..color = kInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5);
    for (var r = 0; r < 6; r++) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(16, 18.0 + r * 11, r % 3 == 2 ? 30 : 48, 4), const Radius.circular(2)), Paint()..color = const Color(0xFFC9D1D8));
    }
    // Sube y baja (14 → 72 → 14).
    final y = 14 + 58 * (v < 0.5 ? v * 2 : (1 - v) * 2);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(10, y, 60, 10), const Radius.circular(3)), Paint()..color = acc.withValues(alpha: 0.35));
  }

  @override
  bool shouldRepaint(_PintorHoja old) => old.v != v;
}

String _corto(String s, int n) => s.length > n ? '${s.substring(0, n - 1)}…' : s;

/// Mapa: el árbol que va llegando (los últimos bloques, para que siempre se vea lo nuevo). Cada nodo
/// aparece con rebote y cada arista se dibuja, contando desde que llegó.
class _EscenaArbol extends StatefulWidget {
  final List<RamaProvisional> arbol;
  final TemaCrear tema;
  const _EscenaArbol({required this.arbol, required this.tema});
  @override
  State<_EscenaArbol> createState() => _EscenaArbolState();
}

class _EscenaArbolState extends State<_EscenaArbol> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _ahora = Duration.zero;
  final Map<String, Duration> _visto = {};

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => setState(() => _ahora = d))..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  double _edad(String key) {
    final desde = _visto.putIfAbsent(key, () => _ahora);
    return (_ahora - desde).inMicroseconds / 1e6;
  }

  @override
  Widget build(BuildContext context) {
    final quieto = sinMovimiento(context);
    final bloques = widget.arbol.length > 4 ? widget.arbol.sublist(widget.arbol.length - 4) : widget.arbol;
    final edades = <String, double>{'raiz': quieto ? 9 : _edad('__raiz')};
    for (final b in bloques) {
      edades[b.key] = quieto ? 9 : _edad(b.key);
      for (final h in b.hijos) {
        edades[h.key] = quieto ? 9 : _edad(h.key);
      }
    }
    return CustomPaint(painter: _PintorArbol(bloques, edades, widget.tema), size: Size.infinite);
  }
}

class _PintorArbol extends CustomPainter {
  final List<RamaProvisional> bloques;
  final Map<String, double> edades;
  final TemaCrear tema;
  _PintorArbol(this.bloques, this.edades, this.tema);

  static const double w = 520;
  static const double h = 226;

  @override
  void paint(Canvas c, Size size) {
    final k = math.min(size.width / w, size.height / h);
    c.save();
    c.translate((size.width - w * k) / 2, (size.height - h * k) / 2);
    c.scale(k);
    final arista = Paint()
      ..color = tema.accD
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final borde = Paint()
      ..color = kInk
      ..style = PaintingStyle.stroke;
    const raiz = Offset(62, h / 2);
    double fila(int i) => bloques.length == 1 ? h / 2 : 30 + (i * (h - 60)) / math.max(1, bloques.length - 1);

    for (var i = 0; i < bloques.length; i++) {
      final b = bloques[i];
      final y = fila(i);
      final eb = edades[b.key] ?? 9;
      trazoParcial(c, Path()
        ..moveTo(raiz.dx + 48, raiz.dy)
        ..cubicTo(raiz.dx + 88, raiz.dy, 150, y, 190, y), Curves.easeOut.transform(avance(eb, 0, 0.7)), arista);
      final hijos = b.hijos.length > 2 ? b.hijos.sublist(b.hijos.length - 2) : b.hijos;
      for (var j = 0; j < hijos.length; j++) {
        final hj = hijos[j];
        final eh = edades[hj.key] ?? 9;
        final yh = y - 12 + j * 24 - (hijos.length == 1 ? -12 : 0);
        trazoParcial(c, Path()
          ..moveTo(306, y)
          ..cubicTo(330, y, 334, yh, 352, yh), Curves.easeOut.transform(avance(eh, 0, 0.7)), arista);
        conEscala(c, rebote(avance(eh, 0, 0.45)), Offset(432, yh), () {
          final r = RRect.fromRectAndRadius(Rect.fromLTWH(352, yh - 10, 160, 20), const Radius.circular(7));
          c.drawRRect(r, Paint()..color = kFondoCrear);
          c.drawRRect(r, borde..strokeWidth = 1.8);
          pintarTexto(c, _corto(hj.t, 26), Offset(360, yh + 4), size: 10, peso: FontWeight.w600);
        });
      }
      conEscala(c, rebote(avance(eb, 0, 0.45)), Offset(248, y), () {
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(190, y - 12, 116, 24), const Radius.circular(8));
        c.drawRRect(r, Paint()..color = Colors.white);
        c.drawRRect(r, borde..strokeWidth = 2);
        pintarTexto(c, _corto(b.t, 17), Offset(198, y + 4), size: 10.5, peso: FontWeight.w800);
      });
    }
    conEscala(c, rebote(avance(edades['raiz'] ?? 9, 0, 0.45)), raiz, () {
      final r = RRect.fromRectAndRadius(Rect.fromCenter(center: raiz, width: 96, height: 26), const Radius.circular(9));
      c.drawRRect(r, Paint()..color = tema.acc);
      c.drawRRect(r, borde..strokeWidth = 2);
      pintarTexto(c, 'Tu mapa', Offset(raiz.dx, raiz.dy + 4), size: 11, peso: FontWeight.w900, color: Colors.white, align: TextAlign.center);
    });
    c.restore();
  }

  @override
  bool shouldRepaint(_PintorArbol old) => true;
}

/// Flashcards: las preguntas que llegan, en un montón; arriba, el tema en el que está.
class _EscenaTarjetas extends StatelessWidget {
  final List<LineaProvisional> lineas;
  final TemaCrear tema;
  const _EscenaTarjetas({required this.lineas, required this.tema});

  @override
  Widget build(BuildContext context) {
    final preguntas = lineas.where((l) => l.d >= 2).toList();
    final temaActual = lineas.reversed.where((l) => l.d <= 1).firstOrNull?.t;
    final ultimas = preguntas.length > 5 ? preguntas.sublist(preguntas.length - 5) : preguntas;
    final base = preguntas.length - ultimas.length;
    final quieto = sinMovimiento(context);
    return Stack(children: [
      for (var i = 0; i < ultimas.length; i++)
        Center(
          key: ValueKey(base + i),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: quieto ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutBack,
            builder: (_, v, child) {
              final n = base + i;
              final giro = ((n % 5) - 2) * 2.5;
              return Opacity(
                opacity: v.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(((n % 3) - 1) * 6.0 + 240 * (1 - v), 8 - i * 3.0 - 40 * (1 - v)),
                  child: Transform.rotate(angle: (giro + 25 * (1 - v)) * math.pi / 180, child: child),
                ),
              );
            },
            child: Container(
              width: 210,
              height: 104,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kInk, width: 2), boxShadow: inkShadow(3)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 36, height: 6, decoration: BoxDecoration(color: tema.acc, borderRadius: BorderRadius.circular(99))),
                const SizedBox(height: 6),
                Text(ultimas[i].t, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk, fontSize: 12.5, fontWeight: FontWeight.w800, height: 1.3)),
              ]),
            ),
          ),
        ),
      if (temaActual != null)
        Positioned(
          left: 12,
          top: 12,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: tema.soft, borderRadius: BorderRadius.circular(99)),
              child: Text(temaActual, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: tema.ink, fontSize: 11.5, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
    ]);
  }
}

/// Resumen: el último párrafo que llega, palabra a palabra, con algunos datos tapados.
class _EscenaParrafo extends StatelessWidget {
  final List<LineaProvisional> lineas;
  final TemaCrear tema;
  const _EscenaParrafo({required this.lineas, required this.tema});

  @override
  Widget build(BuildContext context) {
    final parrafos = lineas.where((l) => l.d >= 2).toList();
    final ultimo = parrafos.isEmpty ? '' : parrafos.last.t;
    final temaActual = lineas.reversed.where((l) => l.d <= 1).firstOrNull?.t;
    final palabras = ultimo.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(60).toList();
    final total = 300 + math.min(palabras.length, 50) * 45;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (temaActual != null)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: tema.soft, borderRadius: BorderRadius.circular(99)),
            child: Text(temaActual, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: tema.ink, fontSize: 11.5, fontWeight: FontWeight.w800)),
          ),
        Expanded(
          child: TweenAnimationBuilder<double>(
            key: ValueKey(parrafos.length),
            tween: Tween(begin: sinMovimiento(context) ? 1 : 0, end: 1),
            duration: Duration(milliseconds: total),
            builder: (_, v, __) {
              final ms = v * total;
              return ClipRect(
                child: Wrap(runSpacing: 4, children: [
                  for (var i = 0; i < palabras.length; i++)
                    () {
                      final w = palabras[i];
                      final op = ((ms - math.min(i, 50) * 45) / 300).clamp(0.0, 1.0);
                      final hueco = RegExp(r'\d').hasMatch(w) || (w.length > 9 && i % 4 == 1);
                      return Opacity(
                        opacity: op,
                        child: hueco
                            ? Transform.scale(
                                scale: 0.4 + 0.6 * Curves.easeOutBack.transform(op),
                                child: Container(
                                  margin: const EdgeInsets.only(right: 4),
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  constraints: const BoxConstraints(minWidth: 50),
                                  decoration: BoxDecoration(color: tema.soft, borderRadius: BorderRadius.circular(99), border: Border.all(color: tema.accD, width: 1.5)),
                                  child: Text(w, style: const TextStyle(color: Colors.transparent, fontSize: 13)),
                                ),
                              )
                            : Text('$w ', style: const TextStyle(color: kInk, fontSize: 13, height: 1.5)),
                      );
                    }(),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}
