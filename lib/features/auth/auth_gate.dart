import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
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

  static const slowMessage =
      "Can't reach SUggest. Check your internet; the app opens when the "
      'connection is back.';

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
///
/// Without a connection the student's profile may not load. After
/// [patience] a message says why the app is waiting; the app opens by
/// itself once the connection is back.
class _RestoringSession extends StatefulWidget {
  const _RestoringSession();

  static const patience = Duration(seconds: 8);

  @override
  State<_RestoringSession> createState() => _RestoringSessionState();
}

class _RestoringSessionState extends State<_RestoringSession> {
  late final Timer _timer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      _RestoringSession.patience,
      () => setState(() => _slow = true),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: AppSpacing.pagePadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                color: AppColors.primary,
                semanticsLabel: 'Loading',
              ),
              if (_slow) ...[
                const SizedBox(height: AppSpacing.xl),
                Text(
                  AuthGate.slowMessage,
                  style: AppTextStyles.lead,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
