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
          .snapshots()
          .listen(_onUserDoc, onError: _onUserDocError);
    }
    _notify();
  }

  /// Called with the current `users/{uid}` and again after every change,
  /// so a saved profile or a new handle shows on every screen at once.
  void _onUserDoc(DocumentSnapshot<Map<String, dynamic>> snapshot) {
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

  @override
  Future<void> createAccount({
    required String localPart,
    required String password,
    String? handle,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> changeHandle(String handle) {
    throw UnimplementedError();
  }

  @override
  Future<void> resendVerificationEmail() {
    throw UnimplementedError();
  }

  @override
  Future<bool> checkEmailVerified() {
    throw UnimplementedError();
  }

  @override
  Future<void> sendPasswordReset({required String localPart}) {
    throw UnimplementedError();
  }

  @override
  Future<void> saveProfile(UserProfile profile) {
    throw UnimplementedError();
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
