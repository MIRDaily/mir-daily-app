/// Modelos de datos de la API de MIRDaily.
library;

/// Resuelve la respuesta del backend a un índice 0-based dentro de las
/// opciones. La BD guarda las respuestas en formato 1-based (1..5), pero
/// también puede llegar como letra ('A'..'E'), número en string o el texto
/// literal de la opción — misma lógica que DailyReviewCarousel en la web.
int resolveOptionIndex(dynamic value, List<String> options) {
  if (value == null) return -1;

  if (value is num) {
    final oneBased = value.round() - 1;
    if (oneBased >= 0 && oneBased < options.length) return oneBased;
    final zeroBased = value.round();
    if (zeroBased >= 0 && zeroBased < options.length) return zeroBased;
    return -1;
  }

  final raw = value.toString().trim();
  if (raw.isEmpty) return -1;

  final upper = raw.toUpperCase();
  if (upper.length == 1) {
    final code = upper.codeUnitAt(0) - 65; // 'A' == 0
    if (code >= 0 && code < options.length) return code;
  }

  final numeric = num.tryParse(raw);
  if (numeric != null) {
    final oneBased = numeric.round() - 1;
    if (oneBased >= 0 && oneBased < options.length) return oneBased;
  }

  return options.indexWhere((opt) => opt.trim() == raw);
}

class DailyQuestion {
  final String id;
  final int? year;
  final int? questionNumber;
  final String? subject;
  final String? topic;
  final String statement;
  final List<String> options;

  /// Valor crudo del backend (1-based, letra o texto). Usa [correctIndex].
  final dynamic correctAnswer;
  final String? explanation;
  final bool hasImage;
  final String? imageUrl;

  const DailyQuestion({
    required this.id,
    this.year,
    this.questionNumber,
    this.subject,
    this.topic,
    required this.statement,
    required this.options,
    required this.correctAnswer,
    this.explanation,
    this.hasImage = false,
    this.imageUrl,
  });

  /// Índice 0-based de la opción correcta dentro de [options].
  int get correctIndex => resolveOptionIndex(correctAnswer, options);

  factory DailyQuestion.fromJson(Map<String, dynamic> json) {
    return DailyQuestion(
      id: json['id'].toString(),
      year: json['year'] as int?,
      questionNumber: json['question_number'] as int?,
      subject: json['subject'] as String?,
      topic: json['topic'] as String?,
      statement: (json['statement'] ?? '') as String,
      options: ((json['options'] ?? []) as List).map((e) => '$e').toList(),
      correctAnswer: json['correct_answer'],
      explanation: json['explanation'] as String?,
      hasImage: (json['has_image'] ?? false) as bool,
      imageUrl: json['image_url'] as String?,
    );
  }
}

/// Respuesta del usuario a una pregunta (se envía a /api/submit-answers).
///
/// [selectedIndex] es 0-based dentro de la app; el backend espera el valor
/// 1-based (igual que la web: `selectedOption: index + 1`), de ahí el +1
/// en [toJson].
class UserAnswer {
  final String questionId;

  /// Índice 0-based de la opción elegida, o `null` si se dejó EN BLANCO.
  final int? selectedIndex;
  final int timeSpent;

  const UserAnswer({
    required this.questionId,
    required this.selectedIndex,
    required this.timeSpent,
  });

  bool get isBlank => selectedIndex == null;

  Map<String, dynamic> toJson() => {
        'questionId': questionId,
        // null = en blanco; el backend lo registra sin opción marcada.
        'selectedOption': selectedIndex == null ? null : selectedIndex! + 1,
        'timeSpent': timeSpent,
      };
}

class ScoreBreakdown {
  final int knowledgeScore;
  final int timeBonus;
  final int total;

  const ScoreBreakdown({
    required this.knowledgeScore,
    required this.timeBonus,
    required this.total,
  });

  factory ScoreBreakdown.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const ScoreBreakdown(knowledgeScore: 0, timeBonus: 0, total: 0);
    }
    return ScoreBreakdown(
      knowledgeScore: ((json['knowledgeScore'] ?? 0) as num).round(),
      timeBonus: ((json['timeBonus'] ?? 0) as num).round(),
      total: ((json['total'] ?? 0) as num).round(),
    );
  }
}

/// Resultado inmediato tras enviar respuestas.
class SubmitResult {
  final int correctCount;
  final int totalQuestions;
  final int score;
  final int totalTime;
  final int percentage;
  final ScoreBreakdown breakdown;

  const SubmitResult({
    required this.correctCount,
    required this.totalQuestions,
    required this.score,
    required this.totalTime,
    required this.percentage,
    required this.breakdown,
  });

  factory SubmitResult.fromJson(Map<String, dynamic> json) {
    return SubmitResult(
      correctCount: ((json['correctCount'] ?? 0) as num).round(),
      totalQuestions: ((json['totalQuestions'] ?? 5) as num).round(),
      score: ((json['score'] ?? 0) as num).round(),
      totalTime: ((json['totalTime'] ?? 0) as num).round(),
      percentage: ((json['percentage'] ?? 0) as num).round(),
      breakdown:
          ScoreBreakdown.fromJson(json['breakdown'] as Map<String, dynamic>?),
    );
  }
}

class ReviewQuestion {
  final String? questionId;
  final String statement;
  final List<String> options;

