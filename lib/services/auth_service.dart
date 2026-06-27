// lib/services/auth_service.dart
// Authentication service — replaces Next.js API routes /api/auth/*
// Uses Supabase Auth directly (no iron-session)
//
// KENDALA: iron-session dari Next.js tidak ada di Flutter.
// Solusi: Gunakan Supabase Auth built-in session management.
// Google OAuth: Menggunakan google_sign_in plugin, berbeda dengan Google GSI Web.

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/user.dart';
import '../core/config/app_config.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Google Sign In using google_sign_in plugin
  Future<Map<String, dynamic>> signInWithGoogle() async {
    try {
      final googleSignIn = GoogleSignIn(
        clientId: AppConfig.googleClientId,
      );
      
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        return {'success': false, 'error': 'Google Sign-In was cancelled.'};
      }

      final googleAuth = await googleUser.authentication;
      final accessToken = googleAuth.accessToken;
      final idToken = googleAuth.idToken;

      if (idToken == null) {
        return {'success': false, 'error': 'Google Sign-In failed: missing ID Token.'};
      }

      final response = await _supabase.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );

      if (response.user == null) {
        return {'success': false, 'error': 'Google Sign-In failed to authenticate with Supabase.'};
      }

      // Check if user row exists in public.users table
      final userRow = await _supabase
          .from('users')
          .select('id')
          .eq('id', response.user!.id)
          .maybeSingle();

      if (userRow == null) {
        // Create user row if it doesn't exist (OAuth signup)
        final username = response.user!.email?.split('@')[0] ?? 'user';
        await _supabase.from('users').upsert({
          'id': response.user!.id,
          'username': username,
          'email': response.user!.email ?? '',
          'role': 'user',
          'profile_picture': 'default_user.png',
        });
      }

      final user = await getCurrentUser();
      return {'success': true, 'user': user};
    } on AuthException catch (e) {
      return {'success': false, 'error': e.message};
    } catch (e) {
      return {'success': false, 'error': 'Google Sign-In error: $e'};
    }
  }

  /// Login with username/password
  /// Ported from: app/api/auth/login/route.ts
  Future<Map<String, dynamic>> login({
    required String username,
    required String password,
  }) async {
    try {
      // Look up user by username first
      final userRow = await _supabase
          .from('users')
          .select('id, username, email, role, profile_picture')
          .eq('username', username)
          .maybeSingle();

      if (userRow == null) {
        return {'success': false, 'error': 'Username or password is incorrect.'};
      }

      // Supabase Auth sign in with email
      final email = userRow['email']?.toString() ?? '';
      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.session == null) {
        return {'success': false, 'error': 'Login failed. Check your credentials.'};
      }

      final user = PublicUser.fromJson(userRow);
      return {'success': true, 'user': user};
    } on AuthException catch (e) {
      return {'success': false, 'error': e.message};
    } catch (e) {
      return {'success': false, 'error': 'Login error: $e'};
    }
  }

  /// Register a new user
  /// Ported from: app/api/auth/register/route.ts
  Future<Map<String, dynamic>> register({
    required String username,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    if (password != confirmPassword) {
      return {'success': false, 'error': 'Passwords do not match.'};
    }
    if (password.length < 8) {
      return {'success': false, 'error': 'Password must be at least 8 characters.'};
    }

    try {
      // Check if username already taken
      final existing = await _supabase
          .from('users')
          .select('id')
          .eq('username', username)
          .maybeSingle();

      if (existing != null) {
        return {'success': false, 'error': 'Username is already taken.'};
      }

      // Sign up with Supabase Auth
      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: {'username': username},
      );

      if (response.user == null) {
        return {'success': false, 'error': 'Registration failed. Please try again.'};
      }

      // Insert user record into users table
      await _supabase.from('users').upsert({
        'id': response.user!.id,
        'username': username,
        'email': email,
        'role': 'user',
        'profile_picture': 'default_user.png',
      });

      return {'success': true};
    } on AuthException catch (e) {
      return {'success': false, 'error': e.message};
    } catch (e) {
      return {'success': false, 'error': 'Registration error: $e'};
    }
  }

  /// Logout
  /// Ported from: app/api/auth/logout/route.ts
  Future<void> logout() async {
    await _supabase.auth.signOut();
  }

  /// Get current logged-in user
  Future<PublicUser?> getCurrentUser() async {
    final authUser = _supabase.auth.currentUser;
    if (authUser == null) return null;

    try {
      final row = await _supabase
          .from('users')
          .select('id, username, email, role, profile_picture')
          .eq('id', authUser.id)
          .maybeSingle();

      if (row == null) return null;
      return PublicUser.fromJson(row);
    } catch (_) {
      return null;
    }
  }

  /// Get current session data
  Session? get currentSession => _supabase.auth.currentSession;

  /// Check if user is logged in
  bool get isLoggedIn => _supabase.auth.currentUser != null;

  /// Listen to auth state changes
  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;
}
