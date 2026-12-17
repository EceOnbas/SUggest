/// The four things students rate a course on. Also used as review tags
/// and as the topic chips on the Reviews tab.
enum ReviewTopic {
  difficulty('Difficulty'),
  instructor('Instructor'),
  attendance('Attendance'),
  workload('Workload');

  const ReviewTopic(this.label);

  /// Text shown on screen.
  final String label;

  /// The topics named in a Firestore list such as `["workload"]`, in
  /// enum order. Unknown names are skipped.
  static List<ReviewTopic> listFrom(Object? names) {
    if (names is! List) return const [];
    return [
      for (final topic in values)
        if (names.contains(topic.name)) topic,
    ];
  }

  /// The scores in a Firestore map such as `{"difficulty": 4}`, each
  /// from 1 to 5. Unknown names and non-numbers are skipped.
  static Map<ReviewTopic, int> scoresFrom(Object? map) {
    if (map is! Map) return const {};
    return Map.unmodifiable({
      for (final topic in values)
        if (map[topic.name] case final num score)
          topic: score.toInt().clamp(1, 5),
    });
  }

  /// A short word for an average rating, for example 3.6 difficulty is
  /// "fairly hard". Ratings are on the 1–5 scale.
  String wordFor(double average) {
    final words = switch (this) {
      ReviewTopic.difficulty => const [
        'very easy',
        'easy',
        'moderate',
        'fairly hard',
        'hard',
      ],
      ReviewTopic.instructor => const [
        'poor',
        'weak',
        'okay',
        'good',
        'excellent',
      ],
      ReviewTopic.attendance => const [
        'not taken',
        'rarely taken',
        'sometimes taken',
        'often taken',
        'always taken',
      ],
      ReviewTopic.workload => const [
        'very light',
        'light',
        'moderate',
        'fairly heavy',
        'heavy',
      ],
    };
    // Five equal steps between 1 and 5.
    final step = ((average - 1) / 0.8).floor().clamp(0, 4);
    return words[step];
  }
}
