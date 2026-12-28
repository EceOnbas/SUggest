import 'package:flutter/foundation.dart';

import 'models/profile_details.dart';
import 'profile_details_repository.dart';

/// The one place My Profile and My Courses read and save the signed-in
/// student's contact details and graduation ([MyProfileData]). Reviews
/// are not here: they are in the `ReviewRepository`.
///
/// It loads the details of one uid at a time through a
/// [ProfileDetailsRepository] (Firestore in the app). Screens call
/// [loadFor] with the signed-in uid when they build, then show
/// [loading], [error] or [details].
class MyProfileStore extends ChangeNotifier {
  /// [_repository] is for tests; the app uses the Firestore one.
  MyProfileStore([this._repository]);

  /// The store the app shares through Provider.
  static final instance = MyProfileStore();

  ProfileDetailsRepository? _repository;

  /// Made on first use, so making the store never touches Firebase.
  ProfileDetailsRepository get _repo =>
      _repository ??= ProfileDetailsRepository();

  String? _uid;
  bool _started = false;
  MyProfileData? _details;
  Object? _error;

  /// Counts the loads, so an old load that finishes late is ignored.
  int _loadNumber = 0;

  /// The loaded details. Null while loading or after an error.
  MyProfileData? get details => _details;

  /// Why loading failed, or null.
  Object? get error => _error;

  bool get loading => _details == null && _error == null;

  /// Starts loading [uid]'s details, unless they are already loaded or
  /// loading. With no one signed in the details are empty.
  ///
  /// Safe to call while building: it never notifies right away, only
  /// when the load finishes.
  void loadFor(String? uid) {
    if (_started && uid == _uid) return;
    _started = true;
    _uid = uid;
    _start();
  }

  /// Loads the same account again, for example after an error.
  void retry() {
    _start();
    notifyListeners();
  }

  /// Loads the same account again in the background, for example when the
  /// connection is back. What is on screen stays until the new details
  /// arrive, and stays if they don't.
  void refresh() {
    final uid = _uid;
    if (uid == null || loading) return;
    if (_details == null) return retry();
    _load(uid, ++_loadNumber);
  }

  void _start() {
    final number = ++_loadNumber;
    _details = null;
    _error = null;
    final uid = _uid;
    if (uid == null) {
      _details = const MyProfileData();
      return;
    }
    _load(uid, number);
  }

  Future<void> _load(String uid, int number) async {
    MyProfileData? details;
    Object? error;
    try {
      details = await _repo.load(uid);
    } catch (e) {
      // Also covers a missing Firebase app, so a screen shows an error
      // instead of crashing.
      error = e is ProfileDetailsException
          ? e
          : const ProfileDetailsException("Couldn't load your details.");
    }
    if (number != _loadNumber) return;
    if (error != null && _details != null) return;
    _details = details;
    _error = error;
    notifyListeners();
  }

  /// Saves the contact details. Returns true when the server has them,
  /// false when they are kept on the phone until it is back online.
  /// Throws a [ProfileDetailsException] when they cannot be saved; then
  /// nothing changes.
  Future<bool> saveContact({
    required String fullName,
    required String backupEmail,
    required String phone,
  }) => _save(
    (d) =>
        d.copyWith(fullName: fullName, backupEmail: backupEmail, phone: phone),
  );

  /// Saves graduation, like [saveContact].
  Future<bool> saveGraduation({
    required bool graduated,
    required String graduationYear,
  }) => _save(
    (d) => d.copyWith(graduated: graduated, graduationYear: graduationYear),
  );

  /// Shows the change at once, then saves it, and puts the old details
  /// back if the save is refused.
  Future<bool> _save(MyProfileData Function(MyProfileData) change) async {
    final uid = _uid;
    final before = _details;
    if (uid == null || before == null) {
      throw const ProfileDetailsException(
        "Your details haven't loaded yet. Please try again.",
      );
    }
    final after = change(before);
    // A refresh that started before this change must not undo it.
    _loadNumber++;
    _details = after;
    notifyListeners();
    try {
      return await _repo.save(uid, after);
    } catch (e) {
      if (uid == _uid && identical(_details, after)) {
        _details = before;
        notifyListeners();
      }
      if (e is ProfileDetailsException) rethrow;
      throw const ProfileDetailsException(
        "Couldn't save your details. Please try again.",
      );
    }
  }

  /// Forgets everything, so each test starts fresh, and uses
  /// [repository] from now on (null: the app's Firestore one).
  @visibleForTesting
  void reset({ProfileDetailsRepository? repository}) {
    _repository = repository;
    _uid = null;
    _started = false;
    _details = null;
    _error = null;
    _loadNumber++;
  }
}
