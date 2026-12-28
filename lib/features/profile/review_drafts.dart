import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/map_read.dart';
import '../../models/review_topic.dart';

/// A new review the student has started but not submitted.
class ReviewDraft {
  const ReviewDraft({
    this.courseCode,
    this.scores = const {},
    this.tags = const [],
    this.feedback = '',
  });

  /// For example "CS 310", or null when no course is picked yet.
  final String? courseCode;
  final Map<ReviewTopic, int> scores;
  final List<ReviewTopic> tags;
  final String feedback;

  /// True when there is nothing worth keeping. A course alone does not
  /// count: it takes one tap to pick again.
  bool get isEmpty => scores.isEmpty && tags.isEmpty && feedback.trim().isEmpty;

  Map<String, dynamic> toMap() => {
    'courseCode': courseCode,
    'scores': {for (final e in scores.entries) e.key.name: e.value},
    'tags': [for (final t in tags) t.name],
    'feedback': feedback,
  };

  /// Missing or wrong fields get empty defaults.
  factory ReviewDraft.fromMap(Map<String, dynamic> map) => ReviewDraft(
    courseCode: readOptionalString(map['courseCode']),
    scores: ReviewTopic.scoresFrom(map['scores']),
    tags: ReviewTopic.listFrom(map['tags']),
    feedback: readString(map['feedback']),
  );
}

/// Keeps an unfinished review with Shared Preferences, so it is still
/// there after the app is closed and opened again.
///
/// Each signed-in student has one draft, the latest, saved under their
/// uid, so another student on the same phone never sees it.
class ReviewDrafts {
  const ReviewDrafts();

  static String _key(String uid) => 'review.draft.$uid';

  /// The saved draft. Null when there is none or it can't be read.
  Future<ReviewDraft?> load(String? uid) async {
    if (uid == null) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString(_key(uid)) ?? 'null');
      if (saved is! Map<String, dynamic>) return null;
      final draft = ReviewDraft.fromMap(saved);
      return draft.isEmpty ? null : draft;
    } catch (_) {
      return null;
    }
  }

  /// Saves [draft] over the last one. An empty draft removes it.
  Future<void> save(String? uid, ReviewDraft draft) async {
    if (uid == null) return;
    if (draft.isEmpty) return clear(uid);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(uid), jsonEncode(draft.toMap()));
    } catch (_) {
      // The form still works; only the draft is not kept.
    }
  }

  Future<void> clear(String? uid) async {
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key(uid));
    } catch (_) {
      // Nothing to remove.
    }
  }
}
