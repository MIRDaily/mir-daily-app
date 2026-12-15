import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models/analytics.dart';
import '../../core/models/models.dart';
import '../../core/models/progreso_semana.dart';
import '../../core/providers/progress_provider.dart';
import '../../core/responsive/adaptive_modal.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/levels.dart';
import 'graficas_tablero.dart';
import 'portadas_seda.dart' show ApareceSeda;
import 'tema_seda.dart';

// El Panel de la D como un tablero: las mismas métricas que el Panel de la web (progreso global,
// actividad, la más fallada, esfuerzo, asignaturas y puntos débiles), con los mismos endpoints,
// pero ordenadas para leerse de un vistazo:
//
//  1. Resumen (lo que no depende de un periodo): la puntuación media como cifra grande con su
//     curva, tres cifras (racha, dailys, tiempo), el nivel y la tira de los últimos 30 días.
//  2. La más fallada de la semana.
//  3. En detalle, con UN selector de periodo encima que manda en todo lo de debajo: el esfuerzo
//     (cuánto y cómo), las asignaturas y los puntos débiles.
//
// Es un tablero de datos: nada lleva pegatina. Lo que se puede tocar (una asignatura, la más
// fallada) lleva su flecha. Mientras carga, cada tarjeta guarda su sitio (sin cajas falsas) y, al
// cambiar de periodo, lo anterior se queda a media luz hasta que llega lo nuevo: nada salta.
//
// Se elige en Perfil → Preferencias → «Panel en tablero» (estilo_panel_seda.dart).

// =============================================================================
// Datos
// =============================================================================

/// Un dato que llega de la red: lo último que llegó, si está pidiéndose y si falló la última vez.
class PiezaTablero<T> {
  T? dato;
  bool llego = false;
  bool cargando = false;
  bool fallo = false;
}

/// Todo lo que pinta el tablero. Lo crea la portada (`ChangeNotifierProvider`) y lo pide tras el
/// primer fotograma, como el Panel de siempre.
class DatosTablero extends ChangeNotifier {
  DatosTablero(this._api);

  final ApiService _api;

  AnalyticsWindow ventana = AnalyticsWindow.month;

  final PiezaTablero<TimeSeriesResponse> serie = PiezaTablero();
  final PiezaTablero<ActivityHeatmap> actividad = PiezaTablero();
  final PiezaTablero<MasFallada> fallada = PiezaTablero();
  final PiezaTablero<WeakPointsResponse> debiles = PiezaTablero();
  final PiezaTablero<EffortResponse> esfuerzo = PiezaTablero();
  final PiezaTablero<SubjectHeatmapResponse> asignaturas = PiezaTablero();

  /// Para descartar lo que llega de un periodo que ya no es el elegido.
  int _vuelta = 0;
  bool _vivo = true;

  void cargarTrasElFotograma() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_vivo) cargar();
      });

  Future<void> cargar() => Future.wait([
        _pedir(serie, _api.getTimeSeries),
        _pedir(actividad, _api.getActivityHeatmap),
        _pedir(fallada, _api.getMostFailedWeek),
        _pedir(debiles, _api.getWeakPoints),
        _delPeriodo(),
      ]);

  void cambiarVentana(AnalyticsWindow w) {
    if (w == ventana) return;
    ventana = w;
    _avisar();
    _delPeriodo();
  }

  Future<void> _delPeriodo() {
    final vuelta = ++_vuelta;
    final w = ventana;
    bool vigente() => vuelta == _vuelta;
    return Future.wait([
      _pedir(esfuerzo, () => _api.getEffort(w), vigente: vigente),
      _pedir(asignaturas, () => _api.getSubjectHeatmap(w, AnalyticsMode.all), vigente: vigente),
    ]);
  }

  Future<void> _pedir<T>(PiezaTablero<T> p, Future<T?> Function() pedir, {bool Function()? vigente}) async {
    p
      ..cargando = true
      ..fallo = false;
    _avisar();
    try {
      final d = await pedir();
      if (vigente != null && !vigente()) return;
      p
        ..dato = d
        ..llego = true;
    } catch (_) {
      if (vigente != null && !vigente()) return;
      p.fallo = true;
    }
    p.cargando = false;
    _avisar();
  }

  void _avisar() {
    if (_vivo) notifyListeners();
  }

  @override
  void dispose() {
    _vivo = false;
    super.dispose();
  }
}

// =============================================================================
// La portada
// =============================================================================

