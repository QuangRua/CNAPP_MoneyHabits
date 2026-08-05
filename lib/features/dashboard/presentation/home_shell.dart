import 'dart:ui';
import 'package:flutter/material.dart';

import '../../statistics/presentation/statistics_screen.dart';
import '../../statistics/presentation/calendar_view.dart';
import '../../wallets/presentation/wallets_screen.dart';
import '../../budget/presentation/budget_screen.dart';
import '../../profile/presentation/profile_screen.dart';

/// Shell chính với Custom Floating Bottom Navigation
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  late final List<Widget> _screens = [
    const CalendarView(),
    const StatisticsScreen(showAppBar: false),
    const WalletsScreen(showAppBar: false),
    const BudgetScreen(),
    const ProfileScreen(showAppBar: false),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(
            index: _index,
            children: _screens,
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 32,
            child: _buildBottomNav(),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNav() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(40),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          height: 74,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF151517).withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(40),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.1),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _NavItem(
                  icon: Icons.home_filled,
                  isSelected: _index == 0,
                  onTap: () => setState(() => _index = 0)),
              _NavItem(
                  icon: Icons.pie_chart_rounded,
                  isSelected: _index == 1,
                  onTap: () => setState(() => _index = 1)),
              _NavItem(
                  icon: Icons.receipt_long_rounded,
                  isSelected: _index == 2,
                  onTap: () => setState(() => _index = 2)),
              _NavItem(
                  icon: Icons.credit_card_rounded,
                  isSelected: _index == 3,
                  onTap: () => setState(() => _index = 3)),
              _NavItem(
                  icon: Icons.person_rounded,
                  isSelected: _index == 4,
                  onTap: () => setState(() => _index = 4)),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem(
      {required this.icon, required this.isSelected, required this.onTap});

  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 62,
        height: 58,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF4A90E2).withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Icon(
          icon,
          color: isSelected ? const Color(0xFF4A90E2) : Colors.white,
          size: 28,
        ),
      ),
    );
  }
}
