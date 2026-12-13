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

  test('an unknown code never crashes', () {
    expect(authErrorFor('something-new'), AuthError.unknown);
    expect(authErrorFor(''), AuthError.unknown);
  });
}