  /// Valores crudos del backend (1-based). Usa [correctIndex]/[selectedIndex].
  final dynamic correctAnswer;
  final dynamic selectedAnswer;
  final bool isCorrect;
  final String? explanation;
  final bool hasImage;
  final String? imageUrl;

  const ReviewQuestion({
    this.questionId,
    required this.statement,
    required this.options,
    required this.correctAnswer,
    required this.selectedAnswer,
    required this.isCorrect,
    this.explanation,
    this.hasImage = false,
    this.imageUrl,
  });

  int get correctIndex => resolveOptionIndex(correctAnswer, options);
  int get selectedIndex => resolveOptionIndex(selectedAnswer, options);

  factory ReviewQuestion.fromJson(Map<String, dynamic> json) {
    return ReviewQuestion(
      questionId: json['questionId']?.toString(),
      statement: (json['statement'] ?? '') as String,
      options: ((json['options'] ?? []) as List).map((e) => '$e').toList(),
      correctAnswer: json['correctAnswer'],
      selectedAnswer: json['selectedAnswer'],
      isCorrect: (json['isCorrect'] ?? false) as bool,
      explanation: json['explanation'] as String?,
      hasImage: (json['hasImage'] ?? false) as bool,
      imageUrl: json['imageUrl'] as String?,
    );
  }
}

/// Resultados completos del día (/api/results/today).
class DailyResults {
  final int score;
  final int correctCount;
  final int totalQuestions;
  final int totalTime;
  final ScoreBreakdown breakdown;
  final List<ReviewQuestion> reviewQuestions;
  final double? mean;
  final double? stdDev;
  final double? zScore;

  const DailyResults({
    required this.score,
    required this.correctCount,
    required this.totalQuestions,
    required this.totalTime,
    required this.breakdown,
    required this.reviewQuestions,
    this.mean,
    this.stdDev,
    this.zScore,
  });

  factory DailyResults.fromJson(Map<String, dynamic> json) {
    final me = (json['meToday'] ?? {}) as Map<String, dynamic>;
    return DailyResults(
      score: ((me['score'] ?? 0) as num).round(),
      correctCount: ((me['correctCount'] ?? 0) as num).round(),
      totalQuestions: ((me['totalQuestions'] ?? 5) as num).round(),
      totalTime: ((me['totalTime'] ?? 0) as num).round(),
      breakdown:
          ScoreBreakdown.fromJson(me['breakdown'] as Map<String, dynamic>?),
      reviewQuestions: ((json['reviewQuestions'] ?? []) as List)
          .map((e) => ReviewQuestion.fromJson(e as Map<String, dynamic>))
          .toList(),
      mean: (json['mean'] as num?)?.toDouble(),
      stdDev: ((json['stdDev'] ?? json['std_dev']) as num?)?.toDouble(),
      zScore: (json['zScore'] as num?)?.toDouble(),
    );
  }
}

class RankingEntry {
  final int position;
  final String displayName;
  final int avatarId;
  final int score;
  final int correctCount;
  final int totalTime;
  final bool isBot;
  final String? userId;

  const RankingEntry({
    required this.position,
    required this.displayName,
    required this.avatarId,
    required this.score,
    required this.correctCount,
    required this.totalTime,
    required this.isBot,
    this.userId,
  });

  factory RankingEntry.fromJson(Map<String, dynamic> json) {
    return RankingEntry(
      position: ((json['position'] ?? 0) as num).round(),
      displayName: (json['displayName'] ?? 'Anónimo') as String,
      avatarId: ((json['avatarId'] ?? 1) as num).round(),
      score: ((json['score'] ?? 0) as num).round(),
      correctCount: ((json['correctCount'] ?? 0) as num).round(),
      totalTime: ((json['totalTime'] ?? 0) as num).round(),
      isBot: (json['isBot'] ?? false) as bool,
      userId: json['userId']?.toString(),
    );
  }
}

class UserProfile {
  final String id;
  final String? email;
  final String? displayName;
  final String? username;
  final int avatarId;
  final bool onboardingCompleted;
  final int? medicalYear;
  final String? mirSpecialty;
  final String? university;
  final String? mainGoal;
  final DateTime? createdAt;

  /// Presentación libre del usuario (columna `users.bio`).
  final String? bio;

  /// Si el perfil se puede ver desde fuera.
  final bool profilePublic;

  /// Ids del catálogo, que hacen falta para preseleccionar el editor.
  final int? universityId;
  final int? mirSpecialtyId;

  /// Cuándo se podrá volver a cambiar el username. Viene del backend, no se
  /// calcula aquí: así el bloqueo se respeta desde el primer render y en
  /// cualquier dispositivo, no solo en el que hizo el cambio.
  final DateTime? usernameNextChangeAt;

  /// Textura de las tarjetas de la galería de mazos: 'default' (las cartas
  /// ilustradas de siempre) o 'gradient' (el degradado propio de cada mazo).
  /// Es una preferencia GLOBAL del usuario, no por mazo — columna
  /// `users.deck_gallery_style`, la misma que usa la web.
  final String deckGalleryStyle;

  /// Tutoriales de la mascota ya vistos («daily.v2», «studio.v3»…), en la cuenta: los mismos que en
  /// la web (`users.tutorials_seen`). Vacía si el servidor aún no tiene la columna.
  final List<String> tutorialsSeen;

