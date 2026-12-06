import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:suggest/app.dart';
import 'package:suggest/features/auth/welcome_screen.dart';
import 'package:suggest/features/home/catalog_repository.dart';
import 'package:suggest/services/auth_service.dart';
import 'package:suggest/services/course_catalog.dart';
import 'package:suggest/services/fake_auth_service.dart';
import 'package:suggest/services/review_repository.dart';

void main() {
  testWidgets('the shared services are available from Provider', (
    tester,
  ) async {
    final auth = FakeAuthService(delay: Duration.zero);
    final catalog = CourseCatalog(
      repository: const MockCatalogRepository(delay: Duration.zero),
    );
    final reviews = FakeReviewRepository();
    await tester.pumpWidget(
      SUggestApp(auth: auth, catalog: catalog, reviews: reviews),
    );

    final context = tester.element(find.byType(WelcomeScreen));
    expect(AuthScope.of(context), same(auth));
    expect(context.read<AuthService>(), same(auth));
    expect(context.read<CourseCatalog>(), same(catalog));
    expect(context.read<ReviewRepository>(), same(reviews));
  });

  testWidgets('AuthScope rebuilds its listeners when the user changes', (
    tester,
  ) async {
    final auth = FakeAuthService(delay: Duration.zero);
    await tester.pumpWidget(
      AuthScope(
        service: auth,
        child: Builder(
          builder: (context) => Text(
            AuthScope.of(context).uid ?? 'nobody',
            textDirection: TextDirection.ltr,
          ),
        ),
      ),
    );
    expect(find.text('nobody'), findsOneWidget);

    await auth.logIn(
      localPart: FakeAuthService.showcaseAccount,
      password: FakeAuthService.demoAccounts[FakeAuthService.showcaseAccount]!,
    );
    await tester.pump();
    expect(
      find.text('fake-${FakeAuthService.showcaseAccount}'),
      findsOneWidget,
    );
  });
}
