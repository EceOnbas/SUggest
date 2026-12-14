import 'package:shared_preferences/shared_preferences.dart';

import 'geo.dart';

/// The exchange screen's saved setting: which map the student looked at
/// last, kept with Shared Preferences so it is the same after the app is
/// closed and opened again.
class ExchangeSettings {
  const ExchangeSettings();

  static const _regionKey = 'exchange.mapRegion';

  /// The saved map, or Europe when nothing is saved yet or the saved
  /// value can't be read.
  Future<MapRegion> loadRegion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_regionKey);
      return MapRegion.values.firstWhere(
        (r) => r.name == name,
        orElse: () => MapRegion.europe,
      );
    } catch (_) {
      return MapRegion.europe;
    }
  }

  /// Saves [region]. A failed save only means the next launch opens on
  /// Europe, so it is ignored.
  Future<void> saveRegion(MapRegion region) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_regionKey, region.name);
    } catch (_) {}
  }
}
