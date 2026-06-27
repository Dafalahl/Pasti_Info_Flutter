// lib/screens/auth/auth_screen.dart
// Authentication screen — ported from app/auth/AuthClient.tsx
//
// KENDALA: Google GSI Web SDK tidak ada di Flutter.
// Solusi: Gunakan google_sign_in plugin (SHA-1 fingerprint + google-services.json diperlukan).
// Animated poster background (ScrollController-based) menggantikan Tailwind animate-scroll-*.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../services/competition_service.dart';
import '../../core/config/app_config.dart';

class AuthScreen extends StatefulWidget {
  final String? initialTab;
  final String? errorMessage;
  final String? successMessage;

  const AuthScreen({
    super.key,
    this.initialTab,
    this.errorMessage,
    this.successMessage,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Login form
  final _loginFormKey = GlobalKey<FormState>();
  final _loginUsernameController = TextEditingController();
  final _loginPasswordController = TextEditingController();
  bool _loginPasswordVisible = false;

  // Register form
  final _registerFormKey = GlobalKey<FormState>();
  final _registerUsernameController = TextEditingController();
  final _registerEmailController = TextEditingController();
  final _registerPasswordController = TextEditingController();
  final _registerConfirmPasswordController = TextEditingController();
  bool _registerPasswordVisible = false;
  bool _registerConfirmVisible = false;

  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  List<String> _posters = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    if (widget.initialTab == 'register') {
      _tabController.animateTo(1);
    }

    _errorMessage = widget.errorMessage;
    _successMessage = widget.successMessage;
    _fetchPosters();
  }

  Future<void> _fetchPosters() async {
    try {
      final list = await CompetitionService().getCompetitionPosters();
      if (mounted) {
        setState(() {
          _posters = list;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginUsernameController.dispose();
    _loginPasswordController.dispose();
    _registerUsernameController.dispose();
    _registerEmailController.dispose();
    _registerPasswordController.dispose();
    _registerConfirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_loginFormKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final auth = context.read<AuthProvider>();
    final result = await auth.login(
      username: _loginUsernameController.text.trim(),
      password: _loginPasswordController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      final user = auth.user;
      if (user?.isAdmin == true) {
        context.go('/profile');
      } else {
        context.go('/home');
      }
    } else {
      setState(() => _errorMessage = result['error']?.toString() ?? 'Login failed.');
    }
  }

  Future<void> _handleRegister() async {
    if (!_registerFormKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final auth = context.read<AuthProvider>();
    final result = await auth.register(
      username: _registerUsernameController.text.trim(),
      email: _registerEmailController.text.trim(),
      password: _registerPasswordController.text,
      confirmPassword: _registerConfirmPasswordController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      setState(() {
        _successMessage = 'Registration successful! Please login.';
        _errorMessage = null;
      });
      _tabController.animateTo(0);
      _registerUsernameController.clear();
      _registerEmailController.clear();
      _registerPasswordController.clear();
      _registerConfirmPasswordController.clear();
    } else {
      setState(() => _errorMessage = result['error']?.toString() ?? 'Registration failed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: Stack(
        children: [
          // Animated background
          _buildAnimatedBackground(),
          // Main content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: _buildAuthCard(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedBackground() {
    final images = _posters.isNotEmpty 
        ? _posters 
        : List.generate(20, (index) => 'placeholder_$index');

    final screenWidth = MediaQuery.of(context).size.width;
    final int colsCount = screenWidth > 900 ? 7 : (screenWidth > 600 ? 5 : 3);
    
    final columnsData = List.generate(colsCount, (_) => <String>[]);
    for (int i = 0; i < images.length; i++) {
      columnsData[i % colsCount].add(images[i]);
    }

    return Stack(
      children: [
        Positioned.fill(
          child: Row(
            children: List.generate(colsCount, (index) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: _ScrollingColumn(
                    images: columnsData[index],
                    scrollUp: index % 2 == 0,
                  ),
                ),
              );
            }),
          ),
        ),
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.7),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.6),
                  AppColors.navy.withValues(alpha: 0.85),
                  Colors.black.withValues(alpha: 0.9),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAuthCard() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 280),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 64,
            offset: const Offset(0, 24),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Logo
            _buildLogo(),
            // Alert messages
            if (_errorMessage != null) _buildAlert(_errorMessage!, isError: true),
            if (_successMessage != null) _buildAlert(_successMessage!, isError: false),
            const SizedBox(height: 8),
            // Tab toggle
            _buildTabToggle(),
            const SizedBox(height: 24),
            // Tab content
            _buildTabContent(),
          ],
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: CachedNetworkImage(
        imageUrl: '${AppConfig.websiteUrl}/logo_biru.png',
        width: 160,
        height: 93,
        fit: BoxFit.contain,
        placeholder: (context, url) => const SizedBox(
          width: 160,
          height: 93,
          child: Center(child: CircularProgressIndicator()),
        ),
        errorWidget: (context, url, error) => const Icon(Icons.error),
      ),
    );
  }

  Widget _buildAlert(String message, {required bool isError}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isError ? AppColors.errorBg : AppColors.successBg,
        border: Border.all(
          color: isError ? AppColors.errorBorder : AppColors.successBorder,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            color: isError ? AppColors.error : AppColors.success,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: isError ? AppColors.error : AppColors.success,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabToggle() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.bgTert,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          _buildTabButton(0, 'Login'),
          _buildTabButton(1, 'Register'),
        ],
      ),
    );
  }

  Widget _buildTabButton(int index, String label) {
    final isActive = _tabController.index == index;
    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              setState(() {
                _tabController.animateTo(index);
                _errorMessage = null;
                _successMessage = null;
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive ? AppColors.navy : AppColors.textMut,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent() {
    return AnimatedBuilder(
      animation: _tabController,
      builder: (context, _) {
        if (_tabController.index == 0) {
          return _buildLoginForm();
        }
        return _buildRegisterForm();
      },
    );
  }

  Widget _buildLoginForm() {
    return Form(
      key: _loginFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildInputField(
            label: 'Username',
            controller: _loginUsernameController,
            hint: 'Enter username...',
            prefixIcon: Icons.person_outline,
            validator: (v) => v?.isEmpty == true ? 'Username is required' : null,
          ),
          const SizedBox(height: 16),
          _buildInputField(
            label: 'Password',
            controller: _loginPasswordController,
            hint: 'Enter password...',
            prefixIcon: Icons.lock_outline,
            isPassword: true,
            isPasswordVisible: _loginPasswordVisible,
            onTogglePassword: () => setState(() => _loginPasswordVisible = !_loginPasswordVisible),
            validator: (v) => v?.isEmpty == true ? 'Password is required' : null,
          ),
          const SizedBox(height: 24),
          _buildSubmitButton(
            label: _isLoading ? 'Logging in...' : 'Login',
            onPressed: _isLoading ? null : _handleLogin,
          ),
          const SizedBox(height: 16),
          Row(
            children: const [
              Expanded(child: Divider(color: Color(0xFFE2E8F0))),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'atau',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppColors.textMut,
                  ),
                ),
              ),
              Expanded(child: Divider(color: Color(0xFFE2E8F0))),
            ],
          ),
          const SizedBox(height: 16),
          _buildGoogleSignInButton(),
          const SizedBox(height: 16),
          Center(
            child: GestureDetector(
              onTap: () => setState(() {
                _tabController.animateTo(1);
                _errorMessage = null;
              }),
              child: RichText(
                text: const TextSpan(
                  text: "Don't have an account? ",
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: AppColors.textSec,
                  ),
                  children: [
                    TextSpan(
                      text: 'Register here',
                      style: TextStyle(
                        color: AppColors.accentDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterForm() {
    return Form(
      key: _registerFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildInputField(
            label: 'Full Name / Username',
            controller: _registerUsernameController,
            hint: 'Enter your name or username...',
            prefixIcon: Icons.person_outline,
            validator: (v) => v?.isEmpty == true ? 'Username is required' : null,
          ),
          const SizedBox(height: 16),
          _buildInputField(
            label: 'Email',
            controller: _registerEmailController,
            hint: 'Enter email address...',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              if (v?.isEmpty == true) return 'Email is required';
              if (!v!.contains('@')) return 'Enter a valid email';
              return null;
            },
          ),
          const SizedBox(height: 16),
          _buildInputField(
            label: 'Password',
            controller: _registerPasswordController,
            hint: 'Min. 8 characters',
            prefixIcon: Icons.lock_outline,
            isPassword: true,
            isPasswordVisible: _registerPasswordVisible,
            onTogglePassword: () => setState(() => _registerPasswordVisible = !_registerPasswordVisible),
            validator: (v) {
              if (v?.isEmpty == true) return 'Password is required';
              if (v!.length < 8) return 'Password must be at least 8 characters';
              return null;
            },
          ),
          const SizedBox(height: 16),
          _buildInputField(
            label: 'Confirm Password',
            controller: _registerConfirmPasswordController,
            hint: 'Repeat password...',
            prefixIcon: Icons.lock_outline,
            isPassword: true,
            isPasswordVisible: _registerConfirmVisible,
            onTogglePassword: () => setState(() => _registerConfirmVisible = !_registerConfirmVisible),
            validator: (v) {
              if (v != _registerPasswordController.text) return 'Passwords do not match';
              return null;
            },
          ),
          const SizedBox(height: 24),
          _buildSubmitButton(
            label: _isLoading ? 'Registering...' : 'Register',
            onPressed: _isLoading ? null : _handleRegister,
          ),
          const SizedBox(height: 16),
          Center(
            child: GestureDetector(
              onTap: () => setState(() {
                _tabController.animateTo(0);
                _errorMessage = null;
              }),
              child: RichText(
                text: const TextSpan(
                  text: 'Already have an account? ',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: AppColors.textSec,
                  ),
                  children: [
                    TextSpan(
                      text: 'Login here',
                      style: TextStyle(
                        color: AppColors.accentDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required String hint,
    required IconData prefixIcon,
    bool isPassword = false,
    bool isPasswordVisible = false,
    VoidCallback? onTogglePassword,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF374151),
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: isPassword && !isPasswordVisible,
          keyboardType: keyboardType,
          validator: validator,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            color: AppColors.textPri,
          ),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(prefixIcon, size: 18, color: AppColors.textMut),
            suffixIcon: isPassword
                ? IconButton(
                    icon: Icon(
                      isPasswordVisible ? Icons.visibility_off : Icons.visibility,
                      size: 18,
                      color: AppColors.textMut,
                    ),
                    onPressed: onTogglePassword,
                  )
                : null,
          ),
        ),
      ],
    );
  }

  Widget _buildSubmitButton({required String label, VoidCallback? onPressed}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          elevation: 4,
          shadowColor: AppColors.navy.withValues(alpha: 0.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  Widget _buildGoogleSignInButton() {
    return OutlinedButton(
      onPressed: _isLoading ? null : _handleGoogleSignIn,
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFCBD5E1)),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SvgPicture.asset(
            'assets/icons/google.svg',
            width: 18,
            height: 18,
          ),
          const SizedBox(width: 12),
          const Text(
            'Masuk dengan Google',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E293B),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final auth = context.read<AuthProvider>();
    final result = await auth.signInWithGoogle();

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      final user = auth.user;
      if (user?.isAdmin == true) {
        context.go('/profile');
      } else {
        context.go('/home');
      }
    } else {
      final err = result['error']?.toString() ?? 'Google Sign-In failed.';
      if (!err.contains('cancelled') && !err.contains('canceled')) {
        setState(() => _errorMessage = err);
      } else {
        Fluttertoast.showToast(msg: 'Google Sign-In cancelled');
      }
    }
  }
}

class _ScrollingColumn extends StatefulWidget {
  final List<String> images;
  final bool scrollUp;

  const _ScrollingColumn({required this.images, required this.scrollUp});

  @override
  State<_ScrollingColumn> createState() => _ScrollingColumnState();
}

class _ScrollingColumnState extends State<_ScrollingColumn> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startScrolling();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _startScrolling() async {
    if (!mounted || !_scrollController.hasClients) return;
    
    final maxScroll = _scrollController.position.maxScrollExtent;
    final minScroll = _scrollController.position.minScrollExtent;
    
    final duration = Duration(seconds: widget.images.length * 8);
    
    if (widget.scrollUp) {
      _scrollController.jumpTo(minScroll);
      await _scrollController.animateTo(
        maxScroll,
        duration: duration,
        curve: Curves.linear,
      );
    } else {
      _scrollController.jumpTo(maxScroll);
      await _scrollController.animateTo(
        minScroll,
        duration: duration,
        curve: Curves.linear,
      );
    }
    
    if (mounted) {
      _startScrolling();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) return const SizedBox.shrink();

    final repeatedImages = [...widget.images, ...widget.images, ...widget.images, ...widget.images];

    return SizedBox(
      width: double.infinity,
      child: ListView.builder(
        controller: _scrollController,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: repeatedImages.length,
        itemBuilder: (context, index) {
          final img = repeatedImages[index];
          if (img.startsWith('placeholder_')) {
            final colorIndex = index % 5;
            final gradients = [
              [const Color(0xFF1E3A8A), const Color(0xFF3B82F6)],
              [const Color(0xFF312E81), const Color(0xFF4F46E5)],
              [const Color(0xFF581C87), const Color(0xFF7C3AED)],
              [const Color(0xFF0369A1), const Color(0xFF0EA5E9)],
              [const Color(0xFF0F766E), const Color(0xFF0D9488)],
            ];
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: AspectRatio(
                  aspectRatio: 0.7,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: gradients[colorIndex],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: const Icon(
                      Icons.emoji_events_outlined,
                      color: Colors.white24,
                      size: 32,
                    ),
                  ),
                ),
              ),
            );
          }

          final imageUrl = img.startsWith('http://') || img.startsWith('https://')
              ? img
              : '${AppConfig.postersUrl}/$img';
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AspectRatio(
                aspectRatio: 0.7,
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.cover,
                  errorWidget: (context, url, error) => Container(
                    color: Colors.white12,
                    child: const Icon(Icons.broken_image, color: Colors.white30),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
