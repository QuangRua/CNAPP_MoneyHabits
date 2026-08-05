import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_constants.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../routes/route_names.dart';
import '../../dashboard/providers/app_data_providers.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key, this.showAppBar = true});
  final bool showAppBar;

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  TransactionType? _type;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(transactionsProvider);
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(reportDataProvider);
    ref.invalidate(categoryBreakdownProvider);
    ref.invalidate(budgetsProvider);
  }

  Future<void> _deleteReceiptFile(String? path) async {
    if (kIsWeb || path == null || path.isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Không chặn thao tác xóa giao dịch nếu tệp ảnh đã mất.
    }
  }

  @override
  Widget build(BuildContext context) {
    final transactions = ref.watch(transactionsProvider);
    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: const Text('Giao dịch')) : null,
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: widget.showAppBar ? 12 : 86),
        child: FloatingActionButton(
          onPressed: () async {
            await context.push(RouteNames.addTransaction);
            _refresh();
          },
          backgroundColor: AppTheme.accentBlue,
          foregroundColor: Colors.white,
          child: const Icon(Icons.add),
        ),
      ),
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Giao dịch',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const Text('Theo dõi mọi khoản thu và chi',
                  style: TextStyle(color: AppTheme.textSecondary)),
              const SizedBox(height: 16),
              TextField(
                controller: _searchController,
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Tìm ghi chú hoặc danh mục'),
              ),
              const SizedBox(height: 12),
              SegmentedButton<TransactionType?>(
                segments: const [
                  ButtonSegment(value: null, label: Text('Tất cả')),
                  ButtonSegment(
                      value: TransactionType.income,
                      label: Text('Thu'),
                      icon: Icon(Icons.south_west)),
                  ButtonSegment(
                      value: TransactionType.expense,
                      label: Text('Chi'),
                      icon: Icon(Icons.north_east)),
                ],
                selected: {_type},
                onSelectionChanged: (value) =>
                    setState(() => _type = value.first),
                showSelectedIcon: false,
              ),
            ]),
          ),
          Expanded(
            child: transactions.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(child: Text('Lỗi: $error')),
              data: (items) {
                final filtered = items.where((item) {
                  final transaction = item.transaction;
                  if (_type != null && transaction.type != _type) return false;
                  final haystack =
                      '${item.categoryName ?? ''} ${item.walletName ?? ''} ${transaction.note ?? ''}'
                          .toLowerCase();
                  return _query.isEmpty || haystack.contains(_query);
                }).toList();
                if (filtered.isEmpty) {
                  return const Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.receipt_long_outlined,
                        size: 64, color: AppTheme.textSecondary),
                    SizedBox(height: 12),
                    Text('Chưa có giao dịch',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    SizedBox(height: 6),
                    Text('Nhấn + để thêm khoản thu hoặc chi',
                        style: TextStyle(color: AppTheme.textSecondary)),
                  ]));
                }
                return RefreshIndicator(
                  onRefresh: () async => _refresh(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final transaction = item.transaction;
                      final income = transaction.type == TransactionType.income;
                      final color = income
                          ? const Color(0xFF68D17A)
                          : const Color(0xFFFF6B72);
                      return Dismissible(
                        key: ValueKey(transaction.id),
                        direction: DismissDirection.endToStart,
                        confirmDismiss: (_) async =>
                            await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Xóa giao dịch?'),
                                content: const Text(
                                    'Số dư ví sẽ được cập nhật lại.'),
                                actions: [
                                  TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('Hủy')),
                                  FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text('Xóa')),
                                ],
                              ),
                            ) ??
                            false,
                        onDismissed: (_) async {
                          await ref
                              .read(transactionRepositoryProvider)
                              .delete(transaction);
                          await _deleteReceiptFile(transaction.photoPath);
                          _refresh();
                        },
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 24),
                          decoration: BoxDecoration(
                              color: Colors.red.shade700,
                              borderRadius: BorderRadius.circular(20)),
                          child: const Icon(Icons.delete_outline,
                              color: Colors.white),
                        ),
                        child: Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            onTap: () async {
                              await context.push(RouteNames.addTransaction,
                                  extra: transaction);
                              _refresh();
                            },
                            leading: _TransactionThumbnail(
                              photoPath: transaction.photoPath,
                              color: color,
                              fallbackIcon:
                                  iconFromName(item.categoryIcon ?? 'category'),
                            ),
                            title: Text(item.categoryName ?? 'Khác',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: Text(
                                '${item.walletName ?? 'Ví'} • ${FormatUtils.formatDate(transaction.date)}'),
                            trailing: Text(
                              '${income ? '+' : '-'}${FormatUtils.formatCurrency(transaction.amount)}',
                              style: TextStyle(
                                  color: color, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class _TransactionThumbnail extends StatelessWidget {
  const _TransactionThumbnail({
    required this.photoPath,
    required this.color,
    required this.fallbackIcon,
  });

  final String? photoPath;
  final Color color;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final path = photoPath;
    final fallback = ColoredBox(
      color: color.withValues(alpha: .16),
      child: Center(child: Icon(fallbackIcon, color: color)),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox.square(
        dimension: 48,
        child: path == null || path.isEmpty
            ? fallback
            : kIsWeb
                ? Image.network(path,
                    fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback)
                : Image.file(File(path),
                    fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback),
      ),
    );
  }
}
