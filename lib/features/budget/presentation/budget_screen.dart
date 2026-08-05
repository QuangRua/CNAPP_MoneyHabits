import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/repository_providers.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/utils/money_input_formatter.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/budget_model.dart';
import '../../../models/category_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/providers/app_data_providers.dart';

class BudgetScreen extends ConsumerWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgetsAsync = ref.watch(budgetsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(budgetsProvider);
            ref.invalidate(categoriesProvider);
          },
          child: budgetsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => _MessageList('Lỗi: $error'),
            data: (budgets) => categoriesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _MessageList('Lỗi: $error'),
              data: (categories) {
                final expenseCategories = categories
                    .where((item) => item.type.name == 'expense')
                    .toList();
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 120),
                  children: [
                    _Header(
                      onMembers: () => _showMembers(context, ref),
                      onAdd: () => _showBudgetDialog(
                        context,
                        ref,
                        expenseCategories,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (budgets.isEmpty)
                      _EmptyBudget(
                        onAdd: () => _showBudgetDialog(
                          context,
                          ref,
                          expenseCategories,
                        ),
                      )
                    else ...[
                      _BudgetSummary(budgets: budgets),
                      const SizedBox(height: 14),
                      ...budgets.map(
                        (item) => _BudgetCard(
                          item: item,
                          onEdit: () => _showBudgetDialog(
                            context,
                            ref,
                            expenseCategories,
                            existing: item.budget,
                          ),
                          onDelete: () =>
                              _confirmDelete(context, ref, item.budget),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showBudgetDialog(
    BuildContext context,
    WidgetRef ref,
    List<CategoryModel> categories, {
    BudgetModel? existing,
  }) async {
    if (categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hãy tạo ít nhất một danh mục chi tiêu trước.'),
        ),
      );
      return;
    }

    var categoryId = existing?.categoryId ?? categories.first.id;
    final amountController = TextEditingController(
      text: existing == null ? '' : formatVietnameseMoneyInput(existing.amount),
    );
    final now = DateTime.now();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(existing == null ? 'Tạo ngân sách' : 'Sửa ngân sách'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: categoryId,
              decoration: const InputDecoration(labelText: 'Danh mục chi tiêu'),
              items: categories
                  .map(
                    (category) => DropdownMenuItem(
                      value: category.id,
                      child: Text(category.name),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) categoryId = value;
              },
            ),
            const SizedBox(height: 14),
            TextField(
              controller: amountController,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [VietnameseMoneyInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Hạn mức',
                suffixText: '₫',
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_month_rounded),
              title: const Text('Áp dụng cho'),
              subtitle: Text(
                'Tháng ${existing?.month ?? now.month}/${existing?.year ?? now.year}',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () async {
              final amount = parseVietnameseMoney(amountController.text);
              final user = ref.read(authStateProvider).valueOrNull;
              if (user == null || amount <= 0) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('Hạn mức phải lớn hơn 0.')),
                );
                return;
              }

              final model = BudgetModel(
                id: existing?.id ?? const Uuid().v4(),
                userId: user.id,
                categoryId: categoryId,
                amount: amount,
                month: existing?.month ?? now.month,
                year: existing?.year ?? now.year,
                createdAt: existing?.createdAt,
              );
              try {
                final repository = ref.read(budgetRepositoryProvider);
                existing == null
                    ? await repository.create(model)
                    : await repository.update(model);
                ref.invalidate(budgetsProvider);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              } catch (error) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text('$error')),
                  );
                }
              }
            },
            child: Text(existing == null ? 'Tạo' : 'Lưu'),
          ),
        ],
      ),
    );
    // showDialog hoàn tất trước khi animation đóng route kết thúc. Chờ route
    // được tháo hẳn rồi mới hủy controller để TextField/IME không giữ dependency.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    amountController.dispose();
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    BudgetModel budget,
  ) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Xóa ngân sách?'),
            content: const Text(
              'Các giao dịch vẫn được giữ lại, chỉ hạn mức theo dõi bị xóa.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Xóa'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    await ref.read(budgetRepositoryProvider).delete(budget.id);
    ref.invalidate(budgetsProvider);
  }

  void _showMembers(BuildContext context, WidgetRef ref) {
    final user = ref.read(authStateProvider).valueOrNull;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Người quản lý ngân sách',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  child: Text(
                    user?.fullName.isNotEmpty == true
                        ? user!.fullName[0].toUpperCase()
                        : 'B',
                  ),
                ),
                title: Text(user?.fullName ?? 'Bạn'),
                subtitle: const Text('Chủ sở hữu'),
                trailing: const Icon(Icons.verified_rounded,
                    color: Color(0xFF6EADE5)),
              ),
              const SizedBox(height: 8),
              const Text(
                'Dữ liệu hiện được lưu riêng trên thiết bị này.',
                style: TextStyle(color: Colors.white54),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onMembers, required this.onAdd});

  final VoidCallback onMembers;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quản lý ngân sách',
                  style: TextStyle(fontSize: 29, fontWeight: FontWeight.w900),
                ),
                SizedBox(height: 7),
                Text(
                  'Tạo và theo dõi nhiều ngân sách',
                  style: TextStyle(color: Colors.white54, fontSize: 16),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Người quản lý',
            onPressed: onMembers,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            color: const Color(0xFF6EADE5),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFF1A2735),
              fixedSize: const Size(52, 52),
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            tooltip: 'Tạo ngân sách',
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded, size: 32),
            color: Colors.white,
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFF6EADE5),
              fixedSize: const Size(58, 58),
            ),
          ),
        ],
      );
}

