import 'package:flutter/foundation.dart';

import '../features/home/catalog_repository.dart';
import '../models/course.dart';

/// The course list the whole app shares: Home, Search, the course page,
/// profile setup and My Courses all read it from Provider with
/// `context.watch<CourseCatalog>()`.
///
/// It loads the courses once through a [CatalogRepository]. Which
/// repository it uses by default is decided here, so switching the
/// catalog to Firestore changes only this file.
class CourseCatalog extends ChangeNotifier {
  CourseCatalog({CatalogRepository? repository})
    : _repository = repository ?? const MockCatalogRepository();

  final CatalogRepository _repository;

  bool _loading = false;
  Object? _error;
  List<Course> _courses = const [];
  bool _disposed = false;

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
      _courses = List.unmodifiable(await _repository.fetchCourses());
    } catch (e) {
      _error = e;
    } finally {
      _loading = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
