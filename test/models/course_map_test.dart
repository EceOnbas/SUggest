import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/data/mock_data.dart';
import 'package:suggest/features/home/catalog_repository.dart';
import 'package:suggest/models/course.dart';

void main() {
  test('every starter course survives a trip through Firestore', () {
    for (final course in MockData.courses) {
      final back = Course.fromMap(course.toMap());
      expect(back.toMap(), course.toMap(), reason: course.code);
    }
  });

  test('a section keeps its lab, or has none', () {
    const withLab = CourseSection(
      id: 'A',
      instructor: 'Instructor A',
      lectureTimes: 'Mon 10:40',
      crn: '10001',
      labId: 'A1',
      labTimes: 'Fri 13:40',
    );
    final back = CourseSection.fromMap(withLab.toMap());
    expect(back.labId, 'A1');
    expect(back.labTimes, 'Fri 13:40');

    final noLab = CourseSection.fromMap({
      'id': 'B',
      'instructor': 'Instructor B',
      'lectureTimes': 'Tue 8:40',
      'crn': '10002',
    });
    expect(noLab.labId, isNull);
    expect(noLab.labTimes, isNull);
  });

  test('ratings are not stored with the course', () {
    final map = MockData.courses.first.toMap();
    expect(map.containsKey('ratings'), isFalse);
    expect(map.containsKey('majorShares'), isFalse);
    expect(map.containsKey('instructorRatings'), isFalse);
  });

  test('a broken document gives empty values instead of crashing', () {
    final course = Course.fromMap({
      'code': 'CS 999',
      'suCredits': '3',
      'prerequisites': ['CS 201', 7],
      'sections': ['not a map'],
    });
    expect(course.code, 'CS 999');
    expect(course.title, '');
    expect(course.suCredits, 0);
    expect(course.prerequisites, ['CS 201']);
    expect(course.sections, isEmpty);
    expect(course.syllabusTerm, isNull);
  });

  test('document ids are made from the course code', () {
    expect(FirestoreCatalogRepository.documentId('CS 310'), 'cs-310');
    expect(FirestoreCatalogRepository.documentId('MATH 102'), 'math-102');
  });
}
