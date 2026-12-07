import 'package:flutter/foundation.dart';

import 'profile_mock_data.dart';

/// What My Profile keeps for one account besides the setup answers
/// (those stay in `AuthService.profile`).
class MyProfileData {
  MyProfileData({
    this.fullName = '',
    this.backupEmail = '',
    this.phone = '',
    this.graduated = false,
    this.graduationYear = '2026',
  });

  String fullName;
  String backupEmail;
  String phone;
  bool graduated;

  /// For example "2024"; used only when [graduated].
  String graduationYear;
}

/// The one place My Profile, My Courses and Write Review read and save
/// contact details and graduation, by account email. Reviews are not
/// here: they are in the `ReviewRepository`. A new account starts empty; only the showcase account starts
/// with [ProfileMockData]'s placeholders.
///
/// Step 2 keeps everything in memory. Step 3 replaces this with
/// Firestore.
class MyProfileStore extends ChangeNotifier {
  MyProfileStore._();

  static final instance = MyProfileStore._();

  final Map<String, MyProfileData> _data = {};

  /// The data of [email], made on first use.
  MyProfileData dataFor(String email) =>
      _data.putIfAbsent(email, () => ProfileMockData.startingDataFor(email));

  void saveContact(
    String email, {
    required String fullName,
    required String backupEmail,
    required String phone,
  }) {
    dataFor(email)
      ..fullName = fullName
      ..backupEmail = backupEmail
      ..phone = phone;
    notifyListeners();
  }

  void saveGraduation(
    String email, {
    required bool graduated,
    required String graduationYear,
  }) {
    dataFor(email)
      ..graduated = graduated
      ..graduationYear = graduationYear;
    notifyListeners();
  }

  /// Forgets everything, so each test starts fresh.
  @visibleForTesting
  void reset() => _data.clear();
}
