import 'dart:math' as math;
import 'dart:typed_data';

import 'catalogo_musica.dart';

/// Genera un WAV de ruido que se repite sin costura.
///
/// No hay fichero en la APK ni en el servidor: se calcula en el móvil la
/// primera vez que se pone el ruido (en un isolate, unos milisegundos) y se
/// guarda en disco. Pesa ~900 KB por color.
///
/// El bucle no se nota porque los últimos [_fundido] segundos se mezclan con
/// el principio (fundido de igual potencia): la muestra que sigue a la última
/// es la que el generador habría dado a continuación.
Uint8List generarRuidoWav(TipoRuido tipo, {int semilla = 7}) {
  const fs = _frecuencia;
  final n = (fs * _duracion).round();
  final f = (fs * _fundido).round();
  final crudo = _generar(tipo, n + f, math.Random(semilla));

  // Fundido de la cola sobre la cabeza.
  final salida = Float64List(n);
  for (var i = 0; i < n; i++) {
    salida[i] = crudo[i];
  }
  for (var i = 0; i < f; i++) {
    final t = i / f;
    salida[i] = crudo[i] * math.sqrt(t) + crudo[n + i] * math.sqrt(1 - t);
  }

  _normalizar(salida);
  return _wav16(salida, fs);
}

/// Nombre del fichero en caché. Lleva versión: si cambia el generador, se
/// regenera en vez de seguir sonando el antiguo.
String archivoRuido(TipoRuido tipo) => 'ruido/${tipo.name}_v1.wav';

const int _frecuencia = 22050;
const double _duracion = 20;
const double _fundido = 1.5;

/// Nivel eficaz de salida (unos −16 dBFS): deja margen a los picos.
const double _rmsObjetivo = 0.16;

Float64List _generar(TipoRuido tipo, int total, math.Random r) {
  final s = Float64List(total);
  double blanco() => r.nextDouble() * 2 - 1;

  switch (tipo) {
    case TipoRuido.marron:
      // Integral del blanco con fuga, más un paso alto a ~20 Hz para que no
      // se vaya de deriva (componente continua que el altavoz no reproduce).
      var b = 0.0, xAnt = 0.0, yAnt = 0.0;
      for (var i = 0; i < total; i++) {
        b = (b + 0.02 * blanco()) / 1.02;
        final y = b - xAnt + 0.995 * yAnt;
        xAnt = b;
        yAnt = y;
        s[i] = y;
      }
    case TipoRuido.rosa:
      // Filtro de Paul Kellet (versión refinada).
      var b0 = 0.0, b1 = 0.0, b2 = 0.0, b3 = 0.0, b4 = 0.0, b5 = 0.0, b6 = 0.0;
      for (var i = 0; i < total; i++) {
        final w = blanco();
        b0 = 0.99886 * b0 + w * 0.0555179;
        b1 = 0.99332 * b1 + w * 0.0750759;
        b2 = 0.96900 * b2 + w * 0.1538520;
        b3 = 0.86650 * b3 + w * 0.3104856;
        b4 = 0.55000 * b4 + w * 0.5329522;
        b5 = -0.7616 * b5 - w * 0.0168980;
        s[i] = b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362;
        b6 = w * 0.115926;
      }
    case TipoRuido.blanco:
      // Paso bajo de un polo a ~6 kHz: quita el siseo que cansa.
      final a = 1 - math.exp(-2 * math.pi * 6000 / _frecuencia);
      var y = 0.0;
      for (var i = 0; i < total; i++) {
        y += a * (blanco() - y);
        s[i] = y;
      }
  }
  return s;
}

void _normalizar(Float64List s) {
  var suma = 0.0;
  for (final v in s) {
    suma += v * v;
  }
  final rms = math.sqrt(suma / s.length);
  if (rms == 0) return;
  final k = _rmsObjetivo / rms;
  for (var i = 0; i < s.length; i++) {
    // Saturación suave en vez de recorte: los picos raros no chasquean.
    s[i] = _tanh(s[i] * k * 1.1) / 1.1;
  }
}

double _tanh(double x) {
  final e = math.exp(2 * x);
  return (e - 1) / (e + 1);
}

Uint8List _wav16(Float64List s, int fs) {
  final datos = s.length * 2;
  final b = ByteData(44 + datos);
  void ascii(int o, String t) {
    for (var i = 0; i < t.length; i++) {
      b.setUint8(o + i, t.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  b.setUint32(4, 36 + datos, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  b.setUint32(16, 16, Endian.little); // tamaño del bloque fmt
  b.setUint16(20, 1, Endian.little); // PCM
  b.setUint16(22, 1, Endian.little); // mono
  b.setUint32(24, fs, Endian.little);
  b.setUint32(28, fs * 2, Endian.little); // bytes por segundo
  b.setUint16(32, 2, Endian.little); // bytes por muestra
  b.setUint16(34, 16, Endian.little); // bits
  ascii(36, 'data');
  b.setUint32(40, datos, Endian.little);
  for (var i = 0; i < s.length; i++) {
    b.setInt16(44 + i * 2, (s[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  return b.buffer.asUint8List();
}
