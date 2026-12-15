/* ════════════════════════════════════════════════════════════════════════
   Motor 3D mínimo para el tocadiscos de Perfil > Música.

   Por qué propio y no una librería: la escena son una docena de piezas
   convexas (~1.000 triángulos) vistas siempre desde arriba. Con eso basta el
   algoritmo del pintor (cada pieza convexa con sus caras traseras quitadas,
   las piezas de atrás a delante) y `Canvas.drawVertices`, que va a la GPU.
   No hay modelos que descargar ni shaders que compilar, y la app no carga
   nada de esto hasta que se abre la pantalla.

   Lo plano que va encima de una superficie (los surcos, la etiqueta, la
   placa de la marca) se pinta en 2D con la matriz de perspectiva del plano
   (`Canvas.transform`): sale exacto y cuesta una llamada.

   Convenciones: Y hacia arriba, el frente del tocadiscos mira a +Z y las
   matrices van por columnas, como `Matrix4` de Flutter.
═══════════════════════════════════════════════════════════════════════════ */
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Matriz 4x4 por columnas: el elemento (fila r, columna c) está en `m[c*4+r]`.
class M4 {
  M4._(this.m);

  final Float64List m;

  factory M4.identidad() {
    final m = Float64List(16);
    m[0] = m[5] = m[10] = m[15] = 1;
    return M4._(m);
  }

  factory M4.traslacion(double x, double y, double z) {
    final r = M4.identidad();
    r.m[12] = x;
    r.m[13] = y;
    r.m[14] = z;
    return r;
  }

  factory M4.rotX(double a) {
    final c = math.cos(a), s = math.sin(a);
    final r = M4.identidad();
    r.m[5] = c;
    r.m[6] = s;
    r.m[9] = -s;
    r.m[10] = c;
    return r;
  }

  /// Gira +Z hacia +X con [a] positivo.
  factory M4.rotY(double a) {
    final c = math.cos(a), s = math.sin(a);
    final r = M4.identidad();
    r.m[0] = c;
    r.m[2] = -s;
    r.m[8] = s;
    r.m[10] = c;
    return r;
  }

  factory M4.rotZ(double a) {
    final c = math.cos(a), s = math.sin(a);
    final r = M4.identidad();
    r.m[0] = c;
    r.m[1] = s;
    r.m[4] = -s;
    r.m[5] = c;
    return r;
  }

  factory M4.escala(double x, [double? y, double? z]) {
    final r = M4.identidad();
    r.m[0] = x;
    r.m[5] = y ?? x;
    r.m[10] = z ?? x;
    return r;
  }

  /// Plano horizontal a la altura [y] con origen en ([ox], [oz]): lo que se
  /// pinte en 2D en (u, v) cae en el mundo en (ox + u, y, oz + v). Visto desde
  /// arriba y desde delante no sale en espejo: u va a la derecha y v hacia el
  /// que mira.
  factory M4.planoHorizontal(double ox, double y, double oz) {
    final m = Float64List(16);
    m[0] = 1; // u -> x
    m[6] = 1; // v -> z
    m[9] = 1; // w -> y (para que la matriz tenga inversa)
    m[12] = ox;
    m[13] = y;
    m[14] = oz;
    m[15] = 1;
    return M4._(m);
  }

  M4 operator *(M4 o) {
    final a = m, b = o.m, r = Float64List(16);
    for (var c = 0; c < 4; c++) {
      final b0 = b[c * 4], b1 = b[c * 4 + 1], b2 = b[c * 4 + 2], b3 = b[c * 4 + 3];
      for (var f = 0; f < 4; f++) {
        r[c * 4 + f] = a[f] * b0 + a[4 + f] * b1 + a[8 + f] * b2 + a[12 + f] * b3;
      }
    }
    return M4._(r);
  }
}

/// Cámara en órbita alrededor de un punto, siempre por encima de la mesa.
class Camara {
  Camara({
    this.azimut = -0.38,
    this.elevacion = 0.66,
    this.distancia = 11,
    this.ox = 0,
    this.oy = 0.35,
    this.oz = 0.1,
  });

  double azimut;
  double elevacion;
  double distancia;
  double ox, oy, oz;