class _EmptyBudget extends StatelessWidget {
  const _EmptyBudget({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onAdd,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          height: 310,
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF1D1D21),
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.account_balance_wallet_outlined,
                  size: 68, color: Colors.white30),
              SizedBox(height: 20),
              Text(
                'Chưa có ngân sách',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 16),
              Text(
                'Tạo ngân sách để theo dõi chi tiêu',
                style: TextStyle(color: Colors.white38, fontSize: 16),
              ),
            ],
          ),
        ),
      );
}

class _BudgetSummary extends StatelessWidget {
  const _BudgetSummary({required this.budgets});

  final List<BudgetWithSpent> budgets;

  @override
  Widget build(BuildContext context) {
    final limit =
        budgets.fold<double>(0, (sum, item) => sum + item.budget.amount);
    final spent = budgets.fold<double>(0, (sum, item) => sum + item.spent);
    final progress = limit == 0 ? 0.0 : (spent / limit).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1D1D21),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Tổng ngân sách tháng',
              style: TextStyle(color: Colors.white60)),
          const SizedBox(height: 5),
          Text(
            '${FormatUtils.formatCurrency(spent)} / ${FormatUtils.formatCurrency(limit)}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: .07),
              valueColor: AlwaysStoppedAnimation(
                progress >= 1
                    ? const Color(0xFFFF6B72)
                    : const Color(0xFF6EADE5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final BudgetWithSpent item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = parseColor(item.categoryColor ?? '#6EADE5');
    final overBudget = item.remaining < 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1D1D21),
        borderRadius: BorderRadius.circular(22),
        border: overBudget
            ? Border.all(color: const Color(0xFFFF6B72).withValues(alpha: .55))
            : null,
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: .16),
                child: Icon(Icons.account_balance_wallet_rounded, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.categoryName ?? 'Danh mục',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Còn lại ${FormatUtils.formatCurrency(item.remaining)}',
                      style: TextStyle(
                        color: overBudget
                            ? const Color(0xFFFF6B72)
                            : const Color(0xFF79D58B),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Sửa hạn mức')),
                  PopupMenuItem(value: 'delete', child: Text('Xóa')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 15),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: item.progress,
              minHeight: 9,
              backgroundColor: Colors.white.withValues(alpha: .07),
              valueColor: AlwaysStoppedAnimation(
                  overBudget ? const Color(0xFFFF6B72) : color),
            ),
          ),
          const SizedBox(height: 9),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Đã chi ${FormatUtils.formatCurrency(item.spent)}',
                  style: const TextStyle(color: Colors.white54)),
              Text(FormatUtils.formatCurrency(item.budget.amount),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: 500, child: Center(child: Text(message))),
        ],
      );
}
