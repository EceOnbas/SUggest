import 'dart:async';

/// Loads one thing from the [server], or the copy saved on the phone
/// when there is no connection.
///
/// The saved [cache] copy is used when the server has not answered after
/// [patience], or fails with an error that [isOffline] recognises. With
/// no saved copy it keeps waiting for the server, [limit] in all, and
/// then throws the server's error or a [TimeoutException].
Future<T> loadOrCached<T>({
  required Future<T> Function() server,
  required Future<T> Function() cache,
  required bool Function(Object error) isOffline,
  Duration patience = const Duration(seconds: 4),
  Duration limit = const Duration(seconds: 10),
}) async {
  final answer = server();
  try {
    return await answer.timeout(patience);
  } catch (e) {
    if (e is! TimeoutException && !isOffline(e)) rethrow;
  }
  try {
    return await cache();
  } catch (_) {
    // Nothing saved on this phone.
    return answer.timeout(limit - patience);
  }
}
