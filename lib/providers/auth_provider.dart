// lib/providers/auth_provider.dart
// Auth state provider — manages authentication state globally
// Replaces Next.js session/middleware pattern

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  PublicUser? _user;
  bool _isLoading = true;

  PublicUser? get user => _user;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _user != null;
  bool get isAdmin => _user?.isAdmin ?? false;

  AuthProvider() {
    _init();
  }

  Future<void> _init() async {
    // Listen to auth state changes
    Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
      final event = data.event;
      if (event == AuthChangeEvent.signedIn || event == AuthChangeEvent.tokenRefreshed) {
        await _loadUser();
      } else if (event == AuthChangeEvent.signedOut) {
        _user = null;
        _isLoading = false;
        notifyListeners();
      }
    });

    // Load current user on startup
    await _loadUser();
  }

  Future<void> _loadUser() async {
    _isLoading = true;
    notifyListeners();

    _user = await _authService.getCurrentUser();
    _isLoading = false;
    notifyListeners();
  }

  /// Login with username and password
  Future<Map<String, dynamic>> login({
    required String username,
    required String password,
  }) async {
    final result = await _authService.login(
      username: username,
      password: password,
    );

    if (result['success'] == true) {
      _user = result['user'] as PublicUser?;
      notifyListeners();
    }

    return result;
  }

  /// Register new account
  Future<Map<String, dynamic>> register({
    required String username,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    return _authService.register(
      username: username,
      email: email,
      password: password,
      confirmPassword: confirmPassword,
    );
  }

  /// Logout
  Future<void> logout() async {
    await _authService.logout();
    _user = null;
    notifyListeners();
  }

  /// Refresh user data
  Future<void> refreshUser() async {
    await _loadUser();
  }

  /// Update local user data
  void updateUser(PublicUser updatedUser) {
    _user = updatedUser;
    notifyListeners();
  }

  /// Google Sign In
  Future<Map<String, dynamic>> signInWithGoogle() async {
    final result = await _authService.signInWithGoogle();
    if (result['success'] == true) {
      _user = result['user'] as PublicUser?;
      notifyListeners();
    }
    return result;
  }
}
