import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../services/auth_service.dart';
import '../../../services/review_repository.dart';
import '../models/my_review.dart';

/// The signed-in student's reviews as one screen sees them right now.
class MyReviews {
  const MyReviews._({this.list, this.error, required this.retry});

  /// Newest first. Null while loading or after an error.
  final List<MyReview>? list;

  /// Why loading failed, or null.
  final Object? error;

  /// Starts loading again after an error.
  final VoidCallback retry;

  bool get loading => list == null && error == null;

  /// The review of [courseCode], or null.
  MyReview? forCourse(String? courseCode) {
    for (final r in list ?? const <MyReview>[]) {
      if (r.courseCode == courseCode) return r;
    }
    return null;
  }

  /// The codes of the reviewed courses, for example {"CS 310"}.
  Set<String> get courseCodes => {
    for (final r in list ?? const []) r.courseCode,
  };
}

/// Listens to the signed-in student's reviews from the
/// [ReviewRepository] and rebuilds [builder] whenever they change: after
/// a save or delete on any screen, or when another student signs in.
class MyReviewsBuilder extends StatefulWidget {
  const MyReviewsBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, MyReviews reviews) builder;

  @override
  State<MyReviewsBuilder> createState() => _MyReviewsBuilderState();
}

class _MyReviewsBuilderState extends State<MyReviewsBuilder> {
  String? _uid;
  bool _started = false;
  StreamSubscription<List<MyReview>>? _subscription;
  List<MyReview>? _list;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Depends on the auth service, so this runs again when the user
    // signs in or out.
    final uid = AuthScope.of(context).uid;
    if (_started && uid == _uid) return;
    _started = true;
    _uid = uid;
    _listen();
  }

  void _listen() {
    _subscription?.cancel();
    _list = null;
    _error = null;
    final uid = _uid;
    // Nullable lookup: a screen shown without the app's providers says
    // the reviews could not load instead of crashing.
    final repository = context.read<ReviewRepository?>();
    if (uid == null) {
      _list = const [];
    } else if (repository == null) {
      _error = const ReviewException("Couldn't load your reviews.");
    } else {
      _subscription = repository
          .watchMyReviews(uid)
          .listen(
            (list) => setState(() {
              _list = list;
              _error = null;
            }),
            onError: (Object e) => setState(() {
              _list = null;
              _error = e;
            }),
          );
    }
  }

  void _retry() => setState(_listen);

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    MyReviews._(list: _list, error: _error, retry: _retry),
  );
}
