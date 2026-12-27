import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/dismiss_keyboard_on_tap.dart';
import 'core/widgets/offline_banner.dart';
import 'features/profile/my_profile_store.dart';
import 'features/program/program_post_store.dart';
import 'services/auth_service.dart';
import 'services/course_catalog.dart';
import 'services/review_repository.dart';
import 'services/sync_status.dart';

class SUggestApp extends StatelessWidget {
  const SUggestApp({
    super.key,
    required this.auth,
    this.catalog,
    this.reviews,
    this.syncStatus,
  });

  /// Sign-in for the whole app: FakeAuthService until Firebase sign-in
  /// is ready.
  final AuthService auth;

  /// Tests pass their own catalog and reviews; the app makes the real
  /// ones.
  final CourseCatalog? catalog;
  final ReviewRepository? reviews;
  final SyncStatus? syncStatus;

  @override
  Widget build(BuildContext context) {
    // Shared state for every screen. AuthScope also provides AuthService.
    return AuthScope(
      service: auth,
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<SyncStatus>(
            create: (_) => syncStatus ?? SyncStatus(),
          ),
          ChangeNotifierProvider<CourseCatalog>(
            create: (_) => catalog ?? (CourseCatalog()..load()),
          ),
          Provider<ReviewRepository>(
            create: (context) =>
                reviews ?? ReviewRepository(status: context.read<SyncStatus>()),
          ),
          ChangeNotifierProvider<MyProfileStore>.value(
            value: MyProfileStore.instance,
          ),
          ChangeNotifierProvider<ProgramPostStore>.value(
            value: ProgramPostStore.instance,
          ),
        ],
        child: MaterialApp(
          title: 'SUggest',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          initialRoute: AppRoutes.start,
          routes: AppRoutes.table,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          // Tapping empty space closes the keyboard on every screen.
          // The banner above them says when the data may be old.
          builder: (context, child) => OfflineBanner(
            child: DismissKeyboardOnTap(
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
