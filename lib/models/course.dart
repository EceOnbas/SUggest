import 'map_read.dart';
import 'review.dart';
import 'review_topic.dart';

/// A course in the catalog, with everything the course page shows.
class Course {
  const Course({
    required this.code,
    required this.title,
    required this.suCredits,
    required this.ects,
    this.format = '',
    this.faculty = '',
    this.about = '',
    this.syllabusTerm,
    this.prerequisites = const [],
    this.corequisites = const [],
    this.unlocks = const [],
    this.ratings,
    this.majorShares = const [],
    this.sections = const [],
    this.instructorRatings = const [],
  });

  /// For example "CS 310". Also the seed of the course's sakura branch.
  final String code;
  final String title;
  final int suCredits;
  final int ects;

  /// For example "lecture and lab".
  final String format;
  final String faculty;
  final String about;

  /// The term of the linked syllabus, for example "Fall 2026".
  final String? syllabusTerm;

  /// Course codes.
  final List<String> prerequisites;
  final List<String> corequisites;
  final List<String> unlocks;

  /// Null while no student has rated the course.
  final CourseRatings? ratings;

  /// Who takes the course, as anonymous shares.
  final List<MajorShare> majorShares;

  /// This term's sections.
  final List<CourseSection> sections;
  final List<InstructorTermRating> instructorRatings;

  /// "CS 310 Mobile Application Development".
  String get fullName => '$code $title';

  /// The course as a Firestore document in `courses`. The ratings, "Who
  /// takes it" and instructor ratings are left out: they are worked out
  /// from the reviews.
  Map<String, dynamic> toMap() => {
    'code': code,
    'title': title,
    'suCredits': suCredits,
    'ects': ects,
    'format': format,
    'faculty': faculty,
    'about': about,
    'syllabusTerm': syllabusTerm,
    'prerequisites': prerequisites,
    'corequisites': corequisites,
    'unlocks': unlocks,
    'sections': [for (final s in sections) s.toMap()],
  };

  /// Reads a `courses` document. Missing or wrong fields get empty
  /// defaults, so a broken document never crashes the catalog.
  factory Course.fromMap(Map<String, dynamic> map) => Course(
    code: readString(map['code']),
    title: readString(map['title']),
    suCredits: readInt(map['suCredits']),
    ects: readInt(map['ects']),
    format: readString(map['format']),
    faculty: readString(map['faculty']),
    about: readString(map['about']),
    syllabusTerm: readOptionalString(map['syllabusTerm']),
    prerequisites: readStrings(map['prerequisites']),
    corequisites: readStrings(map['corequisites']),
    unlocks: readStrings(map['unlocks']),
    sections: readMaps(map['sections'], CourseSection.fromMap),
  );

  /// A copy whose [ratings], [majorShares] and [instructorRatings] are
  /// worked out from [reviews], this course's reviews, newest first.
  Course withTotalsFrom(List<Review> reviews) => Course(
    code: code,
    title: title,
    suCredits: suCredits,
    ects: ects,
    format: format,
    faculty: faculty,
    about: about,
    syllabusTerm: syllabusTerm,
    prerequisites: prerequisites,
    corequisites: corequisites,
    unlocks: unlocks,
    ratings: CourseRatings.fromReviews(reviews),
    majorShares: MajorShare.fromReviews(reviews),
    sections: sections,
    instructorRatings: InstructorTermRating.fromReviews(reviews),
  );

  /// "3 SU credits, 6 ECTS, lecture and lab".
  String get creditsLine => [
    '$suCredits SU credits',
    '$ects ECTS',
    if (format.isNotEmpty) format,
  ].join(', ');
}

/// The average of each rating, from 1 to 5, and how many students rated.
class CourseRatings {
  const CourseRatings({
    required this.difficulty,
    required this.instructor,
    required this.attendance,
    required this.workload,
    required this.count,
  });

  final double difficulty;
  final double instructor;
  final double attendance;
  final double workload;

  /// Number of students who rated.
  final int count;

  /// The averages of the [reviews] that score all four topics, or null
  /// when none does.
  static CourseRatings? fromReviews(Iterable<Review> reviews) {
    final scores = [
      for (final review in reviews)
        if (review.ratings.length == ReviewTopic.values.length) review.ratings,
    ];
    if (scores.isEmpty) return null;
    double average(ReviewTopic topic) =>
        scores.fold(0, (sum, s) => sum + s[topic]!) / scores.length;
    return CourseRatings(
      difficulty: average(ReviewTopic.difficulty),
      instructor: average(ReviewTopic.instructor),
      attendance: average(ReviewTopic.attendance),
      workload: average(ReviewTopic.workload),
      count: scores.length,
    );
  }

