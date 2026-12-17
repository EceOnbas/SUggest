import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/features/profile/models/my_review.dart';
import 'package:suggest/models/review.dart';
import 'package:suggest/models/review_topic.dart';

void main() {
  final review = MyReview(
    id: 'abc',
    courseCode: 'CS 310',
    courseTitle: 'Mobile Application Development',
    term: 'Fall 2025',
    instructor: 'Instructor A',
    ratings: const {
      ReviewTopic.difficulty: 4,
      ReviewTopic.workload: 3,
      ReviewTopic.instructor: 5,
      ReviewTopic.attendance: 1,
    },
    tags: const [ReviewTopic.instructor, ReviewTopic.workload],
    feedback: 'Great labs.',
    posted: DateTime(2025, 12, 1, 10),
    edited: DateTime(2025, 12, 3, 9),
    authorMajor: 'Economics',
  );

  test('a review is saved with plain names and Timestamps', () {
    final map = review.toMap();
    expect(map['ratings'], {
      'difficulty': 4,
      'workload': 3,
      'instructor': 5,
      'attendance': 1,
    });
    expect(map['tags'], ['instructor', 'workload']);
    expect(map['posted'], Timestamp.fromDate(DateTime(2025, 12, 1, 10)));
    expect(map['edited'], isA<Timestamp>());
    expect(map.containsKey('id'), isFalse);
  });

  test('MyReview.fromMap reads back what toMap wrote', () {
    final back = MyReview.fromMap(review.toMap(), id: 'abc');
    expect(back.id, 'abc');
    expect(back.courseLabel, review.courseLabel);
    expect(back.term, review.term);
    expect(back.instructor, review.instructor);
    expect(back.ratings, review.ratings);
    expect(back.tags, review.tags);
    expect(back.feedback, review.feedback);
    expect(back.posted, review.posted);
    expect(back.edited, review.edited);
    expect(back.authorMajor, 'Economics');
  });

  test('Review.fromMap reads the same document for the course page', () {
    final shown = Review.fromMap({
      ...review.toMap(),
      'authorHandle': 'night_owl',
    }, id: 'abc');
    expect(shown.id, 'abc');
    expect(shown.courseCode, 'CS 310');
    expect(shown.text, 'Great labs.');
    expect(shown.topics, [ReviewTopic.instructor, ReviewTopic.workload]);
    expect(shown.authorHandle, 'night_owl');
    expect(shown.ratings, review.ratings);
    expect(shown.authorMajor, 'Economics');
  });

  test('missing or wrong fields never crash', () {
    final empty = MyReview.fromMap({});
    expect(empty.courseCode, '');
    expect(empty.ratings, isEmpty);
    expect(empty.tags, isEmpty);
    expect(empty.edited, isNull);
    expect(empty.authorMajor, isNull);
    expect(Review.fromMap({'authorMajor': ' '}).authorMajor, isNull);

    final odd = MyReview.fromMap({
      'courseCode': null,
      'ratings': {'difficulty': 9, 'workload': 'high', 'unknown': 2},
      'tags': ['workload', 'nonsense', 3],
      'posted': 'yesterday',
    });
    expect(odd.courseCode, '');
    expect(odd.ratings, {ReviewTopic.difficulty: 5});
    expect(odd.tags, [ReviewTopic.workload]);

    final course = Review.fromMap({'tags': 'workload'});
    expect(course.text, '');
    expect(course.topics, isEmpty);
    expect(course.authorHandle, isNull);
  });
}