class PortadaPanelTablero extends StatelessWidget {
  const PortadaPanelTablero({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<DatosTablero>(
        create: (ctx) => DatosTablero(ctx.read<ApiService>())..cargarTrasElFotograma(),
        child: const _Tablero(),
      );
}

class _Tablero extends StatelessWidget {
  const _Tablero();

  @override
  Widget build(BuildContext context) {
    final datos = context.read<DatosTablero>();
    final ventana = context.select<DatosTablero, AnalyticsWindow>((d) => d.ventana);
    // En una tablet en horizontal, dos columnas: el resumen (y la más fallada) a la izquierda y el
    // detalle a la derecha, que así quedan de un largo parecido.
    final ancha = tabletApaisadaSeda(context);
    const resumen = [
      ApareceSeda(orden: 0, child: _TarjetaPuntuacion()),
      SizedBox(height: 12),
      ApareceSeda(orden: 1, child: _Cifras()),
      SizedBox(height: 12),
      ApareceSeda(orden: 2, child: _TarjetaNivel()),
      SizedBox(height: 12),
      ApareceSeda(orden: 3, child: _TarjetaActividad()),
      RotuloSeda('La más fallada de la semana'),
      _TarjetaFallada(),
    ];
    final detalle = [
      // Arriba del todo en su columna (al lado del resumen), sin el hueco de un rótulo intermedio.
      RotuloSeda('En detalle', arriba: ancha ? 0 : 26),
      // Un solo selector, encima de todo lo que filtra.
      SelectorVentana(valor: ventana, alCambiar: datos.cambiarVentana),
      const SizedBox(height: 12),
      const _TarjetaEsfuerzo(),
      const SizedBox(height: 12),
      const _TarjetaAsignaturas(),
      const SizedBox(height: 12),
      const _TarjetaDebiles(),
    ];
    return PaginaSeda(
      titulo: 'Panel',
      subtitulo: 'Cómo vas, de un vistazo.',
      anchoMaximo: ancha ? kAnchoPaginaAnchaSeda : kAnchoPaginaSeda,
      recargar: () async {
        context.read<ProgressProvider?>()?.refresh();
        await datos.cargar();
      },
      hijos: ancha
          ? [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: resumen),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: detalle),
                ),
              ]),
            ]
          : [...resumen, ...detalle],
    );
  }
}

// =============================================================================
// Piezas comunes
// =============================================================================

/// Una tarjeta del tablero: título (y su detalle) arriba, lo de la derecha y el contenido.
class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.child, this.titulo, this.detalle, this.extremo});

  final String? titulo;
  final String? detalle;
  final Widget? extremo;
  final Widget child;

  @override
  Widget build(BuildContext context) => SuperficieSeda(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        radio: 22,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (titulo != null) ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(titulo!, style: const TextStyle(color: kTintaSeda, fontSize: 15.5, fontWeight: FontWeight.w600)),
                  if (detalle != null) ...[
                    const SizedBox(height: 2),
                    Text(detalle!, style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5)),
                  ],
                ]),
              ),
              if (extremo != null) ...[const SizedBox(width: 12), extremo!],
            ]),
            const SizedBox(height: 14),
          ],
          child,
        ]),
      );
}

/// Lo que va dentro de una tarjeta según cómo esté su dato: esperando (su sitio, del mismo alto),
/// sin poder cargar (con «Reintentar») o listo. Al refrescar, lo anterior se queda a media luz.
class _SegunPieza<T> extends StatelessWidget {
  const _SegunPieza({required this.pieza, required this.alto, required this.listo, required this.reintentar});

  final PiezaTablero<T> pieza;
  final double alto;
  final Widget Function(T dato) listo;
  final VoidCallback reintentar;

  @override
  Widget build(BuildContext context) {
    final d = pieza.dato;
    if (!pieza.llego || d == null) {
      if (pieza.fallo) return _Fallo(reintentar: reintentar);
      if (pieza.llego) return const _Vacio('Aún no hay datos.');
      return _Espera(alto: alto);
    }
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: pieza.cargando ? 0.45 : 1,
      child: listo(d),
    );
  }
}

/// El sitio de lo que está cargando, del mismo alto que tendrá: sin cajas falsas. Si tarda más de
/// 450 ms, un indicador pequeño (antes no, para que una carga rápida no parpadee). El temporizador se
/// cancela al desmontarse.
class _Espera extends StatefulWidget {
  const _Espera({required this.alto});

  final double alto;

  @override
  State<_Espera> createState() => _EsperaState();
}

