import 'dart:async';

import 'package:flutter/foundation.dart';

/// Knows whether the lists on screen come from the server or from the
/// copy Firestore saved on the phone. `OfflineBanner` shows it.
///
/// Repositories pass their live queries through [track]. As soon as one
/// of them only has the saved copy, and still does after [grace], the
/// app counts as [offline]. When the server answers again it stops.
class SyncStatus extends ChangeNotifier {
  SyncStatus({this.grace = const Duration(seconds: 3)});

  /// Firestore often sends the saved copy just before the server's
  /// answer. Waiting this long keeps the banner from flashing.
  final Duration grace;

  /// The queries that only have the saved copy right now.
  final Set<Object> _waiting = {};
  Timer? _timer;
  bool _offline = false;
  bool _disposed = false;

  /// True while a list on screen may be out of date.
  bool get offline => _offline;

  /// Opens a query with [open] and passes its results on. [fromCache]
  /// says whether a result is the saved copy. The query is closed, and
  /// forgotten here, as soon as nobody listens any more.
  Stream<T> track<T>(
    Stream<T> Function() open, {
    required bool Function(T result) fromCache,
  }) => Stream.multi((controller) {
    final query = Object();
    final Stream<T> results;
    try {
      results = open();
    } catch (e, stack) {
      controller.addError(e, stack);
      controller.close();
      return;
    }
    final subscription = results.listen(
      (result) {
        _report(query, waiting: fromCache(result));
        controller.add(result);
      },
      onError: (Object e, StackTrace stack) {
        _report(query, waiting: false);
        controller.addError(e, stack);
      },
      onDone: () {
        _report(query, waiting: false);
        controller.close();
      },
    );
    controller.onCancel = () {
      _report(query, waiting: false);
      return subscription.cancel();
    };
  });

  void _report(Object query, {required bool waiting}) {
    if (_disposed) return;
    waiting ? _waiting.add(query) : _waiting.remove(query);
    if (_waiting.isEmpty) {
      _timer?.cancel();
      _timer = null;
      // A query can close while Flutter is removing its screen, when
      // widgets may not rebuild yet, so tell them right after.
      if (_offline) scheduleMicrotask(_update);
    } else if (!_offline) {
      _timer ??= Timer(grace, _update);
    }
  }

  void _update() {
    _timer = null;
    final offline = _waiting.isNotEmpty;
    if (_disposed || offline == _offline) return;
    _offline = offline;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
