import 'package:shared_preferences/shared_preferences.dart';

/// 初回チュートリアルの既読フラグ。
class TutorialPrefs {
  static const seenKey = 'plugmap_tutorial_seen_v1';

  static Future<bool> hasSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(seenKey) ?? false;
  }

  static Future<void> markSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(seenKey, true);
  }
}
