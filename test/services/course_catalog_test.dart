import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/features/home/catalog_repository.dart';
import 'package:suggest/features/profile/models/my_review.dart';
import 'package:suggest/models/course.dart';
import 'package:suggest/models/review.dart';
import 'package:suggest/models/review_topic.dart';
import 'package:suggest/services/course_catalog.dart';
import 'package:suggest/services/review_repository.dart';

class _FailingOnce implements CatalogRepository {
  int calls = 0;

  @override
  Future<List<Course>> fetchCourses() async {
    if (calls++ == 0) throw Exception('offline');
    return const MockCatalogRepository(delay: Duration.zero).fetchCourses();
  }
}

/// Fails the first time all reviews are watched, like a dropped
/// connection, then serves [FakeReviewRepository]'s reviews.
class _ReviewsFailingOnce extends FakeReviewRepository {
  int calls = 0;

  @override
  Stream<List<Review>> watchAllReviews() {
    if (calls++ == 0) return Stream.error(const ReviewException('offline'));
    return super.watchAllReviews();
  }
}

/// Empty the first time, like Firestore before anyone signed in to
/// upload the starter courses, then the full list.
class _EmptyBeforeSignIn implements CatalogRepository {
  int calls = 0;

  @override
  Future<List<Course>> fetchCourses() async {
    if (calls++ == 0) return const [];
    return const MockCatalogRepository(delay: Duration.zero).fetchCourses();
  }
}

MyReview cs310Review(String id, int score) => MyReview(
  id: id,
  courseCode: 'CS 310',
  courseTitle: 'Mobile Application Development',
  term: 'Fall 2026',
  instructor: 'Instructor A',
  ratings: {for (final topic in ReviewTopic.values) topic: score},
  feedback: 'Fine.',
  posted: DateTime(2026, 12, 1),
);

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

  test('ratings come from the reviews and follow every change', () async {
    final catalog = CourseCatalog(
      repository: const MockCatalogRepository(delay: Duration.zero),
    );
    await catalog.load();
    // The course list itself has no ratings.
    expect(catalog.byCode('CS 310')!.ratings, isNull);

    final reviews = FakeReviewRepository();
    await reviews.saveReview(cs310Review('a', 4), uid: 'u1');
    catalog.followReviews(reviews);
    await Future<void>.delayed(Duration.zero);
    expect(catalog.byCode('CS 310')!.ratings!.difficulty, 4.0);
    expect(catalog.byCode('CS 201')!.ratings, isNull);

    await reviews.saveReview(cs310Review('b', 2), uid: 'u2');
    await Future<void>.delayed(Duration.zero);
    final ratings = catalog.byCode('CS 310')!.ratings!;
    expect(ratings.difficulty, 3.0);
    expect(ratings.count, 2);

    await reviews.deleteReview('a');
    await reviews.deleteReview('b');
    await Future<void>.delayed(Duration.zero);
    expect(catalog.byCode('CS 310')!.ratings, isNull);
    catalog.dispose();
  });

  test('follows the reviews once and again after an error', () async {
    final catalog = CourseCatalog(
      repository: const MockCatalogRepository(delay: Duration.zero),
    );
    await catalog.load();
    final reviews = _ReviewsFailingOnce();
    await reviews.saveReview(cs310Review('a', 5), uid: 'u1');

    catalog.followReviews(reviews);
    await Future<void>.delayed(Duration.zero);
    expect(catalog.byCode('CS 310')!.ratings, isNull);

    catalog.followReviews(reviews); // tries again
    await Future<void>.delayed(Duration.zero);
    expect(catalog.byCode('CS 310')!.ratings!.difficulty, 5.0);

    catalog.followReviews(reviews); // already following
    expect(reviews.calls, 2);
    catalog.dispose();
  });

  test('ratings that arrive before the courses are kept', () async {
    final catalog = CourseCatalog(
      repository: const MockCatalogRepository(delay: Duration.zero),
    );
    final reviews = FakeReviewRepository();
    await reviews.saveReview(cs310Review('a', 3), uid: 'u1');
    catalog.followReviews(reviews);
    await Future<void>.delayed(Duration.zero);
    await catalog.load();
    expect(catalog.byCode('CS 310')!.ratings!.count, 1);
    catalog.dispose();
  });

  test('an empty catalog loads again once the reviews are followed', () async {
    final repo = _EmptyBeforeSignIn();
    final catalog = CourseCatalog(repository: repo);
    await catalog.load();
    expect(catalog.courses, isEmpty);

    catalog.followReviews(FakeReviewRepository());
    await pumpEventQueue();
    expect(repo.calls, 2);
    expect(catalog.byCode('CS 310'), isNotNull);

    // A full catalog is not loaded again.
    catalog.followReviews(FakeReviewRepository());
    await pumpEventQueue();
    expect(repo.calls, 2);
    catalog.dispose();
  });
}
