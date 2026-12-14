import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'models/program_info.dart';
import 'program_post_repository.dart';

/// Where the programs are read and added, and where the app checks who
/// is an admin. [ProgramPostStore] is the only class that uses it.
abstract interface class ProgramRepository {
  /// All programs, sorted by name, sent again after every change.
  Stream<List<ProgramInfo>> watchPrograms();

  /// Adds [programs] as new documents. Only admins may do this.
  Future<void> addAll(List<ProgramInfo> programs);

  /// True when `admins/{uid}` exists.
  Future<bool> isAdmin(String uid);
}

/// Programs in the Firestore collection `programs`, one document per
/// program holding [ProgramInfo.toMap]. Admins are the documents of the
/// `admins` collection, added by hand in the Firebase console.
class FirestoreProgramRepository implements ProgramRepository {
  FirestoreProgramRepository({this.firestore});

  /// For tests; null uses the app's default Firestore.
  final FirebaseFirestore? firestore;

  /// Looked up only when a query runs, so creating the repository never
  /// touches Firebase.
  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _programs =>
      _db.collection('programs');

  @override
  Stream<List<ProgramInfo>> watchPrograms() async* {
    try {
      await for (final snapshot in _programs.snapshots()) {
        final programs = [
          for (final doc in snapshot.docs)
            ProgramInfo.fromMap(doc.data(), id: doc.id),
        ]..sort((a, b) => a.name.compareTo(b.name));
        yield programs;
      }
    } on FirebaseException catch (e) {
      throw _problem(e, 'load the programs');
    }
  }

  @override
  Future<void> addAll(List<ProgramInfo> programs) async {
    try {
      // One batch: either every program is added or none is.
      final batch = _db.batch();
      for (final program in programs) {
        batch.set(_programs.doc(), program.toMap());
      }
      await batch.commit();
    } on FirebaseException catch (e) {
      throw _problem(e, 'add the programs');
    }
  }

  @override
  Future<bool> isAdmin(String uid) async {
    try {
      final doc = await _db.collection('admins').doc(uid).get();
      return doc.exists;
    } on FirebaseException catch (e) {
      throw _problem(e, 'check admin access');
    }
  }

  static ProgramPostException _problem(FirebaseException e, String action) =>
      ProgramPostException(switch (e.code) {
        'permission-denied' => 'You are not allowed to $action.',
        'unavailable' => "Couldn't $action. Check your internet and try again.",
        _ => "Couldn't $action. Please try again.",
      });
}

/// Keeps programs in memory. Tests use it, so they never touch Firebase.
class FakeProgramRepository implements ProgramRepository {
  FakeProgramRepository({
    List<ProgramInfo> programs = const [],
    this.admins = const <String>{},
  }) : _programs = [...programs];

  /// The uids that count as admins.
  final Set<String> admins;

  final List<ProgramInfo> _programs;
  final StreamController<void> _changes = StreamController.broadcast(
    sync: true,
  );
  int _nextId = 1;

  @override
  Stream<List<ProgramInfo>> watchPrograms() => Stream.multi((controller) {
    controller.add(List.of(_programs));
    final sub = _changes.stream.listen(
      (_) => controller.add(List.of(_programs)),
    );
    controller.onCancel = sub.cancel;
  });

  @override
  Future<void> addAll(List<ProgramInfo> programs) async {
    for (final p in programs) {
      _programs.add(
        ProgramInfo(
          id: 'program${_nextId++}',
          name: p.name,
          type: p.type,
          route: p.route,
        ),
      );
    }
    _changes.add(null);
  }

  @override
  Future<bool> isAdmin(String uid) async => admins.contains(uid);
}
