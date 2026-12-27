import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../features/profile/models/my_review.dart';
import '../models/review.dart';
import 'sync_status.dart';

/// Where every screen reads and saves course reviews. Screens get it
/// with `context.read<ReviewRepository>()` and never talk to Firestore
/// themselves.
///
/// The `watch...` methods return streams: they send the current list
/// first and a new list after every change, so a saved or deleted
/// review shows up on every screen without a manual refresh.
abstract interface class ReviewRepository {
  /// The repository the app uses: Firestore. Tests pass a
  /// [FakeReviewRepository] instead.
  factory ReviewRepository({SyncStatus? status}) = FirestoreReviewRepository;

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
  ///
  /// Returns true once the server has it. Returns false when there is no
  /// connection: the review is then kept on this phone, already shows in
  /// the lists, and is sent when the phone is back online. Saving again
  /// meanwhile would post it twice.
  Future<bool> saveReview(
    MyReview review, {
    required String uid,
    String? authorHandle,
  });

  /// Returns false when there is no connection, like [saveReview]: the
  /// review is gone from the lists and is deleted online later.
  Future<bool> deleteReview(String reviewId);
}

/// Puts a new handle on reviews already written.
extension ReviewAuthorHandle on ReviewRepository {
  /// Saves every review of [uid] again with [handle] as its author
  /// handle, so the course page, Home and Admin show the new handle on
  /// earlier reviews too. Nothing else in them changes, and they do not
  /// count as edited.
  ///
  /// Returns false when some are kept on the phone until it is back
  /// online, like [saveReview]. Throws a [ReviewException] when they
  /// cannot be loaded or saved.
  Future<bool> changeAuthorHandle(String uid, String? handle) async {
    final List<MyReview> reviews;
    try {
      reviews = await watchMyReviews(uid).first
          .timeout(FirestoreReviewRepository.offlineWait);
    } on TimeoutException {
      throw const ReviewException(
        "Couldn't update your reviews. Check your internet and try again.",
      );
    }
    final sent = await Future.wait([
      for (final review in reviews)
        saveReview(review, uid: uid, authorHandle: handle),
    ]);
    return sent.every((s) => s);
  }
}

/// Why a review could not be loaded, saved or deleted, in words the
/// screen can show as it is.
class ReviewException implements Exception {
  const ReviewException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reviews in the Firestore collection `reviews`, one document per
/// review. The document holds [MyReview.toMap] plus the author's `uid`
/// and `authorHandle`.
///
/// Queries filter with `where` only and sort in Dart: `where` together
/// with `orderBy` would need a composite index.
class FirestoreReviewRepository implements ReviewRepository {
  FirestoreReviewRepository({this.firestore, SyncStatus? status})
    : _status = status ?? SyncStatus();

  /// Told whether the lists come from the server or from the phone.
  final SyncStatus _status;

  /// For tests; null uses the app's default Firestore.
  final FirebaseFirestore? firestore;

  /// How long a save or delete waits for the server. Firestore keeps the
  /// change on the phone after that and sends it once online.
  static const offlineWait = Duration(seconds: 10);

  /// Looked up only when a query runs, so making the repository never
  /// touches Firebase.
  CollectionReference<Map<String, dynamic>> get _reviews =>
      (firestore ?? FirebaseFirestore.instance).collection('reviews');

  @override
  Stream<List<Review>> watchCourseReviews(String courseCode) => _watch(
    () => _reviews.where('courseCode', isEqualTo: courseCode),
    _toReview,
  );

  @override
  Stream<List<Review>> watchLatestReviews({int limit = 10}) => _watch(
    () => _reviews.orderBy('posted', descending: true).limit(limit),
    _toReview,
  );

  @override
  Stream<List<Review>> watchAllReviews() => _watch(() => _reviews, _toReview);

  @override
  Stream<List<MyReview>> watchMyReviews(String uid) =>
      _watch(() => _reviews.where('uid', isEqualTo: uid), _toMyReview);

