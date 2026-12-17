import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../data/mock_data.dart';
import '../../models/course.dart';

/// Where the app gets the course list. The screens only know this
/// interface, through [CourseCatalog]: the app uses
/// [FirestoreCatalogRepository], tests use [MockCatalogRepository].
abstract interface class CatalogRepository {
  Future<List<Course>> fetchCourses();
}

/// Why the courses could not be loaded, in words the screen can show as
/// it is.
class CatalogException implements Exception {
  const CatalogException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The courses in the Firestore collection `courses`, one document per
/// course, sorted by code.
///
/// When the collection is empty, the repository uploads the starter
/// list in [MockData.courses] once, so a new Firebase project has
/// courses without any setup. Only a signed-in student may write, so
/// until one opens the app the list stays empty. After that the courses
/// are only read from Firestore.
class FirestoreCatalogRepository implements CatalogRepository {
  FirestoreCatalogRepository({this.firestore});

  /// For tests; null uses the app's default Firestore.
  final FirebaseFirestore? firestore;

  /// How long a request may take before the screen shows an error.
  static const timeout = Duration(seconds: 10);

  /// Looked up only when a query runs, so creating the repository never
  /// touches Firebase.
  CollectionReference<Map<String, dynamic>> get _courses =>
      (firestore ?? FirebaseFirestore.instance).collection('courses');

  @override
  Future<List<Course>> fetchCourses() async {
    try {
      var snapshot = await _courses.get().timeout(timeout);
      if (snapshot.docs.isEmpty) {
        // Offline, Firestore answers from the phone, which may hold
        // nothing yet. That is not an empty catalog.
        if (snapshot.metadata.isFromCache) throw _offline;
        if (await _uploadStarterCourses()) {
          snapshot = await _courses.get().timeout(timeout);
        }
      }
      return [for (final doc in snapshot.docs) Course.fromMap(doc.data())]
        ..sort((a, b) => a.code.compareTo(b.code));
    } on TimeoutException {
      throw _offline;
    } on FirebaseException catch (e) {
      throw CatalogException(switch (e.code) {
        'unavailable' => _offline.message,
        'permission-denied' => 'You are not allowed to load the courses.',
        _ => "Couldn't load the courses. Please try again.",
      });
    }
  }

  static const _offline = CatalogException(
    "Couldn't load the courses. Check your internet and try again.",
  );

  /// Uploads [MockData.courses]. Every course has a fixed document id,
  /// so two phones doing this at once write the same documents instead
  /// of adding copies. Returns false when it could not, for example
  /// before sign-in.
  Future<bool> _uploadStarterCourses() async {
    try {
      final batch = (firestore ?? FirebaseFirestore.instance).batch();
      for (final course in MockData.courses) {
        batch.set(_courses.doc(documentId(course.code)), course.toMap());
      }
      await batch.commit().timeout(timeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// "CS 310" -> "cs-310".
  static String documentId(String code) => code
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');
}

/// Serves [MockData.courses] from memory. Tests use it, so they never
/// touch Firebase.
class MockCatalogRepository implements CatalogRepository {
  const MockCatalogRepository({this.delay = const Duration(milliseconds: 600)});

  final Duration delay;

  @override
  Future<List<Course>> fetchCourses() async {
    await Future<void>.delayed(delay);
    return MockData.courses;
  }
}
