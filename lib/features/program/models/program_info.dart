/// The three kinds of program a student can be in.
enum ProgramType {
  major('Major'),
  doubleMajor('Double major'),
  minor('Minor');

  const ProgramType(this.label);

  /// Text shown on screen.
  final String label;
}

/// Which program page to open: the program's name and its type.
///
/// Passed as the argument of `AppRoutes.program`.
class ProgramRef {
  const ProgramRef({required this.name, required this.type});

  /// For example "Computer Science and Engineering".
  final String name;
  final ProgramType type;
}

/// One term of a program's usual route, for example
/// "Year 2, Fall" with the courses most students take then.
class RouteTerm {
  const RouteTerm({required this.label, required this.courseCodes});

  final String label;

  /// Course codes, for example "CS 204".
  final List<String> courseCodes;

  Map<String, dynamic> toMap() => {'label': label, 'courseCodes': courseCodes};

  /// Firestore returns lists as `List<dynamic>`, so the codes are
  /// filtered to strings instead of cast. Missing fields become empty.
  factory RouteTerm.fromMap(Map<String, dynamic> map) => RouteTerm(
    label: (map['label'] as String?) ?? '',
    courseCodes: _strings(map['courseCodes']),
  );
}

/// A program as stored in the `programs` collection: its name, its type
/// and the usual route through it.
class ProgramInfo {
  const ProgramInfo({
    required this.id,
    required this.name,
    required this.type,
    this.route = const [],
  });

  /// The Firestore document id.
  final String id;

  /// For example "Computer Science and Engineering".
  final String name;
  final ProgramType type;

  /// The usual terms, in order. Empty if none is written out yet.
  final List<RouteTerm> route;

  /// What the program page needs to open this program.
  ProgramRef get ref => ProgramRef(name: name, type: type);

  /// The program as a `programs` document. The type is stored by its
  /// name, for example "doubleMajor", because Firestore cannot store an
  /// enum.
  Map<String, dynamic> toMap() => {
    'name': name,
    'type': type.name,
    'route': [for (final t in route) t.toMap()],
  };

  /// Reads a `programs` document. [id] is the document id. An unknown
  /// type becomes a major, and broken route entries are skipped.
  factory ProgramInfo.fromMap(Map<String, dynamic> map, {String id = ''}) {
    final rawRoute = map['route'];
    return ProgramInfo(
      id: id,
      name: (map['name'] as String?) ?? '',
      type: ProgramType.values.asNameMap()[map['type']] ?? ProgramType.major,
      route: [
        if (rawRoute is List)
          for (final t in rawRoute)
            if (t is Map) RouteTerm.fromMap(Map<String, dynamic>.from(t)),
      ],
    );
  }
}

List<String> _strings(Object? value) =>
    value is List ? value.whereType<String>().toList() : const [];
