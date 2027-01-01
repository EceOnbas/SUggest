import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/services/auth_service.dart';
import 'package:suggest/services/firebase_auth_service.dart';

// Tests never talk to Firebase, so only the error mapping is checked
// here. The sign-in flow itself is tested with FakeAuthService.
void main() {
  test('wrong password and unknown email look the same', () {
    for (final code in [
      'invalid-credential',
      'wrong-password',
      'user-not-found',
      'invalid-email',
      'user-disabled',
    ]) {
      expect(authErrorFor(code), AuthError.wrongCredentials, reason: code);
    }
  });

  test('each common Firebase error gets its own message', () {
    expect(authErrorFor('email-already-in-use'), AuthError.emailInUse);
    expect(authErrorFor('weak-password'), AuthError.weakPassword);
    expect(authErrorFor('too-many-requests'), AuthError.tooManyRequests);
    expect(authErrorFor('network-request-failed'), AuthError.network);
    expect(authErrorFor('unavailable'), AuthError.network);
  });

  test('a profile missing only on the phone is not taken as no profile', () {
    // Offline and never saved on this phone: wait for the server.
    expect(userDocIsKnown(exists: false, fromCache: true), isFalse);
    // The server says there is none: a new student, open setup.
    expect(userDocIsKnown(exists: false, fromCache: false), isTrue);
    // The saved copy is enough to open the app offline.
    expect(userDocIsKnown(exists: true, fromCache: true), isTrue);
    expect(userDocIsKnown(exists: true, fromCache: false), isTrue);
  });

  test('an unknown code never crashes', () {
    expect(authErrorFor('something-new'), AuthError.unknown);
    expect(authErrorFor(''), AuthError.unknown);
  });
}
