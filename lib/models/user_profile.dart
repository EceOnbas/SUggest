/// The private profile filled in during profile setup. Only its owner can
/// see it; the app adds it to anonymous totals only.
class UserProfile {
  const UserProfile({
    this.major,
    this.doubleMajor,
    this.minor,
    this.classYear,
    this.currentTerm,
    this.startTerm,
    this.coursesTaken = const [],
    this.exchanges = const [],
  });

  /// Every field is optional: each setup step can be skipped.
  final String? major;
  final String? doubleMajor;
  final String? minor;

  /// "1" to "4", or "5+".
  final String? classYear;
  final String? currentTerm;
  final String? startTerm;
  final List<TakenCourse> coursesTaken;

  /// The student's outgoing exchange experiences, at most one for each
  /// [ExchangeProgram]. Empty when they have not been on exchange.
  final List<ExchangeInfo> exchanges;

  /// The experience for [program], or null when there is none.
  ExchangeInfo? exchangeFor(ExchangeProgram program) {
    for (final e in exchanges) {
      if (e.program == program) return e;
    }
    return null;
  }

  /// A copy with the program step's answers. Unlike [copyWith], a null
  /// here clears the field (the user picked "None").
  UserProfile withProgram({
    String? major,
    String? doubleMajor,
    String? minor,
  }) => UserProfile(
    major: major,
    doubleMajor: doubleMajor,
    minor: minor,
    classYear: classYear,
    currentTerm: currentTerm,
    startTerm: startTerm,
    coursesTaken: coursesTaken,
    exchanges: exchanges,
  );

  /// A copy with the year step's answers.
  UserProfile withYear({
    String? classYear,
    String? currentTerm,
    String? startTerm,
  }) => UserProfile(
    major: major,
    doubleMajor: doubleMajor,
    minor: minor,
    classYear: classYear,
    currentTerm: currentTerm,
    startTerm: startTerm,
    coursesTaken: coursesTaken,
    exchanges: exchanges,
  );

  /// A copy with the exchange step's answers; an empty list means
  /// "Not yet".
  UserProfile withExchanges(List<ExchangeInfo> exchanges) => UserProfile(
    major: major,
    doubleMajor: doubleMajor,
    minor: minor,
    classYear: classYear,
    currentTerm: currentTerm,
    startTerm: startTerm,
    coursesTaken: coursesTaken,
    exchanges: exchanges,
  );

  UserProfile copyWith({
    String? major,
    String? doubleMajor,
    String? minor,
    String? classYear,
    String? currentTerm,
    String? startTerm,
    List<TakenCourse>? coursesTaken,
    List<ExchangeInfo>? exchanges,
  }) => UserProfile(
    major: major ?? this.major,
    doubleMajor: doubleMajor ?? this.doubleMajor,
    minor: minor ?? this.minor,
    classYear: classYear ?? this.classYear,
    currentTerm: currentTerm ?? this.currentTerm,
    startTerm: startTerm ?? this.startTerm,
    coursesTaken: coursesTaken ?? this.coursesTaken,
    exchanges: exchanges ?? this.exchanges,
  );

  /// The fields stored in the `users/{uid}` document. The auth service
  /// adds `email`, `handle` and `setupDone` next to them.
  Map<String, dynamic> toMap() => {
    'major': major,
    'doubleMajor': doubleMajor,
    'minor': minor,
    'classYear': classYear,
    'currentTerm': currentTerm,
    'startTerm': startTerm,
    'coursesTaken': [for (final c in coursesTaken) c.toMap()],
    'exchanges': [for (final e in exchanges) e.toMap()],
  };

  /// Reads a `users/{uid}` document. Missing or wrong fields become null
  /// or an empty list, so an old or half-written document never crashes
  /// the app.
  factory UserProfile.fromMap(Map<String, dynamic> map) => UserProfile(
    major: _textOrNull(map['major']),
    doubleMajor: _textOrNull(map['doubleMajor']),
    minor: _textOrNull(map['minor']),
    classYear: _textOrNull(map['classYear']),
    currentTerm: _textOrNull(map['currentTerm']),
    startTerm: _textOrNull(map['startTerm']),
    coursesTaken: _mapsIn(map['coursesTaken'])
        .map(TakenCourse.fromMap)
        .toList(),
    // An exchange without a known program can't be shown, so it is left
    // out instead of guessed.
    exchanges: _mapsIn(map['exchanges'])
        .where((e) => ExchangeProgram.byName(e['program']) != null)
        .map(ExchangeInfo.fromMap)
        .toList(),
  );
}

/// [value] when it is a non-empty string, otherwise null.
String? _textOrNull(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

/// [value] when it is a string, otherwise ''.
String _text(Object? value) => value is String ? value : '';

/// The maps inside a Firestore list field. Anything that is not a list of
/// maps gives an empty list.
List<Map<String, dynamic>> _mapsIn(Object? value) => [
  if (value is List)
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
];

/// A course the student finished, with the term and instructor so their
/// reviews stay accurate. Shown as a card in "Courses you've taken".
class TakenCourse {
  const TakenCourse({
    required this.courseName,
    required this.term,
    required this.instructor,
  });

  /// For example "CS 204 Advanced Programming".
  final String courseName;
  final String term;
  final String instructor;

  Map<String, dynamic> toMap() => {
    'courseName': courseName,
    'term': term,
    'instructor': instructor,
  };

  factory TakenCourse.fromMap(Map<String, dynamic> map) => TakenCourse(
    courseName: _text(map['courseName']),
    term: _text(map['term']),
    instructor: _text(map['instructor']),
  );
}

/// The two kinds of outgoing exchange. A student may have done both.
enum ExchangeProgram {
  erasmus('Erasmus'),
  exchange('Exchange');

  const ExchangeProgram(this.label);
  final String label;

  /// The program saved under [name] (for example "erasmus"), or null.
  static ExchangeProgram? byName(Object? name) {
    for (final program in values) {
      if (program.name == name) return program;
    }
    return null;
  }
}

/// One outgoing exchange experience: where and when.
class ExchangeInfo {
  const ExchangeInfo({
    required this.hostUniversity,
    required this.term,
    required this.program,
  });

  final String hostUniversity;
  final String term;
  final ExchangeProgram program;

  /// The program is saved by its name, for example "erasmus".
  Map<String, dynamic> toMap() => {
    'hostUniversity': hostUniversity,
    'term': term,
    'program': program.name,
  };

  /// An unknown program reads as [ExchangeProgram.exchange];
  /// [UserProfile.fromMap] skips those entries before calling this.
  factory ExchangeInfo.fromMap(Map<String, dynamic> map) => ExchangeInfo(
    hostUniversity: _text(map['hostUniversity']),
    term: _text(map['term']),
    program: ExchangeProgram.byName(map['program']) ?? ExchangeProgram.exchange,
  );
}