  double ex = 0, ey = 0, ez = 0;
  M4 vista = M4.identidad();

  /// Píxeles por unidad del mundo a [distancia], y centro de la imagen.
  double focal = 1, cx = 0, cy = 0;

  /// Mundo → pantalla como matriz de `Canvas.transform` (con la división de
  /// perspectiva en la cuarta fila).
  M4 pantalla = M4.identidad();

  /// Prepara las matrices para un lienzo de [s]. [ancho] y [alto] son lo que
  /// tiene que caber de la escena, en unidades del mundo.
  void preparar(Size s, {double ancho = 5.9, double alto = 4.9, double bajar = 0.03}) {
    final ce = math.cos(elevacion);
    ex = ox + distancia * ce * math.sin(azimut);
    ey = oy + distancia * math.sin(elevacion);
    ez = oz + distancia * ce * math.cos(azimut);

    // Base de la vista: f hacia el objetivo, r a la derecha, u arriba.
    var fx = ox - ex, fy = oy - ey, fz = oz - ez;
    final fl = math.sqrt(fx * fx + fy * fy + fz * fz);
    fx /= fl;
    fy /= fl;
    fz /= fl;
    // r = f × (0,1,0)
    var rx = -fz, rz = fx;
    const ry = 0.0;
    final rl = math.sqrt(rx * rx + rz * rz);
    rx /= rl;
    rz /= rl;
    // u = r × f
    final ux = ry * fz - rz * fy;
    final uy = rz * fx - rx * fz;
    final uz = rx * fy - ry * fx;

    final v = Float64List(16);
    v[0] = rx;
    v[4] = ry;
    v[8] = rz;
    v[12] = -(rx * ex + ry * ey + rz * ez);
    v[1] = ux;
    v[5] = uy;
    v[9] = uz;
    v[13] = -(ux * ex + uy * ey + uz * ez);
    v[2] = -fx;
    v[6] = -fy;
    v[10] = -fz;
    v[14] = fx * ex + fy * ey + fz * ez;
    v[15] = 1;
    vista = M4._(v);

    focal = math.min(s.width / ancho, s.height / alto) * distancia;
    cx = s.width / 2;
    cy = s.height * (0.5 + bajar);

    // x' = focal·x − cx·z, y' = −focal·y − cy·z, w = −z. La z de salida es
    // una constante pequeña: no se usa para nada y así ningún motor de
    // pintado recorta por profundidad.
    final p = Float64List(16);
    p[0] = focal;
    p[8] = -cx;
    p[5] = -focal;
    p[9] = -cy;
    p[14] = 0.5;
    p[11] = -1;
    pantalla = M4._(p) * vista;
  }

  /// Proyecta un punto del mundo. Devuelve la profundidad (positiva delante).
  double proyectar(double x, double y, double z, List<double> salida) {
    final v = vista.m;
    final vx = v[0] * x + v[4] * y + v[8] * z + v[12];
    final vy = v[1] * x + v[5] * y + v[9] * z + v[13];
    final vz = v[2] * x + v[6] * y + v[10] * z + v[14];
    final d = math.max(-vz, 0.01);
    salida[0] = cx + focal * vx / d;
    salida[1] = cy - focal * vy / d;
    return d;
  }

  /// Profundidad de un punto del mundo (para ordenar piezas).
  double profundidad(double x, double y, double z) {
    final v = vista.m;
    return -(v[2] * x + v[6] * y + v[10] * z + v[14]);
  }
}

/// Cómo refleja la luz una superficie.
class Mat {
  const Mat(
    this.color, {
    this.brillo = 0,
    this.dureza = 24,
    this.rayas = 0,
    this.emision = 0,
  });

  final Color color;

  /// Intensidad del reflejo especular (0 = mate).
  final double brillo;

  /// Lo concentrado del reflejo: más alto, más pequeño y nítido.
  final double dureza;

  /// Oscurece una de cada dos caras laterales (los puntos estroboscópicos del
  /// canto de un plato). 0 = sin rayas.
  final double rayas;

  /// Luz propia: no la oscurece la sombra (un piloto encendido).
  final double emision;
}

