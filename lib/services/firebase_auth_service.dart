import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/utils/su_email.dart';
import '../models/user_profile.dart';
import 'auth_service.dart';

/// The real sign-in: Firebase Authentication with email and password,
/// plus the student's document `users/{uid}` in Firestore.
///
/// How the status is worked out:
///
/// 1. Firebase keeps the session on the phone. When the app opens,
///    [FirebaseAuth.authStateChanges] reports the saved user (or null).
///    Until then the status is [AuthStatus.loading].
/// 2. For a signed-in user, the service listens to `users/{uid}`. The
///    document holds `email`, `handle`, `setupDone` and the
///    [UserProfile.toMap] fields.
/// 3. No user → signed out. Email not verified → unverified.
///    `setupDone` not true → needs profile. Otherwise → ready.
///
/// Screens never see Firebase: they call the [AuthService] methods and
/// read [status], [profile] and [handle].
class FirebaseAuthService extends AuthService {
  /// Pass [auth] and [firestore] to use other instances; null uses the
  /// app's default ones.
  FirebaseAuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance {
    _authChanges = _auth.authStateChanges().listen(_onUserChanged);
  }

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  late final StreamSubscription<User?> _authChanges;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocChanges;

  /// False until Firebase has said whether a session was saved.
  bool _sessionKnown = false;

  /// False until the first `users/{uid}` snapshot arrived for [_user].
  bool _userDocKnown = false;

  User? _user;
  String? _handle;
  bool _setupDone = false;
  UserProfile? _profile;
  bool _disposed = false;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  /// `handles/{handle}` holds the owner's `uid`. A document id can exist
  /// only once, so two students can never get the same handle.
  DocumentReference<Map<String, dynamic>> _handleDoc(String handle) =>
      _firestore.collection('handles').doc(handle);

  /// How many made-up handles to try before giving up.
  static const _handleAttempts = 5;

  /// How long a profile save waits for the server. Offline, Firestore
  /// keeps the change on the phone and sends it later; the screens
  /// already show it, so the app goes on instead of waiting.
  static const _offlineWait = Duration(seconds: 10);

  @override
  AuthStatus get status {
    if (!_sessionKnown) return AuthStatus.loading;
    final user = _user;
    if (user == null) return AuthStatus.signedOut;
    if (!user.emailVerified) return AuthStatus.unverified;
    if (!_userDocKnown) return AuthStatus.loading;
    if (!_setupDone) return AuthStatus.needsProfile;
    return AuthStatus.ready;
  }

  @override
  String? get uid => _user?.uid;

  @override
  String? get email => _user?.email;

  @override
  UserProfile? get profile => _profile;

  @override
  String? get handle => _handle;

  /// Called by Firebase on launch and after every log in or log out.
  void _onUserChanged(User? user) {
    _sessionKnown = true;
    unawaited(_userDocChanges?.cancel());
    _userDocChanges = null;
    _user = user;
    _userDocKnown = false;
    _handle = null;
    _setupDone = false;
    _profile = null;
    if (user != null) {
      _userDocChanges = _userDoc(user.uid)
          // Also report when the server confirms what the phone had, so a
          // missing document is known to be really missing.
          .snapshots(includeMetadataChanges: true)
          .listen(_onUserDoc, onError: _onUserDocError);
    }
    _notify();
  }

  /// Called with the current `users/{uid}` and again after every change,
  /// so a saved profile or a new handle shows on every screen at once.
  void _onUserDoc(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (!userDocIsKnown(
      exists: snapshot.exists,
      fromCache: snapshot.metadata.isFromCache,
    )) {
      return;
    }
    final data = snapshot.data() ?? const <String, dynamic>{};
    final handle = data['handle'];
    _handle = handle is String && handle.isNotEmpty ? handle : null;
    _setupDone = data['setupDone'] == true;
    _profile = _setupDone ? UserProfile.fromMap(data) : null;
    _userDocKnown = true;
    _notify();
  }

  /// The document could not be read (for example blocked by the rules).
  /// The app goes on as if there were no profile yet instead of showing
  /// a spinner forever; finishing setup writes the document again.
  void _onUserDocError(Object error) {
    _userDocKnown = true;
    _notify();
  }

