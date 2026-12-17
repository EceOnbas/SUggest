import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../models/review_topic.dart';

/// How each [ReviewTopic] is shown when a student rates one course from
/// 1 to 5 on the Write Review screen.
extension RatingScale on ReviewTopic {
  /// The order the four ratings appear in on screen.
  static const order = [
    ReviewTopic.difficulty,
    ReviewTopic.workload,
    ReviewTopic.instructor,
    ReviewTopic.attendance,
  ];

  /// Title above the 1–5 picker, for example "Instructor Quality".
  String get ratingTitle => switch (this) {
    ReviewTopic.difficulty => 'Difficulty',
    ReviewTopic.workload => 'Workload',
    ReviewTopic.instructor => 'Instructor Quality',
    ReviewTopic.attendance => 'Attendance Requirement',
  };

  /// The word for [score], for example 4 difficulty is "Fairly hard".
  /// It is the course page's word ([ReviewTopic.wordFor]) with a capital
  /// letter, so both pages describe a score the same way.
  String wordForScore(int score) {
    final word = wordFor(score.clamp(1, 5).toDouble());
    return word[0].toUpperCase() + word.substring(1);
  }
}

/// One review written by the signed-in student, as listed under
/// "My Reviews". Only its owner sees the dates and the edit buttons.
class MyReview {
  const MyReview({
    required this.id,
    required this.courseCode,
    required this.courseTitle,
    required this.term,
    required this.instructor,
    required this.ratings,
    required this.posted,
    this.edited,
    this.tags = const [],
    this.feedback = '',
    this.authorMajor,
  });

  final String id;

  /// For example "CS 310".
  final String courseCode;
  final String courseTitle;
  final String term;
  final String instructor;

  /// A score from 1 to 5 for every [ReviewTopic].
  final Map<ReviewTopic, int> ratings;

  /// What the review talks about, the same topics the course page
  /// filters by.
  final List<ReviewTopic> tags;

  /// The written feedback; it may be empty.
  final String feedback;
  final DateTime posted;

  /// Null until the review is edited.
  final DateTime? edited;

  /// The author's major when the review was written, or null. The
  /// course page shows only totals ("Who takes it"), never one
  /// student's major.
  final String? authorMajor;

  /// "CS 310 · Mobile Application Development".
  String get courseLabel => '$courseCode · $courseTitle';

  /// The newest of posted and edited; the list is sorted by it.
  DateTime get lastChanged => edited ?? posted;

  /// What the My Reviews search looks in: course, term and instructor.
  String get searchText => '$courseLabel $term $instructor';

  /// The review as a Firestore document in `reviews`. The repository
  /// adds the author's `uid` and `authorHandle`.
  Map<String, dynamic> toMap() => {
    'courseCode': courseCode,
    'courseTitle': courseTitle,
    'term': term,
    'instructor': instructor,
    'ratings': {for (final e in ratings.entries) e.key.name: e.value},
    'tags': [for (final t in tags) t.name],
    'feedback': feedback,
    'posted': Timestamp.fromDate(posted),
    'edited': edited == null ? null : Timestamp.fromDate(edited!),
    'authorMajor': authorMajor,
  };

  /// Reads a `reviews` document. [id] is the document id. Missing or
  /// wrong fields get empty defaults, so a broken document never crashes
  /// the list.
  factory MyReview.fromMap(Map<String, dynamic> map, {String id = ''}) {
    return MyReview(
      id: id,
      courseCode: (map['courseCode'] as String?) ?? '',
      courseTitle: (map['courseTitle'] as String?) ?? '',
      term: (map['term'] as String?) ?? '',
      instructor: (map['instructor'] as String?) ?? '',
      ratings: ReviewTopic.scoresFrom(map['ratings']),
      tags: ReviewTopic.listFrom(map['tags']),
      feedback: (map['feedback'] as String?) ?? '',
      posted: _date(map['posted']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      edited: _date(map['edited']),
      authorMajor: _textOrNull(map['authorMajor']),
    );
  }

  static String? _textOrNull(Object? value) =>
      value is String && value.trim().isNotEmpty ? value : null;

  static DateTime? _date(Object? value) => switch (value) {
    Timestamp() => value.toDate(),
    DateTime() => value,
    _ => null,
  };

  /// A copy after editing. The course cannot change, and the author's
  /// major stays the one they had when they wrote it.
  MyReview edit({
    required String term,
    required String instructor,
    required Map<ReviewTopic, int> ratings,
    required List<ReviewTopic> tags,
    required String feedback,
    required DateTime edited,
  }) => MyReview(
    id: id,
    courseCode: courseCode,
    courseTitle: courseTitle,
    term: term,
    instructor: instructor,
    ratings: ratings,
    tags: tags,
    feedback: feedback,
    posted: posted,
    edited: edited,
    authorMajor: authorMajor,
  );
}

/// "Oct 12, 2024".
String formatReviewDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final day = date.day.toString().padLeft(2, '0');
  return '${months[date.month - 1]} $day, ${date.year}';
}
