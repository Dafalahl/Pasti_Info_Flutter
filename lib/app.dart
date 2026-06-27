// lib/app.dart
// App routing configuration using go_router
// Replaces Next.js App Router with named routes and navigation guard

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'screens/auth/auth_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/competition/competition_detail_screen.dart';
import 'screens/chat_ai/chat_ai_screen.dart';
import 'screens/submit_competition/submit_competition_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'widgets/main_shell.dart';
import 'core/theme/app_theme.dart';

/// Root app widget
class PastiInfoApp extends StatefulWidget {
  const PastiInfoApp({super.key});

  @override
  State<PastiInfoApp> createState() => _PastiInfoAppState();
}

class _PastiInfoAppState extends State<PastiInfoApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    // Build router; auth redirect will be handled via refreshListenable
    _router = GoRouter(
      initialLocation: '/home',
      routes: [
        // Auth
        GoRoute(
          path: '/auth',
          builder: (ctx, state) => AuthScreen(
            initialTab: state.uri.queryParameters['tab'],
            errorMessage: state.uri.queryParameters['error'],
            successMessage: state.uri.queryParameters['success'],
          ),
        ),
        // Main shell with bottom nav
        ShellRoute(
          builder: (ctx, state, child) => MainShell(child: child),
          routes: [
            GoRoute(
              path: '/home',
              builder: (_, _) => const HomeScreen(),
            ),
            GoRoute(
              path: '/competition/:id',
              builder: (_, state) => CompetitionDetailScreen(
                competitionId: state.pathParameters['id'] ?? '0',
              ),
            ),
            GoRoute(
              path: '/chat-ai',
              builder: (_, state) => ChatAiScreen(
                competitionId: state.uri.queryParameters['id'],
              ),
            ),
            GoRoute(
              path: '/submit-competition',
              builder: (_, _) => const SubmitCompetitionScreen(),
            ),
            GoRoute(
              path: '/profile',
              builder: (_, _) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    );
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Pasti Info',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: _router,
    );
  }
}
