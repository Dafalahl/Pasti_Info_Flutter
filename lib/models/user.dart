// lib/models/user.dart
// User model — ported from types/user.ts and types/session.ts

class PublicUser {
  final String id;
  final String username;
  final String email;
  final String role;
  final String? profilePicture;
  final String? institution;
  final String? telegramChatId;
  final bool telegramNotificationsEnabled;

  const PublicUser({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    this.profilePicture,
    this.institution,
    this.telegramChatId,
    this.telegramNotificationsEnabled = false,
  });

  factory PublicUser.fromJson(Map<String, dynamic> json) {
    return PublicUser(
      id: json['id']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'user',
      profilePicture: json['profile_picture']?.toString(),
      institution: json['institution']?.toString(),
      telegramChatId: json['telegram_chat_id']?.toString(),
      telegramNotificationsEnabled:
          (json['telegram_notifications_enabled'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'email': email,
        'role': role,
        'profile_picture': profilePicture,
        'institution': institution,
        'telegram_chat_id': telegramChatId,
        'telegram_notifications_enabled': telegramNotificationsEnabled,
      };

  String get initial => username.isNotEmpty
      ? username[0].toUpperCase()
      : '?';

  bool get isAdmin => role == 'admin';

  String? get avatarUrl {
    if (profilePicture == null || profilePicture == 'default_user.png') {
      return null;
    }
    return 'https://vhuhjnsexdartdszexyo.supabase.co/storage/v1/object/public/user-avatars/$profilePicture';
  }

  PublicUser copyWith({
    String? id,
    String? username,
    String? email,
    String? role,
    String? profilePicture,
    String? institution,
    String? telegramChatId,
    bool? telegramNotificationsEnabled,
  }) {
    return PublicUser(
      id: id ?? this.id,
      username: username ?? this.username,
      email: email ?? this.email,
      role: role ?? this.role,
      profilePicture: profilePicture ?? this.profilePicture,
      institution: institution ?? this.institution,
      telegramChatId: telegramChatId ?? this.telegramChatId,
      telegramNotificationsEnabled:
          telegramNotificationsEnabled ?? this.telegramNotificationsEnabled,
    );
  }
}

/// Session data — mirrors types/session.ts
class SessionData {
  final bool isLoggedIn;
  final String? userId;
  final String? username;
  final String? email;
  final String? role;
  final String? profilePicture;

  const SessionData({
    this.isLoggedIn = false,
    this.userId,
    this.username,
    this.email,
    this.role,
    this.profilePicture,
  });

  factory SessionData.fromJson(Map<String, dynamic> json) {
    return SessionData(
      isLoggedIn: json['isLoggedIn'] as bool? ?? false,
      userId: json['userId']?.toString(),
      username: json['username']?.toString(),
      email: json['email']?.toString(),
      role: json['role']?.toString(),
      profilePicture: json['profilePicture']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'isLoggedIn': isLoggedIn,
        'userId': userId,
        'username': username,
        'email': email,
        'role': role,
        'profilePicture': profilePicture,
      };

  bool get isAdmin => role == 'admin';

  static const SessionData guest = SessionData(isLoggedIn: false);
}
