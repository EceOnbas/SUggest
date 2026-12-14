import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'exchange_data.dart';
import 'exchange_models.dart';
import 'geo.dart';

/// Where the exchange screen gets its data. The screen only knows this
/// interface: the app uses [FirestoreExchangeRepository], tests use
/// [MockExchangeRepository].
abstract interface class ExchangeRepository {
  /// Schools for one map, the most students first. Never includes
  /// schools below [minStudentsToShow].
  Future<List<Destination>> fetchDestinations(MapRegion region);

  /// Posts, newest first. [school] null means every school.
  Future<List<ExchangePost>> fetchPosts({String? school});
}

/// Why the exchange data could not be loaded or saved, in words the
/// screen can show as it is.
class ExchangeException implements Exception {
  const ExchangeException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Schools in the Firestore collection `exchangeDestinations` and posts
/// in `exchangePosts`, one document per school or post.
///
/// The first time the screen loads and the collections are empty, the
/// repository fills them with the demo data in [ExchangeMockData], so a
/// new Firebase project shows schools without any setup. After that the
/// data is only read from Firestore.
///
/// Queries filter with `where` only and sort in Dart, so Firestore needs
/// no composite index.
class FirestoreExchangeRepository implements ExchangeRepository {
  FirestoreExchangeRepository({this.firestore});

  /// For tests; null uses the app's default Firestore.
  final FirebaseFirestore? firestore;

  /// How long a request may take before the screen shows an error.
  static const timeout = Duration(seconds: 10);

  /// Looked up only when a query runs, so creating the repository never
  /// touches Firebase.
  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _destinations =>
      _db.collection('exchangeDestinations');

  CollectionReference<Map<String, dynamic>> get _posts =>
      _db.collection('exchangePosts');

  /// Shared by every load, so the demo data is checked only once.
  Future<void>? _seeding;

  @override
  Future<List<Destination>> fetchDestinations(MapRegion region) async {
    await (_seeding ??= _seedIfEmpty());
    final snapshot = await _run(
      () => _destinations.where('region', isEqualTo: region.name).get(),
      'load the schools',
    );
    return [for (final doc in snapshot.docs) Destination.fromMap(doc.data())]
        .where((d) => d.students >= minStudentsToShow)
        .toList()
      ..sort((a, b) => b.students.compareTo(a.students));
  }

  @override
  Future<List<ExchangePost>> fetchPosts({String? school}) async {
    await (_seeding ??= _seedIfEmpty());
    final snapshot = await _run(
      () =>
          (school == null ? _posts : _posts.where('school', isEqualTo: school))
              .get(),
      'load the posts',
    );
    return [
      for (final doc in snapshot.docs)
        ExchangePost.fromMap(doc.data(), id: doc.id),
    ]..sort(newestFirst);
  }

  /// Uploads [ExchangeMockData] when there are no schools yet. Every
  /// school and post has a fixed document id, so two phones doing this at
  /// once write the same documents instead of adding copies. If the
  /// upload fails, the screen still loads and shows what Firestore has.
  Future<void> _seedIfEmpty() async {
    try {
      final existing = await _destinations.limit(1).get().timeout(timeout);
      if (existing.docs.isNotEmpty) return;
      final batch = _db.batch();
      for (final d in ExchangeMockData.destinations) {
        batch.set(_destinations.doc(_slug(d.school)), d.toMap());
      }
      // The demo posts have no date, so each gets one a day apart to
      // keep their order: the first post is the newest.
      final newest = DateTime(2026, 12, 1);
      for (final (i, p) in ExchangeMockData.posts.indexed) {
        batch.set(_posts.doc(p.id), {
          ...p.toMap(),
          'posted': Timestamp.fromDate(newest.subtract(Duration(days: i))),
        });
      }
      await batch.commit().timeout(timeout);
    } catch (_) {
      // Loading below shows the real problem, if there is one.
      _seeding = null;
    }
  }

  /// "TU Munich" -> "tu-munich".
  static String _slug(String name) => name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');

  /// Runs [request], turning slow requests and Firebase errors into an
  /// [ExchangeException] the screen can show.
  Future<T> _run<T>(Future<T> Function() request, String action) async {
    try {
      return await request().timeout(timeout);
    } on TimeoutException {
      throw ExchangeException(
        "Couldn't $action. Check your internet and try again.",
      );
    } on FirebaseException catch (e) {
      throw ExchangeException(switch (e.code) {
        'permission-denied' => 'You are not allowed to $action.',
        'unavailable' => "Couldn't $action. Check your internet and try again.",
        _ => "Couldn't $action. Please try again.",
      });
    }
  }
}

/// Sorts posts newest first; posts without a date go last.
int newestFirst(ExchangePost a, ExchangePost b) {
  final pa = a.posted, pb = b.posted;
  if (pa == null && pb == null) return 0;
  if (pa == null) return 1;
  if (pb == null) return -1;
  return pb.compareTo(pa);
}

/// Serves [ExchangeMockData] from memory. Tests use it, so they never
/// touch Firebase. With [empty] true it has no data, like a new
/// Firestore project.
class MockExchangeRepository implements ExchangeRepository {
  const MockExchangeRepository({
    this.delay = const Duration(milliseconds: 500),
    this.empty = false,
  });

  final Duration delay;
  final bool empty;

  @override
  Future<List<Destination>> fetchDestinations(MapRegion region) async {
    await Future<void>.delayed(delay);
    if (empty) return const [];
    return [
      for (final d in ExchangeMockData.destinations)
        if (d.region == region && d.students >= minStudentsToShow) d,
    ]..sort((a, b) => b.students.compareTo(a.students));
  }

  @override
  Future<List<ExchangePost>> fetchPosts({String? school}) async {
    await Future<void>.delayed(delay);
    if (empty) return const [];
    return [
      for (final p in ExchangeMockData.posts)
        if (school == null || p.school == school) p,
    ]..sort(newestFirst);
  }
}
