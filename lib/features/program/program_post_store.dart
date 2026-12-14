import 'dart:async';

import 'package:flutter/foundation.dart';

import 'models/program_info.dart';
import 'models/program_post.dart';
import 'program_mock_data.dart';
import 'program_post_repository.dart';
import 'program_repository.dart';

/// The shared state of the program pages and the admin panel: the
/// programs and their posts, kept up to date from Firestore.
///
/// Screens get it with `context.watch<ProgramPostStore>()` and call
/// [start] once in `initState`. The store listens to the repositories'
/// streams and calls `notifyListeners` after every change, so a post
/// written on a program page shows up on the admin panel, and a post
/// the admin deletes disappears from the program page, without a
/// manual refresh.
class ProgramPostStore extends ChangeNotifier {
  ProgramPostStore({ProgramPostRepository? posts, ProgramRepository? programs})
    : _postRepository = posts ?? FirestoreProgramPostRepository(),
      _programRepository = programs ?? FirestoreProgramRepository();

  /// The store the app provides in `app.dart`. Tests make their own
  /// with fake repositories.
  static final instance = ProgramPostStore();

  final ProgramPostRepository _postRepository;
  final ProgramRepository _programRepository;

  StreamSubscription<List<ProgramPost>>? _postSubscription;
  StreamSubscription<List<ProgramInfo>>? _programSubscription;
  bool _disposed = false;

  List<ProgramPost>? _posts;
  Object? _postsError;
  List<ProgramInfo>? _programs;
  Object? _programsError;

  // Posts

  bool get postsLoading => _posts == null && _postsError == null;

  /// Why the posts could not load, or null.
  Object? get postsError => _postsError;

  /// All posts, newest first.
  List<ProgramPost> get all => _posts ?? const [];

  List<ProgramPost> postsFor(String programName) => [
    for (final post in all)
      if (post.programName == programName) post,
  ];

  // Programs

  bool get programsLoading => _programs == null && _programsError == null;

  /// Why the programs could not load, or null.
  Object? get programsError => _programsError;

  /// All programs, sorted by name.
  List<ProgramInfo> get programs => _programs ?? const [];

  List<ProgramInfo> programsOf(ProgramType type) => [
    for (final program in programs)
      if (program.type == type) program,
  ];

  /// The program a program page shows, or null if it is not stored.
  ProgramInfo? programFor(ProgramRef ref) {
    for (final program in programs) {
      if (program.name == ref.name && program.type == ref.type) {
        return program;
      }
    }
    return null;
  }

  // Loading

  /// Starts listening to Firestore. Safe to call from every screen: it
  /// does nothing when the data is already coming in.
  void start() {
    if (_postSubscription == null || _postsError != null) _listenToPosts();
    if (_programSubscription == null || _programsError != null) {
      _listenToPrograms();
    }
  }

  /// Loads again after an error. Used by the "Try again" buttons.
  void retry() {
    if (_postsError != null) _listenToPosts();
    if (_programsError != null) _listenToPrograms();
    _notify();
  }

  void _listenToPosts() {
    _postSubscription?.cancel();
    _posts = null;
    _postsError = null;
    _postSubscription = _postRepository.watchAll().listen(
      (posts) {
        _posts = posts;
        _postsError = null;
        _notify();
      },
      onError: (Object e) {
        _posts = null;
        _postsError = e;
        _notify();
      },
    );
  }

  void _listenToPrograms() {
    _programSubscription?.cancel();
    _programs = null;
    _programsError = null;
    _programSubscription = _programRepository.watchPrograms().listen(
      (programs) {
        _programs = programs;
        _programsError = null;
        _notify();
      },
      onError: (Object e) {
        _programs = null;
        _programsError = e;
        _notify();
      },
    );
  }

  // Create, update, delete. The lists update through the streams, so
  // these methods do not change them. They throw [ProgramPostException]
  // when Firestore refuses.

  Future<void> add({
    required String programName,
    required String topic,
    required String text,
    required String term,
    required String uid,
    String? authorHandle,
  }) => _postRepository.save(
    ProgramPost(
      id: '',
      uid: uid,
      programName: programName,
      topic: topic,
      text: text,
      term: term,
      posted: DateTime.now(),
      authorHandle: authorHandle,
    ),
  );

  Future<void> edit(
    ProgramPost post, {
    required String topic,
    required String text,
  }) => _postRepository.save(
    post.copyWith(topic: topic, text: text, edited: DateTime.now()),
  );

  Future<void> remove(String id) => _postRepository.delete(id);

  // Admin

  Future<bool> isAdmin(String uid) => _programRepository.isAdmin(uid);

  /// Uploads the starter programs and posts, but only to the lists that
  /// are still empty. Posts are saved with the admin's [uid].
  Future<void> loadStarterData({required String uid}) async {
    if (programsLoading || postsLoading) {
      throw const ProgramPostException('Still loading. Try again soon.');
    }
    if (programs.isEmpty) {
      await _programRepository.addAll(ProgramMockData.starterPrograms);
    }
    if (all.isEmpty) {
      for (final post in ProgramMockData.posts) {
        await _postRepository.save(
          ProgramPost(
            id: '',
            uid: uid,
            programName: post.programName,
            topic: post.topic,
            text: post.text,
            term: post.term,
            posted: post.posted,
            authorHandle: post.authorHandle,
          ),
        );
      }
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _postSubscription?.cancel();
    _programSubscription?.cancel();
    super.dispose();
  }
}