  const UserProfile({
    required this.id,
    this.email,
    this.displayName,
    this.username,
    this.avatarId = 1,
    this.onboardingCompleted = false,
    this.medicalYear,
    this.mirSpecialty,
    this.university,
    this.mainGoal,
    this.createdAt,
    this.bio,
    this.profilePublic = false,
    this.universityId,
    this.mirSpecialtyId,
    this.usernameNextChangeAt,
    this.deckGalleryStyle = 'default',
    this.tutorialsSeen = const [],
  });

  bool get deckGalleryIsGradient => deckGalleryStyle == 'gradient';

  /// True mientras el username siga bloqueado.
  bool get usernameLocked =>
      usernameNextChangeAt != null &&
      usernameNextChangeAt!.isAfter(DateTime.now());

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'].toString(),
      email: json['email'] as String?,
      displayName: json['display_name'] as String?,
      username: json['username'] as String?,
      avatarId: ((json['avatar_id'] ?? 1) as num?)?.round() ?? 1,
      onboardingCompleted: _asBool(json['onboarding_completed']),
      medicalYear: (json['medical_year'] as num?)?.round(),
      mirSpecialty:
          (json['mir_specialty'] as Map<String, dynamic>?)?['name'] as String?,
      university:
          (json['university'] as Map<String, dynamic>?)?['name'] as String?,
      mainGoal: json['main_goal'] as String?,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      bio: json['bio'] as String?,
      profilePublic: _asBool(json['profile_public']),
      universityId:
          ((json['university'] as Map<String, dynamic>?)?['id'] as num?)
              ?.round(),
      mirSpecialtyId:
          ((json['mir_specialty'] as Map<String, dynamic>?)?['id'] as num?)
              ?.round(),
      usernameNextChangeAt: DateTime.tryParse(
        json['username_next_change_at']?.toString() ?? '',
      )?.toLocal(),
      deckGalleryStyle:
          json['deck_gallery_style'] == 'gradient' ? 'gradient' : 'default',
      tutorialsSeen: json['tutorials_seen'] is List
          ? (json['tutorials_seen'] as List).whereType<String>().toList()
          : const [],
    );
  }

  String get shortName {
    final name = displayName ?? username ?? email ?? 'Doctor/a';
    return name.split(' ').first;
  }

  String get fullName => displayName ?? username ?? 'Doctor/a';

  /// Lee un booleano venga como bool, número (1/0) o string ("true"/"1").
  /// Así el onboarding se detecta bien aunque el backend cambie el tipo.
  static bool _asBool(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) {
      final s = v.trim().toLowerCase();
      return s == 'true' || s == '1' || s == 't' || s == 'yes';
    }
    return false;
  }
}

/// Mazo del Studio (GET /api/studio/decks).
class Deck {
  final String id;
  final String name;
  final bool systemGenerated;
  final String? autoType; // p. ej. failed_global
  final double accuracy; // 0..1
  final int totalReviews;
  final String visualState; // perfect | clean | destroyed | failed

  /// Bio corta del mazo (`decks.description`, tope 120 en el backend).
  final String? description;

  /// Preset de portada elegido por el usuario (`decks.banner_gradient`).
  /// Vive en base de datos, no en el dispositivo: el mazo se ve igual en la
  /// web y en la app. Null hasta que se elige uno.
  final String? bannerGradient;

  /// Nº de preguntas del mazo. Lo agrega Postgres (vista `deck_item_counts`),
  /// no se cuenta aquí.
  final int totalItems;

  /// Cuándo se creó. Lo usa el orden por antigüedad de la galería.
  final DateTime? createdAt;

  /// Cuándo se guardó en él una pregunta por última vez (`decks.last_saved_at`, lo escribe el
  /// backend en cada guardado, desde la web o desde la app). Null si nunca se guardó nada. Lo usa
  /// el orden del selector nuevo de «guardar en un mazo» (`almacen_selector_mazos.dart`).
  final DateTime? lastSavedAt;

  const Deck({
    required this.id,
    required this.name,
    required this.systemGenerated,
    this.autoType,
    required this.accuracy,
    required this.totalReviews,
    required this.visualState,
    this.description,
    this.bannerGradient,
    this.totalItems = 0,
    this.createdAt,
    this.lastSavedAt,
  });

  /// El mazo automático de fallos: su contenido cambia solo con cada acierto
  /// o fallo, así que no admite bio, ni gradiente, ni % de dominio (un dato
  /// de largo plazo no significa nada ahí). El backend lo bloquea con 403.
  bool get isAutoManaged => autoType == 'failed_global';

  /// Mazos que no son del usuario: no siguen el ajuste de textura de la
  /// galería, conservan siempre su aspecto original.
  bool get isSystemDeck => systemGenerated || isAutoManaged;

  /// El dominio se estima con las últimas 25 respuestas: por debajo de ahí no
  /// hay dato que enseñar, solo ruido.
  bool get hasMastery => totalReviews >= 25;

  int? get masteryPercent =>
      hasMastery ? (accuracy * 100).round().clamp(0, 100) : null;

