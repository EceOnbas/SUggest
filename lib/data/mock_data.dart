import '../models/course.dart';

/// Fixed content the app picks from: terms, majors, universities and
/// instructors. [courses] is only the starter list that
/// [FirestoreCatalogRepository] uploads to an empty `courses` collection;
/// the app reads the courses from Firestore. Ratings and reviews are not
/// here either: they come from Firestore.
///
/// Instructor names are placeholders ("Instructor A") on purpose: the app
/// shows no real people until it reads the university schedule.
abstract final class MockData {
  static const currentTerm = 'Fall 2026';

  /// Terms students pick from, newest first.
  static const terms = [
    'Fall 2026',
    'Spring 2026',
    'Fall 2025',
    'Spring 2025',
    'Fall 2024',
    'Spring 2024',
    'Fall 2023',
  ];

  static const classYears = ['1', '2', '3', '4', '5+'];

  /// Terms a student can be in right now.
  static const currentTerms = ['Fall 2026', 'Spring 2027'];

  /// Terms a current student may have started in, newest first.
  static const startTerms = [
    'Fall 2026',
    'Spring 2026',
    'Fall 2025',
    'Spring 2025',
    'Fall 2024',
    'Spring 2024',
    'Fall 2023',
    'Fall 2022',
    'Fall 2021',
  ];

  static const majors = [
    'Computer Science and Engineering',
    'Electronics Engineering',
    'Industrial Engineering',
    'Mechatronics Engineering',
    'Molecular Biology, Genetics and Bioengineering',
    'Economics',
    'Management',
    'Psychology',
    'Political Science',
    'Visual Arts and Visual Communication Design',
  ];

  static const doubleMajors = [
    'Mathematics',
    'Economics',
    'Industrial Engineering',
    'Computer Science and Engineering',
  ];

  static const minors = [
    'Business Analytics',
    'Mathematics',
    'Physics',
    'Visual Arts',
    'Philosophy',
  ];

  /// Partner universities for the Exchange program.
  static const hostUniversities = [
    'TU Delft, Netherlands',
    'KU Leuven, Belgium',
    'Politecnico di Milano, Italy',
    'TU Munich, Germany',
    'National University of Singapore',
  ];

  /// Partner universities for Erasmus: the European ones only.
  static const erasmusUniversities = [
    'TU Delft, Netherlands',
    'KU Leuven, Belgium',
    'Politecnico di Milano, Italy',
    'TU Munich, Germany',
  ];

  static const instructors = [
    'Instructor A',
    'Instructor B',
    'Instructor C',
    'Instructor D',
  ];

  static const cs310 = Course(
    code: 'CS 310',
    title: 'Mobile Application Development',
    suCredits: 3,
    ects: 6,
    format: 'lecture and lab',
    faculty: 'Faculty of Engineering and Natural Sciences',
    about:
        'Design and development of mobile applications: platform '
        'architecture, UI components, state management, local storage, '
        'networking and cloud back-ends, with a team project built across '
        'the term.',
    syllabusTerm: 'Fall 2026',
    prerequisites: ['CS 204'],
    unlocks: ['CS 408', 'CS 412'],
    sections: [
      CourseSection(
        id: 'A',
        instructor: 'Instructor A',
        lectureTimes: 'Mon 10:40, Wed 10:40',
        labId: 'A1',
        labTimes: 'Thu 14:40',
        crn: '10234',
      ),
      CourseSection(
        id: 'B',
        instructor: 'Instructor B',
        lectureTimes: 'Tue 13:40, Thu 13:40',
        labId: 'B1',
        labTimes: 'Fri 10:40',
        crn: '10236',
      ),
    ],
  );

  /// Short catalog entries for the other courses.
  static const courses = <Course>[
    cs310,
    Course(
      code: 'CS 201',
      title: 'Introduction to Computing',
      suCredits: 3,
      ects: 6,
    ),
    Course(
      code: 'CS 204',
      title: 'Advanced Programming',
      suCredits: 3,
      ects: 6,
    ),
    Course(code: 'CS 300', title: 'Data Structures', suCredits: 3, ects: 6),
    Course(code: 'CS 408', title: 'Computer Networks', suCredits: 3, ects: 6),
    Course(code: 'CS 412', title: 'Machine Learning', suCredits: 3, ects: 6),
    Course(code: 'MATH 102', title: 'Calculus II', suCredits: 3, ects: 6),
    Course(code: 'MATH 201', title: 'Linear Algebra', suCredits: 3, ects: 6),
    Course(
      code: 'HUM 201',
      title: 'Major Works of Western Literature',
      suCredits: 3,
      ects: 5,
    ),
  ];

  static Course? courseByCode(String code) {
    for (final c in courses) {
      if (c.code == code) return c;
    }
    return null;
  }
}
