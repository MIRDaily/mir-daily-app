import 'dart:math' as math;

import 'motor3d.dart';

/// Contorno cerrado en el plano XZ con sus normales hacia fuera, para
/// extruirlo en vertical.
class Perimetro {
  Perimetro(this.xz, this.nxz);

  final List<double> xz;
  final List<double> nxz;

  int get n => xz.length ~/ 2;

  factory Perimetro.circulo(double r, int segmentos) {
    final xz = <double>[], n = <double>[];
    for (var i = 0; i < segmentos; i++) {
      final a = 2 * math.pi * i / segmentos;
      final c = math.cos(a), s = math.sin(a);
      xz
        ..add(r * c)
        ..add(r * s);
      n
        ..add(c)
        ..add(s);
    }
    return Perimetro(xz, n);
  }

  /// Rectángulo de semilados [hw] × [hd] con esquinas de radio [r].
  factory Perimetro.rectRedondeado(double hw, double hd, double r, {int segEsquina = 6}) {
    final rr = math.min(r, math.min(hw, hd) * 0.999);
    final centros = [
      [hw - rr, hd - rr],
      [-(hw - rr), hd - rr],
      [-(hw - rr), -(hd - rr)],
      [hw - rr, -(hd - rr)],
    ];
    final xz = <double>[], n = <double>[];
    for (var e = 0; e < 4; e++) {
      for (var i = 0; i <= segEsquina; i++) {
        final a = (e + i / segEsquina) * math.pi / 2;
        final c = math.cos(a), s = math.sin(a);
        xz
          ..add(centros[e][0] + rr * c)
          ..add(centros[e][1] + rr * s);
        n
          ..add(c)
          ..add(s);
      }
    }
    return Perimetro(xz, n);
  }

  /// Los puntos desplazados [d] hacia fuera (negativo: hacia dentro).
  List<double> desplazado(double d, {double cx = 0, double cz = 0}) => [
        for (var i = 0; i < n; i++) ...[
          cx + xz[i * 2] + nxz[i * 2] * d,
          cz + xz[i * 2 + 1] + nxz[i * 2 + 1] * d,
        ],
      ];
}

/// Materiales de una extrusión, por tipo de cara.
abstract final class CaraExtrusion {
  static const int lado = 0;
  static const int bisel = 1;
  static const int tapa = 2;
  static const int base = 3;
}

/// Sube [per] de [y0] a [y1]. Con [bisel], el canto de arriba se achaflana
/// a 45° (lo que le da el filo de luz a una pieza mecanizada).
///
/// Los lados llevan normales por esquina, así que las curvas se ven lisas y
/// solo marcan contorno la tapa, la base y el bisel.
Malla extruir(
  Perimetro per,
  double y0,
  double y1, {
  double cx = 0,
  double cz = 0,
  double bisel = 0,
}) {
  final b = ConstructorMalla();
  final n = per.n;
  final yMedio = bisel > 0 ? y1 - bisel : y1;

  final abajo = <int>[], medio = <int>[], arriba = <int>[];
  for (var i = 0; i < n; i++) {
    final x = cx + per.xz[i * 2], z = cz + per.xz[i * 2 + 1];
    abajo.add(b.vertice(x, y0, z));
    medio.add(b.vertice(x, yMedio, z));
  }
  if (bisel > 0) {
    for (var i = 0; i < n; i++) {
      arriba.add(b.vertice(
        cx + per.xz[i * 2] - per.nxz[i * 2] * bisel,
        y1,
        cz + per.xz[i * 2 + 1] - per.nxz[i * 2 + 1] * bisel,
      ));
    }
  } else {
    arriba.addAll(medio);
  }

  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n;
    final ax = per.nxz[i * 2], az = per.nxz[i * 2 + 1];
    final bx = per.nxz[j * 2], bz = per.nxz[j * 2 + 1];
    b.cara(
      [abajo[i], abajo[j], medio[j], medio[i]],
      mat: CaraExtrusion.lado,
      k: i,
      normales: [ax, 0, az, bx, 0, bz, bx, 0, bz, ax, 0, az],
    );
    if (bisel > 0) {
      const h = 0.70710678;
      b.cara(
        [medio[i], medio[j], arriba[j], arriba[i]],
        mat: CaraExtrusion.bisel,
        k: i,
        normales: [
          ax * h, h, az * h, bx * h, h, bz * h, //
          bx * h, h, bz * h, ax * h, h, az * h,
        ],
      );
    }
  }
  b.cara(arriba, mat: CaraExtrusion.tapa);
  b.cara(abajo.reversed.toList(), mat: CaraExtrusion.base);
  return b.construir();
}

/// Cilindro vertical centrado en ([cx], [cz]).
Malla cilindro(double r, double y0, double y1,
        {double cx = 0, double cz = 0, int segmentos = 40, double bisel = 0}) =>
    extruir(Perimetro.circulo(r, segmentos), y0, y1, cx: cx, cz: cz, bisel: bisel);

/// Caja de esquinas redondeadas (en planta) centrada en ([cx], [cz]).
Malla caja(double hw, double hd, double y0, double y1,
        {double cx = 0, double cz = 0, double radio = 0.04, int seg = 3, double bisel = 0}) =>
    extruir(Perimetro.rectRedondeado(hw, hd, radio, segEsquina: seg), y0, y1,
        cx: cx, cz: cz, bisel: bisel);
