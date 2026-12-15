import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'motor3d.dart';

/// El acabado del tocadiscos: el estilo pegatina del kit sticker (volumen con
/// luz en bandas, borde de tinta y sombra dura). Se eligió entre tres el
/// 26/11/2026; los otros dos (realista y seda) se quitaron.
class Aspecto {
  const Aspecto._();

  static const Aspecto pegatina = Aspecto._();

  Sombreador get sombreador => const SombreadorPegatina();
  Contorno get contorno => const Contorno(_tinta, 2.4);

  // ---- Materiales de la escena ----
  Mat get plinto => const Mat(Color(0xFFFFF1EC));
  Mat get plintoTapa => const Mat(Colors.white);
  Mat get plato => const Mat(_coral);
  Mat get platoTapa => const Mat(Color(0xFFF2B9AC));
  Mat get vinilo => const Mat(_tinta, brillo: 1);
  Mat get metal => const Mat(Colors.white, brillo: 1);
  Mat get contrapeso => const Mat(_oro);
  Mat get portacapsulas => const Mat(_coralFuerte);
  Mat get capsula => const Mat(_tinta);
  Mat get boton => const Mat(Colors.white);
  Mat get botonAcento => const Mat(_oro);
  Mat get piloto => const Mat(_coralFuerte);
  Color get pilotoLuz => const Color(0xFFFF7A5C);

  /// Dos tonos que se alternan para dibujar los surcos.
  (Color, Color) get surcos => (_tinta, const Color(0xFF3A5068));

  // ---- La pantalla ----
  Color get fondo => _papel;
  Color get texto => _tinta;
  Color get textoSuave => const Color(0xFF7D8A96);
  Color get acento => _coral;
}

const _tinta = Color(0xFF2C3E50);
const _coral = Color(0xFFE8A598);
const _coralFuerte = Color(0xFFC45B4B);
const _papel = Color(0xFFFAF7F4);
const _oro = Color(0xFFF6D87A);

/// Luz principal, por encima y a la izquierda del que mira.
const double _lx = -0.42, _ly = 0.86, _lz = 0.30;

/// Dibujo animado: tres bandas planas de luz y un brillo blanco recortado.
class SombreadorPegatina extends Sombreador {
  const SombreadorPegatina();

  @override
  int color(Mat m, double nx, double ny, double nz, double vx, double vy, double vz, int k) {
    if (m.emision > 0) return argbDe(m.color);
    final d = nx * _lx + ny * _ly + nz * _lz;
    final banda = d > 0.6 ? 1.0 : (d > 0.18 ? 0.9 : 0.78);
    var c = escalar(m.color, banda);
    // La sombra tira hacia la tinta, no hacia el gris: así se pintan las
    // pegatinas.
    if (banda < 1) c = mezclar(c, 0xFF2C3E50, (1 - banda) * 0.55);
    if (m.rayas > 0 && k.isOdd) c = mezclar(c, 0xFF000000, m.rayas);
    if (m.brillo > 0) {
      var hx = _lx + vx, hy = _ly + vy, hz = _lz + vz;
      final hl = math.sqrt(hx * hx + hy * hy + hz * hz);
      hx /= hl;
      hy /= hl;
      hz /= hl;
      if (nx * hx + ny * hy + nz * hz > 0.985) c = mezclar(c, 0xFFFFFFFF, 0.7 * m.brillo.clamp(0, 1));
    }
    return c;
  }
}