  @override
  Future<void> logIn({
    required String localPart,
    required String password,
  }) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: SuEmail.full(localPart),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(authErrorFor(e.code));
    }
    // authStateChanges reports the user and loads the profile.
  }

  /// Creates the Firebase user, then claims the handle and writes
  /// `users/{uid}` in one transaction, then sends the verification email.
  ///
  /// The handle can only be checked once signed in (the rules allow
  /// reading `handles` only then). If the handle is taken or the write
  /// fails, the new Firebase user is deleted again, so the student can
  /// simply try again with another handle.
  @override
  Future<void> createAccount({
    required String localPart,
    required String password,
    String? handle,
  }) async {
    final email = SuEmail.full(localPart);
    final User user;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      user = credential.user!;
    } on FirebaseAuthException catch (e) {
      throw AuthException(authErrorFor(e.code));
    }

    try {
      await _createUserDocs(user, email, HandleRules.clean(handle ?? ''));
    } catch (e) {
      // Undo the half-made account; the screen shows why it failed.
      await user.delete().catchError((_) {});
      if (e is AuthException) rethrow;
      if (e is FirebaseException) throw AuthException(authErrorFor(e.code));
      throw const AuthException(AuthError.unknown);
    }

    // The account exists now. If the email can't be sent, Check your
    // inbox has a Resend button, so this does not fail the sign-up.
    try {
      await user.sendEmailVerification();
    } on FirebaseException {
      // Resend on the next screen.
    }
  }

  /// Claims [chosen] (or a made-up handle when it is empty) and writes
  /// the new `users/{uid}`, both or neither.
  Future<void> _createUserDocs(User user, String email, String chosen) async {
    final attempts = chosen.isEmpty ? _handleAttempts : 1;
    for (var i = 0; i < attempts; i++) {
      final handle = chosen.isEmpty ? HandleRules.generate() : chosen;
      final claimed = await _firestore.runTransaction((transaction) async {
        final handleDoc = _handleDoc(handle);
        if ((await transaction.get(handleDoc)).exists) return false;
        transaction
          ..set(handleDoc, {'uid': user.uid})
          ..set(_userDoc(user.uid), {
            'email': email,
            'handle': handle,
            'setupDone': false,
          });
        return true;
      });
      if (claimed) return;
    }
    throw const AuthException(AuthError.handleInUse);
  }

  /// Moves the student to a new handle in one transaction: the new
  /// `handles` document is created, the old one deleted and `users/{uid}`
  /// updated, all or nothing.
  @override
  Future<void> changeHandle(String handle) async {
    final uid = _user?.uid;
    if (uid == null) return;
    final chosen = HandleRules.clean(handle);
    final old = _handle;
    if (chosen == old) return;
    try {
      await _firestore.runTransaction((transaction) async {
        final newDoc = _handleDoc(chosen);
        final existing = await transaction.get(newDoc);
        if (existing.exists && existing.data()?['uid'] != uid) {
          throw const AuthException(AuthError.handleInUse);
        }
        transaction
          ..set(newDoc, {'uid': uid})
          ..set(_userDoc(uid), {'handle': chosen}, SetOptions(merge: true));
        if (old != null) transaction.delete(_handleDoc(old));
      });
    } on FirebaseException catch (e) {
      throw AuthException(authErrorFor(e.code));
    }
  }

  @override
  Future<void> resendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw AuthException(authErrorFor(e.code));
    }
  }

  /// Asks Firebase again whether the link was tapped. Firebase does not
  /// report this by itself, so the user is reloaded and the status is
  /// worked out again.
  @override
  Future<bool> checkEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      throw AuthException(authErrorFor(e.code));
    }
    _user = _auth.currentUser;
    final verified = _user?.emailVerified ?? false;
    if (verified) _notify();
    return verified;
  }

  /// Firebase emails a reset link. "No such account" is not reported, so
  /// the screen never reveals which emails have an account.
  @override
  Future<void> sendPasswordReset({required String localPart}) async {
    try {
      await _auth.sendPasswordResetEmail(email: SuEmail.full(localPart));
    } on FirebaseAuthException catch (e) {
      final error = authErrorFor(e.code);
      if (error == AuthError.wrongCredentials) return;
      throw AuthException(error);
    }
  }

  /// Writes the profile into `users/{uid}` and marks setup as done.
  /// `merge` keeps `email` and `handle`. The document listener then
  /// updates [profile] and [status], so every screen shows the change.
  @override
  Future<void> saveProfile(UserProfile profile) async {
    final uid = _user?.uid;
    if (uid == null) return;
    try {
      await _userDoc(uid)
          .set({...profile.toMap(), 'setupDone': true}, SetOptions(merge: true))
          .timeout(_offlineWait);
    } on TimeoutException {
      // Saved on the phone; Firestore sends it once online.
    } on FirebaseException catch (e) {
      throw AuthException(authErrorFor(e.code));
    }
  }

  @override
  Future<void> logOut() => _auth.signOut();

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_authChanges.cancel());
    unawaited(_userDocChanges?.cancel());
    super.dispose();
  }
}

/// Whether a `users/{uid}` snapshot really says what the student has.
///
/// Without a connection Firestore answers from the phone. If the document
/// was never saved there, it looks missing even though the server has it.
/// Believing that would open profile setup again, and "Skip for now"
/// would then replace the real profile with an empty one. So "missing"
/// only counts when the server says it.
bool userDocIsKnown({required bool exists, required bool fromCache}) =>
    exists || !fromCache;

/// Turns a Firebase error code into an [AuthError] the screens know.
///
/// An unknown email and a wrong password give the same error, so the
/// app never reveals which accounts exist.
AuthError authErrorFor(String code) => switch (code) {
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' ||
  'invalid-email' ||
  'user-disabled' => AuthError.wrongCredentials,
  'email-already-in-use' => AuthError.emailInUse,
  'weak-password' => AuthError.weakPassword,
  'too-many-requests' => AuthError.tooManyRequests,
  'network-request-failed' || 'unavailable' => AuthError.network,
  _ => AuthError.unknown,
};
