import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/app_constants.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/utils/money_input_formatter.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/transaction_model.dart';
import '../../../models/finance_item_model.dart';
import '../../../models/wallet_model.dart';
import '../../../routes/route_names.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/providers/app_data_providers.dart';
import '../../transactions/presentation/transaction_photo_viewer.dart';

class WalletsScreen extends ConsumerStatefulWidget {
  const WalletsScreen({super.key, this.showAppBar = true});

  final bool showAppBar;

  @override
  ConsumerState<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends ConsumerState<WalletsScreen> {
  int _section = 0;
  int _period = 0;
  DateTime _anchor = DateTime.now();
  bool _sortDescending = true;
  bool _hideBalance = false;

  DateTimeRange? get _range {
    if (_period == 2) return null;
    if (_period == 1) {
      return DateTimeRange(
        start: FormatUtils.startOfYear(_anchor),
        end: FormatUtils.endOfYear(_anchor),
      );
    }
    return DateTimeRange(
      start: FormatUtils.startOfMonth(_anchor),
      end: FormatUtils.endOfMonth(_anchor),
    );
  }

  String get _periodLabel => _period == 1
      ? 'năm ${_anchor.year}'
      : _period == 2
          ? 'Tất cả thời gian'
          : 'tháng ${_anchor.month} ${_anchor.year}';

  void _movePeriod(int direction) {
    if (_period == 2) return;
    setState(() {
      _anchor = _period == 1
          ? DateTime(_anchor.year + direction, 1, 1)
          : DateTime(_anchor.year, _anchor.month + direction, 1);
    });
  }

  void _refresh() {
    ref.invalidate(walletsProvider);
    ref.invalidate(walletTransfersProvider);
    ref.invalidate(transactionsProvider);
    ref.invalidate(dashboardSummaryProvider);
  }

  @override
  Widget build(BuildContext context) {
    final walletsAsync = ref.watch(walletsProvider);
    final transactionsAsync = ref.watch(transactionsProvider);
    final goalsAsync = ref.watch(savingGoalsProvider);
    final financeAsync = ref.watch(financeItemsProvider);

    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: const Text('Tài khoản')) : null,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: walletsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => _MessageList('Lỗi: $error'),
            data: (wallets) => transactionsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _MessageList('Lỗi: $error'),
              data: (allTransactions) {
                final transactions = _filterTransactions(allTransactions);
                final income = _total(transactions, TransactionType.income);
                final expense = _total(transactions, TransactionType.expense);
                final totalBalance = wallets.fold<double>(
                    0, (sum, wallet) => sum + wallet.balance);
                final sortedWallets = [...wallets]..sort((a, b) =>
                    _sortDescending
                        ? b.balance.compareTo(a.balance)
                        : a.balance.compareTo(b.balance));

                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    20,
                    widget.showAppBar ? 14 : 26,
                    20,
                    widget.showAppBar ? 40 : 120,
                  ),
                  children: [
                    _TopSection(
                      selected: _section,
                      onChanged: (value) => setState(() => _section = value),
                    ),
                    const SizedBox(height: 18),
                    if (_section != 0)
                      financeAsync.when(
                        loading: () => const SizedBox(
                          height: 420,
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (error, _) => _MessageList('Lỗi: $error'),
                        data: (items) => _FinanceSectionView(
                          section: _section == 1
                              ? FinanceSection.loan
                              : FinanceSection.investment,
                          items: items,
                          onAdd: () => _showFinanceDialog(
                            _section == 1
                                ? FinanceSection.loan
                                : FinanceSection.investment,
                          ),
                          onEdit: (item) => _showFinanceDialog(
                            item.section,
                            item: item,
                          ),
                        ),
                      )
                    else ...[
                      _BalanceOverview(
                        period: _period,
                        label: _periodLabel,
                        income: income,
                        expense: expense,
                        totalBalance: totalBalance,
                        hidden: _hideBalance,
                        onToggleHidden: () =>
                            setState(() => _hideBalance = !_hideBalance),
                        onPeriodChanged: (value) => setState(() {
                          _period = value;
                          _anchor = DateTime.now();
                        }),
                        onPrevious: () => _movePeriod(-1),
                        onNext: () => _movePeriod(1),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _ActionButton(
                              label: 'Chuyển tiền',
                              icon: Icons.swap_horiz_rounded,
                              color: const Color(0xFF6EADE5),
                              onTap: wallets.length < 2
                                  ? () => _needTwoWallets(context)
                                  : () => _showTransferDialog(wallets),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ActionButton(
                              label: 'Tài khoản',
                              icon: Icons.add_rounded,
                              color: const Color(0xFF79D58B),
                              onTap: () => _showWalletDialog(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          const Text('Tài khoản',
                              style: TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.w900)),
                          const Spacer(),
                          _SmallAction(
                            label: 'Sắp xếp',
                            icon: Icons.swap_vert_rounded,
                            onTap: () => setState(
                                () => _sortDescending = !_sortDescending),
                          ),
                          const SizedBox(width: 8),
                          _SmallAction(
                            label: 'Lịch sử',
                            icon: Icons.swap_horiz_rounded,
                            onTap: _showTransferHistory,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (sortedWallets.isEmpty)
                        _EmptyWallet(onAdd: () => _showWalletDialog())
                      else
                        ...sortedWallets.map(
                          (wallet) => _WalletTile(
                            wallet: wallet,
                            hidden: _hideBalance,
                            onTap: () async {
                              await Navigator.push<void>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => _WalletDetailScreen(
                                    walletId: wallet.id,
                                  ),
                                ),
                              );
                              _refresh();
                            },
                          ),
                        ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          const Text('Sổ tiết kiệm',
                              style: TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.w900)),
                          const Spacer(),
                          _SmallAction(
                            label: 'Thêm sổ',
                            icon: Icons.add_rounded,
                            onTap: () => context.push(RouteNames.savingGoals),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      goalsAsync.maybeWhen(
                        data: (goals) => goals.isEmpty
                            ? const _EmptySaving()
                            : Column(
                                children: goals.take(3).map((goal) {
                                  final color = parseColor(goal.color);
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.all(15),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1D1D21),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor:
                                              color.withValues(alpha: .16),
                                          child: Icon(Icons.savings_rounded,
                                              color: color),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(goal.name,
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800)),
                                              Text(
                                                  '${FormatUtils.formatCurrency(goal.currentAmount)} / ${FormatUtils.formatCurrency(goal.targetAmount)}',
                                                  style: const TextStyle(
                                                      color: Colors.white54)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                        orElse: () => const SizedBox.shrink(),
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

  List<TransactionWithDetails> _filterTransactions(
      List<TransactionWithDetails> transactions) {
    final range = _range;
    if (range == null) return transactions;
    return transactions.where((item) {
      final date = item.transaction.date;
      return !date.isBefore(range.start) && !date.isAfter(range.end);
    }).toList();
  }

  double _total(List<TransactionWithDetails> items, TransactionType type) =>
      items
          .where((item) => item.transaction.type == type)
          .fold<double>(0, (sum, item) => sum + item.transaction.amount);

  void _needTwoWallets(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Cần ít nhất hai tài khoản để chuyển tiền.')),
    );
  }

  Future<void> _showTransferDialog(List<WalletModel> wallets) async {
    var sourceId = wallets.first.id;
    var targetId = wallets[1].id;
    final amountController = TextEditingController();
    final noteController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Chuyển tiền'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: sourceId,
                  decoration: const InputDecoration(labelText: 'Từ tài khoản'),
                  items: wallets
                      .map((wallet) => DropdownMenuItem(
                          value: wallet.id, child: Text(wallet.name)))
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setDialogState(() {
                      sourceId = value;
                      if (targetId == value) {
                        targetId = wallets.firstWhere((w) => w.id != value).id;
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey(targetId),
                  initialValue: targetId,
                  decoration: const InputDecoration(labelText: 'Đến tài khoản'),
                  items: wallets
                      .where((wallet) => wallet.id != sourceId)
                      .map((wallet) => DropdownMenuItem(
                          value: wallet.id, child: Text(wallet.name)))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setDialogState(() => targetId = value);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [VietnameseMoneyInputFormatter()],
                  decoration: const InputDecoration(labelText: 'Số tiền'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(labelText: 'Ghi chú'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Hủy')),
            FilledButton(
              onPressed: () async {
                final user = ref.read(authStateProvider).valueOrNull;
                if (user == null) return;
                try {
                  await ref.read(walletRepositoryProvider).transfer(
                        userId: user.id,
                        fromWalletId: sourceId,
                        toWalletId: targetId,
                        amount: parseVietnameseMoney(amountController.text),
                        note: noteController.text.trim().isEmpty
                            ? null
                            : noteController.text.trim(),
                      );
                  _refresh();
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } catch (error) {
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(content: Text('$error')),
                    );
                  }
                }
              },
              child: const Text('Chuyển'),
            ),
          ],
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 400));
    amountController.dispose();
    noteController.dispose();
  }

  Future<void> _showTransferHistory() async {
    final transfers = await ref.read(walletTransfersProvider.future);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: 480,
          child: Column(
            children: [
              const Text('Lịch sử chuyển tiền',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              Expanded(
                child: transfers.isEmpty
                    ? const Center(child: Text('Chưa có lần chuyển tiền nào'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: transfers.length,
                        itemBuilder: (context, index) {
                          final transfer = transfers[index];
                          return ListTile(
                            leading: const CircleAvatar(
                                child: Icon(Icons.swap_horiz_rounded)),
                            title: Text(
                                '${transfer.fromWalletName ?? 'Tài khoản'} → ${transfer.toWalletName ?? 'Tài khoản'}'),
                            subtitle:
                                Text(FormatUtils.formatDateTime(transfer.date)),
                            trailing: Text(
                              FormatUtils.formatCurrency(transfer.amount),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showWalletDialog({WalletModel? wallet}) async {
    final nameController = TextEditingController(text: wallet?.name ?? '');
    final balanceController = TextEditingController(
        text: formatVietnameseMoneyInput(wallet?.balance ?? 0));
    var isDefault = wallet?.isDefault ?? false;
    var currencyCode = wallet?.currencyCode ?? 'VND';

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(wallet == null ? 'Thêm tài khoản' : 'Sửa tài khoản'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Tên tài khoản'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: currencyCode,
                decoration: const InputDecoration(labelText: 'Tiền tệ'),
                items: const [
                  DropdownMenuItem(value: 'VND', child: Text('🇻🇳 VND')),
                  DropdownMenuItem(value: 'USD', child: Text('🇺🇸 USD')),
                  DropdownMenuItem(value: 'EUR', child: Text('🇪🇺 EUR')),
                  DropdownMenuItem(value: 'GBP', child: Text('🇬🇧 GBP')),
                  DropdownMenuItem(value: 'JPY', child: Text('🇯🇵 JPY')),
                  DropdownMenuItem(value: 'KRW', child: Text('🇰🇷 KRW')),
                  DropdownMenuItem(value: 'CNY', child: Text('🇨🇳 CNY')),
                  DropdownMenuItem(value: 'THB', child: Text('🇹🇭 THB')),
                ],
                onChanged: (value) => setDialogState(
                  () => currencyCode = value ?? currencyCode,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: balanceController,
                enabled: wallet == null,
                keyboardType: TextInputType.number,
                inputFormatters: [VietnameseMoneyInputFormatter()],
                decoration: const InputDecoration(labelText: 'Số dư ban đầu'),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tài khoản mặc định'),
                value: isDefault,
                onChanged: (value) =>
                    setDialogState(() => isDefault = value ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Hủy')),
            FilledButton(
              onPressed: () async {
                final user = ref.read(authStateProvider).valueOrNull;
                if (user == null || nameController.text.trim().isEmpty) return;
                final model = WalletModel(
                  id: wallet?.id ?? const Uuid().v4(),
                  userId: user.id,
                  name: nameController.text.trim(),
                  balance: wallet?.balance ??
                      parseVietnameseMoney(balanceController.text),
                  icon: wallet?.icon ?? 'account_balance_wallet',
                  color: wallet?.color ?? '#6EADE5',
                  currencyCode: currencyCode,
                  isDefault: isDefault,
                  createdAt: wallet?.createdAt,
                );
                final repository = ref.read(walletRepositoryProvider);
                wallet == null
                    ? await repository.create(model)
                    : await repository.update(model);
                _refresh();
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 400));
    nameController.dispose();
    balanceController.dispose();
  }

  Future<void> _showFinanceDialog(
    FinanceSection section, {
    FinanceItemModel? item,
  }) async {
    final isLoan = section == FinanceSection.loan;
    final nameController = TextEditingController(text: item?.name ?? '');
    final amountController = TextEditingController(
      text: item == null ? '' : formatVietnameseMoneyInput(item.amount),
    );
    final currentController = TextEditingController(
      text: item == null ? '' : formatVietnameseMoneyInput(item.currentValue),
    );
    final interestController = TextEditingController(
      text: item?.interestRate.toString() ?? '0',
    );
    final noteController = TextEditingController(text: item?.note ?? '');
    var direction = item?.direction ?? LoanDirection.borrowed;
    var interestMethod = item?.interestMethod ?? 'flat';
    var paymentFrequency = item?.paymentFrequency ?? 'monthly';
    var startDate = item?.startDate ?? DateTime.now();
    var dueDate = item?.dueDate;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFF171719),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item == null
                      ? (isLoan ? 'Thêm khoản vay' : 'Thêm khoản đầu tư')
                      : (isLoan ? 'Sửa khoản vay' : 'Sửa khoản đầu tư'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 18),
                if (isLoan)
                  SegmentedButton<LoanDirection>(
                    segments: const [
                      ButtonSegment(
                        value: LoanDirection.borrowed,
                        label: Text('Tiền đi vay'),
                        icon: Icon(Icons.south_west_rounded),
                      ),
                      ButtonSegment(
                        value: LoanDirection.lent,
                        label: Text('Tiền cho vay'),
                        icon: Icon(Icons.north_east_rounded),
                      ),
                    ],
                    selected: {direction},
                    onSelectionChanged: (value) =>
                        setSheetState(() => direction = value.first),
                  ),
                if (isLoan) const SizedBox(height: 14),
                TextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: isLoan ? 'Tên khoản vay' : 'Tên khoản đầu tư',
                    prefixIcon: Icon(
                      isLoan ? Icons.sell_outlined : Icons.show_chart_rounded,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [VietnameseMoneyInputFormatter()],
                  decoration: InputDecoration(
                    labelText: isLoan ? 'Số tiền gốc' : 'Vốn ban đầu',
                    suffixText: 'đ',
                  ),
                ),
                const SizedBox(height: 12),
                if (isLoan)
                  TextField(
                    controller: interestController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Lãi suất',
                      suffixText: '% / kỳ',
                    ),
                  )
                else
                  TextField(
                    controller: currentController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [VietnameseMoneyInputFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Giá trị hiện tại',
                      suffixText: 'đ',
                    ),
                  ),
                if (isLoan) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: interestMethod,
                    decoration: const InputDecoration(
                      labelText: 'Phương pháp tính lãi',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'flat',
                        child: Text('Lãi đơn'),
                      ),
                      DropdownMenuItem(
                        value: 'declining',
                        child: Text('Dư nợ giảm dần'),
                      ),
                      DropdownMenuItem(
                        value: 'compound',
                        child: Text('Lãi kép'),
                      ),
                    ],
                    onChanged: (value) => setSheetState(
                      () => interestMethod = value ?? interestMethod,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: paymentFrequency,
                    decoration: const InputDecoration(
                      labelText: 'Tần suất thanh toán',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'monthly',
                        child: Text('Hàng tháng'),
                      ),
                      DropdownMenuItem(
                        value: 'quarterly',
                        child: Text('Hàng quý'),
                      ),
                      DropdownMenuItem(
                        value: 'yearly',
                        child: Text('Hàng năm'),
                      ),
                    ],
                    onChanged: (value) => setSheetState(
                      () => paymentFrequency = value ?? paymentFrequency,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _DateField(
                        label: 'Ngày bắt đầu',
                        value: startDate,
                        onTap: () async {
                          final value = await showDatePicker(
                            context: context,
                            initialDate: startDate,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );
                          if (value != null) {
                            setSheetState(() => startDate = value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DateField(
                        label: 'Ngày đáo hạn',
                        value: dueDate,
                        onTap: () async {
                          final value = await showDatePicker(
                            context: context,
                            initialDate: dueDate ?? startDate,
                            firstDate: startDate,
                            lastDate: DateTime(2100),
                          );
                          if (value != null) {
                            setSheetState(() => dueDate = value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final user = ref.read(authStateProvider).valueOrNull;
                      final amount =
                          parseVietnameseMoney(amountController.text);
                      if (user == null ||
                          nameController.text.trim().isEmpty ||
                          amount <= 0) {
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                          const SnackBar(
                            content: Text('Vui lòng nhập đủ tên và số tiền.'),
                          ),
                        );
                        return;
                      }
                      final currentValue = isLoan
                          ? amount
                          : parseVietnameseMoney(currentController.text);
                      await ref.read(financeRepositoryProvider).save(
                            FinanceItemModel(
                              id: item?.id ?? const Uuid().v4(),
                              userId: user.id,
                              section: section,
                              name: nameController.text.trim(),
                              amount: amount,
                              currentValue:
                                  currentValue <= 0 ? amount : currentValue,
                              interestRate: double.tryParse(
                                    interestController.text
                                        .trim()
                                        .replaceAll(',', '.'),
                                  ) ??
                                  0,
                              interestMethod: interestMethod,
                              paymentFrequency: paymentFrequency,
                              direction: isLoan ? direction : null,
                              startDate: startDate,
                              dueDate: dueDate,
                              note: noteController.text.trim().isEmpty
                                  ? null
                                  : noteController.text.trim(),
                              createdAt: item?.createdAt,
                            ),
                          );
                      ref.invalidate(financeItemsProvider);
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                    },
                    child: const Text('Lưu'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 350));
    nameController.dispose();
    amountController.dispose();
    currentController.dispose();
    interestController.dispose();
    noteController.dispose();
  }
}

class _WalletDetailScreen extends ConsumerStatefulWidget {
  const _WalletDetailScreen({required this.walletId});

  final String walletId;

  @override
  ConsumerState<_WalletDetailScreen> createState() =>
      _WalletDetailScreenState();
}

class _WalletDetailScreenState extends ConsumerState<_WalletDetailScreen> {
  int _period = 2;
  bool _hidden = false;

  @override
  Widget build(BuildContext context) {
    final walletsAsync = ref.watch(walletsProvider);
    final transactionsAsync = ref.watch(transactionsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết tài khoản'),
        actions: [
          IconButton(
            onPressed: () async {
              final wallet = walletsAsync.valueOrNull
                  ?.where((item) => item.id == widget.walletId)
                  .firstOrNull;
              if (wallet != null) await _editWallet(wallet);
            },
            icon: const Icon(Icons.edit_rounded),
          ),
        ],
      ),
      body: walletsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Lỗi: $error')),
        data: (wallets) {
          final wallet =
              wallets.where((item) => item.id == widget.walletId).firstOrNull;
          if (wallet == null) {
            return const Center(child: Text('Tài khoản không còn tồn tại.'));
          }
          return transactionsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(child: Text('Lỗi: $error')),
            data: (allItems) {
              final now = DateTime.now();
              final items = allItems.where((item) {
                if (item.transaction.walletId != widget.walletId) return false;
                if (_period == 2) return true;
                final date = item.transaction.date;
                if (_period == 0) {
                  return date.year == now.year && date.month == now.month;
                }
                return date.year == now.year;
              }).toList();
              final income = items
                  .where(
                      (item) => item.transaction.type == TransactionType.income)
                  .fold<double>(
                    0,
                    (sum, item) => sum + item.transaction.amount,
                  );
              final expense = items
                  .where((item) =>
                      item.transaction.type == TransactionType.expense)
                  .fold<double>(
                    0,
                    (sum, item) => sum + item.transaction.amount,
                  );

              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 34,
                      backgroundColor:
                          parseColor(wallet.color).withValues(alpha: .18),
                      child: Icon(
                        wallet.name.toLowerCase().contains('bank')
                            ? Icons.account_balance_rounded
                            : iconFromName(wallet.icon),
                        size: 34,
                        color: parseColor(wallet.color),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        wallet.name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (wallet.isDefault)
                        const Padding(
                          padding: EdgeInsets.only(left: 6),
                          child: Icon(
                            Icons.star_rounded,
                            color: Colors.amber,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                  Center(
                    child: Text(
                      wallet.currencyCode,
                      style: const TextStyle(color: Colors.white38),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _PeriodPill(
                        label: 'Tháng này',
                        selected: _period == 0,
                        onTap: () => setState(() => _period = 0),
                      ),
                      const SizedBox(width: 8),
                      _PeriodPill(
                        label: 'Năm nay',
                        selected: _period == 1,
                        onTap: () => setState(() => _period = 1),
                      ),
                      const SizedBox(width: 8),
                      _PeriodPill(
                        label: 'Tất cả',
                        selected: _period == 2,
                        onTap: () => setState(() => _period = 2),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1D1D21),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      children: [
                        InkWell(
                          onTap: () => setState(() => _hidden = !_hidden),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Tổng số dư',
                                style: TextStyle(color: Colors.white60),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                _hidden
                                    ? Icons.visibility_off_rounded
                                    : Icons.visibility_rounded,
                                size: 18,
                                color: const Color(0xFF6EADE5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _hidden
                              ? '••••••'
                              : FormatUtils.formatCurrency(wallet.balance),
                          style: TextStyle(
                            color: wallet.balance >= 0
                                ? const Color(0xFF79D58B)
                                : const Color(0xFFFF6B72),
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Divider(color: Colors.white.withValues(alpha: .1)),
                        Row(
                          children: [
                            Expanded(
                              child: _MiniTotal(
                                label: 'Thu nhập',
                                amount: _hidden
                                    ? '••••••'
                                    : FormatUtils.formatCurrency(income),
                                color: const Color(0xFF79D58B),
                                icon: Icons.south_west_rounded,
                              ),
                            ),
                            Expanded(
                              child: _MiniTotal(
                                label: 'Chi tiêu',
                                amount: _hidden
                                    ? '••••••'
                                    : FormatUtils.formatCurrency(expense),
                                color: const Color(0xFFFF6B72),
                                icon: Icons.north_east_rounded,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _adjustBalance(wallet),
                      icon: const Icon(Icons.tune_rounded),
                      label: const Text('Điều chỉnh số dư'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Tất cả giao dịch',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 10),
                  if (items.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: Text('Chưa có giao dịch')),
                      ),
                    )
                  else
                    ...items.map((item) {
                      final expense =
                          item.transaction.type == TransactionType.expense;
                      return Card(
                        child: ListTile(
                          onTap: () async {
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TransactionPhotoViewer(
                                  item: item,
                                ),
                              ),
                            );
                            ref.invalidate(transactionsProvider);
                            ref.invalidate(walletsProvider);
                            ref.invalidate(dashboardSummaryProvider);
                            ref.invalidate(categoryBreakdownProvider);
                            ref.invalidate(budgetsProvider);
                          },
                          leading: CircleAvatar(
                            backgroundColor: (expense
                                    ? const Color(0xFFFF6B72)
                                    : const Color(0xFF79D58B))
                                .withValues(alpha: .16),
                            child: Icon(
                              iconFromName(item.categoryIcon ?? 'category'),
                              color: expense
                                  ? const Color(0xFFFF6B72)
                                  : const Color(0xFF79D58B),
                            ),
                          ),
                          title: Text(item.categoryName ?? 'Giao dịch'),
                          subtitle: Text(
                            FormatUtils.formatDateTime(item.transaction.date),
                          ),
                          trailing: Text(
                            '${expense ? '-' : '+'}${FormatUtils.formatCurrency(item.transaction.amount)}',
                            style: TextStyle(
                              color: expense
                                  ? const Color(0xFFFF6B72)
                                  : const Color(0xFF79D58B),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _adjustBalance(WalletModel wallet) async {
    final controller = TextEditingController(
      text: formatVietnameseMoneyInput(wallet.balance),
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewInsetsOf(sheetContext).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Điều chỉnh số dư',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [VietnameseMoneyInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Số dư mới',
                suffixText: 'đ',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  await ref.read(walletRepositoryProvider).updateBalance(
                        wallet.id,
                        parseVietnameseMoney(controller.text),
                      );
                  ref.invalidate(walletsProvider);
                  ref.invalidate(dashboardSummaryProvider);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                },
                child: const Text('Lưu thay đổi'),
              ),
            ),
          ],
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 350));
    controller.dispose();
  }

  Future<void> _editWallet(WalletModel wallet) async {
    final controller = TextEditingController(text: wallet.name);
    var isDefault = wallet.isDefault;
    var currencyCode = wallet.currencyCode;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Sửa tài khoản',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Tên tài khoản'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tài khoản mặc định'),
                value: isDefault,
                onChanged: (value) => setSheetState(() => isDefault = value),
              ),
              DropdownButtonFormField<String>(
                initialValue: currencyCode,
                decoration: const InputDecoration(labelText: 'Tiền tệ'),
                items: const [
                  DropdownMenuItem(value: 'VND', child: Text('🇻🇳 VND')),
                  DropdownMenuItem(value: 'USD', child: Text('🇺🇸 USD')),
                  DropdownMenuItem(value: 'EUR', child: Text('🇪🇺 EUR')),
                  DropdownMenuItem(value: 'GBP', child: Text('🇬🇧 GBP')),
                  DropdownMenuItem(value: 'JPY', child: Text('🇯🇵 JPY')),
                  DropdownMenuItem(value: 'KRW', child: Text('🇰🇷 KRW')),
                  DropdownMenuItem(value: 'CNY', child: Text('🇨🇳 CNY')),
                  DropdownMenuItem(value: 'THB', child: Text('🇹🇭 THB')),
                ],
                onChanged: (value) => setSheetState(
                  () => currencyCode = value ?? currencyCode,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    if (controller.text.trim().isEmpty) return;
                    await ref.read(walletRepositoryProvider).update(
                          wallet.copyWith(
                            name: controller.text.trim(),
                            isDefault: isDefault,
                            currencyCode: currencyCode,
                          ),
                        );
                    ref.invalidate(walletsProvider);
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                  },
                  child: const Text('Lưu'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 350));
    controller.dispose();
  }
}

class _TopSection extends StatelessWidget {
  const _TopSection({required this.selected, required this.onChanged});
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        height: 76,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
            color: const Color(0xFF1D1D21),
            borderRadius: BorderRadius.circular(32)),
        child: Row(
          children: [
            _TopItem(
                label: 'Tài khoản',
                icon: Icons.credit_card_rounded,
                selected: selected == 0,
                onTap: () => onChanged(0)),
            _TopItem(
                label: 'Khoản vay',
                icon: Icons.payments_outlined,
                selected: selected == 1,
                onTap: () => onChanged(1)),
            _TopItem(
                label: 'Đầu tư',
                icon: Icons.show_chart_rounded,
                selected: selected == 2,
                onTap: () => onChanged(2)),
          ],
        ),
      );
}

class _TopItem extends StatelessWidget {
  const _TopItem(
      {required this.label,
      required this.icon,
      required this.selected,
      required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(29),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF6EADE5) : Colors.transparent,
              borderRadius: BorderRadius.circular(29),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon,
                  color: selected ? Colors.white : Colors.white54, size: 21),
              const SizedBox(width: 7),
              Flexible(
                  child: Text(label,
                      maxLines: 1,
                      style: TextStyle(
                          color: selected ? Colors.white : Colors.white54,
                          fontWeight: FontWeight.w800))),
            ]),
          ),
        ),
      );
}

class _BalanceOverview extends StatelessWidget {
  const _BalanceOverview(
      {required this.period,
      required this.label,
      required this.income,
      required this.expense,
      required this.totalBalance,
      required this.hidden,
      required this.onToggleHidden,
      required this.onPeriodChanged,
      required this.onPrevious,
      required this.onNext});
  final int period;
  final String label;
  final double income;
  final double expense;
  final double totalBalance;
  final bool hidden;
  final VoidCallback onToggleHidden;
  final ValueChanged<int> onPeriodChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  String _money(double value) =>
      hidden ? '••••••' : FormatUtils.formatCurrency(value);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
        decoration: BoxDecoration(
            color: const Color(0xFF1D1D21),
            borderRadius: BorderRadius.circular(26)),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _PeriodPill(
                label: 'Tháng này',
                selected: period == 0,
                onTap: () => onPeriodChanged(0)),
            const SizedBox(width: 8),
            _PeriodPill(
                label: 'Năm nay',
                selected: period == 1,
                onTap: () => onPeriodChanged(1)),
            const SizedBox(width: 8),
            _PeriodPill(
                label: 'Tất cả',
                selected: period == 2,
                onTap: () => onPeriodChanged(2)),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            IconButton(
                onPressed: period == 2 ? null : onPrevious,
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF202834),
                  foregroundColor: const Color(0xFF6EADE5),
                ),
                icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w900))),
            IconButton(
                onPressed: period == 2 ? null : onNext,
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF202834),
                  foregroundColor: const Color(0xFF6EADE5),
                ),
                icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          const SizedBox(height: 18),
          InkWell(
              onTap: onToggleHidden,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Text('Tổng số dư',
                    style: TextStyle(color: Colors.white60, fontSize: 16)),
                const SizedBox(width: 7),
                Icon(
                    hidden
                        ? Icons.visibility_off_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: const Color(0xFF6EADE5))
              ])),
          const SizedBox(height: 6),
          Text(_money(totalBalance),
              style: const TextStyle(
                  color: Color(0xFF79D58B),
                  fontSize: 34,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 18),
          Divider(color: Colors.white.withValues(alpha: .1)),
          Row(children: [
            Expanded(
                child: _MiniTotal(
                    label: 'Thu nhập',
                    amount: _money(income),
                    color: const Color(0xFF79D58B),
                    icon: Icons.south_west_rounded)),
            Container(
                width: 1,
                height: 48,
                color: Colors.white.withValues(alpha: .12)),
            Expanded(
                child: _MiniTotal(
                    label: 'Chi tiêu',
                    amount: _money(expense),
                    color: const Color(0xFFFF6B72),
                    icon: Icons.north_east_rounded)),
          ]),
        ]),
      );
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
              color:
                  selected ? const Color(0xFF6EADE5) : const Color(0xFF29292E),
              borderRadius: BorderRadius.circular(20)),
          child: Text(label,
              style:
                  TextStyle(color: selected ? Colors.white : Colors.white54))));
}

class _MiniTotal extends StatelessWidget {
  const _MiniTotal(
      {required this.label,
      required this.amount,
      required this.color,
      required this.icon});
  final String label;
  final String amount;
  final Color color;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          CircleAvatar(
              radius: 9,
              backgroundColor: color,
              child: Icon(icon, size: 12, color: Colors.black)),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: Colors.white60))
        ]),
        const SizedBox(height: 5),
        Text(amount,
            style: TextStyle(color: color, fontWeight: FontWeight.w800))
      ]);
}

class _ActionButton extends StatelessWidget {
  const _ActionButton(
      {required this.label,
      required this.icon,
      required this.color,
      required this.onTap});
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
      onPressed: onTap,
      style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(66),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
      icon: Icon(icon, size: 28),
      label: Text(label,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)));
}

class _SmallAction extends StatelessWidget {
  const _SmallAction(
      {required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
              color: const Color(0xFF1A2735),
              borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Icon(icon, size: 17, color: const Color(0xFF6EADE5)),
            const SizedBox(width: 4),
            Text(label,
                style: const TextStyle(color: Color(0xFF6EADE5), fontSize: 12))
          ])));
}

class _WalletTile extends StatelessWidget {
  const _WalletTile(
      {required this.wallet, required this.hidden, required this.onTap});
  final WalletModel wallet;
  final bool hidden;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final color = parseColor(wallet.color);
    return Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
            onTap: onTap,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            leading: CircleAvatar(
                radius: 27,
                backgroundColor: color.withValues(alpha: .18),
                child: Icon(
                    wallet.name.toLowerCase().contains('bank')
                        ? Icons.account_balance_rounded
                        : iconFromName(wallet.icon),
                    color: color)),
            title: Row(children: [
              Flexible(
                  child: Text(wallet.name,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800))),
              if (wallet.isDefault)
                const Padding(
                    padding: EdgeInsets.only(left: 7),
                    child:
                        Icon(Icons.star_rounded, color: Colors.amber, size: 18))
            ]),
            subtitle: Text(
                hidden ? '••••••' : FormatUtils.formatCurrency(wallet.balance),
                style: const TextStyle(
                    color: Color(0xFF79D58B), fontWeight: FontWeight.w700)),
            trailing: const Icon(Icons.chevron_right_rounded)));
  }
}

class _EmptyWallet extends StatelessWidget {
  const _EmptyWallet({required this.onAdd});
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
          color: const Color(0xFF1D1D21),
          borderRadius: BorderRadius.circular(20)),
      child: Column(children: [
        const Text('Chưa có tài khoản'),
        const SizedBox(height: 10),
        FilledButton(onPressed: onAdd, child: const Text('Thêm tài khoản'))
      ]));
}

class _EmptySaving extends StatelessWidget {
  const _EmptySaving();
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: const Color(0xFF1D1D21),
          borderRadius: BorderRadius.circular(18)),
      child: const Text('Chưa có sổ tiết kiệm',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white54)));
}

