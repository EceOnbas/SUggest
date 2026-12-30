import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'models/program_post.dart';

/// Where program posts are read and saved. [ProgramPostStore] is the
/// only class that uses it; screens never talk to Firestore.
///
/// [watchAll] returns a stream: it sends the current posts first and a
/// new list after every change, so a post written on a program page
/// shows up on the admin screen without a manual refresh.
abstract interface class ProgramPostRepository {
  /// All posts, newest first.
  Stream<List<ProgramPost>> watchAll();

  /// Saves a new post when [post] has no id, otherwise replaces it.
  /// True when the server has it, false when it waits for a connection.
  Future<bool> save(ProgramPost post);

  /// Deletes a post. True and false mean the same as in [save].
  Future<bool> delete(String id);
}

/// Why a post or program could not be loaded, saved or deleted, in
/// words the screen can show as it is. [ProgramRepository] throws it
/// too.
class ProgramPostException implements Exception {
  const ProgramPostException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Posts in the Firestore collection `programPosts`, one document per
/// post, holding [ProgramPost.toMap].
class FirestoreProgramPostRepository implements ProgramPostRepository {
  FirestoreProgramPostRepository({this.firestore});

  /// For tests; null uses the app's default Firestore.
  final FirebaseFirestore? firestore;

  /// How long a save or delete waits for the server. After that
  /// Firestore keeps the change on the phone and sends it once online,
  /// so the screen does not wait forever without a connection.
  static const offlineWait = Duration(seconds: 10);

  /// Looked up only when a query runs, so creating the repository never
  /// touches Firebase.
  CollectionReference<Map<String, dynamic>> get _posts =>
      (firestore ?? FirebaseFirestore.instance).collection('programPosts');

  @override
  Stream<List<ProgramPost>> watchAll() async* {
    try {
      await for (final snapshot in _posts.snapshots()) {
        final posts = [
          for (final doc in snapshot.docs)
            ProgramPost.fromMap(doc.data(), id: doc.id),
        ]..sort((a, b) => b.posted.compareTo(a.posted));
        yield posts;
      }
    } on FirebaseException catch (e) {
      throw _problem(e, 'load the posts');
    }
  }

  @override
  Future<bool> save(ProgramPost post) async {
    try {
      if (post.id.isEmpty) {
        await _posts.add(post.toMap()).timeout(offlineWait);
      } else {
        await _posts.doc(post.id).set(post.toMap()).timeout(offlineWait);
      }
      return true;
    } on TimeoutException {
      // Offline: Firestore already shows the post and sends it later.
      return false;
    } on FirebaseException catch (e) {
      throw _problem(e, 'save the post');
    }
  }

  @override
  Future<bool> delete(String id) async {
    try {
      await _posts.doc(id).delete().timeout(offlineWait);
      return true;
    } on TimeoutException {
      // Offline: Firestore already hides the post and deletes it later.
      return false;
    } on FirebaseException catch (e) {
      throw _problem(e, 'delete the post');
    }
  }

  static ProgramPostException _problem(FirebaseException e, String action) =>
      ProgramPostException(switch (e.code) {
        'permission-denied' => 'You are not allowed to $action.',
        'unavailable' => "Couldn't $action. Check your internet and try again.",
        _ => "Couldn't $action. Please try again.",
      });
}

/// Keeps posts in memory. Tests use it, so they never touch Firebase.
class FakeProgramPostRepository implements ProgramPostRepository {
  FakeProgramPostRepository([List<ProgramPost> posts = const []]) {
    for (final p in posts) {
      _posts[p.id] = p;
    }
  }

  final Map<String, ProgramPost> _posts = {};
  final StreamController<void> _changes = StreamController.broadcast(
    sync: true,
  );
  int _nextId = 1;

  /// Tests set this to false to act like a phone without a connection.
  bool online = true;

  @override
  Stream<List<ProgramPost>> watchAll() => Stream.multi((controller) {
    controller.add(_newestFirst());
    final sub = _changes.stream.listen((_) => controller.add(_newestFirst()));
    controller.onCancel = sub.cancel;
  });

  @override
  Future<bool> save(ProgramPost post) async {
    final id = post.id.isEmpty ? 'fake${_nextId++}' : post.id;
    _posts[id] = ProgramPost.fromMap(post.toMap(), id: id);
    _changes.add(null);
    return online;
  }

  @override
  Future<bool> delete(String id) async {
    if (_posts.remove(id) != null) _changes.add(null);
    return online;
  }

  List<ProgramPost> _newestFirst() =>
      _posts.values.toList()..sort((a, b) => b.posted.compareTo(a.posted));
}