  factory Deck.fromJson(Map<String, dynamic> json) {
    final rawDescription = (json['description'] as String?)?.trim();
    return Deck(
      id: json['id'].toString(),
      name: (json['name'] ?? json['title'] ?? 'Mazo') as String,
      systemGenerated: (json['system_generated'] ?? false) as bool,
      autoType: json['auto_type'] as String?,
      accuracy: ((json['accuracy'] ?? 0) as num).toDouble(),
      totalReviews: ((json['total_reviews'] ?? 0) as num).round(),
      visualState: (json['visual_state'] ?? 'clean') as String,
      description: (rawDescription?.isEmpty ?? true) ? null : rawDescription,
      bannerGradient: json['banner_gradient'] as String?,
      totalItems: ((json['total_items'] ?? 0) as num).round(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '')
          ?.toLocal(),
      lastSavedAt: DateTime.tryParse(json['last_saved_at']?.toString() ?? '')
          ?.toLocal(),
    );
  }

  /// Para pintar al instante lo que el usuario acaba de elegir sin recargar
  /// el mazo entero. `Object?` con centinela porque aquí null es un valor
  /// legítimo (quitar la bio), no "no tocar este campo".
  Deck copyWith({Object? description = _keep, Object? bannerGradient = _keep}) {
    return Deck(
      id: id,
      name: name,
      systemGenerated: systemGenerated,
      autoType: autoType,
      accuracy: accuracy,
      totalReviews: totalReviews,
      visualState: visualState,
      description: identical(description, _keep)
          ? this.description
          : description as String?,
      bannerGradient: identical(bannerGradient, _keep)
          ? this.bannerGradient
          : bannerGradient as String?,
      totalItems: totalItems,
      createdAt: createdAt,
      lastSavedAt: lastSavedAt,
    );
  }
}

const Object _keep = Object();

/// Resumen de stats del usuario (GET /api/stats/summary).
class StatsSummary {
  final double? avgPercentage;
  final int totalQuestions;
  final double? trend;
  final String trendType; // full | partial | insufficient
  final bool insufficientData;
  final int dailys30; // nº de dailys que componen la media (basis.dailys30)

  const StatsSummary({
    this.avgPercentage,
    required this.totalQuestions,
    this.trend,
    required this.trendType,
    required this.insufficientData,
    this.dailys30 = 0,
  });

  factory StatsSummary.fromJson(Map<String, dynamic> json) {
    final basis = json['basis'] as Map<String, dynamic>?;
    return StatsSummary(
      avgPercentage: (json['avgPercentage'] as num?)?.toDouble(),
      totalQuestions: ((json['totalQuestions'] ?? 0) as num).round(),
      trend: (json['trend'] as num?)?.toDouble(),
      trendType: (json['trendType'] ?? 'insufficient') as String,
      insufficientData: json['state'] == 'insufficient_data',
      dailys30: ((basis?['dailys30'] ?? 0) as num).round(),
    );
  }
}

/// Distribución de puntuaciones del día (GET /api/stats/score-distribution).
/// Réplica móvil de la campana de la web: todas las puntuaciones de hoy
/// (usuarios + bots) con tu posición marcada.
class ScoreDistribution {
  final List<int> scores;
  final double? mean;
  final double? median;
  final double? percentile;
  final int totalUsers;
  final int sameScoreCount;
  final int? userScore;

  const ScoreDistribution({
    required this.scores,
    this.mean,
    this.median,
    this.percentile,
    required this.totalUsers,
    required this.sameScoreCount,
    this.userScore,
  });

  bool get hasData => scores.isNotEmpty;

  factory ScoreDistribution.fromJson(Map<String, dynamic> json) {
    return ScoreDistribution(
      scores: ((json['scores'] ?? []) as List)
          .map((e) => (e as num).round())
          .toList(),
      mean: (json['mean'] as num?)?.toDouble(),
      median: (json['median'] as num?)?.toDouble(),
      percentile: (json['percentile'] as num?)?.toDouble(),
      totalUsers: ((json['totalUsers'] ?? 0) as num).round(),
      sameScoreCount: ((json['sameScoreCount'] ?? 0) as num).round(),
      userScore: (json['userScore'] as num?)?.round(),
    );
  }
}

/// Un día del heatmap de actividad. level: 0 nada, 1 login, 2 daily hecho.
class HeatDay {
  final String date;
  final int level;
  const HeatDay({required this.date, required this.level});

  factory HeatDay.fromJson(Map<String, dynamic> json) => HeatDay(
        date: (json['date'] ?? '').toString(),
        level: ((json['level'] ?? 0) as num).round(),
      );
}

/// Heatmap de actividad de los últimos 30 días (GET /api/stats/activity-heatmap).
class ActivityHeatmap {
  final List<HeatDay> days;
  final int currentStreak;
  final int longestStreak;
  final int totalActiveDays;
  final int totalDailyDays;

  const ActivityHeatmap({
    required this.days,
    required this.currentStreak,
    required this.longestStreak,
    required this.totalActiveDays,
    required this.totalDailyDays,
  });

  factory ActivityHeatmap.fromJson(Map<String, dynamic> json) {
    final stats = (json['stats'] ?? {}) as Map<String, dynamic>;
    return ActivityHeatmap(
      days: ((json['days'] ?? []) as List)
          .map((e) => HeatDay.fromJson(e as Map<String, dynamic>))
          .toList(),
      currentStreak: ((stats['currentStreak'] ?? 0) as num).round(),
      longestStreak: ((stats['longestStreak'] ?? 0) as num).round(),
      totalActiveDays: ((stats['totalActiveDays'] ?? 0) as num).round(),
      totalDailyDays: ((stats['totalDailyDays'] ?? 0) as num).round(),
    );
  }
}

