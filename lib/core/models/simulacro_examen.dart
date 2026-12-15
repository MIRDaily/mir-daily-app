// Modo examen del simulacro: lo puro (sin red ni widgets), para poder probarlo.
//
// Un examen es una tirada más (simulacro_tirada.dart) con hora de fin: 210 preguntas, 4 h 30, corrección al
// final. El tiempo lo lleva el SERVIDOR: cada respuesta suya dice cuántos segundos quedan y no se para al salir.
// Aquí solo se va restando entre una y otra. Si esto se equivoca, el examen se cierra igual a su hora.

import 'models.dart' show SimQuestion, SimResult;

const int kPreguntasExamen = 210;
const int kSegundosExamen = 4 * 3600 + 30 * 60;

/// Las que puntúan en el MIR de verdad: las otras 10 son de reserva y solo sustituyen a las anuladas.
const int kPuntuablesMir = 200;

// ============================================================================
// El reloj
// ============================================================================

/// Cuenta atrás contra una hora de fin. Va con la hora del móvil y no con un cronómetro: el cronómetro de Android
/// se para con el móvil dormido, y el examen no.
class RelojExamen {
  /// La hora. Solo la cambian las pruebas.
  static DateTime Function() ahora = DateTime.now;

  /// Por debajo de esto, la diferencia con el servidor es el viaje de la petición: no se toca, o daría saltos.
  static const _desfaseTolerado = Duration(milliseconds: 1500);

  RelojExamen(int restantes) : _fin = ahora().add(Duration(seconds: restantes));

  DateTime _fin;
  DateTime get fin => _fin;

  /// Lo que acaba de decir el servidor.
  void poner(int restantes) {
    final nuevo = ahora().add(Duration(seconds: restantes));
    if (nuevo.difference(_fin).abs() > _desfaseTolerado) _fin = nuevo;
  }

