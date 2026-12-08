import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/core/routes/app_routes.dart';
import 'package:suggest/data/mock_data.dart';
import 'package:suggest/features/home/catalog_repository.dart';
import 'package:suggest/models/course.dart';
import 'package:suggest/models/review.dart';

import 'profile_test_utils.dart';

/// My Courses offers the courses of `CourseCatalog`, and waits for them.
/// Everything is in memory; nothing here touches Firebase.
void main() {
  group('My Courses', () {
    testWidgets('the course list comes from the catalog', (tester) async {
      await openProfile(
        tester,
        showcase: false,
        catalog: const _OneCourseCatalog(),
      );
      await pushRoute(tester, AppRoutes.myCourses);
      await tester.enterText(fieldLabelled('Course'), 'Robotics');
      await tester.pumpAndSettle();
      expect(find.text('ENS 999 · Robotics'), findsOneWidget);

      // A course only in MockData is not offered.
      await tester.enterText(fieldLabelled('Course'), 'Linear');
      await tester.pumpAndSettle();
      expect(find.text('MATH 201 · Linear Algebra'), findsNothing);
    });

    testWidgets('a failed course list shows the error; Try again loads', (
      tester,
    ) async {
      final catalog = _FailingCatalog();
      await openProfile(tester, catalog: catalog);
      await pushRoute(tester, AppRoutes.myCourses);
      expect(find.text("Couldn't load the course list"), findsOneWidget);
      expect(find.text('Add a course'), findsNothing);
      // The courses already taken still show.
      expect(find.text('CS 310 · Mobile Application Development'), findsOne);

      catalog.failing = false;
      await tapText(tester, 'Try again');
      expect(find.text("Couldn't load the course list"), findsNothing);
      expect(find.text('Add a course'), findsOneWidget);
    });

    testWidgets('a course page opens the form with its course picked', (
      tester,
    ) async {
      await openProfile(tester, showcase: false);
      await pushRoute(tester, AppRoutes.myCourses, arguments: 'MATH 201');
      expect(find.text('MATH 201 · Linear Algebra'), findsOneWidget);
    });
  });
}

/// A catalog with one course that is not in MockData.
class _OneCourseCatalog implements CatalogRepository {
  const _OneCourseCatalog();

  @override
  Future<List<Course>> fetchCourses() async => const [
    Course(code: 'ENS 999', title: 'Robotics', suCredits: 3, ects: 6),
  ];

  @override
  Future<List<Review>> fetchLatestReviews() async => const [];
}

/// The mock catalog, failing while [failing] is true.
class _FailingCatalog implements CatalogRepository {
  bool failing = true;

  @override
  Future<List<Course>> fetchCourses() async {
    if (failing) throw Exception('No connection.');
    return MockData.courses;
  }

  @override
  Future<List<Review>> fetchLatestReviews() async => const [];
}