/// Carta de un mazo: una pregunta con sus opciones. Sirve tanto para listar
/// los items del mazo (GET .../items) como para estudiar (GET .../next).
class DeckCard {
  final String itemId; // deck_items.id (deckItemId)
  final String questionId;
  final String statement;
  final List<String> options;
  final dynamic correctAnswer; // 1-based / letra / texto. Usa [correctIndex].
  final String? explanation;
  final bool hasImage;
  final String? imageUrl;
  final String? subject;

  /// Año del MIR del que sale la pregunta. Lo usa la etiqueta de la lista,
  /// junto a la asignatura.
  final int? year;

  const DeckCard({
    required this.itemId,
    required this.questionId,
    required this.statement,
    required this.options,
    required this.correctAnswer,
    this.explanation,
    this.hasImage = false,
    this.imageUrl,
    this.subject,
    this.year,
  });

  int get correctIndex => resolveOptionIndex(correctAnswer, options);

  factory DeckCard.fromJson(Map<String, dynamic> json) {
    final q = (json['questions'] ?? const {}) as Map<String, dynamic>;
    final rawOpts =
        ((q['question_options'] ?? const []) as List).cast<dynamic>();
    final maps = rawOpts
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList()
      ..sort((a, b) => ((a['option_index'] ?? 0) as num)
          .compareTo((b['option_index'] ?? 0) as num));
    final options = maps.map((o) => (o['option_text'] ?? '').toString()).toList();

    return DeckCard(
      itemId: (json['id'] ?? '').toString(),
      questionId: (json['question_id'] ?? q['id'] ?? '').toString(),
      statement: (q['statement'] ?? '') as String,
      options: options,
      correctAnswer: q['correct_answer'],
      explanation: q['explanation'] as String?,
      hasImage: (q['has_image'] ?? false) as bool,
      imageUrl: q['image_url'] as String?,
      subject: q['subject'] as String?,
      year: (q['year'] as num?)?.round(),
    );
  }
}

/// Una página de preguntas de un mazo, con el total REAL que hay detrás.
/// El backend pagina de 20 en 20: sin este total la pantalla creía que el mazo
/// tenía solo las que había pedido.
class DeckItemsPage {
  final List<DeckCard> items;
  final int total;
  final int page;
  final int totalPages;

  const DeckItemsPage({
    required this.items,
    required this.total,
    required this.page,
    required this.totalPages,
  });

  bool get hasMore => page < totalPages;
}

/// Asignatura presente en un mazo (GET .../subjects). El `subjectId` es lo que
/// hay que mandar para filtrar el estudio: la RPC del backend filtra por id
/// numérico, no por nombre.
class DeckSubject {
  final int subjectId;
  final String subject;
  final int count;

  const DeckSubject({
    required this.subjectId,
    required this.subject,
    required this.count,
  });

  factory DeckSubject.fromJson(Map<String, dynamic> json) => DeckSubject(
        subjectId: ((json['subject_id'] ?? 0) as num).round(),
        subject: (json['subject'] ?? 'Desconocido') as String,
        count: ((json['count'] ?? 0) as num).round(),
      );
}

/// Conteo de items del mazo por estado (GET .../summary).
class DeckSummary {
  final int newCount;
  final int failed;
  final int learning;
  final int mastered;

  const DeckSummary({
    required this.newCount,
    required this.failed,
    required this.learning,
    required this.mastered,
  });

  int get total => newCount + failed + learning + mastered;

  factory DeckSummary.fromJson(Map<String, dynamic> json) => DeckSummary(
        newCount: ((json['new'] ?? 0) as num).round(),
        failed: ((json['failed'] ?? 0) as num).round(),
        learning: ((json['learning'] ?? 0) as num).round(),
        mastered: ((json['mastered'] ?? 0) as num).round(),
      );
}

// ==========================
// SIMULACRO (/api/simulacro/*)
// ==========================

class SimSubject {
  final int id;
  final String name;
  const SimSubject({required this.id, required this.name});
  factory SimSubject.fromJson(Map<String, dynamic> j) =>
      SimSubject(id: (j['id'] as num).toInt(), name: (j['name'] ?? '') as String);
}

class SimTopic {
  final int id;
  final String name;
  final int subjectId;
  const SimTopic(
      {required this.id, required this.name, required this.subjectId});
  factory SimTopic.fromJson(Map<String, dynamic> j) => SimTopic(
        id: (j['id'] as num).toInt(),
        name: (j['name'] ?? '') as String,
        subjectId: (j['subject_id'] as num).toInt(),
      );
}

/// Pregunta del simulacro tal y como la entrega el backend: SIN la respuesta
/// correcta ni la explicación (solo se revelan tras /check).
class SimQuestion {
  final int id;
  final String statement;
  final String? subject;
  final String? topic;
  final List<String> options;
  final bool hasImage;
  final String? imageUrl;

  const SimQuestion({
    required this.id,
    required this.statement,
    this.subject,
    this.topic,
    required this.options,
    this.hasImage = false,
    this.imageUrl,
  });