  @override
  Future<bool> saveReview(
    MyReview review, {
    required String uid,
    String? authorHandle,
  }) {
    final data = {...review.toMap(), 'uid': uid, 'authorHandle': authorHandle};
    return _send(
      () => review.id.isEmpty
          ? _reviews.add(data)
          : _reviews.doc(review.id).set(data),
      'save your review',
    );
  }

  @override
  Future<bool> deleteReview(String reviewId) =>
      _send(() => _reviews.doc(reviewId).delete(), 'delete the review');

  /// Runs [write] and waits up to [offlineWait] for the server. True when
  /// the server has it, false when it is waiting for a connection.
  Future<bool> _send(Future<Object?> Function() write, String action) async {
    try {
      await write().timeout(offlineWait);
      return true;
    } on TimeoutException {
      return false;
    } on FirebaseException catch (e) {
      throw _problem(e, action);
    }
  }

  /// Sends the documents of [query] as [T]s, newest first, again after
  /// every change. Offline, Firestore sends the copy saved on the phone,
  /// and the server's list once the connection is back. A failure becomes
  /// a [ReviewException].
  Stream<List<T>> _watch<T>(
    Query<Map<String, dynamic>> Function() query,
    T Function(QueryDocumentSnapshot<Map<String, dynamic>> doc) convert,
  ) => _status
      .track(
        // Metadata changes say when a list goes from saved to live.
        () => query().snapshots(includeMetadataChanges: true),
        fromCache: (snapshot) => snapshot.metadata.isFromCache,
      )
      .map((snapshot) {
        final docs = [...snapshot.docs]
          ..sort((a, b) => _changed(b).compareTo(_changed(a)));
        return [for (final doc in docs) convert(doc)];
      })
      .handleError(
        (Object e) =>
            throw _problem(e as FirebaseException, 'load the reviews'),
        test: (e) => e is FirebaseException,
      );

  static DateTime _changed(QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
      _toMyReview(doc).lastChanged;

  static Review _toReview(QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
      Review.fromMap(doc.data(), id: doc.id);

  static MyReview _toMyReview(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) => MyReview.fromMap(doc.data(), id: doc.id);

  static ReviewException _problem(FirebaseException e, String action) =>
      ReviewException(switch (e.code) {
        'permission-denied' => 'You are not allowed to $action.',
        'unavailable' => "Couldn't $action. Check your internet and try again.",
        _ => "Couldn't $action. Please try again.",
      });
}

/// Keeps reviews in memory while the app runs. Tests use it, so they
/// never touch Firebase.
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
  Stream<List<Review>> watchLatestReviews({int limit = 10}) => _watch(() {
    final byPosted = _reviews.values.toList()
      ..sort((a, b) => b.review.posted.compareTo(a.review.posted));
    return [for (final s in byPosted.take(limit)) s.toReview()];
  });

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
  Future<bool> saveReview(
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
    return true;
  }

  @override
  Future<bool> deleteReview(String reviewId) async {
    if (_reviews.remove(reviewId) != null) _changes.add(null);
    return true;
  }

  List<_Stored> _newestFirst() =>
      _reviews.values.toList()
        ..sort((a, b) => b.review.lastChanged.compareTo(a.review.lastChanged));

  /// Sends [current] now and again after every change.
  Stream<List<T>> _watch<T>(List<T> Function() current) =>
      Stream.multi((controller) {
        controller.add(current());
        final sub = _changes.stream.listen((_) => controller.add(current()));
        // Not waited for: the broadcast stream's cancel gives a future
        // from outside the test's fake clock, so `.first` would never
        // finish in a widget test.
        controller.onCancel = () {
          sub.cancel();
        };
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
    authorMajor: r.authorMajor,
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
    ratings: review.ratings,
    authorHandle: authorHandle,
    authorMajor: review.authorMajor,
  );
}