  /// Segundos que quedan, enteros y nunca negativos.
  int get restantes {
    final ms = _fin.difference(ahora()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }
}

/// Cuándo se avisa, en segundos restantes.
const List<int> kAvisosExamen = [3600, 1800, 300];

/// El aviso que toca al pasar de [antes] a [ahora] segundos restantes, o null. Si se ha saltado alguno (la app
/// estaba cerrada), dice lo que queda de verdad y no el umbral que se pasó.
String? avisoDeTiempo(int antes, int ahora) {
  int? cruzado;
  for (final u in kAvisosExamen) {
    if (antes > u && ahora <= u) cruzado = u;
  }
  if (cruzado == null || ahora <= 0) return null;
  return _quedan(cruzado - ahora < 60 ? cruzado : ahora);
}

String _quedan(int segundos) => '${segundos ~/ 60 == 1 || segundos == 3600 ? 'Queda' : 'Quedan'} ${formatoQueda(segundos)}';

/// «3 h 12 min», «45 min», «menos de 1 min».
String formatoQueda(int segundos) {
  final min = segundos ~/ 60;
  if (min < 1) return 'menos de 1 min';
  final h = min ~/ 60, m = min % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

/// «3:12:08», para el reloj.
String formatoReloj(int segundos) {
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${segundos ~/ 3600}:${dos(segundos % 3600 ~/ 60)}:${dos(segundos % 60)}';
}

/// «18:32».
String horaCorta(DateTime t) => '${t.hour}:${t.minute.toString().padLeft(2, '0')}';

/// A qué hora se acaba si quedan [segundos].
String horaDeFin(int segundos) => horaCorta(RelojExamen.ahora().add(Duration(seconds: segundos)));

/// «a las», o «a la» si se acaba a la una.
String aLas(int segundos) => horaDeFin(segundos).startsWith('1:') ? 'a la' : 'a las';

// ============================================================================
// Netas y nota
// ============================================================================

String _conComa(double n, int decimales) => n.toStringAsFixed(decimales).replaceAll('.', ',').replaceAll('-', '−');

/// 23.33 → «23,33»; 60 → «60»; -20 → «−20».
String formatoNetas(double n) => _conComa(n, 2).replaceFirst(RegExp(r'(,00|(?<=,\d)0)$'), '');

/// Sobre 10 y siempre con dos decimales: «3,89», «10,00».
String formatoNota(double n) => _conComa(n, 2);

/// Las netas de un examen llevadas a las 200 preguntas que puntúan en el MIR, para poder compararse. null si no
/// hay con qué (nada que puntúe).
double? netasSobre200(double netas, int puntuables) => puntuables <= 0 ? null : netas * kPuntuablesMir / puntuables;

/// Lo que se enseña arriba de una corrección. Las cuentas son del servidor; aquí no se recalculan.
class ResumenSimulacro {
  final bool examen;

  /// Se acabó el tiempo (lo cerró el servidor o el reloj).
  final bool sinTiempo;
  final double? netas;
  final double? nota;

  /// Preguntas que puntúan (sin las anuladas).
  final int puntuables;

  /// Segundos usados, solo en los exámenes.
  final int? segundos;

  const ResumenSimulacro({
    this.examen = false,
    this.sinTiempo = false,
    this.netas,
    this.nota,
    required this.puntuables,
    this.segundos,
  });
}

/// Un examen que se quedó sin tiempo sin estar delante: el servidor ya lo ha corregido (`GET /active`, 48 h).
class ExamenSinTiempo {
  final String sessionId;
  final DateTime? finishedAt;
  final int answered;
  final int total;
  final int correct;
  final int wrong;
  final int blank;
  final double? netas;
  final double? nota;

  const ExamenSinTiempo({
    required this.sessionId,
    this.finishedAt,
    this.answered = 0,
    this.total = 0,
    this.correct = 0,
    this.wrong = 0,
    this.blank = 0,
    this.netas,
    this.nota,
  });

  factory ExamenSinTiempo.fromJson(Map<String, dynamic> j) {
    int n(String k) => (j[k] as num?)?.toInt() ?? 0;
    return ExamenSinTiempo(
      sessionId: '${j['sessionId']}',
      finishedAt: DateTime.tryParse('${j['finishedAt']}')?.toLocal(),
      answered: n('answered'),
      total: n('total'),
      correct: n('correct'),
      wrong: n('wrong'),
      blank: n('blank'),
      netas: (j['netas'] as num?)?.toDouble(),
      nota: (j['nota'] as num?)?.toDouble(),
    );
  }
}

// ============================================================================
// La corrección, pregunta a pregunta y por asignatura
// ============================================================================

/// Cómo quedó una pregunta. Las anuladas no puntúan, se contestara lo que se contestara.
enum EstadoCorregida { acierto, fallo, blanco, anulada }

/// [respuesta]: null o negativa = en blanco.
EstadoCorregida estadoCorregida(int? respuesta, SimResult? r) {
  if (r != null && r.anulada) return EstadoCorregida.anulada;
  if (respuesta == null || respuesta < 0) return EstadoCorregida.blanco;
  return r != null && respuesta == r.correctIndex ? EstadoCorregida.acierto : EstadoCorregida.fallo;
}

class ResultadoAsignatura {
  final String nombre;
  int aciertos = 0;
  int fallos = 0;
  int blancos = 0;

  ResultadoAsignatura(this.nombre);

  int get total => aciertos + fallos + blancos;
  double get netas => aciertos - fallos / 3;

  /// Cuánto se ha aprovechado la asignatura: 1 = todas bien; por debajo de 0 si restan más de lo que suman.
  double get rendimiento => total == 0 ? 0 : netas / total;

  /// Netas que se han quedado por el camino: lo que más sube la nota si se repasa.
  double get perdidas => total - netas;
}

/// El resultado por asignatura, de donde más netas se han perdido a donde menos. Las anuladas no entran.
List<ResultadoAsignatura> porAsignatura(List<SimQuestion> questions, List<int?> answers, List<SimResult?> results) {
  final mapa = <String, ResultadoAsignatura>{};
  for (var i = 0; i < questions.length; i++) {
    final estado = estadoCorregida(answers[i], results[i]);
    if (estado == EstadoCorregida.anulada) continue;
    final nombre = questions[i].subject?.trim() ?? '';
    final a = mapa.putIfAbsent(nombre.isEmpty ? 'Sin asignatura' : nombre, () => ResultadoAsignatura(nombre.isEmpty ? 'Sin asignatura' : nombre));
    switch (estado) {
      case EstadoCorregida.acierto:
        a.aciertos++;
      case EstadoCorregida.fallo:
        a.fallos++;
      default:
        a.blancos++;
    }
  }
  return mapa.values.toList()
    ..sort((a, b) {
      final c = b.perdidas.compareTo(a.perdidas);
      return c != 0 ? c : a.nombre.compareTo(b.nombre);
    });
}

/// Qué se enseña en el repaso.
enum FiltroRepaso { todas, falladas, enBlanco, marcadas }

List<int> posicionesDelRepaso(FiltroRepaso f, List<int?> answers, List<SimResult?> results, Set<int> marcas) => [
      for (var i = 0; i < answers.length; i++)
        if (switch (f) {
          FiltroRepaso.todas => true,
          FiltroRepaso.falladas => estadoCorregida(answers[i], results[i]) == EstadoCorregida.fallo,
          FiltroRepaso.enBlanco => estadoCorregida(answers[i], results[i]) == EstadoCorregida.blanco,
          FiltroRepaso.marcadas => marcas.contains(i),
        })
          i
    ];