  double valueOf(ReviewTopic topic) => switch (topic) {
    ReviewTopic.difficulty => difficulty,
    ReviewTopic.instructor => instructor,
    ReviewTopic.attendance => attendance,
    ReviewTopic.workload => workload,
  };
}

/// One slice of "Who takes it": a major and its share of students.
class MajorShare {
  const MajorShare(this.major, this.percent);

  final String major;
  final int percent;

  /// How many slices get their own major; the rest go into "Other".
  static const shown = 3;

  /// The share of each author major in [reviews], largest first, as
  /// whole percents that add up to 100. Past [shown] majors, the rest
  /// are one "Other" slice. Reviews with no major are left out; empty
  /// when none has one.
  static List<MajorShare> fromReviews(Iterable<Review> reviews) {
    final counts = <String, int>{};
    for (final review in reviews) {
      final major = review.authorMajor;
      if (major != null) counts[major] = (counts[major] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    final slices = <(String, int)>[
      for (final e in sorted.take(shown)) (e.key, e.value),
      if (sorted.length == shown + 1)
        (sorted.last.key, sorted.last.value)
      else if (sorted.length > shown + 1)
        ('Other', sorted.skip(shown).fold(0, (sum, e) => sum + e.value)),
    ];
    final percents = _wholePercents([for (final (_, n) in slices) n]);
    return [
      for (final (i, (major, _)) in slices.indexed)
        MajorShare(major, percents[i]),
    ];
  }

  /// Rounds the shares of [counts] to whole percents that add up to 100:
  /// each gets its rounded-down share, and the points left go to the
  /// largest remainders. Every slice keeps at least 1, so it shows.
  static List<int> _wholePercents(List<int> counts) {
    final total = counts.fold(0, (sum, n) => sum + n);
    if (total == 0) return const [];
    final percents = [for (final n in counts) n * 100 ~/ total];
    // Largest remainder first; on a tie, the larger slice first.
    final byRemainder = List.generate(counts.length, (i) => i)
      ..sort((a, b) {
        final order = (counts[b] * 100 % total).compareTo(
          counts[a] * 100 % total,
        );
        return order != 0 ? order : a.compareTo(b);
      });
    var left = 100 - percents.fold(0, (sum, p) => sum + p);
    for (final i in byRemainder) {
      if (left == 0) break;
      percents[i]++;
      left--;
    }
    for (var i = 0; i < percents.length; i++) {
      if (percents[i] > 0) continue;
      percents[i] = 1;
      final largest = percents.indexOf(
        percents.reduce((a, b) => a > b ? a : b),
      );
      percents[largest]--;
    }
    return percents;
  }
}

/// A section offered this term, with its linked lab.
class CourseSection {
  const CourseSection({
    required this.id,
    required this.instructor,
    required this.lectureTimes,
    required this.crn,
    this.labId,
    this.labTimes,
  });

  /// For example "A".
  final String id;
  final String instructor;

  /// For example "Mon 10:40, Wed 10:40".
  final String lectureTimes;
  final String crn;

  /// For example "A1". Null when the course has no lab.
  final String? labId;
  final String? labTimes;

  Map<String, dynamic> toMap() => {
    'id': id,
    'instructor': instructor,
    'lectureTimes': lectureTimes,
    'crn': crn,
    'labId': labId,
    'labTimes': labTimes,
  };

  factory CourseSection.fromMap(Map<String, dynamic> map) => CourseSection(
    id: readString(map['id']),
    instructor: readString(map['instructor']),
    lectureTimes: readString(map['lectureTimes']),
    crn: readString(map['crn']),
    labId: readOptionalString(map['labId']),
    labTimes: readOptionalString(map['labTimes']),
  );
}

/// An instructor's rating in one term, shown on the Sections tab.
class InstructorTermRating {
  const InstructorTermRating({
    required this.instructor,
    required this.term,
    required this.rating,
    required this.count,
  });

  final String instructor;
  final String term;
  final double rating;
  final int count;

  /// The average instructor score for each instructor and term in
  /// [reviews], in the order they first appear, so newest first when the
  /// reviews are. Reviews with no instructor or no score are skipped.
  static List<InstructorTermRating> fromReviews(Iterable<Review> reviews) {
    final scores = <(String, String), List<int>>{};
    for (final review in reviews) {
      final score = review.ratings[ReviewTopic.instructor];
      if (score == null || review.instructor.isEmpty) continue;
      scores.putIfAbsent((review.instructor, review.term), () => []).add(score);
    }
    return [
      for (final MapEntry(key: (instructor, term), value: list)
          in scores.entries)
        InstructorTermRating(
          instructor: instructor,
          term: term,
          rating: list.fold(0, (sum, s) => sum + s) / list.length,
          count: list.length,
        ),
    ];
  }
}
