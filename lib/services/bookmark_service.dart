// lib/services/bookmark_service.dart
// Bookmark service — ported from services/bookmarkService.ts and app/api/bookmarks/

import 'package:supabase_flutter/supabase_flutter.dart';

class BookmarkService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Toggle bookmark (save/unsave competition)
  /// Ported from: app/api/bookmarks/toggle/route.ts
  Future<Map<String, dynamic>> toggleBookmark({
    required int competitionId,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      return {'success': false, 'message': 'Please login to save competitions.', 'status': 401};
    }

    // Check if already saved
    final existing = await _supabase
        .from('saved_competitions')
        .select('id')
        .eq('user_id', userId)
        .eq('competition_id', competitionId)
        .maybeSingle();

    if (existing != null) {
      // Remove bookmark
      await _supabase
          .from('saved_competitions')
          .delete()
          .eq('user_id', userId)
          .eq('competition_id', competitionId);

      return {'success': true, 'action': 'removed'};
    } else {
      // Add bookmark
      await _supabase.from('saved_competitions').insert({
        'user_id': userId,
        'competition_id': competitionId,
      });
      return {'success': true, 'action': 'saved'};
    }
  }

  /// Get saved competition IDs for current user
  /// Ported from: bookmarkService.getUserBookmarkIds()
  Future<List<int>> getUserBookmarkIds() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    try {
      final response = await _supabase
          .from('saved_competitions')
          .select('competition_id')
          .eq('user_id', userId);

      return (response as List)
          .map((r) => (r as Map<String, dynamic>)['competition_id'] as int)
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Get saved competitions with full data
  /// Ported from: bookmarkService.getUserSavedCompetitions()
  Future<List<Map<String, dynamic>>> getUserSavedCompetitions() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    try {
      final response = await _supabase
          .from('saved_competitions')
          .select('competition_id, competitions(id, uid, title, image, format, date_range, target_audience, registration_fee, category)')
          .eq('user_id', userId)
          .order('saved_at', ascending: false);

      return (response as List)
          .map((r) {
            final comp = (r as Map<String, dynamic>)['competitions'];
            if (comp == null) return null;
            return comp as Map<String, dynamic>;
          })
          .whereType<Map<String, dynamic>>()
          .toList();
    } catch (_) {
      return [];
    }
  }
}
