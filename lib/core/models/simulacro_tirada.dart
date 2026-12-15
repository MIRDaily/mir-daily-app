// Simulacro con tirada en el servidor (tanda 16 del plan de la app): empezar, ir guardando el borrador,
// continuar en otro momento o dispositivo y terminar. Es el lado cliente de `POST /api/simulacro/start`,
// `/answers`, `/resume`, `/finish` y `GET /active` (backend: routes/simulacroDraws.js).
//
// Aquí solo hay datos y lógica pura (sin red ni widgets), para poder probarla. El mapa de preguntas también
// cuelga de aquí: [ResumenMapa] cuenta lo respondido, lo que está en blanco y lo marcado.

import 'models.dart' show SimQuestion, SimResult;

/// Una respuesta del borrador, tal y como la guarda y la devuelve el servidor.
class RespuestaBorrador {
  final int questionId;

  /// Opción elegida (0-based) o null si no hay.
  final int? selectedIndex;

  /// Dejada en blanco a propósito.
  final bool blank;
  final int timeSpent;

  const RespuestaBorrador({
    required this.questionId,
    this.selectedIndex,
    this.blank = false,
    this.timeSpent = 0,
  });

  factory RespuestaBorrador.fromJson(Map<String, dynamic> j) => RespuestaBorrador(
        questionId: (j['questionId'] as num).toInt(),
        selectedIndex: j['selectedIndex'] is num ? (j['selectedIndex'] as num).toInt() : null,
        blank: j['blank'] == true,
        timeSpent: j['timeSpent'] is num ? (j['timeSpent'] as num).toInt() : 0,
      );
}

/// El simulacro que el servidor ha sorteado y guarda: lo que devuelven `/start` y `/resume`.
class SimTirada {
  final String sessionId;

  /// Sube cada vez que se continúa el simulacro. Si otro sitio lo continúa, el nuestro queda viejo y el
  /// servidor lo rechaza (`stale_turn`).
  final int turn;
  final String mode; // immediate | deferred
  final bool showSubject;
  final List<SimQuestion> questions;

  // Solo al continuar (`/resume`):
  final List<RespuestaBorrador> answers;
  final int position;
  final int elapsedSeconds;
  final List<int> flaggedQuestionIds;
  final List<SimResult> results;

  /// Segundos que quedan, solo si es un examen (simulacro_examen.dart). El reloj es del servidor y no se para al
  /// salir; null en un simulacro normal.
  final int? remainingSeconds;

  const SimTirada({
    required this.sessionId,
    required this.turn,
    required this.mode,
    required this.showSubject,
    required this.questions,
    this.answers = const [],
    this.position = 0,
    this.elapsedSeconds = 0,
    this.flaggedQuestionIds = const [],
    this.results = const [],
    this.remainingSeconds,
  });

  // Con una selección sin preguntas el servidor contesta solo `{ questions: [] }`, sin tirada ni turno.
  factory SimTirada.fromJson(Map<String, dynamic> j) => SimTirada(
        sessionId: '${j['sessionId'] ?? ''}',
        turn: (j['turn'] as num?)?.toInt() ?? 0,
        remainingSeconds: (j['remainingSeconds'] as num?)?.toInt(),
        mode: j['mode'] == 'deferred' ? 'deferred' : 'immediate',
        showSubject: j['showSubject'] == true,
        questions: _lista(j['questions']).map(SimQuestion.fromJson).toList(),
        answers: _lista(j['answers']).map(RespuestaBorrador.fromJson).toList(),
        position: j['position'] is num ? (j['position'] as num).toInt() : 0,
        elapsedSeconds: j['elapsedSeconds'] is num ? (j['elapsedSeconds'] as num).toInt() : 0,
        flaggedQuestionIds: j['flaggedQuestionIds'] is List
            ? [for (final v in j['flaggedQuestionIds'] as List) if (v is num) v.toInt()]
            : const [],
        results: _lista(j['results']).map(SimResult.fromJson).toList(),
      );
}