/// Calcula el color de una cara a partir de su normal. Cada estilo tiene el
/// suyo: bandas planas de dibujo animado, metal con reflejos o mate suave.
abstract class Sombreador {
  const Sombreador();

  /// [nx..nz]: normal en el mundo, unitaria. [vx..vz]: hacia el ojo, unitaria.
  /// [k]: índice de la cara en su anillo (para [Mat.rayas]).
  int color(Mat m, double nx, double ny, double nz, double vx, double vy, double vz, int k);
}

/// Una cara plana y convexa. Las normales por esquina, si las hay, la pintan
/// con degradado (superficies curvas); si no, de un color.
class Cara {
  Cara(this.v, this.mat, this.k, this.normales);

  Int32List v;
  final int mat;
  final int k;
  Float64List? normales;
  double nx = 0, ny = 0, nz = 0;
}

class Arista {
  const Arista(this.a, this.b, this.c1, this.c2, this.pliegue);

  final int a, b;

  /// Las dos caras que la comparten (`c2 == -1` si es un borde suelto).
  final int c1, c2;

  /// Si es un canto vivo (las caras forman ángulo): se dibuja cuando se ve,
  /// no solo cuando es silueta.
  final bool pliegue;
}

class Malla {
  Malla._(this.p, this.caras, this.aristas, this.cx, this.cy, this.cz);

  /// x, y, z de cada vértice.
  final Float64List p;
  final List<Cara> caras;
  final List<Arista> aristas;

  /// Centro de la caja que la envuelve (para ordenar).
  final double cx, cy, cz;

  int get nv => p.length ~/ 3;
}

/// Va juntando vértices y caras, y al final orienta las caras hacia fuera y
/// saca las aristas.
class ConstructorMalla {
  final List<double> _p = [];
  final List<Cara> _caras = [];

  int vertice(double x, double y, double z) {
    _p
      ..add(x)
      ..add(y)
      ..add(z);
    return _p.length ~/ 3 - 1;
  }

  void cara(List<int> v, {int mat = 0, int k = 0, List<double>? normales}) {
    _caras.add(Cara(
      Int32List.fromList(v),
      mat,
      k,
      normales == null ? null : Float64List.fromList(normales),
    ));
  }

  /// [umbralPliegue]: coseno del ángulo a partir del cual una arista es canto.
  Malla construir({double umbralPliegue = 0.82}) {
    final p = Float64List.fromList(_p);
    final n = p.length ~/ 3;

    var minX = double.infinity, minY = double.infinity, minZ = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity, maxZ = -double.infinity;
    var sx = 0.0, sy = 0.0, sz = 0.0;
    for (var i = 0; i < n; i++) {
      final x = p[i * 3], y = p[i * 3 + 1], z = p[i * 3 + 2];
      sx += x;
      sy += y;
      sz += z;
      minX = math.min(minX, x);
      minY = math.min(minY, y);
      minZ = math.min(minZ, z);
      maxX = math.max(maxX, x);
      maxY = math.max(maxY, y);
      maxZ = math.max(maxZ, z);
    }
    // Centro de la caja, no la media de vértices: los anillos densos de las
    // esquinas desplazarían la media y alguna cara saldría al revés.
    final ccx = (minX + maxX) / 2, ccy = (minY + maxY) / 2, ccz = (minZ + maxZ) / 2;
    assert(sx.isFinite && sy.isFinite && sz.isFinite);

    for (final c in _caras) {
      _normalNewell(p, c);
      // Todas las piezas son convexas: la normal tiene que alejarse del centro.
      var fx = 0.0, fy = 0.0, fz = 0.0;
      for (final i in c.v) {
        fx += p[i * 3];
        fy += p[i * 3 + 1];
        fz += p[i * 3 + 2];
      }
      final k = c.v.length;
      fx = fx / k - ccx;
      fy = fy / k - ccy;
      fz = fz / k - ccz;
      if (c.nx * fx + c.ny * fy + c.nz * fz < 0) {
        c.v = Int32List.fromList(c.v.reversed.toList());
        final nn = c.normales;
        if (nn != null) {
          final r = Float64List(nn.length);
          for (var i = 0; i < k; i++) {
            final j = k - 1 - i;
            r[i * 3] = nn[j * 3];
            r[i * 3 + 1] = nn[j * 3 + 1];
            r[i * 3 + 2] = nn[j * 3 + 2];
          }
          c.normales = r;
        }
        c.nx = -c.nx;
        c.ny = -c.ny;
        c.nz = -c.nz;
      }
    }

    // Aristas: cada par de vértices consecutivos de una cara.
    final porArista = <int, List<int>>{};
    for (var ci = 0; ci < _caras.length; ci++) {
      final v = _caras[ci].v;
      for (var i = 0; i < v.length; i++) {
        final a = v[i], b = v[(i + 1) % v.length];
        final clave = a < b ? a * 1048576 + b : b * 1048576 + a;
        (porArista[clave] ??= []).add(ci);
      }
    }
    final aristas = <Arista>[];
    porArista.forEach((clave, cs) {
      final a = clave ~/ 1048576, b = clave % 1048576;
      if (cs.length >= 2) {
        final c1 = _caras[cs[0]], c2 = _caras[cs[1]];
        final d = c1.nx * c2.nx + c1.ny * c2.ny + c1.nz * c2.nz;
        aristas.add(Arista(a, b, cs[0], cs[1], d < umbralPliegue));
      } else {
        aristas.add(Arista(a, b, cs[0], -1, true));
      }
    });

    return Malla._(p, List.unmodifiable(_caras), aristas, ccx, ccy, ccz);
  }

