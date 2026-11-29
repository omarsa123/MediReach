import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class UserPreferences {
  static const String _keySelectedRole = 'selected_role';
  static const String _keyIsVisited = 'isVisit';
  static const String _keyUserId = 'user_id';
  static const String _keyUserName = 'user_name';
  static const String _keyUserEmail = 'user_email';
  static const String _keyPendingGoogleRole = 'pending_google_role';
  static const String _keyPendingGoogleRememberMe = 'pending_google_remember_me';

  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static const String _keyRememberedEmail = 'remembered_login_email';
  static const String _keyRememberedPassword = 'remembered_login_password';
  static const String _keyRememberedRole = 'remembered_login_role';

  /// Save the user role ('patient' or 'provider' / 'doctor')
  static Future<void> saveRole(String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySelectedRole, role);
  }

  /// Retrieve the stored role, or null if none was saved
  static Future<String?> getRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keySelectedRole);
  }

  /// Remove stored role
  static Future<void> clearRole() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keySelectedRole);
  }

  /// Check if the onboarding has been completed
  static Future<bool> isVisited() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsVisited) ?? false;
  }

  /// Set onboarding completed status
  static Future<void> setVisited(bool visited) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsVisited, visited);
  }

  /// Save basic user info for fast access
  static Future<void> saveUserInfo({
    required String userId,
    required String name,
    required String email,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUserId, userId);
    await prefs.setString(_keyUserName, name);
    await prefs.setString(_keyUserEmail, email);
  }
  /// Update only the cached display name without overwriting other user fields.
  static Future<void> saveUserName(String name) async {
    final normalized = name.trim();
    if (normalized.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUserName, normalized);
  }

  static Future<Map<String, String?>> getUserInfo() async {
  final prefs = await SharedPreferences.getInstance();

  return {
    'userId': prefs.getString(_keyUserId),
    'name': prefs.getString(_keyUserName),
    'email': prefs.getString(_keyUserEmail),
    'role': prefs.getString(_keySelectedRole),
  };
}
static const String _keyRememberMe = 'remember_me';
static const String _keyAutoRestoreSession = 'auto_restore_session';

static Future<void> saveRememberMe(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyRememberMe, value);
    await prefs.setBool(_keyAutoRestoreSession, value);
  }

  static Future<bool> getRememberMe() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyRememberMe) ?? false;
  }

  /// Controls automatic session restoration separately from saved form
  /// credentials. An explicit Logout disables auto sign-in but can keep the
  /// user's remembered email/password available on the login screen.
  static Future<void> setAutoRestoreSession(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAutoRestoreSession, value);
  }

  static Future<bool> getAutoRestoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyAutoRestoreSession) ??
        (prefs.getBool(_keyRememberMe) ?? false);
  }

  /// Save the last successful email/password login securely.
  static Future<void> saveRememberedLogin({
    required String email,
    required String password,
    required String role,
  }) async {
    await _secureStorage.write(key: _keyRememberedEmail, value: email.trim());
    await _secureStorage.write(key: _keyRememberedPassword, value: password);
    await _secureStorage.write(key: _keyRememberedRole, value: role.trim().toLowerCase());
    await saveRememberMe(true);
  }

  /// Return saved credentials for prefill, even after an explicit logout.
  static Future<Map<String, String?>> getRememberedLogin() async {
    // Return credentials for login-form prefill even after explicit logout.
    // Automatic restoration is controlled separately by getAutoRestoreSession().
    return {
      'email': await _secureStorage.read(key: _keyRememberedEmail),
      'password': await _secureStorage.read(key: _keyRememberedPassword),
      'role': await _secureStorage.read(key: _keyRememberedRole),
    };
  }

  /// Remove saved credentials when the user disables Remember Me.
  static Future<void> clearRememberedLogin() async {
    await _secureStorage.delete(key: _keyRememberedEmail);
    await _secureStorage.delete(key: _keyRememberedPassword);
    await _secureStorage.delete(key: _keyRememberedRole);
    await saveRememberMe(false);
  }

  /// Store the login screen context before opening the external Google browser.
  static Future<void> savePendingGoogleLogin({
    required String role,
    required bool rememberMe,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPendingGoogleRole, role);
    await prefs.setBool(_keyPendingGoogleRememberMe, rememberMe);
  }

  static Future<Map<String, dynamic>> getPendingGoogleLogin() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'role': prefs.getString(_keyPendingGoogleRole),
      'rememberMe': prefs.getBool(_keyPendingGoogleRememberMe) ?? false,
    };
  }

  static Future<void> clearPendingGoogleLogin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyPendingGoogleRole);
    await prefs.remove(_keyPendingGoogleRememberMe);
  }

  /// Clear user info on logout
  static Future<void> clearUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyUserId);
    await prefs.remove(_keyUserName);
    await prefs.remove(_keyUserEmail);
  }
}
