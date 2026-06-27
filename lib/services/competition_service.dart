// lib/services/competition_service.dart
// Competition service — ported from services/competitionService.ts
// Queries Supabase directly (replaces Next.js API routes)

import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/competition.dart';

class CompetitionService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Fetch published competitions with optional search and category filters
  /// Ported from: getPublishedCompetitions()
  Future<List<CompetitionListItem>> getPublishedCompetitions({
    String? search,
    List<String>? categories,
  }) async {
    var query = _supabase
        .from('competitions')
        .select(
            'id, uid, title, image, format, date_range, target_audience, registration_fee, category')
        .eq('submission_status', 'published');

    if (search != null && search.trim().isNotEmpty) {
      query = query.ilike('title', '%${search.trim()}%');
    }

    if (categories != null && categories.isNotEmpty) {
      // Build OR filter for categories
      final orFilter = categories
          .map((cat) => 'category.ilike.%$cat%')
          .join(',');
      query = query.or(orFilter);
    }

    final response = await query;
    return (response as List)
        .map((item) => CompetitionListItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Fetch a single competition by ID
  /// Ported from: getCompetitionById()
  Future<Competition?> getCompetitionById(dynamic id) async {
    final response = await _supabase
        .from('competitions')
        .select('*')
        .eq('id', id)
        .maybeSingle();

    if (response == null) return null;
    return Competition.fromJson(response);
  }

  /// Fetch all competition poster images for auth background
  /// Ported from: getCompetitionPosters()
  Future<List<String>> getCompetitionPosters() async {
    final response = await _supabase
        .from('competitions')
        .select('image')
        .eq('submission_status', 'published')
        .not('image', 'is', null)
        .neq('image', '');

    return (response as List)
        .map((r) => (r as Map<String, dynamic>)['image']?.toString() ?? '')
        .where((img) => img.isNotEmpty)
        .toList();
  }

  /// Fetch all competitions for admin
  /// Ported from: getAllCompetitionsForAdmin()
  Future<List<Competition>> getAllCompetitionsForAdmin() async {
    final response = await _supabase
        .from('competitions')
        .select('*')
        .order('id', ascending: false);

    return (response as List)
        .map((item) => Competition.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Get pending reviews for admin
  /// Ported from: getPendingReviews()
  Future<List<Competition>> getPendingReviews() async {
    final response = await _supabase
        .from('competitions')
        .select('*, users:users!competitions_user_id_fkey(username, email)')
        .eq('submission_status', 'pending_review')
        .eq('payment_status', 'paid')
        .order('paid_at', ascending: true);

    return (response as List).map((r) {
      final map = r as Map<String, dynamic>;
      final users = map['users'] as Map<String, dynamic>?;
      return Competition.fromJson({
        ...map,
        'submitter_name': users?['username'],
        'submitter_email': users?['email'],
      });
    }).toList();
  }

  /// Approve a competition
  /// Ported from: approveCompetition()
  Future<void> approveCompetition(int id, String adminId) async {
    await _supabase.from('competitions').update({
      'approval_status': 'approved',
      'submission_status': 'published',
      'reviewed_by': adminId,
      'published_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
  }

  /// Reject a competition
  /// Ported from: rejectCompetition()
  Future<void> rejectCompetition(int id, String adminId, String note) async {
    await _supabase.from('competitions').update({
      'approval_status': 'rejected',
      'submission_status': 'rejected',
      'reviewed_by': adminId,
      'review_note': note,
    }).eq('id', id);
  }

  /// Delete a competition
  /// Ported from: deleteCompetition()
  Future<String?> deleteCompetition(int id) async {
    final existing = await _supabase
        .from('competitions')
        .select('image')
        .eq('id', id)
        .maybeSingle();

    final image = existing?['image']?.toString();
    await _supabase.from('competitions').delete().eq('id', id);
    return image;
  }

  /// Update a competition (admin)
  Future<void> updateCompetition(int id, Map<String, dynamic> data) async {
    await _supabase.from('competitions').update(data).eq('id', id);
  }

  /// Insert a new competition
  Future<int> insertCompetition(Map<String, dynamic> payload) async {
    final response = await _supabase
        .from('competitions')
        .insert(payload)
        .select('id')
        .single();
    return (response['id'] as num).toInt();
  }

  /// Get user submissions
  /// Ported from: getUserSubmissions()
  Future<List<Competition>> getUserSubmissions(String userId) async {
    final response = await _supabase
        .from('competitions')
        .select('*')
        .eq('user_id', userId)
        .order('id', ascending: false);

    return (response as List)
        .map((item) => Competition.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Get payment history (admin)
  /// Ported from: getPaymentHistory()
  Future<List<Competition>> getPaymentHistory() async {
    final response = await _supabase
        .from('competitions')
        .select('*, users:users!competitions_user_id_fkey(username, email)')
        .not('user_id', 'is', null)
        .inFilter('payment_status', ['paid', 'refunded', 'expired'])
        .order('paid_at', ascending: false);

    return (response as List).map((r) {
      final map = r as Map<String, dynamic>;
      final users = map['users'] as Map<String, dynamic>?;
      return Competition.fromJson({
        ...map,
        'submitter_name': users?['username'],
        'submitter_email': users?['email'],
      });
    }).toList();
  }

  /// Get all categories
  Future<List<Map<String, dynamic>>> getCategories() async {
    final response = await _supabase
        .from('categories')
        .select('id, name')
        .order('name');
    return (response as List).cast<Map<String, dynamic>>();
  }

  /// Get all competitions for chat AI picker
  Future<List<CompetitionListItem>> getAllForChatPicker() async {
    final response = await _supabase
        .from('competitions')
        .select(
            'id, uid, title, image, format, date_range, target_audience, registration_fee, category')
        .eq('submission_status', 'published')
        .order('title');

    return (response as List)
        .map((item) => CompetitionListItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Upload competition poster image to Supabase Storage and return its public URL
  Future<String> uploadPoster(File imageFile, String competitionId) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = 'posters/comp_${competitionId}_$timestamp.jpg';

    // Upload to pasti-info bucket
    await _supabase.storage.from('pasti-info').upload(
          path,
          imageFile,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
        );

    // Get public URL
    final publicUrl = _supabase.storage.from('pasti-info').getPublicUrl(path);
    return publicUrl;
  }

  /// Get submission fee from settings table
  Future<int> getSubmissionFee() async {
    try {
      final row = await _supabase
          .from('settings')
          .select('value')
          .eq('key', 'submission_fee')
          .maybeSingle();
      if (row == null) return 20000;
      return int.tryParse(row['value']?.toString() ?? '') ?? 20000;
    } catch (_) {
      return 20000;
    }
  }

  /// Submit a new competition (user-facing)
  /// Returns the new competition ID on success
  Future<Map<String, dynamic>> submitCompetition({
    required String userId,
    required String telegramChatId,
    required String title,
    required String format,
    required String targetAudience,
    required String startDate,
    required String endDate,
    required double registrationFee,
    required List<int> categoryIds,
    required String registrationLink,
    required String description,
    required String imageUrl,
    bool isAdmin = false,
  }) async {
    try {
      final uid = 'COMP-${DateTime.now().millisecondsSinceEpoch}';
      final dateRange = '$startDate,$endDate';

      // Fetch category names for the categoryIds to join them for the 'category' text column
      String categoryText = '';
      if (categoryIds.isNotEmpty) {
        final catResponse = await _supabase
            .from('categories')
            .select('name')
            .inFilter('id', categoryIds);
        final names = (catResponse as List)
            .map((c) => c['name']?.toString() ?? '')
            .where((n) => n.isNotEmpty)
            .toList();
        categoryText = names.join(', ');
      }

      // Insert competition
      final response = await _supabase
          .from('competitions')
          .insert({
            'user_id': userId,
            'uid': uid,
            'telegram_chat_id': telegramChatId.isEmpty ? null : telegramChatId,
            'title': title,
            'format': format,
            'target_audience': targetAudience,
            'date_range': dateRange,
            'registration_fee': registrationFee,
            'category': categoryText,
            'registration_link': registrationLink,
            'description': description,
            'image': imageUrl,
            'submission_status': isAdmin ? 'published' : 'unpaid',
            'payment_status': isAdmin ? 'paid' : 'unpaid',
            'approval_status': isAdmin ? 'approved' : 'pending',
            if (isAdmin) 'published_at': DateTime.now().toIso8601String(),
            if (isAdmin) 'reviewed_by': userId,
          })
          .select('id')
          .single();

      final newId = (response['id'] as num).toInt();

      // Insert competition_categories
      if (categoryIds.isNotEmpty) {
        final catRows = categoryIds
            .map((catId) => {'competition_id': newId, 'category_id': catId})
            .toList();
        await _supabase.from('competition_categories').insert(catRows);
      }

      // Update telegram_chat_id in users table if provided and not empty
      if (telegramChatId.isNotEmpty) {
        await _supabase
            .from('users')
            .update({'telegram_chat_id': telegramChatId})
            .eq('id', userId);
      }

      return {'success': true, 'id': newId, 'uid': uid};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }
}