  static void _normalNewell(Float64List p, Cara c) {
    var nx = 0.0, ny = 0.0, nz = 0.0;
    final v = c.v;
    for (var i = 0; i < v.length; i++) {
      final a = v[i] * 3, b = v[(i + 1) % v.length] * 3;
      nx += (p[a + 1] - p[b + 1]) * (p[a + 2] + p[b + 2]);
      ny += (p[a + 2] - p[b + 2]) * (p[a] + p[b]);
      nz += (p[a] - p[b]) * (p[a + 1] + p[b + 1]);
    }
    final l = math.sqrt(nx * nx + ny * ny + nz * nz);
    if (l > 0) {
      c.nx = nx / l;
      c.ny = ny / l;
      c.nz = nz / l;
    }
  }
}

/// Una malla colocada en la escena, con un material por tipo de cara.
class Pieza {
  Pieza(this.malla, this.mats, {M4? local}) : local = local ?? M4.identidad();

  final Malla malla;

  /// Indexado por [Cara.mat]; si falta, el primero.
  final List<Mat> mats;
  M4 local;
}

/// Trazo de los cantos y siluetas (el borde de tinta del estilo pegatina).
class Contorno {
  const Contorno(this.color, this.grosor, {this.soloSilueta = false});

  final Color color;
  final double grosor;

  /// Solo el perfil exterior, sin los cantos interiores.
  final bool soloSilueta;
}

/// Proyecta y pinta piezas. Reutiliza sus búferes de un fotograma a otro.
class Proyector {
  Float64List _sx = Float64List(0), _sy = Float64List(0);
  Float64List _wx = Float64List(0), _wy = Float64List(0), _wz = Float64List(0);
  Uint8List _frente = Uint8List(0);
  Float32List _pos = Float32List(0);
  Int32List _col = Int32List(0);
  final Paint _pintura = Paint();
  final Paint _trazo = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// Profundidad del centro de [pz] colocada con [mundo]: para ordenar.
  static double profundidad(Pieza pz, M4 mundo, Camara cam) {
    final m = (mundo * pz.local).m, ma = pz.malla;
    final x = m[0] * ma.cx + m[4] * ma.cy + m[8] * ma.cz + m[12];
    final y = m[1] * ma.cx + m[5] * ma.cy + m[9] * ma.cz + m[13];
    final z = m[2] * ma.cx + m[6] * ma.cy + m[10] * ma.cz + m[14];
    return cam.profundidad(x, y, z);
  }

