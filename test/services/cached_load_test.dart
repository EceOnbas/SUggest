import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/services/cached_load.dart';

class _Offline implements Exception {}

class _Refused implements Exception {}

void main() {
  Future<String> load(
    Future<String> Function() server, {
    Future<String> Function()? cache,
  }) => loadOrCached(
    server: server,
    cache: cache ?? () async => 'saved',
    isOffline: (e) => e is _Offline,
    patience: const Duration(milliseconds: 20),
    limit: const Duration(milliseconds: 200),
  );
  Future<String> nothingSaved() async => throw StateError('nothing saved');

  test('the server answer wins when there is a connection', () async {
    expect(await load(() async => 'live'), 'live');
  });

  test('the saved copy is used when the server does not answer', () async {
    expect(await load(() => Completer<String>().future), 'saved');
  });

  test('the saved copy is used when the server cannot be reached', () async {
    expect(await load(() async => throw _Offline()), 'saved');
  });

  test('a refused load is an error, never the saved copy', () {
    expect(load(() async => throw _Refused()), throwsA(isA<_Refused>()));
  });

  test('with nothing saved, a slow answer still counts', () async {
    Future<String> slow() =>
        Future.delayed(const Duration(milliseconds: 60), () => 'late');
    expect(await load(slow, cache: nothingSaved), 'late');
  });

  test('with nothing saved and no answer it stops waiting', () {
    expect(
      load(() => Completer<String>().future, cache: nothingSaved),
      throwsA(isA<TimeoutException>()),
    );
  });
}
