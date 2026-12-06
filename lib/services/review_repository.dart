import 'dart:async';

import '../features/profile/models/my_review.dart';
import '../models/review.dart';

/// Where every screen reads and saves course reviews. Screens get it
/// with `context.read<ReviewRepository>()` and never talk to Firestore
/// themselves.
///
/// The `watch...` methods return streams: they send the current list
/// first and a new list after every change, so a saved or deleted
/// review shows up on every screen without a manual refresh.
abstract interface class ReviewRepository {
  /// The repository the app uses. It is chosen here, so moving to
  /// Firestore changes only this file.
  factory ReviewRepository() = FakeReviewRepository;

  /// Reviews of one course, newest first. Used by the course page.
  Stream<List<Review>> watchCourseReviews(String courseCode);

  /// The newest [limit] reviews of any course. Used by Home.
  Stream<List<Review>> watchLatestReviews({int limit = 10});

  /// Every review, newest first. Used by Admin.
  Stream<List<Review>> watchAllReviews();

  /// The reviews written by [uid], newest first. Used by My Profile.
  Stream<List<MyReview>> watchMyReviews(String uid);

  /// Creates the review when its `id` is empty, otherwise updates the
  /// review with that id.
  Future<void> saveReview(
    MyReview review, {
    required String uid,
    String? authorHandle,
  });

  Future<void> deleteReview(String reviewId);
}

/// Keeps reviews in memory while the app runs. Tests use it, and the
/// app uses it until the Firestore version is ready.
class FakeReviewRepository implements ReviewRepository {
  final Map<String, _Stored> _reviews = {};
  final StreamController<void> _changes = StreamController.broadcast(
    sync: true,
  );
  int _nextId = 1;

  @override
  Stream<List<Review>> watchCourseReviews(String courseCode) => _watch(
    () => [
      for (final s in _newestFirst())
        if (s.review.courseCode == courseCode) s.toReview(),
    ],
  );

  @override
  Stream<List<Review>> watchLatestReviews({int limit = 10}) =>
      _watch(() => [for (final s in _newestFirst().take(limit)) s.toReview()]);

  @override
  Stream<List<Review>> watchAllReviews() =>
      _watch(() => [for (final s in _newestFirst()) s.toReview()]);

  @override
  Stream<List<MyReview>> watchMyReviews(String uid) => _watch(
    () => [
      for (final s in _newestFirst())
        if (s.uid == uid) s.review,
    ],
  );

  @override
  Future<void> saveReview(
    MyReview review, {
    required String uid,
    String? authorHandle,
  }) async {
    final id = review.id.isEmpty ? 'r${_nextId++}' : review.id;
    _reviews[id] = _Stored(
      review: review.id == id ? review : _withId(review, id),
      uid: uid,
      authorHandle: authorHandle,
    );
    _changes.add(null);
  }

  @override
  Future<void> deleteReview(String reviewId) async {
    if (_reviews.remove(reviewId) != null) _changes.add(null);
  }

  List<_Stored> _newestFirst() =>
      _reviews.values.toList()
        ..sort((a, b) => b.review.lastChanged.compareTo(a.review.lastChanged));

  /// Sends [current] now and again after every change.
  Stream<List<T>> _watch<T>(List<T> Function() current) =>
      Stream.multi((controller) {
        controller.add(current());
        final sub = _changes.stream.listen((_) => controller.add(current()));
        controller.onCancel = sub.cancel;
      });

  static MyReview _withId(MyReview r, String id) => MyReview(
    id: id,
    courseCode: r.courseCode,
    courseTitle: r.courseTitle,
    term: r.term,
    instructor: r.instructor,
    ratings: r.ratings,
    tags: r.tags,
    feedback: r.feedback,
    posted: r.posted,
    edited: r.edited,
  );
}

class _Stored {
  const _Stored({
    required this.review,
    required this.uid,
    required this.authorHandle,
  });

  final MyReview review;
  final String uid;
  final String? authorHandle;

  /// The same review as the course page shows it.
  Review toReview() => Review(
    id: review.id,
    courseCode: review.courseCode,
    term: review.term,
    instructor: review.instructor,
    text: review.feedback,
    topics: review.tags,
    authorHandle: authorHandle,
  );
}
