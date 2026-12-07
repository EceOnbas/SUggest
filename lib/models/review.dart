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
    this.authorHandle,
  });

  final String id;
  final String courseCode;
  final String term;
  final String instructor;
  final String text;

  /// What the review talks about; used by the topic chips.
  final List<ReviewTopic> topics;

  /// The author's public handle without the "@", for example
  /// "bosphorus_coder". Null for reviews that show no handle.
  final String? authorHandle;

  /// Reads a `reviews` document, the same one My Profile reads as a
  /// `MyReview`: the written feedback is [text] and the tags are
  /// [topics]. Missing fields get empty defaults.
  factory Review.fromMap(Map<String, dynamic> map, {String id = ''}) => Review(
    id: id,
    courseCode: (map['courseCode'] as String?) ?? '',
    term: (map['term'] as String?) ?? '',
    instructor: (map['instructor'] as String?) ?? '',
    text: (map['feedback'] as String?) ?? '',
    topics: ReviewTopic.listFrom(map['tags']),
    authorHandle: map['authorHandle'] as String?,
  );
}
