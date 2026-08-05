import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/app_constants.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/services/location_service.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../models/wallet_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/providers/app_data_providers.dart';
import 'camera_capture_screen.dart';

class QuickTransactionScreen extends ConsumerStatefulWidget {
  const QuickTransactionScreen({
    super.key,
    this.initialPhotoPath,
    this.initialDate,
    this.stepIndex = 1,
    this.maxSteps = 3,
  });

  final String? initialPhotoPath;
  final DateTime? initialDate;
  final int stepIndex;
  final int maxSteps;

  @override
  ConsumerState<QuickTransactionScreen> createState() =>
      _QuickTransactionScreenState();
}

class _QuickTransactionScreenState
    extends ConsumerState<QuickTransactionScreen> {
  String _entry = '0';
  double? _storedValue;
  String? _operator;
  String? _calculationExpression;
  String? _photoPath;
  String? _categoryId;
  String? _walletId;
  String _note = '';
  final _noteController = TextEditingController();
  final _noteFocusNode = FocusNode();
  final _scrollController = ScrollController();
  late DateTime _date;
  TransactionType _type = TransactionType.expense;
  bool _saving = false;
  bool _showCalculator = false;
  late final Future<TransactionLocation?> _locationFuture;

  @override
  void initState() {
    super.initState();
    _photoPath = widget.initialPhotoPath;
    _date = widget.initialDate ?? DateTime.now();
    _locationFuture = ref.read(locationServiceProvider).currentLocation();
  }

  @override
  void dispose() {
    _noteController.dispose();
    _noteFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  double get _amount => double.tryParse(_entry) ?? 0;

  void _pressDigit(String value) {
    setState(() {
      if (_entry == '0') {
        _entry = value == '000' ? '0' : value;
      } else if (_entry.length < 13) {
        _entry += value;
      }
    });
  }

  void _pressDecimal() {
    setState(() {
      if (!_entry.contains('.') && _entry.length < 13) _entry += '.';
    });
  }

  void _pressOperator(String value) {
    if (_storedValue != null && _operator != null && !_evaluate()) return;
    setState(() {
      _storedValue = _amount;
      _operator = value;
      _entry = '0';
    });
  }

  bool _evaluate() {
    final left = _storedValue;
    final operator = _operator;
    if (left == null || operator == null) return true;
    try {
      final result = ref.read(calculatorServiceProvider).evaluate(
            left: left,
            operator: operator,
            right: _amount,
          );
      setState(() {
        _entry = _formatEntry(result.value.abs());
        _calculationExpression = result.expression;
        _storedValue = null;
        _operator = null;
      });
      return true;
    } on FormatException catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
      return false;
    }
  }

  String _formatEntry(double value) => value == value.roundToDouble()
      ? value.round().toString()
      : value.toString().replaceFirst(RegExp(r'0+$'), '');

  void _backspace() {
    setState(() {
      _entry =
          _entry.length <= 1 ? '0' : _entry.substring(0, _entry.length - 1);
    });
  }

  Future<void> _retake() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => CameraCaptureScreen(
          showSkip: true,
          currentStep: widget.stepIndex,
          maxSteps: widget.maxSteps,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _photoPath = result == CameraCaptureScreen.skipResult ? null : result;
    });
  }

  void _editNote() {
    setState(() => _showCalculator = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _noteFocusNode.requestFocus();
    });
  }

  void _openCalculator() {
    _noteFocusNode.unfocus();
    setState(() => _showCalculator = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _closeCalculator() {
    if (_operator != null && !_evaluate()) return;
    setState(() => _showCalculator = false);
  }

  void _shareDraft() {
    final sign = _type == TransactionType.expense ? '-' : '+';
    Share.share(
      '$sign${FormatUtils.formatCurrency(_amount)}'
      '${_note.isEmpty ? '' : ' • $_note'}',
    );
  }

  Future<void> _save(
      List<CategoryModel> categories, List<WalletModel> wallets) async {
    if (_operator != null && !_evaluate()) return;
    if (_amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập số tiền.')),
      );
      return;
    }
    final filtered = categories.where((item) => item.type == _type).toList();
    final categoryId = _categoryId ?? filtered.firstOrNull?.id;
    final walletId = _walletId ??
        wallets.where((item) => item.isDefault).firstOrNull?.id ??
        wallets.firstOrNull?.id;
    final user = ref.read(authStateProvider).valueOrNull;
    if (categoryId == null || walletId == null || user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cần có danh mục và tài khoản trước.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final created = await ref.read(quickTransactionServiceProvider).create(
            transaction: TransactionModel(
              id: const Uuid().v4(),
              userId: user.id,
              walletId: walletId,
              categoryId: categoryId,
              amount: _amount,
              type: _type,
              date: _date,
              note: _note.trim().isEmpty ? null : _note.trim(),
              calculationExpression: _calculationExpression,
            ),
            sourcePhotoPath: _photoPath,
          );
      final repository = ref.read(transactionRepositoryProvider);
      unawaited(
        _locationFuture.then((location) async {
          if (location == null) return;
          await repository.updateLocation(
            transactionId: created.id,
            latitude: location.latitude,
            longitude: location.longitude,
          );
        }),
      );
      if (_type == TransactionType.expense) {
        unawaited(
          ref
              .read(budgetRepositoryProvider)
              .checkBudgetAlertForCategory(
                userId: user.id,
                categoryId: categoryId,
              )
              .catchError((_) {}),
        );
      }
      ref.invalidate(transactionsProvider);
      ref.invalidate(filteredTransactionsProvider);
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(reportDataProvider);
      ref.invalidate(walletsProvider);
      ref.invalidate(categoryBreakdownProvider);
      ref.invalidate(budgetsProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Không thể lưu: $error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final walletsAsync = ref.watch(walletsProvider);
    return Scaffold(
      backgroundColor: const Color(0xFF101011),
      body: SafeArea(
        child: categoriesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(child: Text('Lỗi: $error')),
          data: (categories) => walletsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(child: Text('Lỗi: $error')),
            data: (wallets) => _buildContent(categories, wallets),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
      List<CategoryModel> categories, List<WalletModel> wallets) {
    final filteredCategories =
        categories.where((item) => item.type == _type).toList();
    if (filteredCategories.isNotEmpty &&
        !filteredCategories.any((item) => item.id == _categoryId)) {
      _categoryId = filteredCategories.first.id;
    }
    if (wallets.isNotEmpty && !wallets.any((item) => item.id == _walletId)) {
      _walletId = wallets.where((item) => item.isDefault).firstOrNull?.id ??
          wallets.first.id;
    }
    final category =
        filteredCategories.where((item) => item.id == _categoryId).firstOrNull;
    final wallet = wallets.where((item) => item.id == _walletId).firstOrNull;

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        Row(
          children: [
            OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Hủy')),
            const Spacer(),
            _StepBadge(label: '${widget.stepIndex}/${widget.maxSteps}'),
          ],
        ),
        const SizedBox(height: 16),
        _PhotoAmountCard(
          photoPath: _photoPath,
          amount: _amount,
          type: _type,
          compact: _showCalculator,
          noteController: _noteController,
          noteFocusNode: _noteFocusNode,
          onNoteChanged: (value) => _note = value,
          onAmountTap: _openCalculator,
          onNote: _editNote,
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _ChoiceMenu<CategoryModel>(
              value: category,
              items: filteredCategories,
              label: (item) => item.name,
              icon: (item) => iconFromName(item.icon),
              onSelected: (item) => setState(() => _categoryId = item.id),
            ),
            const SizedBox(width: 10),
            _ChoiceMenu<WalletModel>(
              value: wallet,
              items: wallets,
              label: (item) => item.name,
              icon: (_) => Icons.account_balance_wallet_rounded,
              onSelected: (item) => setState(() => _walletId = item.id),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Center(
          child: SegmentedButton<TransactionType>(
            segments: const [
              ButtonSegment(
                  value: TransactionType.expense,
                  icon: Icon(Icons.north_east_rounded),
                  tooltip: 'Chi tiêu'),
              ButtonSegment(
                  value: TransactionType.income,
                  icon: Icon(Icons.south_west_rounded),
                  tooltip: 'Thu nhập'),
            ],
            selected: {_type},
            showSelectedIcon: false,
            onSelectionChanged: (value) => setState(() {
              _type = value.first;
              _categoryId = null;
            }),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: ActionChip(
            avatar: const Icon(Icons.calendar_month_rounded),
            label: Text(DateUtils.isSameDay(_date, DateTime.now())
                ? 'Hôm nay'
                : FormatUtils.formatDate(_date)),
            onPressed: () async {
              final value = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (value != null) setState(() => _date = value);
            },
          ),
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _showCalculator
              ? _CalculatorPad(
                  key: const ValueKey('calculator'),
                  onDigit: _pressDigit,
                  onOperator: _pressOperator,
                  onClear: () => setState(() {
                    _entry = '0';
                    _storedValue = null;
                    _operator = null;
                    _calculationExpression = null;
                  }),
                  onBackspace: _backspace,
                  onDecimal: _pressDecimal,
                  onConfirm: _closeCalculator,
                  saving: _saving,
                )
              : _ReviewActions(
                  key: const ValueKey('review_actions'),
                  saving: _saving,
                  onRetake: _retake,
                  onSave: () => _save(categories, wallets),
                  onShare: _shareDraft,
                ),
        ),
      ],
    );
  }
}

class _StepBadge extends StatelessWidget {
  const _StepBadge({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        decoration: BoxDecoration(
            color: const Color(0xFF202834),
            borderRadius: BorderRadius.circular(22)),
        child: Row(children: [
          const Icon(Icons.edit_square, size: 17, color: Color(0xFF6EADE5)),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                  color: Color(0xFF6EADE5), fontWeight: FontWeight.w800)),
        ]),
      );
}

class _PhotoAmountCard extends StatelessWidget {
  const _PhotoAmountCard(
      {required this.photoPath,
      required this.amount,
      required this.type,
      required this.compact,
      required this.noteController,
      required this.noteFocusNode,
      required this.onNoteChanged,
      required this.onAmountTap,
      required this.onNote});
  final String? photoPath;
  final double amount;
  final TransactionType type;
  final bool compact;
  final TextEditingController noteController;
  final FocusNode noteFocusNode;
  final ValueChanged<String> onNoteChanged;
  final VoidCallback onAmountTap;
  final VoidCallback onNote;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: compact ? 300 : 330,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: const LinearGradient(
              colors: [Color(0xFF27182E), Color(0xFF17171B)]),
        ),
        child: Stack(fit: StackFit.expand, children: [
          if (photoPath != null)
            Image.file(File(photoPath!),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withValues(alpha: .72)
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.all(18),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF4C2635).withValues(alpha: .78),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: .16)),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                InkWell(
                  onTap: onAmountTap,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
                    child: Text(
                      '${type == TransactionType.expense ? '−' : '+'} ${FormatUtils.formatCurrency(amount)}',
                      style: TextStyle(
                        color: type == TransactionType.expense
                            ? const Color(0xFFFF6B72)
                            : const Color(0xFF79D58B),
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                      border: Border.all(color: Colors.white24),
                      borderRadius: BorderRadius.circular(18)),
                  child: TextField(
                    controller: noteController,
                    focusNode: noteFocusNode,
                    onTap: onNote,
                    onChanged: onNoteChanged,
                    textCapitalization: TextCapitalization.sentences,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      prefixIcon: Icon(Icons.edit_outlined, size: 18),
                      hintText: 'Thêm chi tiết',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      );
}

class _ChoiceMenu<T> extends StatelessWidget {
  const _ChoiceMenu(
      {required this.value,
      required this.items,
      required this.label,
      required this.icon,
      required this.onSelected});
  final T? value;
  final List<T> items;
  final String Function(T) label;
  final IconData Function(T) icon;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
        onSelected: onSelected,
        itemBuilder: (_) => items
            .map((item) => PopupMenuItem(value: item, child: Text(label(item))))
            .toList(),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF162B1D),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFF2C7040)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (value != null) Icon(icon(value as T), size: 18),
            const SizedBox(width: 7),
            Flexible(
                child: Text(value == null ? 'Chọn' : label(value as T),
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
            const Icon(Icons.keyboard_arrow_down_rounded),
          ]),
        ),
      );
}

class _CalculatorPad extends StatelessWidget {
  const _CalculatorPad(
      {super.key,
      required this.onDigit,
      required this.onOperator,
      required this.onClear,
      required this.onBackspace,
      required this.onDecimal,
      required this.onConfirm,
      required this.saving});
  final ValueChanged<String> onDigit;
  final ValueChanged<String> onOperator;
  final VoidCallback onClear;
  final VoidCallback onBackspace;
  final VoidCallback onDecimal;
  final VoidCallback onConfirm;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['C', '⌫', '000', '÷'],
      ['7', '8', '9', '×'],
      ['4', '5', '6', '−'],
      ['1', '2', '3', '+'],
      ['0', '.', '✓'],
    ];
    return Column(
      children: rows
          .map((row) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                    children: row.map((key) {
                  final isOperator = ['÷', '×', '−', '+'].contains(key);
                  return Expanded(
                    flex: row == rows.last && key == '0' ? 2 : 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: SizedBox(
                          height: 56,
                          child: FilledButton(
                            onPressed: saving
                                ? null
                                : () {
                                    if (key == 'C') return onClear();
                                    if (key == '⌫') return onBackspace();
                                    if (key == '✓') return onConfirm();
                                    if (key == '.') return onDecimal();
                                    if (isOperator) {
                                      return onOperator(key == '−' ? '-' : key);
                                    }
                                    onDigit(key);
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: isOperator || key == '✓'
                                  ? const Color(0xFF5A2C32)
                                  : const Color(0xFF1D1D21),
                              foregroundColor: isOperator || key == '✓'
                                  ? const Color(0xFFFF6B72)
                                  : Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            child: saving && key == '✓'
                                ? const CircularProgressIndicator()
                                : Text(key,
                                    style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700)),
                          )),
                    ),
                  );
                }).toList()),
              ))
          .toList(),
    );
  }
}