/// El aviso «tienes un simulacro a medias» (`GET /active`).
class SimActivo {
  final String sessionId;
  final String mode;
  final int total;
  final int answered;
  final int elapsedSeconds;
  final DateTime? updatedAt;
  final DateTime? expiresAt;

  /// Es un examen: su reloj sigue corriendo aunque no se esté en él.
  final int? remainingSeconds;

  const SimActivo({
    required this.sessionId,
    required this.mode,
    required this.total,
    required this.answered,
    required this.elapsedSeconds,
    this.updatedAt,
    this.expiresAt,
    this.remainingSeconds,
  });

  bool get esExamen => remainingSeconds != null;

  /// Sin nada contestado no hay nada que continuar (el servidor lo descarta solo al empezar otro). Un examen
  /// sí se avisa siempre: el tiempo corre.
  bool get mereceAviso => answered > 0 || esExamen;

  factory SimActivo.fromJson(Map<String, dynamic> j) => SimActivo(
        sessionId: '${j['sessionId']}',
        mode: j['mode'] == 'deferred' ? 'deferred' : 'immediate',
        total: (j['total'] as num?)?.toInt() ?? 0,
        answered: (j['answered'] as num?)?.toInt() ?? 0,
        elapsedSeconds: (j['elapsedSeconds'] as num?)?.toInt() ?? 0,
        updatedAt: DateTime.tryParse('${j['updatedAt']}'),
        expiresAt: DateTime.tryParse('${j['expiresAt']}'),
        remainingSeconds: (j['remainingSeconds'] as num?)?.toInt(),
      );
}

/// Lo que devuelve `/finish`: la corrección entera y, si el servidor las calcula, las netas y la nota.
class SimCierre {
  final bool saved;
  final int total;
  final int correct;
  final int wrong;
  final int blank;
  final double? netas;
  final double? nota;

  /// normal | smart | exam, y si lo que lo cerró fue quedarse sin tiempo.
  final String kind;
  final bool timeUp;
  final List<SimResult> results;

  const SimCierre({
    required this.saved,
    required this.total,
    required this.correct,
    required this.wrong,
    required this.blank,
    this.netas,
    this.nota,
    this.kind = 'normal',
    this.timeUp = false,
    this.results = const [],
  });

  factory SimCierre.fromJson(Map<String, dynamic> j) => SimCierre(
        saved: j['saved'] == true,
        total: (j['total'] as num?)?.toInt() ?? 0,
        correct: (j['correct'] as num?)?.toInt() ?? 0,
        wrong: (j['wrong'] as num?)?.toInt() ?? 0,
        blank: (j['blank'] as num?)?.toInt() ?? 0,
        netas: (j['netas'] as num?)?.toDouble(),
        nota: (j['nota'] as num?)?.toDouble(),
        kind: '${j['kind'] ?? 'normal'}',
        timeUp: j['timeUp'] == true,
        results: _lista(j['results']).map(SimResult.fromJson).toList(),
      );
}

List<Map<String, dynamic>> _lista(Object? v) =>
    v is List ? [for (final e in v) if (e is Map) Map<String, dynamic>.from(e)] : const [];

// ============================================================================
// El borrador que se manda a `/answers` y `/finish`
// ============================================================================

/// Las respuestas dadas hasta ahora, en la forma del servidor. Solo van las que el usuario ha dado de verdad
/// (opción elegida o blanco a propósito); lo no contestado se queda fuera, y así el servidor sabe que sigue
/// pendiente. `-1` es el centinela de «en blanco» que usa la pantalla.
List<Map<String, dynamic>> borradorParaEnviar({
  required List<SimQuestion> questions,
  required List<int?> answers,
  required List<int?> times,
}) {
  return [
    for (var i = 0; i < questions.length; i++)
      if (answers[i] != null)
        {
          'questionId': questions[i].id,
          'selectedIndex': answers[i]! < 0 ? null : answers[i],
          if (answers[i]! < 0) 'blank': true,
          if (times[i] != null) 'timeSpent': times[i],
        }
  ];
}

