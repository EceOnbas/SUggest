import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/services/sync_status.dart';

/// A query result: true when it is the copy saved on the phone.
typedef _Result = bool;

void main() {
  late SyncStatus status;
  late StreamController<_Result> query;

  setUp(() {
    status = SyncStatus(grace: const Duration(milliseconds: 20));
    query = StreamController<_Result>();
  });
  tearDown(() => status.dispose());

  Stream<_Result> track() =>
      status.track(() => query.stream, fromCache: (saved) => saved);
  Future<void> waitForGrace() =>
      Future<void>.delayed(const Duration(milliseconds: 80));

  test('saved data counts as offline until the server answers', () async {
    final results = <_Result>[];
    final sub = track().listen(results.add);

    query.add(true);
    await waitForGrace();
    expect(status.offline, isTrue);

    query.add(false);
    await pumpEventQueue();
    expect(status.offline, isFalse);
    expect(results, [true, false], reason: 'every result is passed on');
    await sub.cancel();
  });

  test('a quick answer from the server never counts as offline', () async {
    var changes = 0;
    status.addListener(() => changes++);
    final sub = track().listen((_) {});

    query.add(true);
    await pumpEventQueue();
    query.add(false);
    await waitForGrace();

    expect(changes, 0);
    await sub.cancel();
  });

  test('closing a screen closes its query and forgets it', () async {
    final sub = track().listen((_) {});
    query.add(true);
    await waitForGrace();
    expect(status.offline, isTrue);

    await sub.cancel();
    await pumpEventQueue();
    expect(query.hasListener, isFalse);
    expect(status.offline, isFalse);
  });

  test('a failed query passes its error on and is not offline', () async {
    final errors = <Object>[];
    final sub = track().listen((_) {}, onError: errors.add);
    query.add(true);
    query.addError(StateError('refused'));
    await waitForGrace();

    expect(errors.single, isA<StateError>());
    expect(status.offline, isFalse);
    await sub.cancel();
  });
}
