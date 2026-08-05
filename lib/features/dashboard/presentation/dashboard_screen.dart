import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/format_utils.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/shimmer_widget.dart';
import '../../../routes/route_names.dart';
import '../providers/app_data_providers.dart';
import '../../auth/providers/auth_provider.dart';

/// Màn hình Dashboard chính
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  void _showBudgetAlerts(BuildContext context, WidgetRef ref) {
    final budgetsAsync = ref.read(budgetsProvider);

    budgetsAsync.when(
      loading: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đang tải thông báo...')),
        );
      },
      error: (e, _) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e')),
        );
      },
      data: (budgets) {
        final overBudget =
            budgets.where((b) => b.spent >= b.budget.amount).toList();

        showModalBottomSheet(
          context: context,
          showDragHandle: true,
          builder: (ctx) {
            if (overBudget.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_outline,
                        size: 48, color: Colors.green),
                    SizedBox(height: 16),
                    Text(
                      'Không có cảnh báo',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Tất cả danh mục đang trong hạn mức ngân sách.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            }

            return ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Text(
                  'Cảnh báo ngân sách (${overBudget.length})',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                ...overBudget.map((item) {
                  return ListTile(
                    leading: const Icon(Icons.warning_amber_rounded,
                        color: Colors.orange),
                    title: Text(item.categoryName ?? 'Danh mục'),
                    subtitle: Text(
                      '${FormatUtils.formatCurrency(item.spent)} / ${FormatUtils.formatCurrency(item.budget.amount)}',
                    ),
                    trailing: TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        context.push(RouteNames.budget);
                      },
                      child: const Text('Xem'),
                    ),
                  );
                }),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(dashboardSummaryProvider);
    final breakdownAsync = ref.watch(categoryBreakdownProvider);
    final transactionsAsync = ref.watch(transactionsProvider);
    final budgetsAsync = ref.watch(budgetsProvider);
    final user = ref.watch(authStateProvider).valueOrNull;

    final alertCount = budgetsAsync.maybeWhen(
      data: (budgets) =>
          budgets.where((b) => b.spent >= b.budget.amount).length,
      orElse: () => 0,
    );

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Xin chào,',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(user?.fullName ?? 'Bạn'),
          ],
        ),
        actions: [
          Badge(
            isLabelVisible: alertCount > 0,
            label: Text('$alertCount'),
            child: IconButton(
              icon: const Icon(Icons.notifications_outlined),
              onPressed: () => _showBudgetAlerts(context, ref),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(RouteNames.settings),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardSummaryProvider);
          ref.invalidate(categoryBreakdownProvider);
          ref.invalidate(transactionsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            summaryAsync.when(
              loading: () => const SizedBox(
                height: 120,
                child: ShimmerList(itemCount: 1),
              ),
              error: (e, _) => Text('Lỗi: $e'),
              data: (summary) => _BalanceCard(summary: summary),
            ),
            const SizedBox(height: 16),
            summaryAsync.when(
              loading: () => const SizedBox(height: 100),
              error: (_, __) => const SizedBox.shrink(),
              data: (summary) => SizedBox(
                height: 110,
                child: Row(
                  children: [
                    Expanded(
                      child: SummaryCard(
                        title: 'Thu nhập',
                        amount: FormatUtils.formatCurrency(summary.totalIncome),
                        icon: Icons.arrow_downward_rounded,
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SummaryCard(
                        title: 'Chi tiêu',
                        amount:
                            FormatUtils.formatCurrency(summary.totalExpense),
                        icon: Icons.arrow_upward_rounded,
                        color: Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Chi tiêu theo danh mục',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                TextButton(
                  onPressed: () => context.push(RouteNames.statistics),
                  child: const Text('Xem thêm'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 200,
              child: breakdownAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Lỗi: $e')),
                data: (data) {
                  if (data.isEmpty) {
                    return const Center(child: Text('Chưa có dữ liệu'));
                  }
                  return _CategoryPieChart(data: data);
                },
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Giao dịch gần đây',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                TextButton(
                  onPressed: () => context.push(RouteNames.transactions),
                  child: const Text('Tất cả'),
                ),
              ],
            ),
            transactionsAsync.when(
              loading: () => const ShimmerList(itemCount: 3),
              error: (e, _) => Text('Lỗi: $e'),
              data: (items) {
                if (items.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Chưa có giao dịch nào'),
                  );
                }
                return Column(
                  children: items.take(5).map((item) {
                    return _TransactionTile(item: item);
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Số dư ví',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              FormatUtils.formatCurrency(summary.walletBalance),
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Số dư tháng: ${FormatUtils.formatCurrency(summary.balance)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryPieChart extends StatelessWidget {
  const _CategoryPieChart({required this.data});

  final Map<String, double> data;

  static const _colors = [
    Color(0xFFE53935),
    Color(0xFF1E88E5),
    Color(0xFF8E24AA),
    Color(0xFFFB8C00),
    Color(0xFF43A047),
    Color(0xFF00897B),
  ];

  @override
  Widget build(BuildContext context) {
    final entries = data.entries.toList();
    final total = entries.fold<double>(0, (s, e) => s + e.value);

    return PieChart(
      PieChartData(
        sectionsSpace: 2,
        centerSpaceRadius: 40,
        sections: List.generate(entries.length, (i) {
          final entry = entries[i];
          return PieChartSectionData(
            value: entry.value,
            title: '${(entry.value / total * 100).toStringAsFixed(0)}%',
            color: _colors[i % _colors.length],
            radius: 60,
            titleStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          );
        }),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.item});

  final dynamic item;

  @override
  Widget build(BuildContext context) {
    final t = item.transaction;
    final isIncome = t.type.name == 'income';
    final color = parseColor(item.categoryColor ?? '#6750A4');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(iconFromName(item.categoryIcon ?? 'category'), color: color),
        ),
        title: Text(item.categoryName ?? 'Khác'),
        subtitle: Text(FormatUtils.formatDate(t.date)),
        trailing: Text(
          '${isIncome ? '+' : '-'}${FormatUtils.formatCurrency(t.amount)}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isIncome ? Colors.green : Colors.red,
          ),
        ),
      ),
    );
  }
}
