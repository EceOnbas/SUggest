import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/app.dart';
import 'package:suggest/features/auth/auth_gate.dart';
import 'package:suggest/features/auth/welcome_screen.dart';
import 'package:suggest/services/auth_service.dart';
import 'package:suggest/services/fake_auth_service.dart';

/// A fake that is still restoring the session until [finishRestoring].
class _RestoringAuth extends FakeAuthService {
  _RestoringAuth() : super(delay: Duration.zero);

  bool _restoring = true;

  @override
  AuthStatus get status => _restoring ? AuthStatus.loading : super.status;

  void finishRestoring() {
    _restoring = false;
    notifyListeners();
  }
}

void main() {
  testWidgets('shows a spinner while the session is restored, then Welcome', (
    tester,
  ) async {
    final auth = _RestoringAuth();
    await tester.pumpWidget(SUggestApp(auth: auth));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(WelcomeScreen), findsNothing);

    auth.finishRestoring();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets('a session that takes long says to check the internet', (
    tester,
  ) async {
    final auth = _RestoringAuth();
    await tester.pumpWidget(SUggestApp(auth: auth));
    expect(find.text(AuthGate.slowMessage), findsNothing);

    await tester.pump(const Duration(seconds: 8));
    expect(find.text(AuthGate.slowMessage), findsOneWidget);

    auth.finishRestoring();
    await tester.pump();
    expect(find.text(AuthGate.slowMessage), findsNothing);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  test('every auth error has its own message', () {
    final messages = {for (final e in AuthError.values) e.message};
    expect(messages, hasLength(AuthError.values.length));
    expect(messages.every((m) => m.isNotEmpty), isTrue);
    expect(
      const AuthException(AuthError.tooManyRequests).message,
      AuthError.tooManyRequests.message,
    );
  });
}
