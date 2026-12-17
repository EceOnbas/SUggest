import 'package:suggest/models/review.dart';
import 'package:suggest/models/review_topic.dart';

/// Four reviews of CS 310 for the course page tests. Their scores
/// average to difficulty 3.5, instructor 4.0, attendance 2.0 and
/// workload 4.5. Two authors study Computer Science and Engineering, one
/// Industrial Engineering, and one gave no major.
const sampleReviews = <Review>[
  Review(
    id: 'r1',
    authorMajor: 'Computer Science and Engineering',
    ratings: {
      ReviewTopic.difficulty: 4,
      ReviewTopic.instructor: 5,
      ReviewTopic.attendance: 2,
      ReviewTopic.workload: 5,
    },
    authorHandle: 'sakura_dev',
    courseCode: 'CS 310',
    term: 'Spring 2026',
    instructor: 'Instructor A',
    topics: [ReviewTopic.workload, ReviewTopic.attendance],
    text:
        'The team project is most of the grade, so pick your group '
        'early. Labs are weekly and attendance is only taken in labs.',
  ),
  Review(
    id: 'r2',
    authorMajor: 'Computer Science and Engineering',
    ratings: {
      ReviewTopic.difficulty: 4,
      ReviewTopic.instructor: 4,
      ReviewTopic.attendance: 1,
      ReviewTopic.workload: 4,
    },
    authorHandle: 'night_owl',
    courseCode: 'CS 310',
    term: 'Fall 2025',
    instructor: 'Instructor A',
    topics: [ReviewTopic.instructor, ReviewTopic.difficulty],
    text:
        'Clear lectures and fast answers on the forum. The exam asks you '
        'to reason about state, not memorise widgets.',
  ),
  Review(
    id: 'r3',
    authorMajor: 'Industrial Engineering',
    ratings: {
      ReviewTopic.difficulty: 3,
      ReviewTopic.instructor: 4,
      ReviewTopic.attendance: 2,
      ReviewTopic.workload: 5,
    },
    authorHandle: 'tulip_coder',
    courseCode: 'CS 310',
    term: 'Fall 2025',
    instructor: 'Instructor B',
    topics: [ReviewTopic.difficulty],
    text:
        'Hard if you have never built a UI. Start each project step the '
        'week it is posted.',
  ),
  Review(
    id: 'r4',
    ratings: {
      ReviewTopic.difficulty: 3,
      ReviewTopic.instructor: 3,
      ReviewTopic.attendance: 3,
      ReviewTopic.workload: 4,
    },
    authorHandle: 'ferry_commuter',
    courseCode: 'CS 310',
    term: 'Spring 2025',
    instructor: 'Instructor B',
    topics: [ReviewTopic.attendance, ReviewTopic.workload],
    text:
        'Attendance counted in lectures too in this section. Workload '
        'peaks in the last two project steps.',
  ),
];

List<Review> sampleReviewsFor(String courseCode) =>
    sampleReviews.where((r) => r.courseCode == courseCode).toList();
