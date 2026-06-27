// lib/models/competition.dart
// Competition models — ported from types/competition.ts

import '../core/config/app_config.dart';

enum PaymentStatus { unpaid, paid, expired, refunded }
enum ApprovalStatus { pending, approved, rejected }
enum SubmissionStatus { unpaid, pendingReview, published, rejected, expired }

class Competition {
  final int id;
  final String uid;
  final String title;
  final String image;
  final String format;
  final String dateRange;
  final String targetAudience;
  final double registrationFee;
  final String category;
  final String description;
  final String registrationLink;

  // User submission fields
  final String? userId;
  final String? telegramChatId;
  final String? paymentStatus;
  final String? approvalStatus;
  final String? submissionStatus;
  final String? xenditInvoiceId;
  final String? xenditInvoiceUrl;
  final String? reviewNote;
  final String? reviewedBy;
  final String? publishedAt;
  final String? paidAt;
  final String? refundStatus;
  final String? refundedAt;

  // Joined fields (from admin queries)
  final String? submitterName;
  final String? submitterEmail;

  const Competition({
    required this.id,
    required this.uid,
    required this.title,
    required this.image,
    required this.format,
    required this.dateRange,
    required this.targetAudience,
    required this.registrationFee,
    required this.category,
    required this.description,
    required this.registrationLink,
    this.userId,
    this.telegramChatId,
    this.paymentStatus,
    this.approvalStatus,
    this.submissionStatus,
    this.xenditInvoiceId,
    this.xenditInvoiceUrl,
    this.reviewNote,
    this.reviewedBy,
    this.publishedAt,
    this.paidAt,
    this.refundStatus,
    this.refundedAt,
    this.submitterName,
    this.submitterEmail,
  });

  factory Competition.fromJson(Map<String, dynamic> json) {
    return Competition(
      id: (json['id'] as num).toInt(),
      uid: json['uid']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
      format: json['format']?.toString() ?? 'Online',
      dateRange: json['date_range']?.toString() ?? '',
      targetAudience: json['target_audience']?.toString() ?? '',
      registrationFee: (json['registration_fee'] as num?)?.toDouble() ?? 0,
      category: json['category']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      registrationLink: json['registration_link']?.toString() ?? '',
      userId: json['user_id']?.toString(),
      telegramChatId: json['telegram_chat_id']?.toString(),
      paymentStatus: json['payment_status']?.toString(),
      approvalStatus: json['approval_status']?.toString(),
      submissionStatus: json['submission_status']?.toString(),
      xenditInvoiceId: json['xendit_invoice_id']?.toString(),
      xenditInvoiceUrl: json['xendit_invoice_url']?.toString(),
      reviewNote: json['review_note']?.toString(),
      reviewedBy: json['reviewed_by']?.toString(),
      publishedAt: json['published_at']?.toString(),
      paidAt: json['paid_at']?.toString(),
      refundStatus: json['refund_status']?.toString(),
      refundedAt: json['refunded_at']?.toString(),
      submitterName: json['submitter_name']?.toString(),
      submitterEmail: json['submitter_email']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uid': uid,
        'title': title,
        'image': image,
        'format': format,
        'date_range': dateRange,
        'target_audience': targetAudience,
        'registration_fee': registrationFee,
        'category': category,
        'description': description,
        'registration_link': registrationLink,
      };

  /// Get list of category names from comma-separated string
  List<String> get categoryList =>
      category.split(',').map((c) => c.trim()).where((c) => c.isNotEmpty).toList();

  /// Get image URL path for network display
  String get imageUrl {
    if (image.isEmpty) return '';
    if (image.startsWith('http://') || image.startsWith('https://')) return image;
    return '${AppConfig.postersUrl}/$image';
  }
}

/// Lightweight version for list display — mirrors CompetitionListItem in TS
class CompetitionListItem {
  final int id;
  final String uid;
  final String title;
  final String image;
  final String format;
  final String dateRange;
  final String targetAudience;
  final double registrationFee;
  final String category;
  final String? description;
  final String? registrationLink;

  const CompetitionListItem({
    required this.id,
    required this.uid,
    required this.title,
    required this.image,
    required this.format,
    required this.dateRange,
    required this.targetAudience,
    required this.registrationFee,
    required this.category,
    this.description,
    this.registrationLink,
  });

  factory CompetitionListItem.fromJson(Map<String, dynamic> json) {
    return CompetitionListItem(
      id: (json['id'] as num).toInt(),
      uid: json['uid']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
      format: json['format']?.toString() ?? 'Online',
      dateRange: json['date_range']?.toString() ?? '',
      targetAudience: json['target_audience']?.toString() ?? '',
      registrationFee: (json['registration_fee'] as num?)?.toDouble() ?? 0,
      category: json['category']?.toString() ?? '',
      description: json['description']?.toString(),
      registrationLink: json['registration_link']?.toString(),
    );
  }

  /// Get image URL
  String get imageUrl {
    if (image.isEmpty) return '';
    if (image.startsWith('http://') || image.startsWith('https://')) return image;
    return '${AppConfig.postersUrl}/$image';
  }

  /// Convert to full Competition object
  Competition toCompetition() => Competition(
        id: id,
        uid: uid,
        title: title,
        image: image,
        format: format,
        dateRange: dateRange,
        targetAudience: targetAudience,
        registrationFee: registrationFee,
        category: category,
        description: description ?? '',
        registrationLink: registrationLink ?? '',
      );
}