class _EsperaState extends State<_Espera> {
  bool _visible = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 450), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: widget.alto,
        child: Center(
          child: AnimatedOpacity(
            opacity: _visible ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: kAcentoSeda),
            ),
          ),
        ),
      );
}

class _Fallo extends StatelessWidget {
  const _Fallo({required this.reintentar});

  final VoidCallback reintentar;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          const Icon(Icons.cloud_off_rounded, size: 18, color: kTextoSecundarioTablero),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('No se ha podido cargar.', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 13.5)),
          ),
          TextButton(
            onPressed: reintentar,
            style: TextButton.styleFrom(foregroundColor: kAcentoProfundoSeda),
            child: const Text('Reintentar', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ]),
      );
}

class _Vacio extends StatelessWidget {
  const _Vacio(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(texto, style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 13.5, height: 1.4)),
      );
}

String _horas(int segundos) {
  final m = (segundos / 60).round();
  if (m < 60) return '$m min';
  final h = m ~/ 60;
  final r = m % 60;
  return r == 0 ? '$h h' : '$h h $r min';
}

String _pct(double? v) => v == null ? '—' : '${numeroEs(v.round())} %';

// =============================================================================
// Resumen
// =============================================================================

/// La cifra que manda: la puntuación media de tus últimos dailys, grande, con su curva debajo.
class _TarjetaPuntuacion extends StatelessWidget {
  const _TarjetaPuntuacion();

  @override
  Widget build(BuildContext context) {
    final datos = context.watch<DatosTablero>();
    return _Tarjeta(
      child: _SegunPieza<TimeSeriesResponse>(
        pieza: datos.serie,
        alto: 300,
        reintentar: datos.cargar,
        listo: (ts) {
          final puntos = [...ts.points]..sort((a, b) => a.date.compareTo(b.date));
          if (!ts.hasPoints || puntos.isEmpty) {
            return const _Vacio('Haz tu primer daily y aquí verás cómo evoluciona tu puntuación.');
          }
          final media = ts.avgScore30 ?? puntos.map((p) => p.score).reduce((a, b) => a + b) / puntos.length;
          final ultimo = puntos.last.score;
          final diferencia = (ultimo - media).round();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Puntuación media', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 13.5, fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              CifraTablero(
                key: const ValueKey('tablero.media'),
                valor: media,
                estilo: const TextStyle(color: kTintaSeda, fontSize: 50, fontWeight: FontWeight.w600, letterSpacing: -2, height: 1.05),
              ),
              const SizedBox(width: 8),
              const Text('de 1300', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 14)),
            ]),
            const SizedBox(height: 6),
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
              Text(
                puntos.length == 1 ? 'Tu primer daily' : 'Tus últimos ${puntos.length} dailys',
                style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5),
              ),
              if (puntos.length > 1) _Diferencia(diferencia),
            ]),
            const SizedBox(height: 18),
            CurvaPuntuacion(puntos: puntos, media: media),
          ]);
        },
      ),
    );
  }
}

/// El último daily frente a la media: con su flecha y su color (arriba es bueno), y dicho en palabras.
class _Diferencia extends StatelessWidget {
  const _Diferencia(this.puntos);

  final int puntos;

  @override
  Widget build(BuildContext context) {
    final sube = puntos > 0;
    final igual = puntos == 0;
    final tinta = igual ? kTextoSecundarioTablero : (sube ? const Color(0xFF2F7449) : const Color(0xFFB0564A));
    final fondo = igual ? kNadaTablero : (sube ? const Color(0xFFE3F1E7) : const Color(0xFFF8E3DF));
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 3, 9, 3),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(igual ? Icons.trending_flat_rounded : (sube ? Icons.trending_up_rounded : Icons.trending_down_rounded), size: 15, color: tinta),
        const SizedBox(width: 4),
        Text(
          igual ? 'El último, en tu media' : 'El último, ${sube ? '+' : '−'}${numeroEs(puntos.abs())} sobre tu media',
          style: TextStyle(color: tinta, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ]),
    );
  }
}

/// Tres cifras de un vistazo, del mismo tamaño: racha, dailys y tiempo por pregunta.
class _Cifras extends StatelessWidget {
  const _Cifras();

