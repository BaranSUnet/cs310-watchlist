import 'package:shared_preferences/shared_preferences.dart';

/// The sign-in form remembers only an email, and only after the user opts in.
class EmailPreference {
  static const _key = 'rememberEmail';

  Future<String?> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_key);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String? email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (email == null) {
        await prefs.remove(_key);
      } else {
        await prefs.setString(_key, email);
      }
    } catch (_) {
      // A device preference failure must not lock the user out.
    }
  }
}
