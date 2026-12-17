import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';
import '../../services/course_catalog.dart';
import '../profile_setup/profile_setup_flow.dart';
import '../shell/main_shell.dart';
import 'check_inbox_screen.dart';
import 'welcome_screen.dart';

/// Picks the first screen from the session, as in the design:
///
/// | Session                        | First screen     |
/// |--------------------------------|------------------|
/// | Still being restored           | Spinner          |
/// | Not signed in                  | Welcome          |
/// | Signed in, email not verified  | Check your inbox |
/// | Verified, no profile yet       | Profile intro    |
/// | Verified, profile exists       | Home             |
///
/// It rebuilds whenever the auth status changes. After logging in or
/// out, screens return here with [AppRoutes.restart].
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final status = AuthScope.of(context).status;
    if (status == AuthStatus.needsProfile || status == AuthStatus.ready) {
      // Courses loaded before sign-in may be empty; see
      // [CourseCatalog.loadIfEmpty].
      final catalog = context.read<CourseCatalog>();
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => catalog.loadIfEmpty(),
      );
    }
    return switch (status) {
      AuthStatus.loading => const _RestoringSession(),
      AuthStatus.signedOut => const WelcomeScreen(),
      AuthStatus.unverified => const CheckInboxScreen(),
      AuthStatus.needsProfile => const ProfileSetupFlow(),
      AuthStatus.ready => const MainShell(),
    };
  }
}

/// Shown for the moment it takes to restore a saved session on launch.
class _RestoringSession extends StatelessWidget {
  const _RestoringSession();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          semanticsLabel: 'Loading',
        ),
      ),
    );
  }
}
