// lib/core/theme/app_colors.dart
// Color constants — ported from tailwind.config.js and globals.css

import 'package:flutter/material.dart';

class AppColors {
  // Brand Colors (from tailwind.config.js)
  static const Color navy = Color(0xFF0d3055);
  static const Color blueBrand = Color(0xFF1565c0);
  static const Color mid = Color(0xFF1976d2);
  static const Color accent = Color(0xFF64b5f6);
  static const Color accentDark = Color(0xFF1976d2);

  // Background Colors
  static const Color bgMain = Color(0xFFF0F4F9);
  static const Color bgSec = Color(0xFFF5F7FA);
  static const Color bgTert = Color(0xFFEEF2F7);
  static const Color bgHov = Color(0xFFE8F0FE);

  // Text Colors
  static const Color textPri = Color(0xFF0C1D2C);
  static const Color textSec = Color(0xFF4A6080);
  static const Color textMut = Color(0xFF8A9AB0);

  // Status Colors
  static const Color error = Color(0xFFDC2626);
  static const Color errorBg = Color(0xFFFEF2F2);
  static const Color errorBorder = Color(0xFFFECACA);
  static const Color success = Color(0xFF16A34A);
  static const Color successBg = Color(0xFFF0FDF4);
  static const Color successBorder = Color(0xFFBBF7D0);
  static const Color warning = Color(0xFFD97706);
  static const Color warningBg = Color(0xFFFFFBEB);

  // White / Black
  static const Color white = Colors.white;
  static const Color black = Colors.black;

  // Card / Surface
  static const Color surface = Colors.white;
  static const Color border = Color(0xFFE2E8F0);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, blueBrand],
  );

  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, blueBrand, mid],
  );
}
