import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Medición de las transiciones de la D, apagada salvo que se compile con
/// `--dart-define=SEDA_MEDIR=true`. Con ella, cada apertura y cierre de una herramienta deja en el
/// registro (logcat, etiqueta `flutter`) una línea con lo que costó cada fotograma:
///
///     SEDA_MEDIR abrir: 74 fotogramas · 1.º 12,1+4,3 ms · peor build 9,8 ms · peor raster 6,2 ms · >8,3 ms: 2 · >16,7 ms: 0
///
/// «1.º» es el primer fotograma (build + raster): el que decide si el toque se nota al instante.
const bool medirSeda = bool.fromEnvironment('SEDA_MEDIR');

class MedidorSeda {
  MedidorSeda(this.nombre);

  final String nombre;
  final List<FrameTiming> _tiempos = [];
  bool _activo = false;

  void empezar() {
    if (!medirSeda || _activo) return;
    _activo = true;
    _tiempos.clear();
    SchedulerBinding.instance.addTimingsCallback(_alRecibir);
  }

  void _alRecibir(List<FrameTiming> t) => _tiempos.addAll(t);

  /// Cierra la medición. Los tiempos del motor llegan con algo de retraso: se espera un poco antes
  /// de contar.
  void terminar() {
    if (!_activo) return;
    _activo = false;
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      SchedulerBinding.instance.removeTimingsCallback(_alRecibir);
      if (_tiempos.isEmpty) return;
      double ms(Duration d) => d.inMicroseconds / 1000;
      final builds = _tiempos.map((t) => ms(t.buildDuration)).toList();
      final rasters = _tiempos.map((t) => ms(t.rasterDuration)).toList();
      final peor = [for (var i = 0; i < _tiempos.length; i++) builds[i] > rasters[i] ? builds[i] : rasters[i]];
      String f(double x) => x.toStringAsFixed(1);
      final peorBuild = builds.reduce((a, b) => a > b ? a : b);
      final peorRaster = rasters.reduce((a, b) => a > b ? a : b);
      debugPrint('SEDA_MEDIR $nombre: ${_tiempos.length} fotogramas'
          ' · 1.º ${f(builds.first)}+${f(rasters.first)} ms'
          ' · peor build ${f(peorBuild)} ms (n.º ${builds.indexOf(peorBuild) + 1})'
          ' · peor raster ${f(peorRaster)} ms (n.º ${rasters.indexOf(peorRaster) + 1})'
          ' · >8,3 ms: ${peor.where((x) => x > 8.4).length}'
          ' · >16,7 ms: ${peor.where((x) => x > 16.7).length}'
          ' · builds ${builds.take(6).map(f).join('/')}…');
      _tiempos.clear();
    });
  }
}
