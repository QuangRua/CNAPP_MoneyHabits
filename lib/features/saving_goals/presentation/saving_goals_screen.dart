import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/repository_providers.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/utils/money_input_formatter.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../models/saving_goal_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/providers/app_data_providers.dart';

/// Màn hình mục tiêu tiết kiệm
class SavingGoalsScreen extends ConsumerWidget {
  const SavingGoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(savingGoalsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mục tiêu tiết kiệm'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showGoalDialog(context, ref),
          ),
        ],
      ),
      body: goalsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi: $e')),
        data: (goals) {
          if (goals.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.savings_outlined,
              title: 'Chưa có mục tiêu',
              subtitle: 'Tạo mục tiêu tiết kiệm để theo dõi tiến độ',
              action: FilledButton(
                onPressed: () => _showGoalDialog(context, ref),
                child: const Text('Thêm mục tiêu'),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: goals.length,
            itemBuilder: (context, index) {
              final goal = goals[index];
              final color = parseColor(goal.color);
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(iconFromName(goal.icon), color: color),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              goal.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          Text('${(goal.progress * 100).toStringAsFixed(0)}%'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ProgressBar(progress: goal.progress, color: color),
                      const SizedBox(height: 8),
                      Text(
                        '${FormatUtils.formatCurrency(goal.currentAmount)} / ${FormatUtils.formatCurrency(goal.targetAmount)}',
                      ),
                      if (goal.deadline != null)
                        Text(
                          'Hạn: ${FormatUtils.formatDate(goal.deadline!)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () => _addAmount(context, ref, goal),
                            child: const Text('Nạp thêm'),
                          ),
                          TextButton(
                            onPressed: () async {
                              await ref
                                  .read(savingGoalRepositoryProvider)
                                  .delete(goal.id);
                              ref.invalidate(savingGoalsProvider);
                            },
                            child: const Text('Xóa'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showGoalDialog(BuildContext context, WidgetRef ref) {
    final nameController = TextEditingController();
    final targetController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm mục tiêu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Tên mục tiêu'),
            ),
            TextField(
              controller: targetController,
              keyboardType: TextInputType.number,
              inputFormatters: [VietnameseMoneyInputFormatter()],
              decoration: const InputDecoration(labelText: 'Số tiền mục tiêu'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () async {
              final user = ref.read(authStateProvider).valueOrNull;
              if (user == null) return;

              await ref.read(savingGoalRepositoryProvider).create(
                    SavingGoalModel(
                      id: const Uuid().v4(),
                      userId: user.id,
                      name: nameController.text,
                      targetAmount: parseVietnameseMoney(targetController.text),
                      currentAmount: 0,
                    ),
                  );
              ref.invalidate(savingGoalsProvider);
              if (context.mounted) Navigator.pop(ctx);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  void _addAmount(
    BuildContext context,
    WidgetRef ref,
    SavingGoalModel goal,
  ) {
    final amountController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Nạp vào "${goal.name}"'),
        content: TextField(
          controller: amountController,
          keyboardType: TextInputType.number,
          inputFormatters: [VietnameseMoneyInputFormatter()],
          decoration: const InputDecoration(labelText: 'Số tiền'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () async {
              final amount = parseVietnameseMoney(amountController.text);
              await ref
                  .read(savingGoalRepositoryProvider)
                  .addAmount(goal.id, amount);
              ref.invalidate(savingGoalsProvider);
              if (context.mounted) Navigator.pop(ctx);
            },
            child: const Text('Nạp'),
          ),
        ],
      ),
    );
  }
}