  @override
  Widget build(BuildContext context) {
    final datos = context.watch<DatosTablero>();
    final progreso = context.watch<ProgressProvider?>()?.progress;
    final act = datos.actividad.dato;
    final ts = datos.serie.dato;
    final racha = act?.currentStreak ?? progreso?.currentStreak;
    final record = act?.longestStreak ?? progreso?.longestStreak;
    final tiempo = (ts?.hasPoints ?? false) ? ts!.avgTime30 : null;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: _Cifra(
            clave: 'racha',
            nombre: 'Racha',
            valor: racha,
            unidad: racha == 1 ? 'día' : 'días',
            detalle: record == null ? null : 'Récord: ${numeroEs(record)}',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Cifra(
            clave: 'dailys',
            nombre: 'Dailys',
            valor: act?.totalDailyDays,
            detalle: 'En total',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Cifra(
            clave: 'tiempo',
            nombre: 'Tiempo',
            valor: tiempo?.round(),
            unidad: 's',
            detalle: 'Por pregunta',
          ),
        ),
      ]),
    );
  }
}

class _Cifra extends StatelessWidget {
  const _Cifra({required this.clave, required this.nombre, required this.valor, this.unidad, this.detalle});

  final String clave;
  final String nombre;
  final num? valor;
  final String? unidad;
  final String? detalle;

  @override
  Widget build(BuildContext context) => SuperficieSeda(
        key: ValueKey('tablero.cifra.$clave'),
        radio: 20,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(nombre, style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5, fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              if (valor == null)
                const Text('—', style: TextStyle(color: kGrisClaroSeda, fontSize: 26, fontWeight: FontWeight.w600))
              else
                CifraTablero(
                  valor: valor!,
                  estilo: const TextStyle(color: kTintaSeda, fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: -0.8),
                ),
              if (unidad != null && valor != null) ...[
                const SizedBox(width: 3),
                Text(unidad!, style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 13)),
              ],
            ]),
          ),
          const Spacer(),
          // En una línea: si no cabe (móviles estrechos), se encoge un poco en vez de cortarse.
          if (detalle != null)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(detalle!, maxLines: 1, softWrap: false, style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 11.5)),
            ),
        ]),
      );
}

/// El nivel, como un medidor: lo que llevas del nivel y lo que falta para el siguiente.
class _TarjetaNivel extends StatelessWidget {
  const _TarjetaNivel();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProgressProvider?>()?.progress;
    if (p == null) return const SizedBox.shrink();
    final rango = rankForLevel(p.level);
    final fraccion = p.xpForNext <= 0 ? 1.0 : (p.xpIntoLevel / p.xpForNext).clamp(0.0, 1.0);
    final falta = (p.xpForNext - p.xpIntoLevel).clamp(0, p.xpForNext);
    return _Tarjeta(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text('Nivel ${p.level}', style: const TextStyle(color: kTintaSeda, fontSize: 15.5, fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(rango.name,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 13)),
          ),
          Text('${numeroEs(p.xpTotal)} XP',
              style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5, fontWeight: FontWeight.w500)),
        ]),
        const SizedBox(height: 12),
        // El medidor: la pista es un tono claro del mismo coral.
        SizedBox(
          height: 8,
          child: DecoratedBox(
            decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(4)),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fraccion),
              duration: duracionTablero(context, 1000),
              curve: kCurvaSeda,
              builder: (context, v, _) => Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: v,
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: kDegradadoCoral, borderRadius: BorderRadius.circular(4)),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          falta == 0 ? 'Nivel completado' : 'Faltan ${numeroEs(falta)} XP para el nivel ${p.level + 1}',
          style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5),
        ),
      ]),
    );
  }
}

/// Los últimos 30 días: una barrita por día y, arriba, cuántos tuvieron actividad.
class _TarjetaActividad extends StatelessWidget {
  const _TarjetaActividad();

  @override
  Widget build(BuildContext context) {
    final datos = context.watch<DatosTablero>();
    final act = datos.actividad.dato;
    final activos = act == null ? null : TiraActividad.ultimos(act.days).where((d) => d.level > 0).length;
    return _Tarjeta(
      titulo: 'Últimos 30 días',
      extremo: activos == null
          ? null
          : Text('${numeroEs(activos)} con actividad',
              style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5, fontWeight: FontWeight.w500)),
      child: _SegunPieza<ActivityHeatmap>(
        pieza: datos.actividad,
        alto: 70,
        reintentar: datos.cargar,
        listo: (a) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TiraActividad(dias: a.days),
          const SizedBox(height: 6),
          const Row(children: [
            Text('Hace 30 días', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 11)),
            Spacer(),
            Text('Hoy', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 11)),
          ]),
          const SizedBox(height: 12),
          const Wrap(spacing: 16, runSpacing: 6, children: [
            MuestraLeyenda(color: kDailyTablero, nombre: 'Daily hecho'),
            MuestraLeyenda(color: kEntrasteTablero, nombre: 'Entraste'),
            MuestraLeyenda(color: kNadaTablero, nombre: 'Sin actividad'),
          ]),
        ]),
      ),
    );
  }
}

