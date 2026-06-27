// lib/services/user_service.dart
// User profile service — ported from services/userService.ts

import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user.dart';

class UserService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Fetch current user profile (including institution & telegram fields)
  Future<PublicUser?> getProfile() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return null;

    final row = await _supabase
        .from('users')
        .select(
            'id, username, email, role, profile_picture, institution, telegram_chat_id, telegram_notifications_enabled')
        .eq('id', userId)
        .maybeSingle();

    if (row == null) return null;
    return PublicUser.fromJson(row);
  }

  /// Update profile username only
  Future<Map<String, dynamic>> updateUsername(String newUsername) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return {'success': false, 'error': 'Not logged in'};

    // Check if username is taken
    final existing = await _supabase
        .from('users')
        .select('id')
        .eq('username', newUsername)
        .neq('id', userId)
        .maybeSingle();

    if (existing != null) {
      return {'success': false, 'error': 'Username is already taken.'};
    }

    await _supabase.from('users').update({'username': newUsername}).eq('id', userId);
    return {'success': true};
  }

  /// Update full profile (username, institution, telegram_chat_id)
  Future<Map<String, dynamic>> updateProfile({
    required String username,
    String? institution,
    String? telegramChatId,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return {'success': false, 'error': 'Not logged in'};

    // Check if username is taken (by another user)
    final existing = await _supabase
        .from('users')
        .select('id')
        .eq('username', username)
        .neq('id', userId)
        .maybeSingle();

    if (existing != null) {
      return {'success': false, 'error': 'Username is already taken.'};
    }

    await _supabase.from('users').update({
      'username': username,
      'institution': institution ?? '',
      'telegram_chat_id': telegramChatId ?? '',
    }).eq('id', userId);

    return {'success': true};
  }

  /// Update profile picture by uploading it to Supabase Storage and saving the public URL
  Future<void> updateProfilePicture(File imageFile) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = 'avatars/user_${userId}_$timestamp.jpg';

    // Upload to pasti-info bucket
    await _supabase.storage.from('pasti-info').upload(
          path,
          imageFile,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
        );

    // Get public URL
    final publicUrl = _supabase.storage.from('pasti-info').getPublicUrl(path);

    // Save to users table
    await _supabase.from('users').update({'profile_picture': publicUrl}).eq('id', userId);
  }

  /// Remove profile picture (reset to default)
  Future<void> removeProfilePicture() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;
    await _supabase.from('users').update({'profile_picture': null}).eq('id', userId);
  }

  /// Change password
  /// Note: uses Supabase Auth updateUser
  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (newPassword != confirmPassword) {
      return {'success': false, 'error': 'Passwords do not match.'};
    }
    if (newPassword.length < 8) {
      return {'success': false, 'error': 'Password must be at least 8 characters.'};
    }

    try {
      await _supabase.auth.updateUser(UserAttributes(password: newPassword));
      return {'success': true};
    } on AuthException catch (e) {
      return {'success': false, 'error': e.message};
    } catch (e) {
      return {'success': false, 'error': 'Error: $e'};
    }
  }

  /// Get subscribed category IDs
  Future<List<int>> getSubscribedCategoryIds() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final response = await _supabase
        .from('user_category_subscriptions')
        .select('category_id')
        .eq('user_id', userId);

    return (response as List)
        .map((r) => (r as Map<String, dynamic>)['category_id'] as int)
        .toList();
  }

  /// Update subscribed categories
  Future<void> updateSubscriptions(List<int> categoryIds) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    // Delete existing
    await _supabase.from('user_category_subscriptions').delete().eq('user_id', userId);

    // Insert new
    if (categoryIds.isNotEmpty) {
      final rows = categoryIds.map((id) => {'user_id': userId, 'category_id': id}).toList();
      await _supabase.from('user_category_subscriptions').insert(rows);
    }
  }

  /// Get telegram notifications enabled flag
  Future<bool> getTelegramNotificationsEnabled() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return false;

    final row = await _supabase
        .from('users')
        .select('telegram_notifications_enabled')
        .eq('id', userId)
        .maybeSingle();

    if (row == null) return false;
    return row['telegram_notifications_enabled'] as bool? ?? false;
  }

  /// Set telegram notifications enabled flag
  Future<void> setTelegramNotificationsEnabled(bool enabled) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    await _supabase.from('users').update({
      'telegram_notifications_enabled': enabled,
    }).eq('id', userId);
  }
}