class _FinanceSectionView extends StatelessWidget {
  const _FinanceSectionView({
    required this.section,
    required this.items,
    required this.onAdd,
    required this.onEdit,
  });

  final FinanceSection section;
  final List<FinanceItemModel> items;
  final VoidCallback onAdd;
  final ValueChanged<FinanceItemModel> onEdit;

  @override
  Widget build(BuildContext context) {
    final filtered = items.where((item) => item.section == section).toList();
    final isLoan = section == FinanceSection.loan;
    final total = filtered.fold<double>(
      0,
      (sum, item) => sum + (isLoan ? item.projectedValue : item.currentValue),
    );
    final profit = filtered.fold<double>(0, (sum, item) => sum + item.profit);

    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: Text(isLoan ? 'Thêm khoản vay' : 'Thêm khoản đầu tư'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(58),
              backgroundColor: const Color(0xFF6EADE5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF1D1D21),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              Icon(
                isLoan ? Icons.payments_outlined : Icons.show_chart_rounded,
                size: 34,
                color: const Color(0xFF6EADE5),
              ),
              const SizedBox(height: 8),
              Text(
                isLoan ? 'Tổng nghĩa vụ dự kiến' : 'Tổng giá trị đầu tư',
                style: const TextStyle(color: Colors.white60),
              ),
              Text(
                FormatUtils.formatCurrency(total),
                style: TextStyle(
                  color: isLoan
                      ? const Color(0xFFFF6B72)
                      : const Color(0xFF79D58B),
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (!isLoan) ...[
                const SizedBox(height: 5),
                Text(
                  '${profit >= 0 ? '+' : ''}${FormatUtils.formatCurrency(profit)}',
                  style: TextStyle(
                    color: profit >= 0
                        ? const Color(0xFF79D58B)
                        : const Color(0xFFFF6B72),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          Container(
            height: 280,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF1D1D21),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isLoan ? Icons.money_off_csred_outlined : Icons.insights,
                  size: 58,
                  color: Colors.white30,
                ),
                const SizedBox(height: 14),
                Text(
                  isLoan ? 'Chưa có khoản vay' : 'Chưa có khoản đầu tư',
                  style: const TextStyle(fontSize: 20, color: Colors.white54),
                ),
                const SizedBox(height: 6),
                Text(
                  isLoan
                      ? 'Nhấn + để theo dõi tiền vay hoặc cho vay'
                      : 'Nhấn + để theo dõi danh mục đầu tư',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white38),
                ),
              ],
            ),
          )
        else
          ...filtered.map(
            (item) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                onTap: () => onEdit(item),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                leading: CircleAvatar(
                  backgroundColor: (isLoan
                          ? const Color(0xFFFF6B72)
                          : const Color(0xFF79D58B))
                      .withValues(alpha: .16),
                  child: Icon(
                    isLoan
                        ? (item.direction == LoanDirection.lent
                            ? Icons.north_east_rounded
                            : Icons.south_west_rounded)
                        : Icons.trending_up_rounded,
                    color: isLoan
                        ? const Color(0xFFFF6B72)
                        : const Color(0xFF79D58B),
                  ),
                ),
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  isLoan
                      ? '${item.interestRate.toStringAsFixed(2)}% • ${item.dueDate == null ? 'Không kỳ hạn' : FormatUtils.formatDate(item.dueDate!)}'
                      : 'Vốn ${FormatUtils.formatCurrency(item.amount)}',
                  style: const TextStyle(color: Colors.white54),
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      FormatUtils.formatCurrency(
                        isLoan ? item.projectedValue : item.currentValue,
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: const Icon(Icons.calendar_month_rounded),
          ),
          child: Text(
              value == null ? 'Chọn ngày' : FormatUtils.formatDate(value!)),
        ),
      );
}

class _MessageList extends StatelessWidget {
  const _MessageList(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => ListView(
      children: [SizedBox(height: 500, child: Center(child: Text(message)))]);
}
