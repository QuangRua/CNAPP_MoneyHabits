import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../routes/route_names.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/providers/app_data_providers.dart';
import '../../../core/utils/format_utils.dart';

/// Màn hình hồ sơ người dùng
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, this.showAppBar = true});

  final bool showAppBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;
    final summary = ref.watch(dashboardSummaryProvider);

    return Scaffold(
      appBar: showAppBar
          ? AppBar(title: const Text('Hồ sơ'))
          : AppBar(
              title: const Text('Hồ sơ'),
              automaticallyImplyLeading: false,
            ),
      body: user == null
          ? const Center(child: Text('Chưa đăng nhập'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: GestureDetector(
                    onTap: () async {
                      final picker = ImagePicker();
                      final image = await picker.pickImage(
                        source: ImageSource.gallery,
                      );
                      if (image != null) {
                        await ref
                            .read(authStateProvider.notifier)
                            .updateProfile(
                              user.copyWith(avatarPath: image.path),
                            );
                      }
                    },
                    child: Hero(
                      tag: 'profile_avatar',
                      child: CircleAvatar(
                        radius: 48,
                        backgroundImage: user.avatarPath != null
                            ? FileImage(File(user.avatarPath!))
                            : null,
                        child: user.avatarPath == null
                            ? Text(
                                user.fullName.isNotEmpty
                                    ? user.fullName[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(fontSize: 32),
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    user.fullName,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Center(
                  child: Text(
                    user.email,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                ),
                const SizedBox(height: 32),
                summary.maybeWhen(
                  data: (data) => GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.8,
                    children: [
                      _OverviewCard(
                          icon: Icons.south_west,
                          label: 'Tổng thu nhập',
                          value: FormatUtils.formatCurrency(data.totalIncome),
                          color: const Color(0xFF68D17A)),
                      _OverviewCard(
                          icon: Icons.north_east,
                          label: 'Tổng chi tiêu',
                          value: FormatUtils.formatCurrency(data.totalExpense),
                          color: const Color(0xFFFF6B72)),
                      _OverviewCard(
                          icon: Icons.account_balance_wallet_outlined,
                          label: 'Số dư ví',
                          value: FormatUtils.formatCurrency(data.walletBalance),
                          color: const Color(0xFF6EADE5)),
                      _OverviewCard(
                          icon: Icons.pie_chart_outline,
                          label: 'Số dư tháng',
                          value: FormatUtils.formatCurrency(data.balance),
                          color: const Color(0xFF68D17A)),
                    ],
                  ),
                  orElse: () => const SizedBox.shrink(),
                ),
                const SizedBox(height: 24),
                _MenuTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Ví tiền',
                  onTap: () => context.push(RouteNames.wallets),
                ),
                _MenuTile(
                  icon: Icons.category_outlined,
                  title: 'Danh mục',
                  onTap: () => context.push(RouteNames.categories),
                ),
                _MenuTile(
                  icon: Icons.pie_chart_outline,
                  title: 'Ngân sách',
                  onTap: () => context.push(RouteNames.budget),
                ),
                _MenuTile(
                  icon: Icons.savings_outlined,
                  title: 'Mục tiêu tiết kiệm',
                  onTap: () => context.push(RouteNames.savingGoals),
                ),
                _MenuTile(
                  icon: Icons.settings_outlined,
                  title: 'Cài đặt',
                  onTap: () => context.push(RouteNames.settings),
                ),
                const SizedBox(height: 100),
                OutlinedButton.icon(
                  onPressed: () async {
                    await ref.read(authStateProvider.notifier).logout();
                    if (context.mounted) context.go(RouteNames.login);
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Đăng xuất'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    foregroundColor: Colors.red,
                  ),
                ),
              ],
            ),
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard(
      {required this.icon,
      required this.label,
      required this.value,
      required this.color});
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(height: 6),
                Text(label,
                    style:
                        const TextStyle(color: Colors.white60, fontSize: 12)),
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(color: color, fontWeight: FontWeight.w800)),
              ]),
        ),
      );
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