/// Pone el borrador devuelto por `/resume` en las listas de la pantalla. Devuelve las respuestas (null = sin
/// contestar, -1 = blanco), los tiempos y las correcciones ya hechas, todo en el orden de [questions].
({List<int?> answers, List<int?> times, List<SimResult?> results}) restaurarBorrador({
  required List<SimQuestion> questions,
  required List<RespuestaBorrador> borrador,
  required List<SimResult> corregidas,
}) {
  final porId = {for (final r in borrador) r.questionId: r};
  final corregidasPorId = {for (final r in corregidas) r.questionId: r};
  final answers = List<int?>.filled(questions.length, null);
  final times = List<int?>.filled(questions.length, null);
  final results = List<SimResult?>.filled(questions.length, null);
  for (var i = 0; i < questions.length; i++) {
    final id = questions[i].id;
    final r = porId[id];
    if (r != null) {
      answers[i] = r.selectedIndex ?? (r.blank ? -1 : null);
      if (r.timeSpent > 0) times[i] = r.timeSpent;
    }
    final c = corregidasPorId[id];
    if (c != null) {
      results[i] = c;
      // Lo corregido ya está en el servidor aunque el borrador no lo tenga (en inmediato se corrige al
      // comprobar): la respuesta se recupera de ahí.
      answers[i] ??= c.selectedIndex ?? (c.isBlank ? -1 : null);
    }
  }
  return (answers: answers, times: times, results: results);
}

/// Los ids marcados para revisar → posiciones (descarta los que ya no están en el simulacro).
Set<int> marcasDesdeIds(List<SimQuestion> questions, Iterable<int> ids) {
  final posicion = {for (var i = 0; i < questions.length; i++) questions[i].id: i};
  return {for (final id in ids) if (posicion[id] != null) posicion[id]!};
}

// ============================================================================
// El mapa de preguntas
// ============================================================================

/// Cómo está una pregunta en el mapa.
enum EstadoPregunta { sinResponder, respondida, enBlanco }

EstadoPregunta estadoDe(int? respuesta) => switch (respuesta) {
      null => EstadoPregunta.sinResponder,
      < 0 => EstadoPregunta.enBlanco,
      _ => EstadoPregunta.respondida,
    };

/// Cuántas hay de cada tipo, para la leyenda del mapa y el aviso antes de terminar.
class ResumenMapa {
  final int total;
  final int respondidas;
  final int enBlanco;
  final int sinResponder;
  final int marcadas;

  const ResumenMapa({
    required this.total,
    required this.respondidas,
    required this.enBlanco,
    required this.sinResponder,
    required this.marcadas,
  });

  factory ResumenMapa.de(List<int?> answers, Set<int> marcas) {
    var r = 0, b = 0, s = 0;
    for (final a in answers) {
      switch (estadoDe(a)) {
        case EstadoPregunta.respondida:
          r++;
        case EstadoPregunta.enBlanco:
          b++;
        case EstadoPregunta.sinResponder:
          s++;
      }
    }
    return ResumenMapa(
      total: answers.length,
      respondidas: r,
      enBlanco: b,
      sinResponder: s,
      marcadas: marcas.where((i) => i >= 0 && i < answers.length).length,
    );
  }
}

/// Filtro del mapa.
enum FiltroMapa { todas, sinContestar, enBlanco, marcadas }

/// Posiciones que pasan el filtro, en orden.
List<int> posicionesDelFiltro(FiltroMapa filtro, List<int?> answers, Set<int> marcas) {
  return [
    for (var i = 0; i < answers.length; i++)
      if (switch (filtro) {
        FiltroMapa.todas => true,
        FiltroMapa.sinContestar => estadoDe(answers[i]) == EstadoPregunta.sinResponder,
        FiltroMapa.enBlanco => estadoDe(answers[i]) == EstadoPregunta.enBlanco,
        FiltroMapa.marcadas => marcas.contains(i),
      })
        i
  ];
}

/// La siguiente pregunta sin contestar a partir de [desde] (dando la vuelta), o null si no queda ninguna.
int? siguientePendiente(List<int?> answers, int desde) {
  final n = answers.length;
  for (var paso = 1; paso <= n; paso++) {
    final i = (desde + paso) % n;
    if (answers[i] == null) return i;
  }
  return null;
}
