import 'review_topic.dart';

/// A student's review of a course, as shown on the course page.
/// Reviews show no name: only the author's public handle, if any.
class Review {
  const Review({
    required this.id,
    required this.courseCode,
    required this.term,
    required this.instructor,
    required this.text,
    this.topics = const [],
    this.ratings = const {},
    this.authorHandle,
    this.authorMajor,
  });

  final String id;
  final String courseCode;
  final String term;
  final String instructor;
  final String text;

  /// What the review talks about; used by the topic chips.
  final List<ReviewTopic> topics;

  /// The student's score from 1 to 5 for each [ReviewTopic]. The
  /// course's averages are worked out from these.
  final Map<ReviewTopic, int> ratings;

  /// The author's public handle without the "@", for example
  /// "bosphorus_coder". Null for reviews that show no handle.
  final String? authorHandle;

  /// The author's major when they wrote it, or null. Only counted in the
  /// course's "Who takes it" totals, never shown on the review.
  final String? authorMajor;

  /// Reads a `reviews` document, the same one My Profile reads as a
  /// `MyReview`: the written feedback is [text] and the tags are
  /// [topics], the scores are [ratings]. Missing fields get empty
  /// defaults.
  factory Review.fromMap(Map<String, dynamic> map, {String id = ''}) => Review(
    id: id,
    courseCode: (map['courseCode'] as String?) ?? '',
    term: (map['term'] as String?) ?? '',
    instructor: (map['instructor'] as String?) ?? '',
    text: (map['feedback'] as String?) ?? '',
    topics: ReviewTopic.listFrom(map['tags']),
    ratings: ReviewTopic.scoresFrom(map['ratings']),
    authorHandle: map['authorHandle'] as String?,
    authorMajor: switch (map['authorMajor']) {
      final String major when major.trim().isNotEmpty => major,
      _ => null,
    },
  );
}