  /// Pinta [pz] colocada con [mundo]. [alfa] la desvanece entera.
  void dibujar(
    Canvas canvas,
    Pieza pz,
    M4 mundo,
    Camara cam,
    Sombreador sombreador, {
    Contorno? contorno,
    double alfa = 1,
  }) {
    final malla = pz.malla;
    final m = (mundo * pz.local).m;
    final v = cam.vista.m;
    final n = malla.nv;
    final p = malla.p;
    _asegurar(n, malla.caras.length);

    final focal = cam.focal, ccx = cam.cx, ccy = cam.cy;
    for (var i = 0; i < n; i++) {
      final x = p[i * 3], y = p[i * 3 + 1], z = p[i * 3 + 2];
      final wx = m[0] * x + m[4] * y + m[8] * z + m[12];
      final wy = m[1] * x + m[5] * y + m[9] * z + m[13];
      final wz = m[2] * x + m[6] * y + m[10] * z + m[14];
      _wx[i] = wx;
      _wy[i] = wy;
      _wz[i] = wz;
      final vx = v[0] * wx + v[4] * wy + v[8] * wz + v[12];
      final vy = v[1] * wx + v[5] * wy + v[9] * wz + v[13];
      final vz = v[2] * wx + v[6] * wy + v[10] * wz + v[14];
      final d = 1 / math.max(-vz, 0.01);
      _sx[i] = ccx + focal * vx * d;
      _sy[i] = ccy - focal * vy * d;
    }

    final ex = cam.ex, ey = cam.ey, ez = cam.ez;
    var tri = 0;
    final caras = malla.caras;
    for (var ci = 0; ci < caras.length; ci++) {
      final c = caras[ci];
      final i0 = c.v[0];
      // Normal al mundo (las piezas solo giran y se trasladan).
      final nx = m[0] * c.nx + m[4] * c.ny + m[8] * c.nz;
      final ny = m[1] * c.nx + m[5] * c.ny + m[9] * c.nz;
      final nz = m[2] * c.nx + m[6] * c.ny + m[10] * c.nz;
      final dx = ex - _wx[i0], dy = ey - _wy[i0], dz = ez - _wz[i0];
      final delante = nx * dx + ny * dy + nz * dz > 0;
      _frente[ci] = delante ? 1 : 0;
      if (!delante) continue;

      final mat = c.mat < pz.mats.length ? pz.mats[c.mat] : pz.mats[0];
      final k = c.v.length;
      final nn = c.normales;
      int colorPlano = 0;
      if (nn == null) {
        final dl = math.sqrt(dx * dx + dy * dy + dz * dz);
        colorPlano = _alfa(
          sombreador.color(mat, nx, ny, nz, dx / dl, dy / dl, dz / dl, c.k),
          alfa,
        );
      }
      int colorEsquina(int j) {
        if (nn == null) return colorPlano;
        final ax = nn[j * 3], ay = nn[j * 3 + 1], az = nn[j * 3 + 2];
        var gx = m[0] * ax + m[4] * ay + m[8] * az;
        var gy = m[1] * ax + m[5] * ay + m[9] * az;
        var gz = m[2] * ax + m[6] * ay + m[10] * az;
        final gl = math.sqrt(gx * gx + gy * gy + gz * gz);
        gx /= gl;
        gy /= gl;
        gz /= gl;
        final vi = c.v[j];
        var qx = ex - _wx[vi], qy = ey - _wy[vi], qz = ez - _wz[vi];
        final ql = math.sqrt(qx * qx + qy * qy + qz * qz);
        qx /= ql;
        qy /= ql;
        qz /= ql;
        return _alfa(sombreador.color(mat, gx, gy, gz, qx, qy, qz, c.k), alfa);
      }

      final c0 = colorEsquina(0);
      var cAnt = colorEsquina(1);
      for (var j = 1; j < k - 1; j++) {
        final cSig = colorEsquina(j + 1);
        final a = c.v[0], b = c.v[j], d = c.v[j + 1];
        final o = tri * 6;
        _pos[o] = _sx[a];
        _pos[o + 1] = _sy[a];
        _pos[o + 2] = _sx[b];
        _pos[o + 3] = _sy[b];
        _pos[o + 4] = _sx[d];
        _pos[o + 5] = _sy[d];
        _col[tri * 3] = c0;
        _col[tri * 3 + 1] = cAnt;
        _col[tri * 3 + 2] = cSig;
        cAnt = cSig;
        tri++;
      }
    }

    if (tri > 0) {
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        Float32List.sublistView(_pos, 0, tri * 6),
        colors: Int32List.sublistView(_col, 0, tri * 3),
      );
      // `dst`: solo los colores de los vértices, sin mezclar con la pintura.
      canvas.drawVertices(vertices, BlendMode.dst, _pintura);
      vertices.dispose();
    }

