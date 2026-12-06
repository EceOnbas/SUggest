import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/features/home/catalog_repository.dart';
import 'package:suggest/models/course.dart';
import 'package:suggest/models/review.dart';
import 'package:suggest/services/course_catalog.dart';

class _FailingOnce implements CatalogRepository {
  int calls = 0;

  @override
  Future<List<Course>> fetchCourses() async {
    if (calls++ == 0) throw Exception('offline');
    return const MockCatalogRepository(delay: Duration.zero).fetchCourses();
  }

  @override
  Future<List<Review>> fetchLatestReviews() async => const [];
}

void main() {
  test('loads the courses and finds one by code', () async {
    final catalog = CourseCatalog(
      repository: const MockCatalogRepository(delay: Duration.zero),
    );
    expect(catalog.courses, isEmpty);

    final loading = catalog.load();
    expect(catalog.loading, isTrue);
    await loading;

    expect(catalog.loading, isFalse);
    expect(catalog.error, isNull);
    expect(catalog.courses, isNotEmpty);
    final first = catalog.courses.first;
    expect(catalog.byCode(first.code), same(first));
    expect(catalog.byCode('NOPE 000'), isNull);
  });

  test('keeps the error and loads again on retry', () async {
    final catalog = CourseCatalog(repository: _FailingOnce());
    var changes = 0;
    catalog.addListener(() => changes++);

    await catalog.load();
    expect(catalog.error, isNotNull);
    expect(catalog.courses, isEmpty);

    await catalog.load();
    expect(catalog.error, isNull);
    expect(catalog.courses, isNotEmpty);
    expect(changes, 4);
  });
}
