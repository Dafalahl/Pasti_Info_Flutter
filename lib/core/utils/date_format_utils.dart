// lib/core/utils/date_format.dart
// Date formatting utilities — ported from utils/dateFormat.ts

class AppDateUtils {
  /// Format a date range string like "1 Jan 2025 - 31 Mar 2025"
  static String formatDateRange(String? dateRange) {
    if (dateRange == null || dateRange.isEmpty) return 'Date TBA';

    // Split safely by comma, " to ", or " - " (with spaces) to avoid splitting ISO date hyphens (YYYY-MM-DD)
    List<String> parts = [];
    if (dateRange.contains(',')) {
      parts = dateRange.split(',');
    } else if (dateRange.contains(' to ')) {
      parts = dateRange.split(' to ');
    } else if (dateRange.contains(' - ')) {
      parts = dateRange.split(' - ');
    } else {
      parts = [dateRange];
    }

    if (parts.length == 2) {
      final start = _parseDate(parts[0].trim());
      final end = _parseDate(parts[1].trim());
      if (start != null && end != null) {
        return '${_formatNumeric(start)} - ${_formatNumeric(end)}';
      }
    }

    // Try parsing single date
    final singleDate = _parseDate(dateRange.trim());
    if (singleDate != null) {
      return _formatNumeric(singleDate);
    }

    return dateRange;
  }

  static String _formatNumeric(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    final year = (d.year % 100).toString().padLeft(2, '0');
    return '$day/$month/$year';
  }

  static DateTime? _parseDate(String s) {
    try {
      return DateTime.parse(s);
    } catch (_) {
      return null;
    }
  }

  static String _monthShort(int month) {
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[month];
  }

  /// Format currency to Indonesian Rupiah
  static String formatCurrency(num amount) {
    if (amount == 0) return 'Free';
    final formatted = amount.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]}.',
    );
    return 'Rp $formatted';
  }

  /// Format datetime to relative time (Hari ini, Kemarin, etc.)
  static String formatRelativeDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final target = DateTime(date.year, date.month, date.day);

    if (target == today) return 'Hari ini';
    if (target == yesterday) return 'Kemarin';
    return '${date.day} ${_monthShort(date.month)}';
  }
}
