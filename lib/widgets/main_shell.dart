// lib/widgets/main_shell.dart
// Main shell with bottom navigation bar
// Replaces Navbar + mobile bottom navigation from Navbar.tsx

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/theme/app_colors.dart';
import '../providers/auth_provider.dart';
import '../models/user.dart';

class MainShell extends StatelessWidget {
  final Widget child;

  const MainShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final location = GoRouterState.of(context).uri.toString();

    final List<BottomNavigationBarItem> navItems = [
      const BottomNavigationBarItem(
        icon: Icon(Icons.home_outlined),
        activeIcon: Icon(Icons.home),
        label: 'Home',
      ),
    ];

    if (!auth.isLoggedIn) {
      navItems.add(const BottomNavigationBarItem(
        icon: Icon(Icons.login_outlined),
        activeIcon: Icon(Icons.login),
        label: 'Login',
      ));
    } else if (auth.isAdmin) {
      // Admin navigation layout (Only Home, Debate AI, and Admin Dashboard)
      navItems.addAll([
        const BottomNavigationBarItem(
          icon: Icon(Icons.gavel_outlined),
          activeIcon: Icon(Icons.gavel),
          label: 'Debate AI',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.admin_panel_settings_outlined),
          activeIcon: Icon(Icons.admin_panel_settings),
          label: 'Admin',
        ),
      ]);
    } else {
      // Regular user navigation layout
      navItems.addAll([
        const BottomNavigationBarItem(
          icon: Icon(Icons.gavel_outlined),
          activeIcon: Icon(Icons.gavel),
          label: 'Debate AI',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.add_circle_outline),
          activeIcon: Icon(Icons.add_circle),
          label: 'Submit Lomba',
        ),
        BottomNavigationBarItem(
          icon: _buildProfileIcon(auth.user, isActive: false),
          activeIcon: _buildProfileIcon(auth.user, isActive: true),
          label: 'Profile',
        ),
      ]);
    }

    return Scaffold(
      body: child,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _locationToIndex(location, auth),
        onTap: (i) => _onNavTap(context, i, auth),
        selectedItemColor: AppColors.navy,
        unselectedItemColor: AppColors.textMut,
        backgroundColor: Colors.white,
        elevation: 8,
        type: BottomNavigationBarType.fixed,
        items: navItems,
      ),
    );
  }

  Widget _buildProfileIcon(PublicUser? user, {required bool isActive}) {
    final profilePicture = user?.profilePicture;
    final double radius = isActive ? 12 : 11;
    final double outerRadius = isActive ? 13.5 : 12.5;

    if (profilePicture != null && profilePicture.isNotEmpty) {
      return CircleAvatar(
        radius: outerRadius,
        backgroundColor: isActive ? AppColors.navy : Colors.grey[300],
        child: CircleAvatar(
          radius: radius,
          backgroundImage: CachedNetworkImageProvider(profilePicture),
        ),
      );
    }
    return Icon(isActive ? Icons.person : Icons.person_outline);
  }

  void _onNavTap(BuildContext context, int i, AuthProvider auth) {
    if (!auth.isLoggedIn) {
      switch (i) {
        case 0:
          context.go('/home');
          break;
        case 1:
          context.go('/auth');
          break;
      }
    } else if (auth.isAdmin) {
      switch (i) {
        case 0:
          context.go('/home');
          break;
        case 1:
          context.go('/chat-ai');
          break;
        case 2:
          context.go('/profile');
          break;
      }
    } else {
      switch (i) {
        case 0:
          context.go('/home');
          break;
        case 1:
          context.go('/chat-ai');
          break;
        case 2:
          context.go('/submit-competition');
          break;
        case 3:
          context.go('/profile');
          break;
      }
    }
  }

  int _locationToIndex(String location, AuthProvider auth) {
    if (!auth.isLoggedIn) {
      if (location.startsWith('/auth')) return 1;
      return 0;
    } else if (auth.isAdmin) {
      if (location.startsWith('/chat-ai')) return 1;
      if (location.startsWith('/profile')) return 2;
      return 0;
    } else {
      if (location.startsWith('/chat-ai')) return 1;
      if (location.startsWith('/submit-competition')) return 2;
      if (location.startsWith('/profile')) return 3;
      return 0;
    }
  }
}
