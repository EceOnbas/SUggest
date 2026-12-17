import '../../data/mock_data.dart';
import '../../models/course.dart';

/// Where the app gets the course list. The screens only know this
/// interface, through [CourseCatalog].
abstract interface class CatalogRepository {
  Future<List<Course>> fetchCourses();
}

/// The fixed course list in [MockData]: codes, titles, credits and
/// sections. It has no ratings: [CourseCatalog] works those out from the
/// students' reviews in Firestore.
class MockCatalogRepository implements CatalogRepository {
  const MockCatalogRepository({this.delay = const Duration(milliseconds: 600)});

  final Duration delay;

  @override
  Future<List<Course>> fetchCourses() async {
    await Future<void>.delayed(delay);
    return MockData.courses;
  }
}