// =============================================================================
// La más fallada
// =============================================================================

class _TarjetaFallada extends StatelessWidget {
  const _TarjetaFallada();

  @override
  Widget build(BuildContext context) {
    final datos = context.watch<DatosTablero>();
    final p = datos.fallada;
    if (p.llego && p.dato == null) {
      return const _Tarjeta(child: _Vacio('La semana pasada no hubo bastantes respuestas para elegirla.'));
    }
    final f = p.dato;
    if (f == null) {
      return _Tarjeta(child: p.fallo ? _Fallo(reintentar: datos.cargar) : const _Espera(alto: 110));
    }
    return Pulsable(
      key: const ValueKey('tablero.fallada'),
      escala: 0.98,
      onTap: () => _abrirFallada(context, f),
      child: _Tarjeta(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Como una cifra: qué es, cuánto y de cuántos.
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Fallos', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5, fontWeight: FontWeight.w500)),
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                CifraTablero(
                  valor: f.wrongPercentage,
                  estilo: const TextStyle(color: kTintaSeda, fontSize: 32, fontWeight: FontWeight.w600, letterSpacing: -1),
                ),
                const Text(' %', style: TextStyle(color: kTintaSeda, fontSize: 18, fontWeight: FontWeight.w600)),
              ]),
              Text('de ${numeroEs(f.totalResponses)}', style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 12)),
            ]),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                f.statement,
                maxLines: 4,
                overflow: TextOverflow.fade,
                style: const TextStyle(color: kTintaSeda, fontSize: 14, height: 1.4),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            _TuResultado(f),
            const Spacer(),
            const Text('Ver pregunta', style: TextStyle(color: kAcentoProfundoSeda, fontSize: 13, fontWeight: FontWeight.w600)),
            const Icon(Icons.chevron_right_rounded, size: 20, color: kAcentoProfundoSeda),
          ]),
        ]),
      ),
    );
  }
}

/// Qué hiciste tú con ella: con su icono, no solo con su color.
class _TuResultado extends StatelessWidget {
  const _TuResultado(this.f);

  final MasFallada f;

  @override
  Widget build(BuildContext context) {
    final (texto, icono, color) = switch (f.acertaste) {
      true => ('Tú la acertaste', Icons.check_circle_rounded, kAciertoTablero),
      false => ('Tú la fallaste', Icons.cancel_rounded, kFalloTablero),
      null => ('No la hiciste', Icons.remove_circle_outline_rounded, kTextoSecundarioTablero),
    };
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icono, size: 17, color: color),
      const SizedBox(width: 6),
      Text(texto, style: const TextStyle(color: kTintaSeda, fontSize: 13, fontWeight: FontWeight.w500)),
    ]);
  }
}

void _abrirFallada(BuildContext context, MasFallada f) {
  showAdaptiveModal<void>(
    context: context,
    dialogMaxWidth: 560,
    backgroundColor: kFondoSeda,
    builder: (_) => _Hoja(
      titulo: 'La más fallada de la semana',
      detalle: '${_pct(f.wrongPercentage)} la falló, de ${numeroEs(f.totalResponses)} respuestas',
      child: _PreguntaFallada(f),
    ),
  );
}

/// La pregunta, para volver a intentarla: primero eliges y luego se ve cuál era (y la que marcaste
/// entonces). Como en el Panel de siempre («¿La volverías a acertar hoy?»).
class _PreguntaFallada extends StatefulWidget {
  const _PreguntaFallada(this.f);

  final MasFallada f;

  @override
  State<_PreguntaFallada> createState() => _PreguntaFalladaState();
}

class _PreguntaFalladaState extends State<_PreguntaFallada> {
  int? _elegida;

