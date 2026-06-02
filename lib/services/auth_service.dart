import 'package:shared_preferences/shared_preferences.dart';
import '../db/database_helper.dart';
import '../models/user.dart';

class AuthService {
  static const _userIdKey = 'current_user_id';
  static const _userRoleKey = 'current_user_role';
  static const _usernameKey = 'current_username';

  static User? currentUser;

  static Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt(_userIdKey);
    if (userId != null) {
      final data = await DatabaseHelper.instance.readUserById(userId);
      if (data != null) {
        currentUser = User.fromMap(data);
      }
    }
  }

  static Future<User?> login(String username, String password) async {
    final data = await DatabaseHelper.instance.authenticateUser(
      username,
      password,
    );
    if (data == null) return null;

    currentUser = User.fromMap(data);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_userIdKey, currentUser!.id!);
    await prefs.setString(_userRoleKey, currentUser!.role);
    await prefs.setString(_usernameKey, currentUser!.username);
    return currentUser;
  }

  static Future<void> logout() async {
    currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userIdKey);
    await prefs.remove(_userRoleKey);
    await prefs.remove(_usernameKey);
  }

  static bool get isLoggedIn => currentUser != null;
  static bool get isAdmin => currentUser?.role == 'admin';
}