  factory SimQuestion.fromJson(Map<String, dynamic> j) => SimQuestion(
        id: (j['id'] as num).toInt(),
        statement: (j['statement'] ?? '') as String,
        subject: j['subject'] as String?,
        topic: j['topic'] as String?,
        options: ((j['options'] ?? const []) as List)
            .map((e) => '$e')
            .toList(),
        hasImage: (j['has_image'] ?? false) as bool,
        imageUrl: j['image_url'] as String?,
      );
}

/// Corrección de una pregunta del simulacro (POST /check).
class SimResult {
  final int questionId;
  final int correctIndex; // 0-based
  final String? explanation;
  final bool isCorrect;

  /// Resultado ternario del backend: 'correct' | 'wrong' | 'blank'.
  final String? result;

  /// La opción que se eligió (0-based), si el servidor la devuelve (en `/finish` y `/resume`).
  final int? selectedIndex;

  /// El Ministerio la anuló: no puntúa, se contestara lo que se contestara.
  final bool anulada;

  const SimResult({
    required this.questionId,
    required this.correctIndex,
    this.explanation,
    required this.isCorrect,
    this.result,
    this.selectedIndex,
    this.anulada = false,
  });

  bool get isBlank => result == 'blank';

  factory SimResult.fromJson(Map<String, dynamic> j) => SimResult(
        questionId: (j['questionId'] as num).toInt(),
        correctIndex: ((j['correctIndex'] ?? -1) as num).toInt(),
        explanation: j['explanation'] as String?,
        isCorrect: (j['isCorrect'] ?? false) as bool,
        result: j['result'] as String?,
        selectedIndex: j['selectedIndex'] is num ? (j['selectedIndex'] as num).toInt() : null,
        anulada: j['anulada'] == true,
      );
}

/// Universidad para el onboarding (GET /api/profile/universities).
class University {
  final int id;
  final String name;
  final String country;

  const University({required this.id, required this.name, required this.country});

  factory University.fromJson(Map<String, dynamic> j) => University(
        id: (j['id'] as num).toInt(),
        name: (j['name'] ?? '') as String,
        country: (j['country'] ?? '') as String,
      );
}

/// Especialidad MIR para el onboarding (GET /api/profile/mir-specialties).
class MirSpecialty {
  final int id;
  final String name;

  const MirSpecialty({required this.id, required this.name});

  factory MirSpecialty.fromJson(Map<String, dynamic> j) => MirSpecialty(
        id: (j['id'] as num).toInt(),
        name: (j['name'] ?? '') as String,
      );
}

/// Mazo en la papelera (GET .../decks/trash).
class DeckTrashEntry {
  final String id;
  final String name;
  final DateTime? deletedAt;
  final DateTime? purgeAt;

  const DeckTrashEntry({
    required this.id,
    required this.name,
    this.deletedAt,
    this.purgeAt,
  });

  factory DeckTrashEntry.fromJson(Map<String, dynamic> json) => DeckTrashEntry(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? 'Mazo') as String,
        deletedAt: DateTime.tryParse(json['deleted_at']?.toString() ?? ''),
        purgeAt: DateTime.tryParse(json['purge_at']?.toString() ?? ''),
      );
}

/// Un simulacro guardado en el historial.
///
/// Ojo: el backend solo crea la fila si el simulacro se terminó y tenía al
/// menos 50 respuestas persistidas, así que aquí nunca aparecen los tests
/// cortos ni los abandonados.
class SimSession {
  final String id;
  final String mode;
  final int totalQuestions;
  final int correctCount;
  final int wrongCount;
  final int blankCount;
  final int timeSpentSeconds;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final List<String> subjects;

  /// normal | smart (a tu medida) | exam (modo examen).
  final String kind;

  /// Aciertos − fallos/3 y nota sobre 10, calculadas en la base de datos.
  final double? netas;
  final double? nota;

  const SimSession({
    required this.id,
    required this.mode,
    required this.totalQuestions,
    required this.correctCount,
    required this.wrongCount,
    required this.blankCount,
    required this.timeSpentSeconds,
    this.startedAt,
    this.finishedAt,
    this.subjects = const [],
    this.kind = 'normal',
    this.netas,
    this.nota,
  });

  bool get esExamen => kind == 'exam';

  /// Lo que duró. En un examen el reloj no se para, así que es de principio a fin; en los demás, la suma del
  /// tiempo en cada pregunta.
  int get duracionSegundos {
    final a = startedAt, b = finishedAt;
    if (!esExamen || a == null || b == null || !b.isAfter(a)) return timeSpentSeconds;
    return b.difference(a).inSeconds;
  }

  double get accuracy =>
      totalQuestions > 0 ? correctCount / totalQuestions : 0;

  static int _int(dynamic v) => v is num ? v.toInt() : 0;

  static DateTime? _date(dynamic v) =>
      v is String ? DateTime.tryParse(v)?.toLocal() : null;

  factory SimSession.fromJson(Map<String, dynamic> j) => SimSession(
        id: '${j['id']}',
        mode: (j['mode'] ?? 'immediate') as String,
        totalQuestions: _int(j['total_questions']),
        correctCount: _int(j['correct_count']),
        wrongCount: _int(j['wrong_count']),
        blankCount: _int(j['blank_count']),
        timeSpentSeconds: _int(j['time_spent_seconds']),
        startedAt: _date(j['started_at']),
        finishedAt: _date(j['finished_at']),
        subjects: ((j['subjects'] ?? const []) as List)
            .map((e) => '$e')
            .toList(),
        kind: (j['kind'] ?? 'normal') as String,
        netas: j['netas'] is num ? (j['netas'] as num).toDouble() : null,
        nota: j['nota'] is num ? (j['nota'] as num).toDouble() : null,
      );
}

