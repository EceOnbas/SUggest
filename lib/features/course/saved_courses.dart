import 'package:shared_preferences/shared_preferences.dart';

/// Saves the courses a student bookmarked on the course page with Shared
/// Preferences, so a saved course is still saved after the app is closed
/// and opened again.
///
/// Each signed-in student has their own list, saved under their uid.
class SavedCourses {
  const SavedCourses();

  static String _key(String? uid) => 'course.saved.${uid ?? 'guest'}';

  /// The saved course codes. Empty when nothing is saved or the saved
  /// value can't be read.
  Future<Set<String>> load(String? uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return {...?prefs.getStringList(_key(uid))};
    } catch (_) {
      return const {};
    }
  }

  /// Saves [code], or removes it when [saved] is false. Returns false
  /// when the change could not be saved.
  Future<bool> set(String? uid, String code, {required bool saved}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final codes = {...?prefs.getStringList(_key(uid))};
      saved ? codes.add(code) : codes.remove(code);
      return await prefs.setStringList(_key(uid), codes.toList()..sort());
    } catch (_) {
      return false;
    }
  }
}
