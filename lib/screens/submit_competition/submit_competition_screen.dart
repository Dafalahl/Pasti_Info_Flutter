// lib/screens/submit_competition/submit_competition_screen.dart
// Submit Competition screen — paritas penuh dengan web modal submit-competition-modal.php
// Form: Telegram Chat ID, Judul, Format, Target, Tanggal, Biaya, Kategori, Link, Poster, Deskripsi

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../core/theme/app_colors.dart';
import '../../models/category.dart';
import '../../providers/auth_provider.dart';
import '../../services/competition_service.dart';

class SubmitCompetitionScreen extends StatefulWidget {
  const SubmitCompetitionScreen({super.key});

  @override
  State<SubmitCompetitionScreen> createState() => _SubmitCompetitionScreenState();
}

class _SubmitCompetitionScreenState extends State<SubmitCompetitionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _competitionService = CompetitionService();

  // Form controllers
  final _telegramController = TextEditingController();
  final _titleController = TextEditingController();
  final _feeController = TextEditingController(text: '0');
  final _linkController = TextEditingController();
  final _descController = TextEditingController();

  // Form state
  String _format = 'Online';
  String _targetAudience = 'Umum';
  DateTime? _startDate;
  DateTime? _endDate;
  final List<int> _selectedCategoryIds = [];
  File? _posterFile;
  String? _posterPreviewUrl;
  bool _isAdmin = false;

  // Data
  List<Category> _categories = [];
  int _submissionFee = 20000;

  bool _isLoading = true;
  bool _isSubmitting = false;
  int _descCharCount = 0;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _descController.addListener(() {
      setState(() => _descCharCount = _descController.text.length);
    });
  }

  @override
  void dispose() {
    _telegramController.dispose();
    _titleController.dispose();
    _feeController.dispose();
    _linkController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _competitionService.getCategories(),
        _competitionService.getSubmissionFee(),
      ]);

      final catMaps = results[0] as List<Map<String, dynamic>>;
      final fee = results[1] as int;

      // Pre-fill telegram from user profile — read context before any await
      if (!mounted) return;
      final user = context.read<AuthProvider>().user;
      setState(() {
        _categories = catMaps.map((c) => Category.fromJson(c)).toList();
        _submissionFee = fee;
        _isAdmin = user?.isAdmin ?? false;
        _telegramController.text = user?.telegramChatId ?? '';
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickPoster() async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (image == null) return;

      // Check size limit (3MB)
      final file = File(image.path);
      final sizeBytes = await file.length();
      if (sizeBytes > 3 * 1024 * 1024) {
        Fluttertoast.showToast(msg: 'File size exceeds 3MB limit.');
        return;
      }

      setState(() {
        _posterFile = file;
        _posterPreviewUrl = image.path;
      });
    } catch (e) {
      Fluttertoast.showToast(msg: 'Error selecting image: $e');
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_posterFile == null) {
      Fluttertoast.showToast(msg: 'Competition poster image is required.');
      return;
    }
    if (_selectedCategoryIds.isEmpty) {
      Fluttertoast.showToast(msg: 'Please select at least one category.');
      return;
    }
    if (_startDate == null || _endDate == null) {
      Fluttertoast.showToast(msg: 'Please select start and end dates.');
      return;
    }
    if (_endDate!.isBefore(_startDate!)) {
      Fluttertoast.showToast(msg: 'End date cannot be before start date.');
      return;
    }

    final user = context.read<AuthProvider>().user;
    if (user == null) {
      Fluttertoast.showToast(msg: 'Please login first.');
      context.go('/auth');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // 1. Upload poster
      final imageUrl = await _competitionService.uploadPoster(
        _posterFile!,
        'temp_${DateTime.now().millisecondsSinceEpoch}',
      );

      // 2. Submit competition
      final startStr =
          '${_startDate!.year}-${_startDate!.month.toString().padLeft(2, '0')}-${_startDate!.day.toString().padLeft(2, '0')}';
      final endStr =
          '${_endDate!.year}-${_endDate!.month.toString().padLeft(2, '0')}-${_endDate!.day.toString().padLeft(2, '0')}';

      final result = await _competitionService.submitCompetition(
        userId: user.id,
        telegramChatId: _telegramController.text.trim(),
        title: _titleController.text.trim(),
        format: _format,
        targetAudience: _targetAudience,
        startDate: startStr,
        endDate: endStr,
        registrationFee: double.tryParse(_feeController.text) ?? 0,
        categoryIds: _selectedCategoryIds,
        registrationLink: _linkController.text.trim(),
        description: _descController.text.trim(),
        imageUrl: imageUrl,
        isAdmin: _isAdmin,
      );

      if (!mounted) return;

      if (result['success'] == true) {
        // Refresh user data (telegram might have been updated)
        await context.read<AuthProvider>().refreshUser();

        Fluttertoast.showToast(
          msg: _isAdmin
              ? 'Competition published successfully!'
              : 'Competition submitted! Check My Submissions for payment status.',
          toastLength: Toast.LENGTH_LONG,
        );
        if (!mounted) return;
        // Navigate to profile
        context.go('/profile');
      } else {
        Fluttertoast.showToast(msg: result['error'] ?? 'Submission failed. Please try again.');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: 'Error: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgMain,
      appBar: AppBar(
        title: const Text('Submit Competition',
            style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700)),
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: () => context.pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header card
                    _buildHeaderCard(),
                    const SizedBox(height: 16),
                    // Submission fee info banner
                    _buildFeeBanner(),
                    const SizedBox(height: 16),
                    // Form fields
                    _buildFormCard(children: [
                      _buildSectionTitle(
                          Icons.send_outlined, 'Telegram Chat ID', required: !_isAdmin),
                      const SizedBox(height: 8),
                      _buildTextField(
                        controller: _telegramController,
                        hint: 'e.g., 123456789 (Use @userinfobot to get your ID)',
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          if (_isAdmin) return null;
                          return v?.trim().isEmpty == true ? 'Telegram Chat ID is required' : null;
                        },
                      ),
                      _buildHint(_isAdmin ? 'Optional. Used for automated status notifications.' : 'Required for automated status notifications.'),
                    ]),
                    const SizedBox(height: 12),
                    _buildFormCard(children: [
                      _buildSectionTitle(Icons.emoji_events_outlined, 'Competition Title',
                          required: true),
                      const SizedBox(height: 8),
                      _buildTextField(
                        controller: _titleController,
                        hint: 'Full competition name...',
                        maxLength: 255,
                        validator: (v) =>
                            v?.trim().isEmpty == true ? 'Title is required' : null,
                      ),
                    ]),
                    const SizedBox(height: 12),
                    // Format + Target card
                    _buildFormCard(children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildSectionTitle(Icons.location_on_outlined, 'Format',
                                    required: true),
                                const SizedBox(height: 8),
                                _buildFormatDropdown(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildSectionTitle(Icons.people_outlined, 'Target Audience',
                                    required: true),
                                const SizedBox(height: 8),
                                _buildTargetDropdown(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ]),
                    const SizedBox(height: 12),
                    // Dates card
                    _buildFormCard(children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildSectionTitle(Icons.calendar_today_outlined, 'Start Date',
                                    required: true),
                                const SizedBox(height: 8),
                                _buildDatePicker(
                                  label: _startDate != null
                                      ? '${_startDate!.day}/${_startDate!.month}/${_startDate!.year}'
                                      : 'Select date',
                                  onTap: () async {
                                    final d = await showDatePicker(
                                      context: context,
                                      initialDate: DateTime.now(),
                                      firstDate: DateTime.now().subtract(const Duration(days: 30)),
                                      lastDate: DateTime.now().add(const Duration(days: 730)),
                                    );
                                    if (d != null) setState(() => _startDate = d);
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildSectionTitle(Icons.event_outlined, 'End Date',
                                    required: true),
                                const SizedBox(height: 8),
                                _buildDatePicker(
                                  label: _endDate != null
                                      ? '${_endDate!.day}/${_endDate!.month}/${_endDate!.year}'
                                      : 'Select date',
                                  onTap: () async {
                                    final d = await showDatePicker(
                                      context: context,
                                      initialDate: _startDate ?? DateTime.now(),
                                      firstDate: _startDate ?? DateTime.now(),
                                      lastDate: DateTime.now().add(const Duration(days: 730)),
                                    );
                                    if (d != null) setState(() => _endDate = d);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ]),
                    const SizedBox(height: 12),
                    // Registration Fee
                    _buildFormCard(children: [
                      Row(
                        children: [
                          _buildSectionTitle(Icons.attach_money_outlined, 'Registration Fee',
                              required: true),
                          const Spacer(),
                          _buildFeeStatusBadge(),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: AppColors.bgMain,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(10),
                                bottomLeft: Radius.circular(10),
                              ),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const Text('Rp',
                                style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSec)),
                          ),
                          Expanded(
                            child: TextFormField(
                              controller: _feeController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              onChanged: (_) => setState(() {}),
                              style: const TextStyle(fontFamily: 'Inter', fontSize: 14),
                              decoration: const InputDecoration(
                                hintText: '0',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.only(
                                    topRight: Radius.circular(10),
                                    bottomRight: Radius.circular(10),
                                  ),
                                ),
                                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                              ),
                              validator: (v) =>
                                  v == null ? 'Registration fee is required' : null,
                            ),
                          ),
                        ],
                      ),
                      _buildHint('Enter 0 if the competition registration is free'),
                    ]),
                    const SizedBox(height: 12),
                    // Categories
                    _buildFormCard(children: [
                      Row(
                        children: [
                          _buildSectionTitle(Icons.label_outline, 'Category', required: true),
                          const Spacer(),
                          Text('Select one or more',
                              style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  color: AppColors.textMut,
                                  fontStyle: FontStyle.italic)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _categories.map((cat) {
                          final isSelected = _selectedCategoryIds.contains(cat.id);
                          return GestureDetector(
                            onTap: () => setState(() {
                              if (isSelected) {
                                _selectedCategoryIds.remove(cat.id);
                              } else {
                                _selectedCategoryIds.add(cat.id);
                              }
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: isSelected ? AppColors.navy : AppColors.bgMain,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: isSelected ? AppColors.navy : AppColors.border),
                              ),
                              child: Text(cat.name,
                                  style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color:
                                          isSelected ? Colors.white : AppColors.textSec)),
                            ),
                          );
                        }).toList(),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    // Registration Link
                    _buildFormCard(children: [
                      _buildSectionTitle(Icons.link_outlined, 'Registration Link',
                          required: true),
                      const SizedBox(height: 8),
                      _buildTextField(
                        controller: _linkController,
                        hint: 'https://example.com/register',
                        keyboardType: TextInputType.url,
                        validator: (v) {
                          if (v?.trim().isEmpty == true) return 'Registration link is required';
                          if (v != null && !v.startsWith('http')) {
                            return 'Must be a valid URL (start with http)';
                          }
                          return null;
                        },
                      ),
                    ]),
                    const SizedBox(height: 12),
                    // Poster upload
                    _buildFormCard(children: [
                      Row(
                        children: [
                          _buildSectionTitle(Icons.image_outlined, 'Poster / Image',
                              required: true),
                          const Spacer(),
                          Text('JPG, PNG, WebP — max 3MB',
                              style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  color: AppColors.textMut,
                                  fontStyle: FontStyle.italic)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildPosterUploader(),
                    ]),
                    const SizedBox(height: 12),
                    // Description
                    _buildFormCard(children: [
                      _buildSectionTitle(Icons.description_outlined, 'Description',
                          required: true),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _descController,
                        maxLines: 6,
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 14),
                        decoration: InputDecoration(
                          hintText:
                              'Explain this competition: theme, requirements, prizes, etc...',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.all(14),
                        ),
                        validator: (v) =>
                            v?.trim().isEmpty == true ? 'Description is required' : null,
                      ),
                      const SizedBox(height: 4),
                      Text('$_descCharCount characters',
                          style: const TextStyle(
                              fontFamily: 'Inter', fontSize: 11, color: AppColors.textMut)),
                    ]),
                    const SizedBox(height: 24),
                    // Submit button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isSubmitting ? null : _submit,
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : Icon(_isAdmin ? Icons.publish_outlined : Icons.credit_card_outlined, size: 18),
                        label: Text(
                            _isSubmitting
                                ? 'Submitting...'
                                : (_isAdmin ? 'Publish Competition' : 'Submit & Pay'),
                            style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 16,
                                fontWeight: FontWeight.w700)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          elevation: 4,
                          shadowColor: AppColors.navy.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
    );
  }

  // ─────────── FORM BUILDER HELPERS ───────────

  Widget _buildHeaderCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFE6F1FB),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(_isAdmin ? Icons.add_circle_outline : Icons.upload_outlined, color: const Color(0xFF185FA5), size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_isAdmin ? 'Add New Competition' : 'Submit New Competition',
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy)),
                Text(_isAdmin ? 'Publish a competition directly on Pasti Info' : 'Register your competition to be published on Pasti Info',
                    style: const TextStyle(
                        fontFamily: 'Inter', fontSize: 12, color: AppColors.textSec)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeeBanner() {
    if (_isAdmin) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFE6F4EA),
          border: Border.all(color: const Color(0xFFB7E1CD)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Row(
          children: [
            Icon(Icons.info_outline, color: Color(0xFF137333), size: 18),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Admin Mode: This competition will be published instantly without payment.',
                style: TextStyle(
                    fontFamily: 'Inter', fontSize: 13, color: Color(0xFF137333), fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    final feeFormatted = _submissionFee.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9E6),
        border: Border.all(color: const Color(0xFFFFEBAA)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Color(0xFF856404), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                text: 'Submission Fee: ',
                style: const TextStyle(
                    fontFamily: 'Inter', fontSize: 13, color: Color(0xFF856404)),
                children: [
                  TextSpan(
                    text: 'Rp $feeFormatted',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const TextSpan(
                    text: ' per competition. Payment via invoice is required after submission.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildSectionTitle(IconData icon, String label, {bool required = false}) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.textSec),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF374151))),
        if (required) ...[
          const SizedBox(width: 4),
          const Text('*', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w700)),
        ],
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboardType,
    int? maxLength,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLength: maxLength,
      style: const TextStyle(fontFamily: 'Inter', fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        counterText: '',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      validator: validator,
    );
  }

  Widget _buildHint(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(text,
          style: const TextStyle(
              fontFamily: 'Inter', fontSize: 11, color: AppColors.textMut)),
    );
  }

  Widget _buildFormatDropdown() {
    const formats = ['Online', 'Offline', 'Hybrid'];
    return DropdownButtonFormField<String>(
      initialValue: _format,
      style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.textPri),
      decoration: InputDecoration(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      items: formats
          .map((f) => DropdownMenuItem(value: f, child: Text(f)))
          .toList(),
      onChanged: (v) => setState(() => _format = v!),
    );
  }

  Widget _buildFeeStatusBadge() {
    final isFree = _feeController.text.isEmpty || int.tryParse(_feeController.text) == 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isFree ? const Color(0xFFE6F4EA) : const Color(0xFFE8F0FE),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isFree ? 'Free' : 'Paid',
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: isFree ? const Color(0xFF1E7E34) : const Color(0xFF185FA5),
        ),
      ),
    );
  }

  Widget _buildTargetDropdown() {
    const targets = ['SD', 'SMP', 'SMA', 'Mahasiswa', 'Umum'];
    const labels = {
      'SD': 'Elementary',
      'SMP': 'Middle School',
      'SMA': 'High School',
      'Mahasiswa': 'College',
      'Umum': 'General',
    };
    return DropdownButtonFormField<String>(
      initialValue: _targetAudience,
      style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.textPri),
      decoration: InputDecoration(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      items: targets
          .map((t) => DropdownMenuItem(value: t, child: Text(labels[t] ?? t)))
          .toList(),
      onChanged: (v) => setState(() => _targetAudience = v!),
    );
  }

  Widget _buildDatePicker({required String label, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.textMut),
            const SizedBox(width: 8),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: label == 'Select date'
                          ? AppColors.textMut
                          : AppColors.textPri)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPosterUploader() {
    if (_posterPreviewUrl != null) {
      return Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.file(
              File(_posterPreviewUrl!),
              height: 200,
              width: double.infinity,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _posterFile = null;
              _posterPreviewUrl = null;
            }),
            icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.error),
            label: const Text('Remove Image',
                style: TextStyle(fontFamily: 'Inter', color: AppColors.error, fontSize: 13)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.error),
              minimumSize: const Size(double.infinity, 40),
            ),
          ),
        ],
      );
    }

    return GestureDetector(
      onTap: _pickPoster,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 36),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border, style: BorderStyle.solid),
          borderRadius: BorderRadius.circular(10),
          color: AppColors.bgMain,
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFEBF5FF),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.cloud_upload_outlined,
                  color: Color(0xFF93C5FD), size: 28),
            ),
            const SizedBox(height: 10),
            const Text('Click or tap to upload image',
                style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSec)),
            const SizedBox(height: 4),
            const Text('JPG, PNG, WebP, GIF — max 3MB',
                style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.textMut)),
          ],
        ),
      ),
    );
  }
}
