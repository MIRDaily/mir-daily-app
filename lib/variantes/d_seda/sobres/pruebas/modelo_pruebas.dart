import 'package:flutter/widgets.dart';

// Las preguntas del sobre de Pruebas complementarias: un caso, la prueba (o pruebas) que hay que
// leer y la pregunta. MAQUETA: hoy salen de `muestra_pruebas.dart`, dentro de la app; cuando haya
// fuente de verdad (preguntas marcadas en la BD), llegarán con esta misma forma desde el backend.

/// Si un valor cae por encima, por debajo o dentro de su rango.
enum Marca { normal, alta, baja }

/// Una fila de un informe: «pH 7,18 (7,35–7,45) ↓».
class FilaPrueba {
  const FilaPrueba(this.nombre, this.valor, {this.unidad = '', this.rango = '', this.marca = Marca.normal});

  final String nombre;
  final String valor;
  final String unidad;
  final String rango;
  final Marca marca;
}

/// Lo que se enseña de una prueba. Cada forma tiene su manera de pintarse (ver `vista_prueba.dart`).
sealed class VistaPrueba {
  const VistaPrueba();
}

/// Un informe de laboratorio: analítica, gasometría, líquidos, coagulación…
class TablaPrueba extends VistaPrueba {
  const TablaPrueba({required this.titulo, required this.filas});

  final String titulo;
  final List<FilaPrueba> filas;
}

enum PatronEspirometria { normal, obstructivo, restrictivo }

/// La curva flujo-volumen de una espirometría, con la teórica debajo.
class CurvaEspirometria extends VistaPrueba {
  const CurvaEspirometria(this.patron);

  final PatronEspirometria patron;
}

/// Una imagen (radiografía, TC, frotis…). Las preguntas de ejemplo no traen ninguna: está para
/// cuando las preguntas lleguen de la BD, que guardará la imagen en R2 como las del resto.
class ImagenPrueba extends VistaPrueba {
  const ImagenPrueba(this.url);

  final String url;
}

class PreguntaPrueba {
  const PreguntaPrueba({
    required this.id,
    required this.tipo,
    required this.icono,
    required this.caso,
    required this.vistas,
    required this.pregunta,
    required this.opciones,
    required this.correcta,
    required this.clave,
  });

  final String id;

  /// El nombre corto de la prueba («Gasometría»): va en la carta y en el informe.
  final String tipo;
  final IconData icono;

  /// El caso clínico, antes de la prueba.
  final String caso;
  final List<VistaPrueba> vistas;

  /// Lo que se pregunta, después de la prueba.
  final String pregunta;
  final List<String> opciones;
  final int correcta;

  /// La explicación: qué había que ver en la prueba.
  final String clave;
}