/// Un día del calendario de simulacros (para el mapa de calor).
class SimCalendarDay {
  final DateTime day;
  final int sessionCount;
  final int totalQuestions;
  final int correctCount;
  final double accuracy;

  const SimCalendarDay({
    required this.day,
    required this.sessionCount,
    required this.totalQuestions,
    required this.correctCount,
    required this.accuracy,
  });

  factory SimCalendarDay.fromJson(Map<String, dynamic> j) => SimCalendarDay(
        day: DateTime.parse(j['day'] as String),
        sessionCount: SimSession._int(j['session_count']),
        totalQuestions: SimSession._int(j['total_questions']),
        correctCount: SimSession._int(j['correct_count']),
        accuracy: (j['accuracy'] is num)
            ? (j['accuracy'] as num).toDouble()
            : 0,
      );
}

/// El repaso completo de un simulacro pasado: las mismas tres listas que
/// consume la rejilla de resultados en vivo.
class SimHistoryDetail {
  final List<SimQuestion> questions;
  final List<int?> answers;
  final List<SimResult?> results;

  const SimHistoryDetail({
    required this.questions,
    required this.answers,
    required this.results,
  });
}

// ==========================
// FLASHCARDS PERSONALIZADAS
// ==========================
//
// Los GRUPOS de flashcards son mazos con kind='flashcards' en el backend, pero
// tienen sus propios endpoints (/api/studio/flashcard-decks) para no mezclarse
// con la biblioteca de mazos de preguntas. El ESTUDIO reutiliza el motor SRS de
// los mazos (start-session / log / end) más una cola propia. Nada de esto
// cuenta para las estadísticas globales del usuario.

/// Los cuatro cubos del motor SRS, con los mismos nombres que los mazos de
/// preguntas. El servidor los deriva (flashcardStatus de studio.js).
enum FlashStatus { nueva, failed, learning, mastered }

FlashStatus _flashStatus(dynamic v) => switch (v) {
      'failed' => FlashStatus.failed,
      'learning' => FlashStatus.learning,
      'mastered' => FlashStatus.mastered,
      _ => FlashStatus.nueva,
    };

int _flashInt(dynamic v) => v is num && v.isFinite ? v.toInt() : 0;

/// Reparto de un grupo (o de un tema) en los cuatro cubos.
class FlashSummary {
  final int nuevas;
  final int failed;
  final int learning;
  final int mastered;

  const FlashSummary({this.nuevas = 0, this.failed = 0, this.learning = 0, this.mastered = 0});

  factory FlashSummary.fromJson(Map<String, dynamic>? j) => j == null
      ? const FlashSummary()
      : FlashSummary(
          nuevas: _flashInt(j['new']),
          failed: _flashInt(j['failed']),
          learning: _flashInt(j['learning']),
          mastered: _flashInt(j['mastered']),
        );

  int of(FlashStatus s) => switch (s) {
        FlashStatus.nueva => nuevas,
        FlashStatus.failed => failed,
        FlashStatus.learning => learning,
        FlashStatus.mastered => mastered,
      };
}

/// Un grupo de flashcards del usuario.
class FlashDeck {
  final String id;
  final String name;
  final String? description;
  final String? color;
  final String? icon;
  final int totalCards;

  /// Pendientes de repasar: nuevas, falladas o vencidas.
  final int dueCards;

  /// Vencidas que ya se vieron alguna vez (dueCards menos las nuevas).
  final int dueReviewCards;
  final FlashSummary summary;

  /// Carpeta del grupo (null = «Sin clasificar»).
  final int? folderSubjectId;
  final int? folderTopicId;

  const FlashDeck({
    required this.id,
    required this.name,
    this.description,
    this.color,
    this.icon,
    this.totalCards = 0,
    this.dueCards = 0,
    this.dueReviewCards = 0,
    this.summary = const FlashSummary(),
    this.folderSubjectId,
    this.folderTopicId,
  });

  /// Lo que toca repasar sin contar nuevas ni falladas (la tercera columna de
  /// la lista): así ninguna tarjeta sale en dos columnas.
  int get repasos => dueReviewCards - summary.failed < 0 ? 0 : dueReviewCards - summary.failed;

  /// Dominio: qué parte de sus tarjetas están dominadas (0-100).
  int get dominio => totalCards <= 0 ? 0 : (summary.mastered * 100 / totalCards).round();

  factory FlashDeck.fromJson(Map<String, dynamic> j) => FlashDeck(
        id: '${j['id']}',
        name: (j['name'] ?? '') as String,
        description: j['description'] as String?,
        color: j['color'] as String?,
        icon: j['icon'] as String?,
        totalCards: _flashInt(j['totalCards']),
        dueCards: _flashInt(j['dueCards']),
        dueReviewCards: _flashInt(j['dueReviewCards']),
        summary: FlashSummary.fromJson(j['summary'] is Map ? Map<String, dynamic>.from(j['summary'] as Map) : null),
        folderSubjectId: j['folder_subject_id'] is num ? (j['folder_subject_id'] as num).toInt() : null,
        folderTopicId: j['folder_topic_id'] is num ? (j['folder_topic_id'] as num).toInt() : null,
      );
}

