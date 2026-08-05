import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/budget/presentation/budget_screen.dart';
import '../features/categories/presentation/categories_screen.dart';
import '../features/dashboard/presentation/home_shell.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/saving_goals/presentation/saving_goals_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../features/statistics/presentation/statistics_screen.dart';
import '../features/transactions/presentation/add_transaction_screen.dart';
import '../features/transactions/presentation/transactions_screen.dart';
import '../features/wallets/presentation/wallets_screen.dart';
import '../models/transaction_model.dart';
import 'route_names.dart';

/// Custom page transition với fade + slide
CustomTransitionPage<T> _buildPage<T>({
  required Widget child,
  required GoRouterState state,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final slide = Tween<Offset>(
        begin: const Offset(0.05, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      ));
      final fade = CurvedAnimation(
        parent: animation,
        curve: Curves.easeIn,
      );
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(position: slide, child: child),
      );
    },
  );
}

/// Cấu hình GoRouter
GoRouter createRouter() {
  return GoRouter(
    initialLocation: RouteNames.splash,
    routes: [
      GoRoute(
        path: RouteNames.splash,
        pageBuilder: (context, state) => _buildPage(
          child: const SplashScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.onboarding,
        pageBuilder: (context, state) => _buildPage(
          child: const OnboardingScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.login,
        pageBuilder: (context, state) => _buildPage(
          child: const LoginScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.register,
        pageBuilder: (context, state) => _buildPage(
          child: const RegisterScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.forgotPassword,
        pageBuilder: (context, state) => _buildPage(
          child: const ForgotPasswordScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.home,
        pageBuilder: (context, state) => _buildPage(
          child: const HomeShell(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.transactions,
        pageBuilder: (context, state) => _buildPage(
          child: const TransactionsScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.addTransaction,
        pageBuilder: (context, state) => _buildPage(
          child: AddTransactionScreen(
            transaction: state.extra as TransactionModel?,
          ),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.statistics,
        pageBuilder: (context, state) => _buildPage(
          child: const StatisticsScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.wallets,
        pageBuilder: (context, state) => _buildPage(
          child: const WalletsScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.categories,
        pageBuilder: (context, state) => _buildPage(
          child: const CategoriesScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.budget,
        pageBuilder: (context, state) => _buildPage(
          child: const BudgetScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.savingGoals,
        pageBuilder: (context, state) => _buildPage(
          child: const SavingGoalsScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.profile,
        pageBuilder: (context, state) => _buildPage(
          child: const ProfileScreen(),
          state: state,
        ),
      ),
      GoRoute(
        path: RouteNames.settings,
        pageBuilder: (context, state) => _buildPage(
          child: const SettingsScreen(),
          state: state,
        ),
      ),
    ],
  );
}
