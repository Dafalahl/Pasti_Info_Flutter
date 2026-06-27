// lib/widgets/competition_card.dart
// Competition card widget — ported from components/ui/CompetitionCard.tsx

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/date_format_utils.dart';
import '../models/competition.dart';
import '../services/bookmark_service.dart';

class CompetitionCard extends StatefulWidget {
  final CompetitionListItem competition;
  final bool initialIsSaved;

  const CompetitionCard({
    super.key,
    required this.competition,
    this.initialIsSaved = false,
  });

  @override
  State<CompetitionCard> createState() => _CompetitionCardState();
}

class _CompetitionCardState extends State<CompetitionCard> {
  late bool _isSaved;
  bool _isBookmarkLoading = false;
  final _bookmarkService = BookmarkService();

  @override
  void initState() {
    super.initState();
    _isSaved = widget.initialIsSaved;
  }

  Future<void> _toggleBookmark() async {
    if (_isBookmarkLoading) return;
    setState(() => _isBookmarkLoading = true);

    final result = await _bookmarkService.toggleBookmark(
      competitionId: widget.competition.id,
    );

    if (!mounted) return;
    setState(() => _isBookmarkLoading = false);

    if (result['status'] == 401) {
      Fluttertoast.showToast(msg: 'Please login to save competitions.');
      return;
    }

    if (result['success'] == true) {
      final saved = result['action'] == 'saved';
      setState(() => _isSaved = saved);
      Fluttertoast.showToast(
        msg: saved ? 'Competition saved!' : 'Competition removed from bookmarks!',
      );
    } else {
      Fluttertoast.showToast(msg: result['message']?.toString() ?? 'Error saving bookmark.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final comp = widget.competition;
    final fee = AppDateUtils.formatCurrency(comp.registrationFee);
    final dateRange = AppDateUtils.formatDateRange(comp.dateRange);

    return GestureDetector(
      onTap: () => context.push('/competition/${comp.id}'),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Poster Image
            AspectRatio(
              aspectRatio: 0.95,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                child: comp.imageUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: comp.imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => Container(color: AppColors.bgSec),
                        errorWidget: (_, _, _) => _buildFallbackImage(comp.title),
                      )
                    : _buildFallbackImage(comp.title),
              ),
            ),
            // Card Info
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Format, Target, and Category Tags (Horizontal scrolling to prevent bottom overflow)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          // Format tag
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.navy.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              comp.format,
                              style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Inter',
                                height: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          // Target audience tag
                          if (comp.targetAudience.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                comp.targetAudience,
                                style: const TextStyle(
                                  color: Color(0xFFF59E0B),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Inter',
                                  height: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          // Category tags
                          if (comp.category.isNotEmpty)
                            ...comp.category
                                .split(',')
                                .map((c) => c.trim())
                                .where((c) => c.isNotEmpty)
                                .map((catName) => Container(
                                      margin: const EdgeInsets.only(right: 4),
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF10B981).withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        catName,
                                        style: const TextStyle(
                                          color: Color(0xFF10B981),
                                          fontSize: 9,
                                          fontWeight: FontWeight.w600,
                                          fontFamily: 'Inter',
                                          height: 1.2,
                                        ),
                                      ),
                                    )),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Title
                    Text(
                      comp.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPri,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Date range
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(Icons.calendar_today_outlined, size: 11, color: AppColors.textMut),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            dateRange,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              color: AppColors.textMut,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    const SizedBox(height: 6),
                    // Fee & Like Button Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            fee,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: fee == 'Free' ? AppColors.success : AppColors.navy,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: _toggleBookmark,
                          child: _isBookmarkLoading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Icon(
                                  _isSaved ? Icons.favorite : Icons.favorite_border,
                                  size: 18,
                                  color: _isSaved ? AppColors.error : AppColors.textMut,
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackImage(String title) {
    return Container(
      color: AppColors.bgSec,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.emoji_events_rounded, size: 48, color: AppColors.textMut),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  color: AppColors.textMut,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