class _ReviewActions extends StatelessWidget {
  const _ReviewActions({
    super.key,
    required this.saving,
    required this.onRetake,
    required this.onSave,
    required this.onShare,
  });

  final bool saving;
  final VoidCallback onRetake;
  final VoidCallback onSave;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _RoundReviewAction(
              icon: Icons.cameraswitch_rounded,
              label: 'Chụp lại',
              onTap: onRetake,
            ),
            GestureDetector(
              onTap: saving ? null : onSave,
              child: Container(
                width: 92,
                height: 92,
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF25252A),
                  border: Border.all(color: Colors.white24, width: 5),
                ),
                child: Container(
                  decoration: const BoxDecoration(
                      color: Color(0xFF303036), shape: BoxShape.circle),
                  child: saving
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(),
                        )
                      : const Icon(Icons.check_rounded,
                          size: 46, color: Colors.white),
                ),
              ),
            ),
            _RoundReviewAction(
              icon: Icons.ios_share_rounded,
              label: 'Chia sẻ',
              onTap: onShare,
            ),
          ],
        ),
      );
}

class _RoundReviewAction extends StatelessWidget {
  const _RoundReviewAction(
      {required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF222228),
                border: Border.all(color: Colors.white24),
              ),
              child: Icon(icon, color: Colors.white70),
            ),
            const SizedBox(height: 6),
            Text(label,
                style: const TextStyle(color: Colors.white54, fontSize: 12)),
          ],
        ),
      );
}
