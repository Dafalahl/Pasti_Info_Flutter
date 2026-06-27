// lib/screens/competition/competition_detail_screen.dart
// Competition detail screen — ported from app/competition/[id]/CompetitionDetailClient.tsx

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:photo_view/photo_view.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_format_utils.dart';
import '../../models/competition.dart';
import '../../services/competition_service.dart';
import '../../services/bookmark_service.dart';

class CompetitionDetailScreen extends StatefulWidget {
  final String competitionId;

  const CompetitionDetailScreen({super.key, required this.competitionId});

  @override
  State<CompetitionDetailScreen> createState() => _CompetitionDetailScreenState();
}

class _CompetitionDetailScreenState extends State<CompetitionDetailScreen> {
  final _competitionService = CompetitionService();
  final _bookmarkService = BookmarkService();

  Competition? _competition;
  bool _isLoading = true;
  bool _isSaved = false;
  bool _isBookmarkLoading = false;
  bool _isLightboxOpen = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        _competitionService.getCompetitionById(int.tryParse(widget.competitionId) ?? 0),
        _bookmarkService.getUserBookmarkIds(),
      ]);

      if (!mounted) return;
      final comp = results[0] as Competition?;
      final savedIds = results[1] as List<int>;

      setState(() {
        _competition = comp;
        _isSaved = savedIds.contains(comp?.id);
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleBookmark() async {
    if (_isBookmarkLoading || _competition == null) return;
    setState(() => _isBookmarkLoading = true);

    final result = await _bookmarkService.toggleBookmark(
      competitionId: _competition!.id,
    );

    if (!mounted) return;
    setState(() => _isBookmarkLoading = false);

    if (result['status'] == 401) {
      Fluttertoast.showToast(msg: 'Please login to save competitions.');
      context.push('/auth');
      return;
    }

    if (result['success'] == true) {
      final saved = result['action'] == 'saved';
      setState(() => _isSaved = saved);
      Fluttertoast.showToast(
        msg: saved ? 'Competition saved to bookmarks!' : 'Competition removed from bookmarks!',
      );
    }
  }

  Future<void> _openRegistrationLink() async {
    if (_competition?.registrationLink.isEmpty != false) {
      Fluttertoast.showToast(msg: 'Registration link is not available.');
      return;
    }

    final uri = Uri.tryParse(_competition!.registrationLink);
    if (uri == null) {
      Fluttertoast.showToast(msg: 'Invalid registration link.');
      return;
    }

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      Fluttertoast.showToast(msg: 'Could not open registration link.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_competition == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Competition')),
        body: const Center(child: Text('Competition not found.')),
      );
    }

    final comp = _competition!;
    final fee = AppDateUtils.formatCurrency(comp.registrationFee);
    final dateRange = AppDateUtils.formatDateRange(comp.dateRange);

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              // App bar
              SliverAppBar(
                pinned: true,
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
                title: Text(
                  comp.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new),
                  onPressed: () => context.pop(),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Poster + Info card (stacked on mobile)
                      _buildPosterSection(comp),
                      const SizedBox(height: 16),
                      _buildInfoCard(comp, fee, dateRange),
                      const SizedBox(height: 16),
                      // Action buttons
                      _buildActionButtons(comp),
                      const SizedBox(height: 16),
                      // Description
                      _buildDescriptionCard(comp),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
            ],
          ),
          // Lightbox
          if (_isLightboxOpen) _buildLightbox(comp),
        ],
      ),
    );
  }

  Widget _buildPosterSection(Competition comp) {
    return GestureDetector(
      onTap: () => setState(() => _isLightboxOpen = true),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxHeight: 400),
        decoration: BoxDecoration(
          color: AppColors.bgSec,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              if (comp.imageUrl.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: comp.imageUrl,
                  fit: BoxFit.contain,
                  width: double.infinity,
                  placeholder: (_, _) => const Center(child: CircularProgressIndicator()),
                  errorWidget: (_, _, _) => const Center(
                    child: Icon(Icons.image_not_supported, size: 64, color: AppColors.textMut),
                  ),
                )
              else
                const Center(
                  child: Icon(Icons.emoji_events_rounded, size: 80, color: AppColors.textMut),
                ),
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.navy.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.zoom_in, color: Colors.white, size: 14),
                      SizedBox(width: 4),
                      Text(
                        'Tap to enlarge',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard(Competition comp, String fee, String dateRange) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              comp.title,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 16),
            _buildInfoRow('📍', 'Format', comp.format),
            _buildInfoRow('📅', 'Date', dateRange),
            _buildInfoRow('👥', 'Target Audience', comp.targetAudience),
            _buildInfoRow('💰', 'Registration Fee', fee),
            const SizedBox(height: 12),
            // Category chips
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: comp.categoryList.isNotEmpty
                  ? comp.categoryList.map((cat) => Chip(label: Text(cat))).toList()
                  : [const Chip(label: Text('General'))],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String emoji, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.bgMain,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(child: Text(emoji, style: const TextStyle(fontSize: 16))),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: Color(0xFF8A9AB0),
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPri,
                ),
              ),
            ],
          ),
          const Spacer(),
          const Divider(),
        ],
      ),
    );
  }

  Widget _buildActionButtons(Competition comp) {
    return Row(
      children: [
        // Register button
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _openRegistrationLink,
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: const Text(
              'Register Now',
              style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.bold, fontSize: 13),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 2,
            ),
          ),
        ),
        const SizedBox(width: 8),
        // AI Chat button
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => context.push('/chat-ai?id=${comp.id}'),
            icon: const Icon(Icons.smart_toy_outlined, size: 16),
            label: const Text(
              'Debate AI',
              style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.bold, fontSize: 13),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.blueBrand,
              side: const BorderSide(color: AppColors.blueBrand, width: 1.5),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Bookmark button
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          child: OutlinedButton(
            onPressed: _isBookmarkLoading ? null : _toggleBookmark,
            style: OutlinedButton.styleFrom(
              foregroundColor: _isSaved ? AppColors.error : AppColors.textSec,
              side: BorderSide(
                color: _isSaved ? AppColors.error.withValues(alpha: 0.5) : AppColors.border,
              ),
              padding: const EdgeInsets.all(14),
              minimumSize: const Size(48, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: _isBookmarkLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    _isSaved ? Icons.favorite : Icons.favorite_border,
                    size: 20,
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildDescriptionCard(Competition comp) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.mid,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'More Details',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              comp.description.isNotEmpty ? comp.description : 'Description is not available.',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                color: Color(0xFF3A5570),
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLightbox(Competition comp) {
    return GestureDetector(
      onTap: () => setState(() => _isLightboxOpen = false),
      child: Container(
        color: Colors.black.withValues(alpha: 0.92),
        child: Stack(
          children: [
            if (comp.imageUrl.isNotEmpty)
              PhotoView(
                imageProvider: CachedNetworkImageProvider(comp.imageUrl),
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.covered * 5,
                backgroundDecoration: const BoxDecoration(color: Colors.transparent),
              ),
            Positioned(
              top: MediaQuery.of(context).padding.top + 16,
              right: 16,
              child: GestureDetector(
                onTap: () => setState(() => _isLightboxOpen = false),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