  void _elegir(int i) {
    if (_elegida != null) return;
    if (i == widget.f.correctIndex) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.mediumImpact();
    }
    setState(() => _elegida = i);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.f;
    final vista = _elegida != null;
    final acierto = vista && _elegida == f.correctIndex;
    final frase = !vista
        ? '¿La acertarías hoy? Elige una.'
        : (acierto ? 'Bien: esta vez, sí.' : 'Esta vez tampoco. La buena está marcada.');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(f.statement, style: const TextStyle(color: kTintaSeda, fontSize: 15, height: 1.45)),
      if (f.hasImage) ...[
        const SizedBox(height: 8),
        const Text('Lleva imagen: la verás al repasarla.', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5)),
      ],
      const SizedBox(height: 12),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        // A la izquierda, como el resto (por defecto lo centra).
        layoutBuilder: (actual, previos) => Stack(alignment: Alignment.centerLeft, children: [...previos, ?actual]),
        child: Text(
          frase,
          key: ValueKey(frase),
          style: TextStyle(color: vista ? kTintaSeda : kAcentoProfundoSeda, fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 10),
      for (final (i, o) in f.options.indexed)
        _Opcion(
          key: ValueKey('tablero.opcion.$i'),
          texto: o,
          letra: String.fromCharCode(65 + i),
          vista: vista,
          correcta: i == f.correctIndex,
          elegida: i == _elegida,
          entonces: i == f.tuRespuesta,
          alTocar: vista ? null : () => _elegir(i),
        ),
      if (vista && f.explanation != null && f.explanation!.trim().isNotEmpty) ...[
        const SizedBox(height: 10),
        const Text('Por qué', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(f.explanation!, style: const TextStyle(color: kTintaSeda, fontSize: 13.5, height: 1.45)),
      ],
    ]);
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion({
    super.key,
    required this.texto,
    required this.letra,
    required this.vista,
    required this.correcta,
    required this.elegida,
    required this.entonces,
    this.alTocar,
  });

  final String texto;
  final String letra;

  /// Ya se ha elegido: se ve cuál era la buena.
  final bool vista;
  final bool correcta;
  final bool elegida;

  /// La que marcaste en su día.
  final bool entonces;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final buena = vista && correcta;
    final mal = vista && elegida && !correcta;
    final borde = buena ? kAciertoTablero : (mal ? kFalloTablero : kLineaSeda);
    final fondo = buena ? kAciertoSuaveTablero : (mal ? kFalloSuaveTablero : kSuperficieSeda);
    final caja = AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: kCurvaSeda,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borde, width: buena || mal ? 1.4 : 1),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(letra, style: const TextStyle(color: kTintaSeda, fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(width: 10),
        Expanded(child: Text(texto, style: const TextStyle(color: kTintaSeda, fontSize: 14, height: 1.35))),
        if (vista && (buena || mal || entonces)) ...[
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            // Con icono, no solo con color.
            if (buena) const Icon(Icons.check_circle_rounded, size: 18, color: kAciertoTablero),
            if (mal) const Icon(Icons.cancel_rounded, size: 18, color: kFalloTablero),
            if (entonces)
              const Text('Entonces', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ],
      ]),
    );
    if (alTocar == null) return caja;
    return Pulsable(escala: 0.98, onTap: alTocar, child: caja);
  }
}

// =============================================================================
// En detalle (lo filtra el periodo)
// =============================================================================

/// Cuánto has respondido y cómo: el total y las horas, la barra partida en aciertos, fallos y
/// blancos (con sus cifras en la leyenda) y, debajo, por dónde has respondido.
class _TarjetaEsfuerzo extends StatelessWidget {
  const _TarjetaEsfuerzo();

  static String _modo(String m) => switch (m) {
        'daily' => 'Daily',
        'simulacro' => 'Simulacros',
        'studio' || 'deck' || 'decks' => 'Mazos',
        _ => m.isEmpty ? m : '${m[0].toUpperCase()}${m.substring(1)}',
      };

