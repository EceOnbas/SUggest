import 'dart:async';

import 'package:flutter/foundation.dart';

import '../features/home/catalog_repository.dart';
import '../models/course.dart';
import '../models/review.dart';
import 'review_repository.dart';

/// The course list the whole app shares: Home, Search, the course page,
/// profile setup and My Courses all read it from Provider with
/// `context.watch<CourseCatalog>()`.
///
/// It loads the courses once through a [CatalogRepository], by default
/// [FirestoreCatalogRepository].
///
/// The ratings and "Who takes it" shares are not part of the catalog:
/// [followReviews] works them out from the students' reviews in
/// Firestore and keeps them up to date.
class CourseCatalog extends ChangeNotifier {
  CourseCatalog({CatalogRepository? repository})
    : _repository = repository ?? FirestoreCatalogRepository();

  final CatalogRepository _repository;

  bool _loading = false;
  Object? _error;
  List<Course> _courses = const [];
  bool _disposed = false;

  /// The courses as the repository gave them, without ratings.
  List<Course> _catalog = const [];

  /// True once a [load] has finished.
  bool _loadedOnce = false;

  /// Every course's reviews by course code. Null until [followReviews].
  Map<String, List<Review>>? _reviewsByCourse;
  StreamSubscription<List<Review>>? _reviewSubscription;
  Object? _reviewsError;

  /// True while [load] is waiting for the repository.
  bool get loading => _loading;

  /// Why the last [load] failed, or null.
  Object? get error => _error;

  List<Course> get courses => _courses;

  /// The course with [code], for example "CS 310", or null.
  Course? byCode(String code) {
    for (final course in _courses) {
      if (course.code == code) return course;
    }
    return null;
  }

  /// Loads the courses. Call it again to retry after an error.
  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    _notify();
    try {
      _catalog = List.unmodifiable(await _repository.fetchCourses());
      _addRatings();
    } catch (e) {
      _error = e;
    } finally {
      _loading = false;
      _loadedOnce = true;
      _notify();
    }
  }

  /// Loads the courses again if there are none yet, for example because
  /// they were loaded before sign-in: only a signed-in student can
  /// upload the starter courses to Firestore. [AuthGate] calls it once
  /// the student is signed in. After an error it waits for "Try again",
  /// so the error stays on screen.
  void loadIfEmpty() {
    if (!_loading && _error == null && _catalog.isEmpty) load();
  }

  /// Works out every course's ratings and "Who takes it" shares from
  /// [reviews] and keeps them up to date: a review that is written,
  /// edited or deleted changes them on Home, Search and the course page
  /// at once.
  ///
  /// Firestore lets only signed-in students read reviews, so the screens
  /// shown after sign-in call it. Calling it again does nothing, unless
  /// the reviews failed to load: then it tries again. The last ratings
  /// stay on screen meanwhile.
  ///
  /// If the courses came back empty, they are loaded again too: only a
  /// signed-in student can upload the starter courses to Firestore.
  void followReviews(ReviewRepository reviews) {
    if (_loadedOnce && !_loading && _error == null && _catalog.isEmpty) {
      load();
    }
    if (_reviewSubscription != null && _reviewsError == null) return;
    _reviewSubscription?.cancel();
    _reviewsError = null;
    _reviewSubscription = reviews.watchAllReviews().listen((all) {
      final byCourse = <String, List<Review>>{};
      for (final review in all) {
        byCourse.putIfAbsent(review.courseCode, () => []).add(review);
      }
      _reviewsByCourse = byCourse;
      _addRatings();
      _notify();
    }, onError: (Object e) => _reviewsError = e);
  }

  /// Puts the ratings from the reviews on the courses, once
  /// [followReviews] has them.
  void _addRatings() {
    final byCourse = _reviewsByCourse;
    _courses = byCourse == null
        ? _catalog
        : List.unmodifiable([
            for (final course in _catalog)
              course.withTotalsFrom(byCourse[course.code] ?? const []),
          ]);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _reviewSubscription?.cancel();
    super.dispose();
  }
}
