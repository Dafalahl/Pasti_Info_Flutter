// lib/screens/home/home_screen.dart
// Home screen — ported from app/home/HomeClient.tsx
// Shows competition list with search and category filter

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/theme/app_colors.dart';
import '../../models/competition.dart';
import '../../models/category.dart';
import '../../providers/auth_provider.dart';
import '../../services/competition_service.dart';
import '../../services/bookmark_service.dart';
import '../../widgets/competition_card.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/config/app_config.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _competitionService = CompetitionService();
  final _bookmarkService = BookmarkService();
  final _searchController = TextEditingController();  
  final _scrollController = ScrollController();
  bool _showFloatingSearch = false;

  List<CompetitionListItem> _competitions = [];
  List<Category> _categories = [];
  List<int> _savedIds = [];
  final List<String> _selectedCategories = [];
  bool _isLoading = true;
  int _visibleCount = 10;
  bool _isCategoryDropdownOpen = false;

  @override
  void initState() {
    super.initState();
    _loadData();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    // Show floating search bar when scrolled down past header (e.g. 240px)
    final shouldShow = _scrollController.offset > 240;
    if (shouldShow != _showFloatingSearch) {
      setState(() {
        _showFloatingSearch = shouldShow;
      });
    }
  }

  Future<void> _loadData({String? search, List<String>? categories}) async {
    setState(() => _isLoading = true);

    try {
      final results = await Future.wait([
        _competitionService.getPublishedCompetitions(
          search: search,
          categories: categories,
        ),
        _competitionService.getCategories(),
        _bookmarkService.getUserBookmarkIds(),
      ]);

      if (!mounted) return;
      setState(() {
        _competitions = results[0] as List<CompetitionListItem>;
        _categories = (results[1] as List<Map<String, dynamic>>)
            .map((c) => Category.fromJson(c))
            .toList();
        _savedIds = results[2] as List<int>;
        _isLoading = false;
        _visibleCount = 10;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSearch() async {
    final search = _searchController.text.trim();
    await _loadData(
      search: search.isNotEmpty ? search : null,
      categories: _selectedCategories.isNotEmpty ? _selectedCategories : null,
    );
  }

  void _toggleCategory(String catName) {
    setState(() {
      if (_selectedCategories.contains(catName)) {
        _selectedCategories.remove(catName);
      } else {
        _selectedCategories.add(catName);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final displayedCompetitions = _competitions.take(_visibleCount).toList();

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: () => _loadData(
              search: _searchController.text.trim().isNotEmpty ? _searchController.text.trim() : null,
              categories: _selectedCategories.isNotEmpty ? _selectedCategories : null,
            ),
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                // Header with gradient
                SliverToBoxAdapter(
                  child: _buildHeader(auth),
                ),
                // Competition grid
                if (_isLoading)
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.52,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (_, _) => _buildShimmerCard(),
                        childCount: 6,
                      ),
                    ),
                  )
                else if (_competitions.isEmpty)
                  const SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.search_off_rounded, size: 64, color: AppColors.textMut),
                          SizedBox(height: 16),
                          Text(
                            'No competitions found.',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: AppColors.textSec,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.52,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => CompetitionCard(
                          competition: displayedCompetitions[i],
                          initialIsSaved: _savedIds.contains(displayedCompetitions[i].id),
                        ),
                        childCount: displayedCompetitions.length,
                      ),
                    ),
                  ),
                // Load more button
                if (!_isLoading && _competitions.length > _visibleCount)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: ElevatedButton.icon(
                          onPressed: () => setState(() => _visibleCount += 10),
                          icon: const Icon(Icons.expand_more),
                          label: const Text('Load More'),
                        ),
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
          ),
          // Floating Search Bar overlay
          _buildFloatingSearchBar(auth),
        ],
      ),
    );
  }

  Widget _buildHeader(AuthProvider auth) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.headerGradient,
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Navbar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  CachedNetworkImage(
                    imageUrl: '${AppConfig.websiteUrl}/logo_putih.png',
                    height: 40,
                    fit: BoxFit.contain,
                    placeholder: (context, url) => const SizedBox(
                      height: 40,
                      width: 100,
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                    errorWidget: (context, url, error) => const Icon(Icons.error, color: Colors.white),
                  ),
                ],
              ),
            ),
            // Hero text
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                'Find competitions\nthat match your skills',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1.25,
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Search bar
            _buildSearchBar(),
            // Category badges
            if (_selectedCategories.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Wrap(
                  spacing: 8,
                  children: _selectedCategories.map((cat) => Chip(
                    label: Text(cat),
                    deleteIcon: const Icon(Icons.close, size: 14),
                    onDeleted: () {
                      _toggleCategory(cat);
                      _handleSearch();
                    },
                  )).toList(),
                ),
              ),
            // Wave divider
            CustomPaint(
              size: const Size(double.infinity, 40),
              painter: _WavePainter(color: AppColors.bgMain),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(100),
          boxShadow: [
            BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.25),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            const SizedBox(width: 16),
            const Icon(Icons.search, color: AppColors.textMut, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: 'Search competitions...',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  fillColor: Colors.transparent,
                  filled: false,
                ),
                onSubmitted: (_) => _handleSearch(),
                style: const TextStyle(fontFamily: 'Inter', fontSize: 14),
              ),
            ),
            // Category dropdown
            GestureDetector(
              onTap: () {
                setState(() => _isCategoryDropdownOpen = !_isCategoryDropdownOpen);
                if (_isCategoryDropdownOpen) {
                  _showCategorySheet();
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Text(
                      'Category',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _selectedCategories.isNotEmpty ? AppColors.navy : AppColors.textSec,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down, size: 16, color: AppColors.textSec),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            // Search button
            GestureDetector(
              onTap: _handleSearch,
              child: Container(
                margin: const EdgeInsets.all(6),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.navy,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: const Text(
                  'Search',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCategorySheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Filter by Category',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.map((cat) {
                      final isSelected = _selectedCategories.contains(cat.name);
                      return FilterChip(
                        label: Text(cat.name),
                        selected: isSelected,
                        onSelected: (_) {
                          setModalState(() {
                            if (_selectedCategories.contains(cat.name)) {
                              _selectedCategories.remove(cat.name);
                            } else {
                              _selectedCategories.add(cat.name);
                            }
                          });
                          setState(() {});
                        },
                        selectedColor: AppColors.bgHov,
                        checkmarkColor: AppColors.navy,
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _handleSearch();
                      },
                      child: const Text('Apply Filter'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildShimmerCard() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  Widget _buildFloatingSearchBar(AuthProvider auth) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 10,
      left: 16,
      right: 16,
      child: AnimatedSlide(
        offset: _showFloatingSearch ? Offset.zero : const Offset(0, -1.5),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: _showFloatingSearch ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 250),
          child: Container(
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(100),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0D3055).withValues(alpha: 0.18),
                  blurRadius: 32,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              children: [
                const SizedBox(width: 16),
                const Icon(Icons.search, color: AppColors.textMut, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      hintText: 'Search competitions...',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      fillColor: Colors.transparent,
                      filled: false,
                    ),
                    onSubmitted: (_) => _handleSearch(),
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 13),
                  ),
                ),
                // Category popup trigger
                GestureDetector(
                  onTap: _showCategorySheet,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        Text(
                          'Category',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _selectedCategories.isNotEmpty ? AppColors.navy : AppColors.textSec,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down, size: 14, color: AppColors.textSec),
                      ],
                    ),
                  ),
                ),
                // Search submit
                GestureDetector(
                  onTap: _handleSearch,
                  child: Container(
                    margin: const EdgeInsets.all(5),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.navy,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: const Text(
                      'Search',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Wave painter for header bottom — draws 3 waves matching the web's hero-wave SVG:
/// 1. rgba(255,255,255,0.15)
/// 2. rgba(255,255,255,0.25)
/// 3. #f0f4f9 (AppColors.bgMain)
class _WavePainter extends CustomPainter {
  final Color color;
  const _WavePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Wave 1: rgba(255,255,255,0.15)
    final p1 = Paint()..color = Colors.white.withValues(alpha: 0.15);
    final path1 = Path()
      ..moveTo(0, h * 0.5)
      ..cubicTo(w * 0.15, h * 0.9, w * 0.3, h * 0.15, w * 0.45, h * 0.6)
      ..cubicTo(w * 0.6, h * 1.0, w * 0.75, h * 0.25, w * 0.9, h * 0.55)
      ..cubicTo(w * 0.95, h * 0.65, w * 0.98, h * 0.45, w, h * 0.5)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(path1, p1);

    // Wave 2: rgba(255,255,255,0.25)
    final p2 = Paint()..color = Colors.white.withValues(alpha: 0.25);
    final path2 = Path()
      ..moveTo(0, h * 0.65)
      ..cubicTo(w * 0.12, h * 0.25, w * 0.25, h * 0.85, w * 0.4, h * 0.5)
      ..cubicTo(w * 0.55, h * 0.15, w * 0.7, h * 0.75, w * 0.85, h * 0.45)
      ..cubicTo(w * 0.92, h * 0.25, w * 0.97, h * 0.65, w, h * 0.6)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(path2, p2);

    // Wave 3: Solid background color (#f0f4f9)
    final p3 = Paint()..color = color;
    final path3 = Path()
      ..moveTo(0, h * 0.75)
      ..cubicTo(w * 0.1, h * 0.5, w * 0.2, h * 0.95, w * 0.35, h * 0.7)
      ..cubicTo(w * 0.5, h * 0.4, w * 0.65, h * 0.85, w * 0.8, h * 0.65)
      ..cubicTo(w * 0.9, h * 0.45, w * 0.97, h * 0.78, w, h * 0.72)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(path3, p3);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
