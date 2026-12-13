import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/models/user_profile.dart';

void main() {
  const profile = UserProfile(
    major: 'Computer Science and Engineering',
    minor: 'Business Analytics',
    classYear: '3',
    currentTerm: 'Fall 2026',
    startTerm: 'Fall 2024',
    coursesTaken: [
      TakenCourse(
        courseName: 'CS 204 Advanced Programming',
        term: 'Spring 2025',
        instructor: 'Instructor A',
      ),
    ],
    exchanges: [
      ExchangeInfo(
        hostUniversity: 'TU Delft',
        term: 'Spring 2026',
        program: ExchangeProgram.erasmus,
      ),
    ],
  );

  test('a profile is saved with plain names', () {
    final map = profile.toMap();
    expect(map['major'], 'Computer Science and Engineering');
    expect(map['doubleMajor'], isNull);
    expect(map['coursesTaken'], [
      {
        'courseName': 'CS 204 Advanced Programming',
        'term': 'Spring 2025',
        'instructor': 'Instructor A',
      },
    ]);
    expect(map['exchanges'], [
      {
        'hostUniversity': 'TU Delft',
        'term': 'Spring 2026',
        'program': 'erasmus',
      },
    ]);
  });

  test('a saved profile reads back the same', () {
    final back = UserProfile.fromMap(profile.toMap());
    expect(back.major, profile.major);
    expect(back.doubleMajor, isNull);
    expect(back.minor, profile.minor);
    expect(back.classYear, '3');
    expect(back.currentTerm, 'Fall 2026');
    expect(back.startTerm, 'Fall 2024');
    expect(back.coursesTaken.single.courseName, 'CS 204 Advanced Programming');
    expect(back.coursesTaken.single.instructor, 'Instructor A');
    expect(back.exchanges.single.hostUniversity, 'TU Delft');
    expect(back.exchanges.single.program, ExchangeProgram.erasmus);
  });

  test('an empty document gives an empty profile', () {
    final empty = UserProfile.fromMap(const {});
    expect(empty.major, isNull);
    expect(empty.classYear, isNull);
    expect(empty.coursesTaken, isEmpty);
    expect(empty.exchanges, isEmpty);
  });

  test('wrong or broken fields never crash', () {
    final odd = UserProfile.fromMap({
      'major': 42,
      'classYear': '',
      'coursesTaken': [
        {'courseName': 'MATH 101'},
        'not a map',
        {'term': null, 'instructor': 7},
      ],
      'exchanges': [
        {'hostUniversity': 'Uni', 'program': 'spaceProgram'},
        {'hostUniversity': 'KTH', 'program': 'exchange'},
      ],
    });
    expect(odd.major, isNull);
    expect(odd.classYear, isNull);
    expect(odd.coursesTaken, hasLength(2));
    expect(odd.coursesTaken.first.courseName, 'MATH 101');
    expect(odd.coursesTaken.first.term, '');
    expect(odd.coursesTaken.last.instructor, '');
    expect(odd.exchanges.single.hostUniversity, 'KTH');
    expect(odd.exchanges.single.program, ExchangeProgram.exchange);

    final notLists = UserProfile.fromMap({
      'coursesTaken': 'CS 310',
      'exchanges': {'program': 'erasmus'},
    });
    expect(notLists.coursesTaken, isEmpty);
    expect(notLists.exchanges, isEmpty);
  });
}
