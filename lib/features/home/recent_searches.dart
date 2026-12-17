import 'package:shared_preferences/shared_preferences.dart';

/// Saves the recent searches with Shared Preferences, so they are still
/// there after the app is closed and opened again.
///
/// Each signed-in student has their own list, saved under their uid, so
/// a second account on the same phone does not see the first one's
/// searches.
class RecentSearches {
  const RecentSearches();

  static String _key(String? uid) => 'home.recentSearches.${uid ?? 'guest'}';

  /// The saved searches, newest first. Empty when nothing is saved or
  /// the saved value can't be read.
  Future<List<String>> load(String? uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_key(uid)) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  /// Saves [searches]. A failed save only means the list is gone after
  /// a restart, so it is ignored.
  Future<void> save(String? uid, List<String> searches) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key(uid), searches);
    } catch (_) {}
  }
}
