import 'package:cloud_firestore/cloud_firestore.dart';

/// A student's post on a program page, for example a question about
/// which courses to take first.
///
/// Stored in the `programPosts` collection with an auto id.
class ProgramPost {
  const ProgramPost({
    required this.id,
    required this.uid,
    required this.programName,
    required this.topic,
    required this.text,
    required this.term,
    required this.posted,
    this.edited,
    this.authorHandle,
  });

  /// The Firestore document id.
  final String id;

  /// The author's user id. Only the author can edit or delete the post.
  final String uid;

  /// The program the post belongs to, for example "Mathematics".
  final String programName;

  /// One of [ProgramPost.topics].
  final String topic;
  final String text;

  /// The term it was written in, for example "Fall 2026".
  final String term;

  /// When it was posted. Lists are sorted by this, newest first.
  final DateTime posted;

  /// When it was last edited, or null if it never was.
  final DateTime? edited;

  /// The author's public handle without the "@". Null shows "Anonymous".
  final String? authorHandle;

  /// The topics a post can have.
  static const topics = ['Question', 'Advice', 'Course order', 'Experience'];

  /// The post as a `programPosts` document. The id is not stored in
  /// the document; Firestore keeps it as the document id.
  Map<String, dynamic> toMap() => {
    'uid': uid,
    'authorHandle': authorHandle,
    'programName': programName,
    'topic': topic,
    'text': text,
    'term': term,
    'posted': Timestamp.fromDate(posted),
    'edited': edited == null ? null : Timestamp.fromDate(edited!),
  };

  /// Reads a `programPosts` document. [id] is the document id. Missing
  /// or wrong fields get empty defaults, so a broken document never
  /// crashes the list.
  factory ProgramPost.fromMap(Map<String, dynamic> map, {String id = ''}) =>
      ProgramPost(
        id: id,
        uid: (map['uid'] as String?) ?? '',
        programName: (map['programName'] as String?) ?? '',
        topic: (map['topic'] as String?) ?? '',
        text: (map['text'] as String?) ?? '',
        term: (map['term'] as String?) ?? '',
        posted: _date(map['posted']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        edited: _date(map['edited']),
        authorHandle: map['authorHandle'] as String?,
      );

  /// A copy with some fields changed, used when a post is edited.
  ProgramPost copyWith({String? topic, String? text, DateTime? edited}) =>
      ProgramPost(
        id: id,
        uid: uid,
        programName: programName,
        topic: topic ?? this.topic,
        text: text ?? this.text,
        term: term,
        posted: posted,
        edited: edited ?? this.edited,
        authorHandle: authorHandle,
      );

  static DateTime? _date(Object? value) => switch (value) {
    Timestamp() => value.toDate(),
    DateTime() => value,
    _ => null,
  };
}