/// De dónde sale una tarjeta de la IA: archivo, página o diapositiva, rama del
/// mapa y un trozo corto del texto. Todo opcional.
class FlashSource {
  final String? name;
  final int? page;
  final String? unit;
  final String? mapId;
  final String? nodeId;
  final String? snippet;

  const FlashSource({this.name, this.page, this.unit, this.mapId, this.nodeId, this.snippet});

  static FlashSource? fromJson(dynamic j) {
    if (j is! Map) return null;
    String? txt(dynamic v) => v is String && v.trim().isNotEmpty ? v : null;
    final s = FlashSource(
      name: txt(j['name']),
      page: j['page'] is num ? (j['page'] as num).toInt() : null,
      unit: j['unit'] == 'diapositiva' ? 'diapositiva' : (j['unit'] == 'pagina' ? 'pagina' : null),
      mapId: txt(j['mapId']),
      nodeId: txt(j['nodeId']),
      snippet: txt(j['snippet']),
    );
    return s.name == null && s.page == null && s.mapId == null && s.snippet == null ? null : s;
  }

  /// «Tema 03 Vasculitis.pdf · pág. 12» (o «· diapositiva 4»).
  String get lugar {
    final donde = page != null ? '${unit == 'diapositiva' ? 'diapositiva' : 'pág.'} $page' : '';
    return [name ?? '', donde].where((x) => x.isNotEmpty).join(' · ');
  }
}

/// Una tarjeta: anverso y reverso, con su estado de repaso.
class Flashcard {
  /// Id del `deck_item`, que es con el que se registra el repaso.
  final int itemId;
  final String flashcardId;
  final String front;
  final String back;
  final String? topic;

  /// Dificultad del CONTENIDO (1 fácil … 4 demencial); null en las tarjetas
  /// sin nivel. No es la «difficulty» de FSRS, que la calcula el repaso.
  final int? level;
  final bool aiGenerated;
  final FlashSource? source;
  final FlashStatus status;
  final bool isDue;
  final DateTime? nextDueAt;
  final int totalReviews;

  const Flashcard({
    required this.itemId,
    required this.flashcardId,
    required this.front,
    required this.back,
    this.topic,
    this.level,
    this.aiGenerated = false,
    this.source,
    this.status = FlashStatus.nueva,
    this.isDue = true,
    this.nextDueAt,
    this.totalReviews = 0,
  });

  /// El tema como clave ('' = sin tema).
  String get tema => (topic ?? '').trim();

  /// Copia con otro texto o nivel. El nivel va envuelto para poder quitarlo
  /// (`level: () => null`).
  Flashcard copyWith({String? front, String? back, int? Function()? level}) => Flashcard(
        itemId: itemId,
        flashcardId: flashcardId,
        front: front ?? this.front,
        back: back ?? this.back,
        topic: topic,
        level: level != null ? level() : this.level,
        aiGenerated: aiGenerated,
        source: source,
        status: status,
        isDue: isDue,
        nextDueAt: nextDueAt,
        totalReviews: totalReviews,
      );

  /// Nivel válido (1-4) o null.
  static int? levelDe(dynamic v) => v is num && v == v.toInt() && v >= 1 && v <= 4 ? v.toInt() : null;

  factory Flashcard.fromJson(Map<String, dynamic> j) => Flashcard(
        itemId: _flashInt(j['itemId']),
        flashcardId: '${j['flashcardId']}',
        front: (j['front'] ?? '') as String,
        back: (j['back'] ?? '') as String,
        topic: j['topic'] as String?,
        level: levelDe(j['level']),
        aiGenerated: j['aiGenerated'] == true,
        source: FlashSource.fromJson(j['source']),
        status: _flashStatus(j['status']),
        isDue: j['isDue'] != false,
        nextDueAt: j['nextDueAt'] is String ? DateTime.tryParse(j['nextDueAt'] as String) : null,
        totalReviews: _flashInt(j['totalReviews']),
      );
}

/// Lo que pasaría con la tarjeta si se respondiera con un grado. Lo calcula el
/// servidor al servirla: el botón nunca promete una fecha que no vaya a cumplir.
class GradePreview {
  final int scheduledDays;
  final DateTime due;

  const GradePreview(this.scheduledDays, this.due);

  static Map<int, GradePreview> mapFromJson(dynamic raw) {
    final out = <int, GradePreview>{};
    if (raw is! Map) return out;
    for (final g in const [1, 2, 3, 4]) {
      final p = raw['$g'];
      if (p is! Map) continue;
      final due = p['due'] is String ? DateTime.tryParse(p['due'] as String) : null;
      if (due == null) continue;
      out[g] = GradePreview(_flashInt(p['scheduledDays']), due);
    }
    return out;
  }
}

/// Cómo termina cada petición a la cola de estudio.
enum FlashNextKind { card, done, expired, limit }

class FlashNext {
  final FlashNextKind kind;
  final Flashcard? card;

  /// Los cuatro futuros posibles de [card] (por grado, 1-4).
  final Map<int, GradePreview> preview;

  const FlashNext(this.kind, [this.card, this.preview = const {}]);
}