  @override
  Widget build(BuildContext context) {
    final datos = context.watch<DatosTablero>();
    return _Tarjeta(
      titulo: 'Tu esfuerzo',
      detalle: 'Preguntas respondidas en todos los modos',
      child: _SegunPieza<EffortResponse>(
        pieza: datos.esfuerzo,
        alto: 210,
        reintentar: datos.cargar,
        listo: (e) {
          final t = e.totals;
          if (t.questions <= 0) return const _Vacio('Sin preguntas en este periodo.');
          String parte(int n) => _pct(t.questions == 0 ? null : n * 100 / t.questions);
          final modos = [...e.byMode.where((m) => m.questions > 0)]..sort((a, b) => b.questions.compareTo(a.questions));
          final maximo = modos.isEmpty ? 1 : modos.first.questions;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CifraTablero(
                    key: const ValueKey('tablero.preguntas'),
                    valor: t.questions,
                    estilo: const TextStyle(color: kTintaSeda, fontSize: 30, fontWeight: FontWeight.w600, letterSpacing: -1),
                  ),
                  const Text('preguntas', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(_horas(t.timeSpentSeconds),
                    style: const TextStyle(color: kTintaSeda, fontSize: 18, fontWeight: FontWeight.w600)),
                const Text('de estudio', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5)),
              ]),
            ]),
            const SizedBox(height: 16),
            BarraReparto(partes: [
              ParteReparto(t.correct, kAciertoTablero),
              ParteReparto(t.wrong, kFalloTablero),
              ParteReparto(t.blank, kBlancoTablero),
            ]),
            const SizedBox(height: 12),
            LeyendaReparto(partes: [
              (color: kAciertoTablero, nombre: 'Aciertos', cifra: parte(t.correct)),
              (color: kFalloTablero, nombre: 'Fallos', cifra: parte(t.wrong)),
              (color: kBlancoTablero, nombre: 'En blanco', cifra: parte(t.blank)),
            ]),
            if (modos.length > 1) ...[
              const SizedBox(height: 16),
              const Divider(height: 1, thickness: 0.8, color: kLineaSeda),
              const SizedBox(height: 10),
              const Text('Por modo', style: TextStyle(color: kTextoSecundarioTablero, fontSize: 12.5, fontWeight: FontWeight.w500)),
              for (final (i, m) in modos.indexed)
                FilaMedidor(
                  orden: i,
                  nombre: _modo(m.mode),
                  fraccion: m.questions / maximo,
                  cifra: numeroEs(m.questions),
                  color: kVolumenTablero,
                  pista: kVolumenSuaveTablero,
                ),
            ],
          ]);
        },
      ),
    );
  }
}

/// El acierto por asignatura, de más a menos. Se ven seis y, si hay más, «Ver todas». Cada una se
/// toca para ver sus temas.
class _TarjetaAsignaturas extends StatefulWidget {
  const _TarjetaAsignaturas();

  @override
  State<_TarjetaAsignaturas> createState() => _TarjetaAsignaturasState();
}

class _TarjetaAsignaturasState extends State<_TarjetaAsignaturas> {
  static const int _corte = 6;
  bool _todas = false;

  @override
  Widget build(BuildContext context) {
    final datos = context.watch<DatosTablero>();
    return _Tarjeta(
      titulo: 'Por asignatura',
      detalle: 'Acierto sobre las que respondiste',
      child: _SegunPieza<SubjectHeatmapResponse>(
        pieza: datos.asignaturas,
        alto: 300,
        reintentar: datos.cargar,
        listo: (r) {
          final lista = [...r.subjects.where((s) => s.total > 0)]
            ..sort((a, b) => (b.accuracy ?? -1).compareTo(a.accuracy ?? -1));
          if (lista.isEmpty) return const _Vacio('Sin respuestas en este periodo.');
          final vistas = _todas ? lista : lista.take(_corte).toList();
          return AnimatedSize(
            duration: duracionTablero(context, 380),
            curve: kCurvaSeda,
            alignment: Alignment.topCenter,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, s) in vistas.indexed)
                FilaMedidor(
                  key: ValueKey('tablero.asignatura.${s.subjectId}'),
                  orden: i,
                  nombre: s.name,
                  detalle: '${numeroEs(s.total)} ${s.total == 1 ? 'pregunta' : 'preguntas'}',
                  fraccion: (s.accuracy ?? 0) / 100,
                  cifra: _pct(s.accuracy),
                  color: kAciertoTablero,
                  pista: kAciertoSuaveTablero,
                  alTocar: () => _abrirTemas(context, s, datos.ventana),
                ),
              if (lista.length > _corte)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const ValueKey('tablero.asignaturas.todas'),
                    onPressed: () => setState(() => _todas = !_todas),
                    style: TextButton.styleFrom(foregroundColor: kAcentoProfundoSeda, padding: EdgeInsets.zero),
                    child: Text(_todas ? 'Ver menos' : 'Ver las ${lista.length}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
            ]),
          );
        },
      ),
    );
  }
}

