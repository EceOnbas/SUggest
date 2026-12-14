import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/map_read.dart';
import 'geo.dart';

/// A partner school students go to, with how many Sabancı students went.
class Destination {
  const Destination({
    required this.school,
    required this.city,
    required this.lat,
    required this.lon,
    required this.students,
    required this.region,
  });

  final String school;
  final String city;
  final double lat;
  final double lon;
  final int students;
  final MapRegion region;

  /// Distance from the Sabancı campus in kilometres.
  double get distanceKm => haversineKm(sabanciLat, sabanciLon, lat, lon);

  /// "1,850 km from campus".
  String get distanceLabel {
    final km = distanceKm.round();
    final digits = km.toString();
    final grouped = digits.length > 3
        ? '${digits.substring(0, digits.length - 3)},${digits.substring(digits.length - 3)}'
        : digits;
    return '$grouped km from campus';
  }

  /// The school as an `exchangeDestinations` document. The region is
  /// stored by its name ("europe" or "world"), because Firestore cannot
  /// store an enum.
  Map<String, dynamic> toMap() => {
    'school': school,
    'city': city,
    'lat': lat,
    'lon': lon,
    'students': students,
    'region': region.name,
  };

  /// Reads an `exchangeDestinations` document. Missing fields get empty
  /// defaults; an unknown region becomes [MapRegion.world].
  factory Destination.fromMap(Map<String, dynamic> map) => Destination(
    school: readString(map['school']),
    city: readString(map['city']),
    lat: readDouble(map['lat']),
    lon: readDouble(map['lon']),
    students: readInt(map['students']),
    region: regionFromName(map['region']),
  );
}

/// "europe" -> [MapRegion.europe]. Anything else is [MapRegion.world].
MapRegion regionFromName(Object? name) => MapRegion.values.firstWhere(
  (r) => r.name == name,
  orElse: () => MapRegion.world,
);

/// A moderated experience post about one school. Posts are anonymous.
class ExchangePost {
  const ExchangePost({
    required this.id,
    required this.school,
    required this.term,
    required this.text,
    this.topics = const [],
    this.posted,
  });

  /// The Firestore document id.
  final String id;
  final String school;
  final String term;
  final String text;
  final List<String> topics;

  /// When the post was added. Null for posts without a date; they are
  /// listed last.
  final DateTime? posted;

  /// The post as an `exchangePosts` document. Posts are anonymous, so no
  /// author is stored.
  Map<String, dynamic> toMap() => {
    'school': school,
    'term': term,
    'text': text,
    'topics': topics,
    'posted': posted == null ? null : Timestamp.fromDate(posted!),
  };

  /// Reads an `exchangePosts` document. [id] is the document id.
  factory ExchangePost.fromMap(Map<String, dynamic> map, {String id = ''}) {
    final posted = map['posted'];
    return ExchangePost(
      id: id,
      school: readString(map['school']),
      term: readString(map['term']),
      text: readString(map['text']),
      topics: readStrings(map['topics']),
      posted: posted is Timestamp ? posted.toDate() : null,
    );
  }
}

/// Topic filters on the posts list. The first entry means "no filter".
const exchangeTopics = [
  'All topics',
  'Application',
  'Courses',
  'Housing',
  'Costs',
  'Life abroad',
];

/// Schools with fewer students than this are never shown, so nobody can be
/// recognised from a very small group.
const minStudentsToShow = 5;