    if (contorno != null && alfa > 0.02) {
      final path = Path();
      for (final a in malla.aristas) {
        final f1 = _frente[a.c1] == 1;
        final f2 = a.c2 >= 0 && _frente[a.c2] == 1;
        final silueta = f1 != f2;
        final canto = !contorno.soloSilueta && a.pliegue && (f1 || f2);
        if (!silueta && !canto) continue;
        path
          ..moveTo(_sx[a.a], _sy[a.a])
          ..lineTo(_sx[a.b], _sy[a.b]);
      }
      _trazo
        ..color = contorno.color.withValues(alpha: contorno.color.a * alfa)
        ..strokeWidth = contorno.grosor;
      canvas.drawPath(path, _trazo);
    }
  }

  /// Contorno en pantalla del polígono [xz] a la altura [y] (para sombras y
  /// para saber si un toque cae dentro de una pieza).
  static Path contornoEnSuelo(Camara cam, List<double> xz, double y, {Offset desplazar = Offset.zero}) {
    final path = Path();
    final s = [0.0, 0.0];
    for (var i = 0; i < xz.length; i += 2) {
      cam.proyectar(xz[i], y, xz[i + 1], s);
      final o = Offset(s[0], s[1]) + desplazar;
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    return path..close();
  }

  void _asegurar(int vertices, int caras) {
    if (_sx.length < vertices) {
      _sx = Float64List(vertices);
      _sy = Float64List(vertices);
      _wx = Float64List(vertices);
      _wy = Float64List(vertices);
      _wz = Float64List(vertices);
    }
    if (_frente.length < caras) _frente = Uint8List(caras);
    // Peor caso: todas las caras delante, con hasta 64 lados cada una.
    final tris = caras * 64;
    if (_col.length < tris * 3) {
      _pos = Float32List(tris * 6);
      _col = Int32List(tris * 3);
    }
  }

  static int _alfa(int argb, double alfa) {
    if (alfa >= 1) return argb;
    final a = ((argb >>> 24) * alfa.clamp(0.0, 1.0)).round();
    return (a << 24) | (argb & 0x00FFFFFF);
  }
}

/// Pinta en 2D sobre un plano del mundo: entre `save` y `restore`, lo que se
/// dibuje en (u, v) cae en el plano [plano] visto con [cam].
void sobrePlano(Canvas canvas, Camara cam, M4 plano, void Function(Canvas c) pintar) {
  canvas.save();
  canvas.transform((cam.pantalla * plano).m);
  pintar(canvas);
  canvas.restore();
}

// ---- Colores --------------------------------------------------------------

int argbDe(Color c) => c.toARGB32();

/// [c] multiplicado por [k] (sin pasar de 255), con alfa opaco.
int escalar(Color c, double k, {double sumar = 0}) {
  final r = (c.r * 255 * k + sumar).clamp(0, 255).round();
  final g = (c.g * 255 * k + sumar).clamp(0, 255).round();
  final b = (c.b * 255 * k + sumar).clamp(0, 255).round();
  return 0xFF000000 | (r << 16) | (g << 8) | b;
}

/// Mezcla dos colores ARGB opacos: [t] = 0 da [a], 1 da [b].
int mezclar(int a, int b, double t) {
  final u = 1 - t;
  final r = (((a >> 16) & 0xFF) * u + ((b >> 16) & 0xFF) * t).round();
  final g = (((a >> 8) & 0xFF) * u + ((b >> 8) & 0xFF) * t).round();
  final bl = ((a & 0xFF) * u + (b & 0xFF) * t).round();
  return 0xFF000000 | (r << 16) | (g << 8) | bl;
}
