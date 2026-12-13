import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:suggest/core/routes/app_routes.dart';
import 'package:suggest/core/theme/app_theme.dart';
import 'package:suggest/features/home/catalog_repository.dart';
import 'package:suggest/features/shell/main_shell.dart';
import 'package:suggest/services/auth_service.dart';
import 'package:suggest/services/course_catalog.dart';
import 'package:suggest/services/fake_auth_service.dart';
import 'package:suggest/services/review_repository.dart';

/// The app's routes with the services they need, like in the real app:
/// the session, the course catalog and the reviews.
Widget _app() => AuthScope(
  service: FakeAuthService(delay: Duration.zero),
  child: MultiProvider(
    providers: [
      ChangeNotifierProvider<CourseCatalog>(
        create: (_) => CourseCatalog(
          repository: const MockCatalogRepository(delay: Duration.zero),
        )..load(),
      ),
      Provider<ReviewRepository>(create: (_) => FakeReviewRepository()),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      initialRoute: AppRoutes.home,
      routes: AppRoutes.table,
      onGenerateRoute: AppRoutes.onGenerateRoute,
    ),
  ),
);

void main() {
  testWidgets('bottom bar switches between the three tabs', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle(); // Home loads its courses first.
    expect(find.byType(MainShell), findsOneWidget);
    expect(find.text('Courses'), findsWidgets);

    await tester.tap(find.text('Community'));
    await tester.pumpAndSettle();
    expect(find.text('Exchange'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('My Profile'), findsOneWidget);
  });

  testWidgets('a course opens by code and goes back', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle(); // Home loads its courses first.
    await tester.tap(find.byKey(const Key('shelf-CS 310')));
    await tester.pumpAndSettle();
    expect(find.text('CS 310'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(MainShell), findsOneWidget);
  });
}
