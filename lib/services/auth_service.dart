import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../models/user_profile.dart';

/// Where the signed-in user is in the sign-in flow. The app picks the
/// first screen from this (design: "Which screen opens first").
enum AuthStatus {
  /// The app has just opened and is still finding out whether someone is
  /// signed in (Firebase restores the session in the background): show a
  /// spinner, so Welcome doesn't flash before Home.
  loading,

  /// No one is signed in: open Welcome.
  signedOut,

  /// Signed in, email not verified yet: open Check your inbox.
  unverified,

  /// Verified, but profile setup not finished or skipped: open the
  /// profile intro.
  needsProfile,

  /// Verified and set up: open Home.
  ready,
}

/// Why an auth action failed. Screens turn these into messages.
enum AuthError {
  /// Email and password don't match. Deliberately the same error for an
  /// unknown email, so the app never reveals which accounts exist.
  wrongCredentials,

  /// Create account with an email that already has an account.
  emailInUse,

  /// Create account or change handle with a handle someone else has.
  handleInUse,

  /// Create account with a password the server finds too weak.
  weakPassword,

  /// Too many attempts in a short time; the server blocks for a while.
  tooManyRequests,

  /// No internet.
  network,

  /// Anything else that went wrong on the server.
  unknown;

  /// The message a screen shows for this error.
  String get message => switch (this) {
    wrongCredentials =>
      "That email and password don't match. Try again, or reset your "
          'password.',
    emailInUse => 'This email already has an account.',
    handleInUse => HandleRules.takenMessage,
    weakPassword => 'This password is too weak. Choose a stronger one.',
    tooManyRequests => 'Too many attempts. Wait a few minutes and try again.',
    network => 'No connection. Check your internet and try again.',
    unknown => 'Something went wrong. Please try again.',
  };
}

class AuthException implements Exception {
  const AuthException(this.error);
  final AuthError error;

  /// The message a screen shows for this failure.
  String get message => error.message;

  @override
  String toString() => 'AuthException($error)';
}

/// The public handle shown on a student's reviews instead of their name,
/// for example "bosphorus_coder" (shown as "@bosphorus_coder").
abstract final class HandleRules {
  static final _pattern = RegExp(r'^[a-z0-9_]{3,20}$');

  /// The message shown under the field when [isValid] fails.
  static const formatMessage =
      'Use 3–20 lowercase letters, numbers or underscores.';

  /// The message shown when someone else has the handle.
  static const takenMessage = 'That handle is already taken. Try another one.';

  /// Lower case with no "@" or spaces around, so "@Deniz " is "deniz".
  static String clean(String handle) {
    final text = handle.trim().toLowerCase();
    return text.startsWith('@') ? text.substring(1) : text;
  }

  static bool isValid(String handle) => _pattern.hasMatch(clean(handle));

  static const _words = [
    'sakura',
    'tulip',
    'bosphorus',
    'ferry',
    'simit',
    'campus',
    'maple',
    'harbor',
  ];
  static const _animals = ['owl', 'fox', 'heron', 'lynx', 'otter', 'gull'];

  /// A random handle such as "tulip_heron42". Pass [random] for a
  /// repeatable result.
  static String generate([Random? random]) {
    final r = random ?? Random();
    final word = _words[r.nextInt(_words.length)];
    final animal = _animals[r.nextInt(_animals.length)];
    return '${word}_$animal${10 + r.nextInt(90)}';
  }
}

/// Sign-in, sign-up, verification and the private profile.
///
/// In Step 2 the app uses [FakeAuthService]; Step 3 adds a Firebase
/// version of this same class. Emails are always the part before the @,
/// because the @sabanciuniv.edu ending is fixed.
abstract class AuthService extends ChangeNotifier {
  AuthStatus get status;

  /// The signed-in user's id, or null. Every Firestore document a user
  /// creates stores it in its `uid` field. [FakeAuthService] returns
  /// `fake-<name>`, for example `fake-deniz.yilmaz`.
  String? get uid;

  /// The full address of the signed-in user, or null.
  String? get email;

  /// The private profile, or null before setup.
  UserProfile? get profile;

  /// The public handle of the signed-in user, without the "@", or null.
  String? get handle;

  Future<void> logIn({required String localPart, required String password});

  /// Creates the account. [handle] is the public handle the student
  /// chose; when it is null or empty, a free one is made up. Fails with
  /// [AuthError.handleInUse] when the handle is taken.
  Future<void> createAccount({
    required String localPart,
    required String password,
    String? handle,
  });

  /// Changes the public handle. Fails with [AuthError.handleInUse] when
  /// another student has it.
  Future<void> changeHandle(String handle);

  /// Sends the verification link again. The old link stops working.
  Future<void> resendVerificationEmail();

  /// Checks whether the link was tapped. Returns true when verified.
  Future<bool> checkEmailVerified();

  /// Sends a reset link. Succeeds whether or not the account exists, so
  /// the screen never reveals it.
  Future<void> sendPasswordReset({required String localPart});

  /// Saves the profile from setup, or an empty one after "Skip for now".
  Future<void> saveProfile(UserProfile profile);

  Future<void> logOut();
}

/// Gives every screen below it access to the [AuthService] and rebuilds
/// listeners when the status changes.
///
/// It also puts the service in a `ChangeNotifierProvider<AuthService>`,
/// so `context.watch<AuthService>()` works too. Screens can keep using
/// [AuthScope.of], which also works inside callbacks.
class AuthScope extends StatelessWidget {
  const AuthScope({super.key, required this.service, required this.child});

  final AuthService service;
  final Widget child;

  static AuthService of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_AuthNotifierScope>();
    assert(scope != null, 'No AuthScope above this widget.');
    return scope!.notifier!;
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AuthService>.value(
      value: service,
      child: _AuthNotifierScope(notifier: service, child: child),
    );
  }
}

class _AuthNotifierScope extends InheritedNotifier<AuthService> {
  const _AuthNotifierScope({required super.notifier, required super.child});
}
