import 'package:suggest/features/profile/models/my_review.dart';
import 'package:suggest/features/profile/models/profile_details.dart';
import 'package:suggest/models/review_topic.dart';

/// The showcase account's saved data, for profile tests. The app loads
/// it from Firestore; tests put it in the in-memory repositories.
abstract final class ProfileTestData {
  /// The showcase student's contact details.
  static const showcaseDetails = MyProfileData(
    fullName: 'Deniz Yılmaz',
    backupEmail: 'deniz.backup@gmail.com',
    phone: '+90 532 555 0199',
  );

  /// The showcase student's reviews. Each one is for a course
  /// on their My Courses list, with the same term and instructor.
  static final showcaseReviews = [
    MyReview(
      id: 'my-1',
      courseCode: 'CS 310',
      courseTitle: 'Mobile Application Development',
      term: 'Fall 2025',
      instructor: 'Instructor A',
      posted: DateTime(2026, 1, 18),
      ratings: const {
        ReviewTopic.difficulty: 4,
        ReviewTopic.workload: 4,
        ReviewTopic.instructor: 4,
        ReviewTopic.attendance: 3,
      },
      tags: const [ReviewTopic.workload, ReviewTopic.instructor],
      feedback:
          'The course load was manageable during the first half, but the '
          'final project required a tremendous amount of teamwork. Overall, '
          'Instructor A is responsive and helpful during office hours.',
    ),
    MyReview(
      id: 'my-2',
      courseCode: 'MATH 201',
      courseTitle: 'Linear Algebra',
      term: 'Fall 2025',
      instructor: 'Instructor B',
      posted: DateTime(2026, 1, 24),
      edited: DateTime(2026, 9, 10),
      ratings: const {
        ReviewTopic.difficulty: 4,
        ReviewTopic.workload: 4,
        ReviewTopic.instructor: 5,
        ReviewTopic.attendance: 2,
      },
      tags: const [ReviewTopic.instructor, ReviewTopic.difficulty],
      feedback:
          'Instructor B explains abstract concepts exceptionally well. '
          'Midterms were quite tough, but homework assignments prepared us '
          'properly for the final exam. Attendance is not strictly taken.',
    ),
  ];
}
