import 'package:shared_preferences/shared_preferences.dart';

class AppStorage {
  static const _categoriesKey = 'notify_categories';
  static const _eventsKey = 'notify_events';
  static const _soundKey = 'notify_sound';
  static const _vibrationKey = 'notify_vibration';
  static const _enabledKey = 'notify_enabled';
  static const _favoritesKey = 'favorite_matches';
  static const _teamsFavoritesKey = 'favorite_teams';
  static const _reminderMatchesKey = 'reminder_matches';
  static const _deviceIdKey = 'device_id';

  static Future<List<String>> categories() async =>
      (await SharedPreferences.getInstance()).getStringList(_categoriesKey) ??
      const ['senior_men', 'senior_women', 'u23', 'u20_men', 'u20_women', 'u17_men', 'u17_women', 'u15', 'futsal_men', 'futsal_women', 'beach_men', 'beach_women'];

  static Future<List<String>> events() async =>
      (await SharedPreferences.getInstance()).getStringList(_eventsKey) ??
      const ['match_start', 'goal', 'goal_cancelled', 'penalty', 'red_card', 'half_time', 'full_time', 'lineup', 'breaking_news', 'reminder_24h', 'reminder_1h', 'reminder_15m'];

  static Future<bool> sound() async => (await SharedPreferences.getInstance()).getBool(_soundKey) ?? true;
  static Future<bool> vibration() async => (await SharedPreferences.getInstance()).getBool(_vibrationKey) ?? true;
  static Future<bool> enabled() async => (await SharedPreferences.getInstance()).getBool(_enabledKey) ?? true;

  static Future<void> saveNotificationSettings({
    required List<String> categories,
    required List<String> events,
    required bool sound,
    required bool vibration,
    required bool enabled,
  }) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_categoriesKey, categories);
    await p.setStringList(_eventsKey, events);
    await p.setBool(_soundKey, sound);
    await p.setBool(_vibrationKey, vibration);
    await p.setBool(_enabledKey, enabled);
  }

  static Future<Set<int>> favoriteMatches() async {
    final ids = (await SharedPreferences.getInstance()).getStringList(_favoritesKey) ?? [];
    return ids.map((e) => int.tryParse(e)).whereType<int>().toSet();
  }

  static Future<void> toggleFavoriteMatch(int id) async {
    final p = await SharedPreferences.getInstance();
    final ids = (p.getStringList(_favoritesKey) ?? []).toSet();
    ids.contains('$id') ? ids.remove('$id') : ids.add('$id');
    await p.setStringList(_favoritesKey, ids.toList());
  }

  static Future<Set<int>> reminderMatches() async {
    final ids = (await SharedPreferences.getInstance()).getStringList(_reminderMatchesKey) ?? [];
    return ids.map((e) => int.tryParse(e)).whereType<int>().toSet();
  }

  static Future<void> toggleMatchReminder(int id) async {
    final p = await SharedPreferences.getInstance();
    final ids = (p.getStringList(_reminderMatchesKey) ?? []).toSet();
    ids.contains('$id') ? ids.remove('$id') : ids.add('$id');
    await p.setStringList(_reminderMatchesKey, ids.toList());
  }

  static Future<Set<int>> favoriteTeams() async {
    final ids = (await SharedPreferences.getInstance()).getStringList(_teamsFavoritesKey) ?? [];
    return ids.map((e) => int.tryParse(e)).whereType<int>().toSet();
  }

  static Future<void> toggleFavoriteTeam(int id) async {
    final p = await SharedPreferences.getInstance();
    final ids = (p.getStringList(_teamsFavoritesKey) ?? []).toSet();
    ids.contains('$id') ? ids.remove('$id') : ids.add('$id');
    await p.setStringList(_teamsFavoritesKey, ids.toList());
  }

  static Future<String> deviceId() async {
    final p = await SharedPreferences.getInstance();
    var id = p.getString(_deviceIdKey);
    if (id == null) {
      id = 'morocco-plus-${DateTime.now().microsecondsSinceEpoch}';
      await p.setString(_deviceIdKey, id);
    }
    return id;
  }
}
