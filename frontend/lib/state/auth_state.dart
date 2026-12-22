import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_client.dart';
import '../models/user.dart';

class AuthState extends ChangeNotifier {
  static const _tokenKey = 'auth_token';

  final ApiClient api;

  AppUser? user;
  bool loading = false;
  bool restoring = true;
  String? error;
  String? get token => api.token;

  AuthState(this.api);

  bool get isLoggedIn => user != null;

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<void> restoreSession() async {
    restoring = true;
    notifyListeners();
    try {
      final prefs = await _prefs;
      final token = prefs.getString(_tokenKey);
      if (token == null || token.isEmpty) {
        return;
      }
      api.token = token;
      final res = await api.getJson('/auth/me');
      user = AppUser.fromJson(res['user'] as Map<String, dynamic>);
    } catch (_) {
      final prefs = await _prefs;
      await prefs.remove(_tokenKey);
      api.token = null;
      user = null;
    } finally {
      restoring = false;
      notifyListeners();
    }
  }

  Future<void> login(String email, String password) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final res = await api.postJson('/auth/login', {'email': email, 'password': password});
      final token = res['token'] as String;
      api.token = token;
      final prefs = await _prefs;
      await prefs.setString(_tokenKey, token);
      user = AppUser.fromJson(res['user'] as Map<String, dynamic>);
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> register(String email, String password) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final res = await api.postJson('/auth/register', {'email': email, 'password': password});
      final token = res['token'] as String;
      api.token = token;
      final prefs = await _prefs;
      await prefs.setString(_tokenKey, token);
      user = AppUser.fromJson(res['user'] as Map<String, dynamic>);
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    final prefs = await _prefs;
    await prefs.remove(_tokenKey);
    api.token = null;
    user = null;
    notifyListeners();
  }
}

