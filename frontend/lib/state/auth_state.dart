import 'package:flutter/foundation.dart';
import '../api/api_client.dart';
import '../models/user.dart';

class AuthState extends ChangeNotifier {
  final ApiClient api;
  AppUser? user;
  bool loading = false;
  String? error;

  AuthState(this.api);

  bool get isLoggedIn => user != null;

  Future<void> login(String email, String password) async {
    loading = true; error = null; notifyListeners();
    try {
      final res = await api.postJson('/auth/login', {'email': email, 'password': password});
      api.token = res['token'] as String;
      user = AppUser.fromJson(res['user'] as Map<String, dynamic>);
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false; notifyListeners();
    }
  }

  Future<void> register(String email, String password) async {
    loading = true; error = null; notifyListeners();
    try {
      final res = await api.postJson('/auth/register', {'email': email, 'password': password});
      api.token = res['token'] as String;
      user = AppUser.fromJson(res['user'] as Map<String, dynamic>);
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false; notifyListeners();
    }
  }

  void logout() {
    api.token = null;
    user = null;
    notifyListeners();
  }
}
