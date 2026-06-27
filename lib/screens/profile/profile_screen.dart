// lib/screens/profile/profile_screen.dart
// Profile screen — paritas penuh dengan web version Pasti_Info
// Tabs: Profile Info (view+edit mode), Saved Competitions, My Submissions, Settings

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../models/user.dart';
import '../../models/competition.dart';
import '../../models/category.dart';
import '../../providers/auth_provider.dart';
import '../../services/competition_service.dart';
import '../../services/bookmark_service.dart';
import '../../services/user_service.dart';
import '../../widgets/competition_card.dart';
import '../../core/utils/date_format_utils.dart';


class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _userService = UserService();
  final _competitionService = CompetitionService();
  final _bookmarkService = BookmarkService();

  String _activeTab = 'profile-info';
  List<CompetitionListItem> _savedCompetitions = [];
  List<Competition> _mySubmissions = [];
  List<Category> _categories = [];
  List<int> _subscribedCategoryIds = [];
  bool _isLoading = true;

  // Admin Dashboard Data
  List<Competition> _adminAllCompetitions = [];
  List<Competition> _adminPendingReviews = [];
  List<Competition> _adminPaymentHistory = [];

  // Profile edit
  bool _isEditingProfile = false;
  final _usernameController = TextEditingController();
  final _institutionController = TextEditingController();
  final _telegramController = TextEditingController();
  bool _isSavingProfile = false;

  // Password change
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isSavingPassword = false;
  bool _isSavingSubscriptions = false;

  // Telegram notification toggle
  bool _telegramNotifEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _institutionController.dispose();
    _telegramController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _bookmarkService.getUserSavedCompetitions(),
        _competitionService.getCategories(),
        _userService.getSubscribedCategoryIds(),
      ]);

      final savedMaps = results[0] as List<Map<String, dynamic>>;
      final catMaps = results[1] as List<Map<String, dynamic>>;
      final subIds = results[2] as List<int>;

      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      if (auth.user != null) {
        final submissions =
            await _competitionService.getUserSubmissions(auth.user!.id);
        
        List<Competition> adminComps = [];
        List<Competition> adminPending = [];
        List<Competition> adminPayments = [];

        if (auth.user!.isAdmin) {
          final adminResults = await Future.wait([
            _competitionService.getAllCompetitionsForAdmin(),
            _competitionService.getPendingReviews(),
            _competitionService.getPaymentHistory(),
          ]);
          adminComps = adminResults[0];
          adminPending = adminResults[1];
          adminPayments = adminResults[2];
        }

        if (mounted) {
          setState(() {
            _savedCompetitions =
                savedMaps.map((m) => CompetitionListItem.fromJson(m)).toList();
            _categories = catMaps.map((c) => Category.fromJson(c)).toList();
            _subscribedCategoryIds = subIds;
            _mySubmissions = submissions;
            _adminAllCompetitions = adminComps;
            _adminPendingReviews = adminPending;
            _adminPaymentHistory = adminPayments;
            _isLoading = false;

            // Pre-fill edit controllers from auth user
            final user = auth.user!;
            _usernameController.text = user.username;
            _institutionController.text = user.institution ?? '';
            _telegramController.text = user.telegramChatId ?? '';
            _telegramNotifEnabled = user.telegramNotificationsEnabled;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleLogout() async {
    final auth = context.read<AuthProvider>();
    await auth.logout();
    if (mounted) context.go('/auth');
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/auth'));
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(user),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _buildContent(user),
            ),
          ],
        ),
      ),
      bottomNavigationBar: null,
    );
  }

  // ─────────────── APP BAR ───────────────

  Widget _buildAppBar(PublicUser user) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: AppColors.navy,
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
            onPressed: () => context.pop(),
          ),
          const Spacer(),
          const Text(
            'My Profile',
            style: TextStyle(
              fontFamily: 'Inter',
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.menu, color: Colors.white),
            onPressed: () => _showInstagramMenu(user),
          ),
        ],
      ),
    );
  }

  // ─────────────── SIDEBAR (tablet/desktop) ───────────────

  void _showInstagramMenu(PublicUser user) {
    final isAdmin = user.isAdmin;
    final List<(String, IconData, String)> menuItems = isAdmin
        ? [
            ('profile-info', Icons.person_outline, 'Profile Info'),
            ('kelola', Icons.emoji_events_outlined, 'Manage Competitions'),
            ('review-lomba', Icons.checklist_outlined, 'Review Submissions'),
            ('riwayat-keuangan', Icons.history_outlined, 'Payment History'),
            ('settings', Icons.settings_outlined, 'Settings'),
          ]
        : [
            ('profile-info', Icons.person_outline, 'Profile Info'),
            ('saved-competitions', Icons.bookmark_outline, 'Saved Competitions'),
            ('my-submissions', Icons.emoji_events_outlined, 'My Submissions'),
            ('settings', Icons.settings_outlined, 'Settings'),
          ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ...menuItems.map((item) {
                final isSelected = _activeTab == item.$1;
                return ListTile(
                  leading: Icon(
                    item.$2,
                    color: isSelected ? const Color(0xFF185FA5) : AppColors.textSec,
                  ),
                  title: Text(
                    item.$3,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? const Color(0xFF185FA5) : AppColors.textPri,
                    ),
                  ),
                  selected: isSelected,
                  selectedTileColor: AppColors.bgHov,
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _activeTab = item.$1);
                  },
                );
              }),
              const Divider(height: 1, color: AppColors.border),
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.error),
                title: const Text(
                  'Logout',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w500,
                    color: AppColors.error,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleLogout();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // ─────────────── CONTENT ROUTER ───────────────

  Widget _buildContent(PublicUser user) {
    switch (_activeTab) {
      case 'profile-info':
        return _buildProfileInfo(user);
      case 'saved-competitions':
        return _buildSavedCompetitions();
      case 'my-submissions':
        return _buildMySubmissions(user);
      case 'kelola':
        return _buildManageCompetitions();
      case 'review-lomba':
        return _buildReviewSubmissions();
      case 'riwayat-keuangan':
        return _buildPaymentHistory();
      case 'settings':
        return _buildSettings(user);
      default:
        return _buildProfileInfo(user);
    }
  }

  // ─────────────── PROFILE INFO TAB ───────────────

  Widget _buildProfileInfo(PublicUser user) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildAvatarWithEditOverlay(user, 48),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12)],
            ),
            child: _isEditingProfile
                ? _buildProfileEditMode(user)
                : _buildProfileViewMode(user),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileViewMode(PublicUser user) {
    return Column(
      children: [
        // Section header
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3FC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.person_outline, color: Color(0xFF185FA5), size: 18),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Profile Information',
                        style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy)),
                    Text('Account details and contact information',
                        style: TextStyle(
                            fontFamily: 'Inter', fontSize: 12, color: AppColors.textMut)),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _isEditingProfile = true),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_outlined, size: 13, color: AppColors.textSec),
                      SizedBox(width: 4),
                      Text('Edit',
                          style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSec)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 24),
        // Field rows
        _buildFieldRow(Icons.alternate_email, 'Username', user.username,
            trailingWidget: _buildPill('Member', const Color(0xFF185FA5), const Color(0xFFE6F1FB))),
        _buildFieldRow(Icons.mail_outline, 'Email', user.email),
        _buildFieldRow(Icons.business_outlined, 'Institution / School',
            user.institution?.isNotEmpty == true ? user.institution! : null,
            trailingWidget: _buildPill('Optional', AppColors.textMut, AppColors.bgTert),
            emptyLabel: 'Not set'),
        _buildFieldRow(
          Icons.send_outlined,
          'Telegram Chat ID',
          user.telegramChatId?.isNotEmpty == true ? user.telegramChatId! : null,
          trailingWidget: _buildPill('Optional', AppColors.textMut, AppColors.bgTert),
          emptyLabel: 'Not set',
          isLast: true,
        ),
        // Footer
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: const BoxDecoration(
            color: Color(0xFFFAFCFF),
            borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
          ),
          child: const Row(
            children: [
              Icon(Icons.lock_outline, size: 14, color: AppColors.textMut),
              SizedBox(width: 6),
              Text('Data stored securely',
                  style: TextStyle(
                      fontFamily: 'Inter', fontSize: 12, color: AppColors.textMut)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFieldRow(IconData icon, String label, String? value,
      {Widget? trailingWidget, String emptyLabel = 'Not set', bool isLast = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: AppColors.border, width: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: const Color(0xFFF0F4F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: AppColors.textSec),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMut,
                        letterSpacing: 0.4)),
                const SizedBox(height: 2),
                value != null
                    ? Text(value,
                        style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPri))
                    : Text(emptyLabel,
                        style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontStyle: FontStyle.italic,
                            color: AppColors.textMut)),
              ],
            ),
          ),
          // ignore: use_null_aware_elements
          if (trailingWidget != null) trailingWidget,
        ],
      ),
    );
  }

  Widget _buildPill(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textColor)),
    );
  }

  Widget _buildProfileEditMode(PublicUser user) {
    return Column(
      children: [
        // Edit header
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3FC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.edit_outlined, color: Color(0xFF185FA5), size: 18),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Edit Profile Info',
                        style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy)),
                    Text('Update your account information',
                        style: TextStyle(
                            fontFamily: 'Inter', fontSize: 12, color: AppColors.textMut)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 24),
        // Edit fields
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              _buildEditField(Icons.alternate_email, 'Username', _usernameController,
                  hint: 'Your username'),
              const SizedBox(height: 16),
              _buildEditField(Icons.mail_outline, 'Email', null,
                  readOnly: true, staticValue: user.email),
              const SizedBox(height: 16),
              _buildEditField(Icons.business_outlined, 'Institution / School',
                  _institutionController,
                  hint: 'e.g., Gadjah Mada University', optional: true),
              const SizedBox(height: 16),
              _buildEditField(
                  Icons.send_outlined, 'Telegram Chat ID', _telegramController,
                  hint: 'e.g., 123456789', optional: true),
              const SizedBox(height: 20),
            ],
          ),
        ),
        // Avatar change row
        GestureDetector(
          onTap: _pickAndUploadImage,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.bgMain,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: const Row(
              children: [
                Icon(Icons.photo_camera_outlined, size: 18, color: AppColors.textSec),
                SizedBox(width: 10),
                Expanded(
                  child: Text('Change Profile Photo',
                      style: TextStyle(
                          fontFamily: 'Inter', fontSize: 13, color: AppColors.textSec)),
                ),
                Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textMut),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        // Footer with actions
        Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          decoration: const BoxDecoration(
            color: Color(0xFFFAFCFF),
            borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
          ),
          child: Row(
            children: [
              const Icon(Icons.lock_outline, size: 14, color: AppColors.textMut),
              const SizedBox(width: 6),
              const Expanded(
                child: Text('Data stored securely',
                    style: TextStyle(
                        fontFamily: 'Inter', fontSize: 12, color: AppColors.textMut)),
              ),
              TextButton(
                onPressed: () => setState(() => _isEditingProfile = false),
                child: const Text('Cancel',
                    style: TextStyle(
                        fontFamily: 'Inter', color: AppColors.textSec, fontSize: 13)),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: _isSavingProfile ? null : _saveProfile,
                icon: _isSavingProfile
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.save_outlined, size: 14),
                label: Text(_isSavingProfile ? 'Saving...' : 'Save',
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEditField(IconData icon, String label, TextEditingController? controller,
      {String? hint, bool optional = false, bool readOnly = false, String? staticValue}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: AppColors.textSec),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF374151))),
            if (optional) ...[
              const SizedBox(width: 6),
              _buildPill('Optional', AppColors.textMut, AppColors.bgTert),
            ],
          ],
        ),
        const SizedBox(height: 6),
        readOnly
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.bgSec,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(staticValue ?? '',
                          style: const TextStyle(
                              fontFamily: 'Inter', fontSize: 14, color: AppColors.textMut)),
                    ),
                    const Icon(Icons.lock_outline, size: 14, color: AppColors.textMut),
                  ],
                ),
              )
            : TextFormField(
                controller: controller,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 14),
                decoration: InputDecoration(
                  hintText: hint,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
      ],
    );
  }

  Future<void> _saveProfile() async {
    final username = _usernameController.text.trim();
    if (username.isEmpty) {
      Fluttertoast.showToast(msg: 'Username cannot be empty');
      return;
    }

    setState(() => _isSavingProfile = true);
    final result = await _userService.updateProfile(
      username: username,
      institution: _institutionController.text.trim(),
      telegramChatId: _telegramController.text.trim(),
    );
    setState(() => _isSavingProfile = false);

    if (result['success'] == true) {
      Fluttertoast.showToast(msg: 'Profile updated successfully!');
      if (!mounted) return;
      await context.read<AuthProvider>().refreshUser();
      if (!mounted) return;
      setState(() => _isEditingProfile = false);
    } else {
      Fluttertoast.showToast(msg: result['error'] ?? 'Error updating profile.');
    }
  }

  // ─────────────── SAVED COMPETITIONS TAB ───────────────

  Widget _buildSavedCompetitions() {
    if (_savedCompetitions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(48),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.bgMain,
                  borderRadius: BorderRadius.circular(40),
                ),
                child: const Icon(Icons.bookmark_border_rounded, size: 40, color: AppColors.textMut),
              ),
              const SizedBox(height: 16),
              const Text('No competitions saved yet',
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy)),
              const SizedBox(height: 8),
              const Text('Find interesting competitions and click the bookmark icon to save them',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Inter', fontSize: 13, color: AppColors.textSec)),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.52,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: _savedCompetitions.length,
      itemBuilder: (_, i) => CompetitionCard(
        competition: _savedCompetitions[i],
        initialIsSaved: true,
      ),
    );
  }

  // ─────────────── MY SUBMISSIONS TAB ───────────────

  Widget _buildMySubmissions(PublicUser user) {
    return SingleChildScrollView(
      child: Column(
        children: [
          // Header + toolbar
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            color: Colors.white,
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF3FC),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.emoji_events_outlined,
                          color: Color(0xFF185FA5), size: 18),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('My Submissions',
                              style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navy)),
                          Text('Track and pay for your submitted competitions',
                              style: TextStyle(
                                  fontFamily: 'Inter', fontSize: 12, color: AppColors.textMut)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('${_mySubmissions.length} competitions submitted',
                        style: const TextStyle(
                            fontFamily: 'Inter', fontSize: 12, color: AppColors.textSec)),
                    const Spacer(),
                    ElevatedButton.icon(
                      onPressed: () => context.push('/submit-competition'),
                      icon: const Icon(Icons.add, size: 14),
                      label: const Text('Submit Competition',
                          style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Submissions list
          if (_mySubmissions.isEmpty)
            Padding(
              padding: const EdgeInsets.all(48),
              child: Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppColors.bgMain,
                      borderRadius: BorderRadius.circular(40),
                    ),
                    child: const Icon(Icons.emoji_events_outlined,
                        size: 40, color: AppColors.textMut),
                  ),
                  const SizedBox(height: 16),
                  const Text('No submissions yet',
                      style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy)),
                  const SizedBox(height: 8),
                  const Text('Click "Submit Competition" to start listing your competition.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontFamily: 'Inter', fontSize: 13, color: AppColors.textSec)),
                ],
              ),
            )
          else
            ..._mySubmissions.map((comp) => _buildSubmissionCard(comp)),
          // Footer note
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            color: const Color(0xFFFAFCFF),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 14, color: AppColors.textMut),
                SizedBox(width: 6),
                Text('Approval typically takes 1-2 business days after payment.',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.textMut)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmissionCard(Competition comp) {
    final payStatus = (comp.paymentStatus ?? 'unpaid').toLowerCase();
    final appStatus = (comp.approvalStatus ?? 'pending').toLowerCase();
    final subStatus = (comp.submissionStatus ?? 'unpaid').toLowerCase();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title + UID
            Text(comp.title,
                style: const TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.navy)),
            const SizedBox(height: 2),
            Text('UID: ${comp.uid}',
                style: const TextStyle(
                    fontFamily: 'Inter', fontSize: 11, color: AppColors.textMut)),
            const SizedBox(height: 12),
            // Badges row
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                // Payment status
                _buildStatusBadge(_paymentLabel(payStatus), _paymentColor(payStatus)),
                // Approval / publication status
                _buildStatusBadge(
                    _approvalLabel(appStatus, subStatus, payStatus),
                    _approvalColor(appStatus, subStatus, payStatus)),
              ],
            ),
            // Review note if rejected
            if (appStatus == 'rejected' && (comp.reviewNote?.isNotEmpty == true)) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.errorBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.errorBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 14, color: AppColors.error),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('Note: ${comp.reviewNote}',
                          style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: AppColors.error,
                              fontStyle: FontStyle.italic)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            // Action buttons
            Row(
              children: [
                // Pay Now button if unpaid and has invoice URL
                if (payStatus == 'unpaid' && (comp.xenditInvoiceUrl?.isNotEmpty == true))
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openUrl(comp.xenditInvoiceUrl!),
                      icon: const Icon(Icons.credit_card, size: 14),
                      label: const Text('Pay Now',
                          style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF185FA5),
                        side: const BorderSide(color: Color(0xFFC5DAF5)),
                        backgroundColor: const Color(0xFFE6F1FB),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                if (payStatus == 'unpaid' && (comp.xenditInvoiceUrl?.isNotEmpty == true))
                  const SizedBox(width: 8),
                // View Details
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showSubmissionDetails(comp),
                    icon: const Icon(Icons.visibility_outlined, size: 14),
                    label: const Text('View Details',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSec,
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _paymentLabel(String status) {
    return switch (status) {
      'paid' => '✓ Paid',
      'unpaid' => '⏳ Unpaid',
      'refunded' => '↩ Refunded',
      _ => status,
    };
  }

  Color _paymentColor(String status) {
    return switch (status) {
      'paid' => AppColors.success,
      'refunded' => AppColors.warning,
      _ => AppColors.textMut,
    };
  }

  String _approvalLabel(String appStatus, String subStatus, String payStatus) {
    if (appStatus == 'approved' && subStatus == 'published') return '🌐 Published';
    if (appStatus == 'approved') return '✓ Approved';
    if (appStatus == 'rejected') return '✕ Rejected';
    if (payStatus == 'unpaid') return '⏳ Awaiting Payment';
    return '🔍 Under Review';
  }

  Color _approvalColor(String appStatus, String subStatus, String payStatus) {
    if (appStatus == 'approved' && subStatus == 'published') return const Color(0xFF185FA5);
    if (appStatus == 'approved') return AppColors.success;
    if (appStatus == 'rejected') return AppColors.error;
    if (payStatus == 'unpaid') return AppColors.textMut;
    return AppColors.warning;
  }

  Widget _buildStatusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(label,
          style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color)),
    );
  }

  void _showSubmissionDetails(Competition comp) {
    final fee = comp.registrationFee == 0
        ? 'Free'
        : 'Rp ${comp.registrationFee.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        builder: (_, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Header
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F1FB),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.emoji_events_outlined,
                        color: Color(0xFF185FA5), size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Competition Details',
                          style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy)),
                      Text('Registered competition specifications',
                          style: TextStyle(
                              fontFamily: 'Inter', fontSize: 12, color: AppColors.textSec)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // Poster
              if (comp.imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: CachedNetworkImage(
                    imageUrl: comp.imageUrl,
                    fit: BoxFit.contain,
                    width: double.infinity,
                    placeholder: (_, _) =>
                        const Center(child: CircularProgressIndicator()),
                    errorWidget: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              const SizedBox(height: 16),
              // Details
              _detailRow('UID', comp.uid),
              _detailRow('Title', comp.title),
              _detailRow('Format', comp.format),
              _detailRow('Target Audience', comp.targetAudience),
              _detailRow('Dates', AppDateUtils.formatDateRange(comp.dateRange)),
              _detailRow('Registration Fee', fee),
              _detailRow('Category', comp.category),
              const SizedBox(height: 8),
              const Text('Registration Link',
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF374151))),
              const SizedBox(height: 4),
              GestureDetector(
                onTap: () => _openUrl(comp.registrationLink),
                child: Text(comp.registrationLink,
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: Color(0xFF185FA5),
                        decoration: TextDecoration.underline)),
              ),
              const SizedBox(height: 16),
              // Description
              const Text('Description',
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF374151))),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bgMain,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                    comp.description.isNotEmpty ? comp.description : 'No description.',
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: AppColors.textSec,
                        height: 1.6)),
              ),
              // Published link
              if ((comp.submissionStatus ?? '') == 'published') ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => context.push('/competition/${comp.id}'),
                  icon: const Icon(Icons.public, size: 14),
                  label: const Text('View Published Page',
                      style: TextStyle(fontFamily: 'Inter', fontSize: 13)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF185FA5),
                    minimumSize: const Size(double.infinity, 44),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close',
                      style: TextStyle(fontFamily: 'Inter', fontSize: 14)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text('$label:',
                style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF374151))),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontFamily: 'Inter', fontSize: 13, color: AppColors.textSec)),
          ),
        ],
      ),
    );
  }

  // ─────────────── SETTINGS TAB ───────────────

  Widget _buildSettings(PublicUser user) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Category Subscriptions Card
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Category Subscriptions',
                          style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy)),
                      const SizedBox(height: 4),
                      const Text(
                          'Select categories to receive notifications for new competitions',
                          style: TextStyle(
                              fontFamily: 'Inter', fontSize: 11, color: AppColors.textMut)),
                      const SizedBox(height: 16),
                      _categories.isEmpty
                          ? const Text('No categories available.',
                              style: TextStyle(
                                  fontFamily: 'Inter', fontSize: 13, color: AppColors.textMut))
                          : Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _categories.map((cat) {
                                final isSelected = _subscribedCategoryIds.contains(cat.id);
                                return FilterChip(
                                  label: Text(cat.name,
                                      style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12,
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                          color: isSelected ? Colors.white : AppColors.textSec)),
                                  selected: isSelected,
                                  onSelected: (selected) {
                                    setState(() {
                                      if (selected) {
                                        _subscribedCategoryIds.add(cat.id);
                                      } else {
                                        _subscribedCategoryIds.remove(cat.id);
                                      }
                                    });
                                  },
                                  selectedColor: AppColors.navy,
                                  checkmarkColor: Colors.white,
                                  backgroundColor: AppColors.bgSec,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    side: BorderSide(
                                        color: isSelected ? Colors.transparent : AppColors.border),
                                  ),
                                );
                              }).toList(),
                            ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _isSavingSubscriptions ? null : _saveSubscriptions,
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 44),
                            backgroundColor: AppColors.navy,
                            foregroundColor: Colors.white),
                        child: Text(_isSavingSubscriptions ? 'Saving...' : 'Save Subscriptions',
                            style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Telegram Notifications Card
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F1FB),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.send_outlined, color: Color(0xFF185FA5), size: 18),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Telegram Notifications',
                            style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy)),
                        const SizedBox(height: 2),
                        _hasTelegramId(context)
                            ? Text(
                                _telegramNotifEnabled ? 'Enabled' : 'Disabled',
                                style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    color: _telegramNotifEnabled
                                        ? AppColors.success
                                        : AppColors.textMut))
                            : GestureDetector(
                                onTap: () => setState(() {
                                  _isEditingProfile = true;
                                  _activeTab = 'profile-info';
                                }),
                                child: RichText(
                                  text: const TextSpan(
                                    text: 'Set ',
                                    style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        color: AppColors.textMut),
                                    children: [
                                      TextSpan(
                                          text: 'Telegram Chat ID',
                                          style: TextStyle(
                                              color: Color(0xFF185FA5),
                                              fontWeight: FontWeight.w600)),
                                      TextSpan(text: ' in Profile Info first'),
                                    ],
                                  ),
                                ),
                              ),
                      ],
                    ),
                  ),
                  // Toggle
                  Switch(
                    value: _telegramNotifEnabled,
                    activeThumbColor: AppColors.navy,
                    onChanged: _hasTelegramId(context)
                        ? (val) async {
                            await _userService.setTelegramNotificationsEnabled(val);
                            if (mounted) {
                              setState(() => _telegramNotifEnabled = val);
                            }
                            Fluttertoast.showToast(
                                msg: val
                                    ? 'Telegram notifications enabled'
                                    : 'Telegram notifications disabled');
                          }
                        : null,
                  ),
                ],
              ),
            ),
          ),

          // Change Password Card
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Change Password',
                      style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy)),
                  const SizedBox(height: 16),
                  _buildPasswordField('Current Password', _currentPasswordController),
                  const SizedBox(height: 12),
                  _buildPasswordField('New Password', _newPasswordController),
                  const SizedBox(height: 12),
                  _buildPasswordField('Confirm Password', _confirmPasswordController),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _isSavingPassword ? null : _changePassword,
                    style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                        backgroundColor: AppColors.navy,
                        foregroundColor: Colors.white),
                    child: Text(_isSavingPassword ? 'Saving...' : 'Change Password',
                        style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Logout button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _handleLogout,
              icon: const Icon(Icons.logout, color: AppColors.error),
              label: const Text('Logout',
                  style: TextStyle(
                      color: AppColors.error,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.error),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 20),
          // Bottom note
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.notifications_outlined, size: 14, color: AppColors.textMut),
              SizedBox(width: 6),
              Text('Notifications sent via Telegram bot',
                  style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.textMut)),
            ],
          ),
        ],
      ),
    );
  }

  bool _hasTelegramId(BuildContext ctx) {
    final user = ctx.read<AuthProvider>().user;
    return user?.telegramChatId?.isNotEmpty == true;
  }

  Widget _buildPasswordField(String label, TextEditingController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF374151))),
        const SizedBox(height: 6),
        TextFormField(
          controller: ctrl,
          obscureText: true,
          style: const TextStyle(fontFamily: 'Inter', fontSize: 14),
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            prefixIcon: const Icon(Icons.lock_outline, size: 18),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ],
    );
  }

  Future<void> _changePassword() async {
    if (_currentPasswordController.text.isEmpty) {
      Fluttertoast.showToast(msg: 'Current password is required');
      return;
    }
    setState(() => _isSavingPassword = true);
    final result = await _userService.changePassword(
      currentPassword: _currentPasswordController.text,
      newPassword: _newPasswordController.text,
      confirmPassword: _confirmPasswordController.text,
    );
    setState(() => _isSavingPassword = false);
    Fluttertoast.showToast(
        msg: result['success'] == true ? 'Password changed!' : result['error'] ?? 'Error');
    if (result['success'] == true) {
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
    }
  }

  // ─────────────── AVATAR HELPERS ───────────────

  Widget _buildAvatarWidget(PublicUser user, double radius) {
    final profilePicture = user.profilePicture;
    if (profilePicture != null && profilePicture.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: CachedNetworkImageProvider(profilePicture),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFE0F2FE),
      child: Text(user.initial,
          style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              fontSize: radius * 0.65,
              color: const Color(0xFF0284C7))),
    );
  }

  Widget _buildAvatarWithEditOverlay(PublicUser user, double radius) {
    return Center(
      child: Stack(
        children: [
          _buildAvatarWidget(user, radius),
          Positioned(
            right: 0,
            bottom: 0,
            child: GestureDetector(
              onTap: _pickAndUploadImage,
              child: CircleAvatar(
                radius: radius * 0.32,
                backgroundColor: AppColors.navy,
                child: Icon(Icons.camera_alt, size: radius * 0.32, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndUploadImage() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (image == null) return;

      await _userService.updateProfilePicture(File(image.path));
      if (!mounted) return;
      await context.read<AuthProvider>().refreshUser();
      Fluttertoast.showToast(msg: 'Profile picture updated successfully!');
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to upload image: $e');
    }
  }

  Future<void> _saveSubscriptions() async {
    setState(() => _isSavingSubscriptions = true);
    try {
      await _userService.updateSubscriptions(_subscribedCategoryIds);
      Fluttertoast.showToast(msg: 'Subscriptions saved successfully');
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to save subscriptions: $e');
    } finally {
      setState(() => _isSavingSubscriptions = false);
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      Fluttertoast.showToast(msg: 'Invalid URL');
      return;
    }
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      Fluttertoast.showToast(msg: 'Could not open link');
    }
  }

  // ─────────────── ADMIN DASHBOARD TABS ───────────────

  Widget _buildManageCompetitions() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                await context.push('/submit-competition');
                _loadData();
              },
              icon: const Icon(Icons.add),
              label: const Text('Add Competition', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ),
        Expanded(
          child: _adminAllCompetitions.isEmpty
              ? const Center(child: Text('No competitions.', style: TextStyle(fontFamily: 'Inter')))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: _adminAllCompetitions.length,
                  itemBuilder: (_, i) {
                    final comp = _adminAllCompetitions[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.bgMain,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.emoji_events_outlined, color: AppColors.textMut),
                        ),
                        title: Text(comp.title, style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 13)),
                        subtitle: Text(
                          '${comp.format} · ${AppDateUtils.formatCurrency(comp.registrationFee)}',
                          style: const TextStyle(fontFamily: 'Inter', fontSize: 11),
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) async {
                            if (action == 'delete') {
                              await _handleDeleteCompetition(comp);
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'delete', child: Row(
                              children: [
                                Icon(Icons.delete_outline, color: AppColors.error, size: 18),
                                SizedBox(width: 8),
                                Text('Delete', style: TextStyle(color: AppColors.error)),
                              ],
                            )),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _handleDeleteCompetition(Competition comp) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Competition?'),
        content: Text('Are you sure you want to delete "${comp.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _competitionService.deleteCompetition(comp.id);
        Fluttertoast.showToast(msg: 'Competition deleted!');
        await _loadData();
      } catch (_) {
        Fluttertoast.showToast(msg: 'Error deleting competition.');
      }
    }
  }

  Widget _buildReviewSubmissions() {
    if (_adminPendingReviews.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 64, color: AppColors.success),
            SizedBox(height: 12),
            Text('No pending reviews!', style: TextStyle(fontFamily: 'Inter', color: AppColors.textSec)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _adminPendingReviews.length,
      itemBuilder: (_, i) {
        final comp = _adminPendingReviews[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(comp.title, style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.navy)),
                const SizedBox(height: 4),
                Text('Submitted by: ${comp.submitterName ?? "Unknown"}', style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.textSec)),
                Text('Fee: ${AppDateUtils.formatCurrency(comp.registrationFee)}', style: const TextStyle(fontFamily: 'Inter', fontSize: 12)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final auth = context.read<AuthProvider>();
                          try {
                            await _competitionService.approveCompetition(comp.id, auth.user!.id);
                            Fluttertoast.showToast(msg: 'Competition approved!');
                            await _loadData();
                          } catch (_) {
                            Fluttertoast.showToast(msg: 'Error approving.');
                          }
                        },
                        icon: const Icon(Icons.check, size: 16),
                        label: const Text('Approve'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.success,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final auth = context.read<AuthProvider>();
                          try {
                            await _competitionService.rejectCompetition(comp.id, auth.user!.id, 'Rejected by admin');
                            Fluttertoast.showToast(msg: 'Competition rejected.');
                            await _loadData();
                          } catch (_) {
                            Fluttertoast.showToast(msg: 'Error rejecting.');
                          }
                        },
                        icon: const Icon(Icons.close, size: 16, color: AppColors.error),
                        label: const Text('Reject', style: TextStyle(color: AppColors.error)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.error),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPaymentHistory() {
    if (_adminPaymentHistory.isEmpty) {
      return const Center(child: Text('No payment records.', style: TextStyle(fontFamily: 'Inter')));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _adminPaymentHistory.length,
      itemBuilder: (_, i) {
        final comp = _adminPaymentHistory[i];
        final status = comp.paymentStatus ?? 'unknown';
        final color = status == 'paid' ? AppColors.success : status == 'refunded' ? AppColors.warning : AppColors.error;

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            title: Text(comp.title, style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 13)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('By: ${comp.submitterName ?? "Unknown"}', style: const TextStyle(fontFamily: 'Inter', fontSize: 11)),
                Text('Fee: ${AppDateUtils.formatCurrency(comp.registrationFee)}', style: const TextStyle(fontFamily: 'Inter', fontSize: 11)),
              ],
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color.withValues(alpha: 0.3)),
              ),
              child: Text(
                status.toUpperCase(),
                style: TextStyle(fontFamily: 'Inter', fontSize: 10, fontWeight: FontWeight.w700, color: color),
              ),
            ),
          ),
        );
      },
    );
  }
}