void _abrirTemas(BuildContext context, SubjectHeatmapCell s, AnalyticsWindow ventana) {
  final api = context.read<ApiService>();
  showAdaptiveModal<void>(
    context: context,
    dialogMaxWidth: 560,
    backgroundColor: kFondoSeda,
    builder: (_) => _Hoja(
      titulo: s.name,
      detalle: '${_pct(s.accuracy)} de acierto · ${SelectorVentana.nombre(ventana).toLowerCase()}',
      child: _TemasDe(api: api, asignatura: s.subjectId, ventana: ventana),
    ),
  );
}

/// Los temas de una asignatura, cada uno con su acierto.
class _TemasDe extends StatefulWidget {
  const _TemasDe({required this.api, required this.asignatura, required this.ventana});

  final ApiService api;
  final int asignatura;
  final AnalyticsWindow ventana;

  @override
  State<_TemasDe> createState() => _TemasDeState();
}

class _TemasDeState extends State<_TemasDe> {
  final PiezaTablero<TopicHeatmapResponse> _temas = PiezaTablero();

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _temas
        ..cargando = true
        ..fallo = false;
    });
    try {
      final r = await widget.api.getTopicHeatmap(widget.asignatura, widget.ventana, AnalyticsMode.all);
      _temas
        ..dato = r
        ..llego = true;
    } catch (_) {
      _temas.fallo = true;
    }
    if (mounted) setState(() => _temas.cargando = false);
  }

  @override
  Widget build(BuildContext context) => _SegunPieza<TopicHeatmapResponse>(
        pieza: _temas,
        alto: 220,
        reintentar: _cargar,
        listo: (r) {
          final lista = [...r.topics.where((t) => t.total > 0)]..sort((a, b) => (b.accuracy ?? -1).compareTo(a.accuracy ?? -1));
          if (lista.isEmpty) return const _Vacio('Sin respuestas por temas en este periodo.');
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, t) in lista.indexed)
              FilaMedidor(
                orden: i,
                nombre: t.name,
                detalle: '${numeroEs(t.total)} ${t.total == 1 ? 'pregunta' : 'preguntas'}',
                fraccion: (t.accuracy ?? 0) / 100,
                cifra: _pct(t.accuracy),
                color: kAciertoTablero,
                pista: kAciertoSuaveTablero,
              ),
          ]);
        },
      );
}

/// Los temas que más se te resisten en el periodo, del peor al menos malo.
class _TarjetaDebiles extends StatelessWidget {
  const _TarjetaDebiles();

  @override
  Widget build(BuildContext context) {
    final datos = context.watch<DatosTablero>();
    return _Tarjeta(
      titulo: 'Puntos débiles',
      detalle: 'Temas con más fallos y blancos',
      child: _SegunPieza<WeakPointsResponse>(
        pieza: datos.debiles,
        alto: 220,
        reintentar: datos.cargar,
        listo: (r) {
          final temas = [...r.forWindow(datos.ventana)]..sort((a, b) => (b.failRate ?? 0).compareTo(a.failRate ?? 0));
          if (temas.isEmpty) return const _Vacio('Nada flojo en este periodo. Sigue así.');
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, t) in temas.take(5).indexed)
              FilaMedidor(
                key: ValueKey('tablero.debil.${t.topicId}'),
                orden: i,
                delante: _Puesto(i + 1),
                nombre: t.name,
                detalle: t.subjectName,
                fraccion: (t.failRate ?? 0) / 100,
                cifra: _pct(t.failRate),
                color: kFalloTablero,
                pista: kFalloSuaveTablero,
              ),
          ]);
        },
      ),
    );
  }
}

class _Puesto extends StatelessWidget {
  const _Puesto(this.n);

  final int n;

  @override
  Widget build(BuildContext context) => Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: kFalloSuaveTablero, shape: BoxShape.circle),
        child: Text('$n', style: const TextStyle(color: kTintaSeda, fontSize: 12.5, fontWeight: FontWeight.w600)),
      );
}

// =============================================================================
// Hojas
// =============================================================================

class _Hoja extends StatelessWidget {
  const _Hoja({required this.titulo, required this.child, this.detalle});

  final String titulo;
  final String? detalle;
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(width: 36, height: 4, decoration: BoxDecoration(color: kLineaSeda, borderRadius: BorderRadius.circular(2))),
              ),
              const SizedBox(height: 16),
              Text(titulo, style: const TextStyle(color: kTintaSeda, fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -0.3)),
              if (detalle != null) ...[
                const SizedBox(height: 3),
                Text(detalle!, style: const TextStyle(color: kTextoSecundarioTablero, fontSize: 13)),
              ],
              const SizedBox(height: 14),
              child,
            ]),
          ),
        ),
      );
}
