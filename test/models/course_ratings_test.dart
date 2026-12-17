import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/data/mock_data.dart';
import 'package:suggest/models/course.dart';
import 'package:suggest/models/review.dart';
import 'package:suggest/models/review_topic.dart';

Review rated(
  Map<ReviewTopic, int> ratings, {
  String instructor = 'Instructor A',
  String term = 'Fall 2026',
  String? major,
}) => Review(
  id: '',
  courseCode: 'CS 310',
  term: term,
  instructor: instructor,
  text: '',
  ratings: ratings,
  authorMajor: major,
);

/// Reviews by authors of the given majors, one each.
List<Review> byMajors(List<String?> majors) => [
  for (final major in majors) rated(const {}, major: major),
];

List<(String, int)> shares(List<Review> reviews) => [
  for (final s in MajorShare.fromReviews(reviews)) (s.major, s.percent),
];

Map<ReviewTopic, int> all(int d, int i, int a, int w) => {
  ReviewTopic.difficulty: d,
  ReviewTopic.instructor: i,
  ReviewTopic.attendance: a,
  ReviewTopic.workload: w,
};

void main() {
  test('averages each topic over the reviews that score all four', () {
    final ratings = CourseRatings.fromReviews([
      rated(all(4, 5, 1, 3)),
      rated(all(2, 4, 2, 4)),
      rated({ReviewTopic.difficulty: 1}), // left out
    ])!;
    expect(ratings.difficulty, 3.0);
    expect(ratings.instructor, 4.5);
    expect(ratings.attendance, 1.5);
    expect(ratings.workload, 3.5);
    expect(ratings.count, 2);
  });

  test('no ratings until a review scores all four topics', () {
    expect(CourseRatings.fromReviews([]), isNull);
    expect(
      CourseRatings.fromReviews([
        rated({ReviewTopic.instructor: 5}),
      ]),
      isNull,
    );
  });

  test('instructor ratings group by instructor and term, newest first', () {
    final list = InstructorTermRating.fromReviews([
      rated({ReviewTopic.instructor: 5}, term: 'Fall 2026'),
      rated(all(3, 2, 3, 3), instructor: 'Instructor B', term: 'Fall 2026'),
      rated({ReviewTopic.instructor: 3}, term: 'Fall 2026'),
      rated({ReviewTopic.instructor: 4}, term: 'Spring 2026'),
      rated({ReviewTopic.difficulty: 4}, term: 'Fall 2025'), // no score
      rated({ReviewTopic.instructor: 4}, instructor: ''), // no instructor
    ]);
    expect(
      [for (final r in list) (r.instructor, r.term, r.rating, r.count)],
      [
        ('Instructor A', 'Fall 2026', 4.0, 2),
        ('Instructor B', 'Fall 2026', 2.0, 1),
        ('Instructor A', 'Spring 2026', 4.0, 1),
      ],
    );
  });

  test('who takes it: each major\'s share, largest first', () {
    expect(shares(byMajors(['Economics', 'Management', 'Economics', null])), [
      ('Economics', 67),
      ('Management', 33),
    ]);
    // Ties go by name.
    expect(shares(byMajors(['Psychology', 'Economics', 'Management'])), [
      ('Economics', 34),
      ('Management', 33),
      ('Psychology', 33),
    ]);
    expect(shares(byMajors([null])), isEmpty);
    expect(shares(const []), isEmpty);
  });

  test('who takes it: past three majors the rest are Other', () {
    expect(shares(byMajors(['A', 'A', 'A', 'B', 'B', 'C', 'C', 'D'])), [
      ('A', 38),
      ('B', 25),
      ('C', 25),
      ('D', 12),
    ]);
    expect(
      shares(byMajors(['A', 'A', 'A', 'A', 'B', 'B', 'B', 'C', 'C', 'D', 'E'])),
      [('A', 37), ('B', 27), ('C', 18), ('Other', 18)],
    );
  });

  test('who takes it: shares add up to 100 and none is 0', () {
    final reviews = byMajors([...List.filled(300, 'A'), 'B', 'C']);
    final result = MajorShare.fromReviews(reviews);
    expect(result.fold(0, (sum, s) => sum + s.percent), 100);
    expect(result.every((s) => s.percent > 0), isTrue);
    expect(shares(reviews), [('A', 98), ('B', 1), ('C', 1)]);
  });

  test('withTotalsFrom keeps the course and replaces the totals', () {
    final course = MockData.cs310.withTotalsFrom([
      rated(all(5, 5, 5, 5), major: 'Economics'),
    ]);
    expect(course.code, MockData.cs310.code);
    expect(course.sections, MockData.cs310.sections);
    expect(course.prerequisites, MockData.cs310.prerequisites);
    expect(course.ratings!.count, 1);
    expect(course.instructorRatings.single.rating, 5.0);
    expect(shares([rated(const {}, major: 'Economics')]), [('Economics', 100)]);
    expect(course.majorShares.single.major, 'Economics');

    final none = MockData.cs310.withTotalsFrom(const []);
    expect(none.ratings, isNull);
    expect(none.instructorRatings, isEmpty);
    expect(none.majorShares, isEmpty);
  });
}
