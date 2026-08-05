import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/config/app_constants.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format_utils.dart';
import '../../../models/transaction_model.dart';
import '../../../routes/route_names.dart';
import '../../dashboard/providers/app_data_providers.dart';

class TransactionPhotoViewer extends ConsumerStatefulWidget {
  const TransactionPhotoViewer({super.key, required this.item});

  final TransactionWithDetails item;

  @override
  ConsumerState<TransactionPhotoViewer> createState() =>
      _TransactionPhotoViewerState();
}

class _TransactionPhotoViewerState
    extends ConsumerState<TransactionPhotoViewer> {
  bool _deleting = false;

  TransactionModel get transaction => widget.item.transaction;

  void _invalidateData() {
    ref.invalidate(transactionsProvider);
    ref.invalidate(filteredTransactionsProvider);
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(walletsProvider);
    ref.invalidate(categoryBreakdownProvider);
    ref.invalidate(budgetsProvider);
  }

  Future<void> _edit() async {
    await context.push(RouteNames.addTransaction, extra: transaction);
    _invalidateData();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _share() async {
    final path = transaction.photoPath;
    final message =
        '${widget.item.categoryName ?? 'Giao dịch'}: ${FormatUtils.formatCurrency(transaction.amount)}';
    if (!kIsWeb &&
        path != null &&
        path.isNotEmpty &&
        await File(path).exists()) {
      await Share.shareXFiles([XFile(path)], text: message);
    } else {
      await Share.share(message);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xFF1D1D21),
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.delete_outline_rounded,
                  size: 42, color: Color(0xFFFF6B72)),
              const SizedBox(height: 12),
              const Text('Xóa giao dịch',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              const Text(
                'Bạn có chắc chắn muốn xóa giao dịch này? Hành động này không thể hoàn tác.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(sheetContext, false),
                      child: const Text('Hủy'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFF5D68)),
                      onPressed: () => Navigator.pop(sheetContext, true),
                      child: const Text('Xóa'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    await ref.read(transactionRepositoryProvider).delete(transaction);
    final path = transaction.photoPath;
    if (!kIsWeb && path != null && path.isNotEmpty) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
    _invalidateData();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final income = transaction.type == TransactionType.income;
    final accent = income ? const Color(0xFF79D58B) : const Color(0xFFFF6B72);
    final photoPath = transaction.photoPath;

    return Scaffold(
      backgroundColor: const Color(0xFF111113),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: photoPath == null || photoPath.isEmpty
                  ? _PhotoFallback(accent: accent)
                  : kIsWeb
                      ? Image.network(photoPath,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) =>
                              _PhotoFallback(accent: accent))
                      : Image.file(File(photoPath),
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) =>
                              _PhotoFallback(accent: accent)),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black54,
                      Colors.transparent,
                      Colors.black87
                    ],
                    stops: [0, .45, 1],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              top: 4,
              child: Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  ),
                  const Spacer(),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_horiz_rounded),
                    onSelected: (value) {
                      if (value == 'share') _share();
                      if (value == 'edit') _edit();
                      if (value == 'delete') _confirmDelete();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: 'share',
                          child: ListTile(
                            leading: Icon(Icons.ios_share_rounded),
                            title: Text('Chia sẻ giao dịch'),
                          )),
                      PopupMenuItem(
                          value: 'edit',
                          child: ListTile(
                            leading: Icon(Icons.edit_outlined),
                            title: Text('Sửa giao dịch'),
                          )),
                      PopupMenuDivider(),
                      PopupMenuItem(
                          value: 'delete',
                          child: ListTile(
                            leading: Icon(Icons.delete_outline,
                                color: Colors.redAccent),
                            title: Text('Xóa giao dịch',
                                style: TextStyle(color: Colors.redAccent)),
                          )),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 28,
              child: Column(
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      _InfoPill(
                          icon: Icons.category_rounded,
                          label: widget.item.categoryName ?? 'Khác'),
                      _InfoPill(
                          icon: Icons.account_balance_wallet_rounded,
                          label: widget.item.walletName ?? 'Ví'),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: .64),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '${income ? '+' : '-'} ${FormatUtils.formatCurrency(transaction.amount)}',
                          style: TextStyle(
                              color: accent,
                              fontSize: 34,
                              fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          transaction.note?.trim().isNotEmpty == true
                              ? transaction.note!
                              : FormatUtils.formatDateTime(transaction.date),
                          style: const TextStyle(color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_deleting)
              const Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.accentGreen.withValues(alpha: .88),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800)),
        ]),
      );
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: const Color(0xFF171719),
        child: Center(
          child: Icon(Icons.receipt_long_rounded,
              size: 92, color: accent.withValues(alpha: .35)),
        ),
      );
}
