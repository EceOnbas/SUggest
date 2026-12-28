import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:suggest/core/widgets/offline_banner.dart';
import 'package:suggest/services/sync_status.dart';

void main() {
  testWidgets('the banner shows while offline and keeps what was typed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final status = SyncStatus(grace: Duration.zero);
    final query = StreamController<bool>();
    final sub = status
        .track(() => query.stream, fromCache: (saved) => saved)
        .listen((_) {});
    await tester.pumpWidget(
      ChangeNotifierProvider<SyncStatus>(
        create: (_) => status,
        child: MaterialApp(
          builder: (_, child) => OfflineBanner(child: child!),
          home: const Scaffold(body: TextField()),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'half a review');
    expect(find.text(OfflineBanner.message), findsNothing);

    query.add(true);
    await tester.pumpAndSettle(const Duration(milliseconds: 10));
    expect(find.text(OfflineBanner.message), findsOneWidget);
    expect(find.text('half a review'), findsOneWidget);

    query.add(false);
    await tester.pumpAndSettle(const Duration(milliseconds: 10));
    expect(find.text(OfflineBanner.message), findsNothing);
    expect(find.text('half a review'), findsOneWidget);
    unawaited(sub.cancel());
  });
}
