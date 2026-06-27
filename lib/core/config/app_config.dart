// lib/core/config/app_config.dart
// Application configuration — mirrors .env.local from Next.js

import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  // Supabase
  static String get supabaseUrl => dotenv.env['SUPABASE_URL'] ?? '';
  static String get supabaseAnonKey => dotenv.env['SUPABASE_ANON_KEY'] ?? '';
  static String get supabaseServiceRoleKey => dotenv.env['SUPABASE_SERVICE_ROLE_KEY'] ?? '';

  // Gemini AI
  static String get geminiApiKey => dotenv.env['GEMINI_API_KEY'] ?? '';

  // Google OAuth
  static String get googleClientId => dotenv.env['GOOGLE_CLIENT_ID'] ?? '';

  // Telegram Bot
  static String get telegramBotToken => dotenv.env['TELEGRAM_BOT_TOKEN'] ?? '';

  // Xendit
  static String get xenditSecretKey => dotenv.env['XENDIT_SECRET_KEY'] ?? '';

  // App URL (for deep links etc.)
  static String get appUrl => dotenv.env['APP_URL'] ?? '';

  // Gemini AI API URL
  static String get geminiApiUrl => dotenv.env['GEMINI_API_URL'] ?? '';

  // Supabase storage bucket configurations
  static String get storageUrl => '$supabaseUrl/storage/v1/object/public/pasti-info';
  static String get avatarsUrl => '$storageUrl/avatars';
  static String get postersUrl => '$storageUrl/posters';
  static String get websiteUrl => '$storageUrl/website';
}
