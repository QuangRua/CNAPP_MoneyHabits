import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../../core/config/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format_utils.dart';
import '../../../../routes/route_names.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/providers/app_data_providers.dart';
import '../../transactions/presentation/camera_capture_screen.dart';
import '../../transactions/presentation/quick_transaction_screen.dart';

class CalendarView extends ConsumerStatefulWidget {
  const CalendarView({super.key});

  @override
  ConsumerState<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends ConsumerState<CalendarView> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  bool _monthMode = true;
  bool _hideAmounts = false;
  String? _walletFilter;

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _refresh() {
    ref.invalidate(transactionsProvider);
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(reportDataProvider);
    ref.invalidate(categoryBreakdownProvider);
    ref.invalidate(budgetsProvider);
  }

  Future<void> _startQuickTransaction({DateTime? date}) async {
    final selectedDate = date ?? DateTime.now();
    final existing = await ref.read(transactionsProvider.future);
    final completedToday = existing
        .where((item) => _sameDate(item.transaction.date, selectedDate))
        .length;
    final step = (completedToday + 1).clamp(1, 3);
    if (!mounted) return;
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => CameraCaptureScreen(
          showSkip: true,
          currentStep: step,
          maxSteps: 3,
        ),
      ),
    );
    if (result == null || !mounted) return;
    final photoPath = result == CameraCaptureScreen.skipResult ? null : result;
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => QuickTransactionScreen(
          initialPhotoPath: photoPath,
          initialDate: selectedDate,
          stepIndex: step,
          maxSteps: 3,
        ),
      ),
    );
    _refresh();
  }

  Future<void> _openDayGallery(DateTime day) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _DayGalleryScreen(
          day: day,
          onAdd: () => _startQuickTransaction(date: day),
        ),
      ),
    );
    if (mounted) _refresh();
  }

  String _amount(double value) =>
      _hideAmounts ? '••••••' : FormatUtils.formatCurrency(value);

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).valueOrNull;
    final transactionsAsync = ref.watch(transactionsProvider);
    final walletsAsync = ref.watch(walletsProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: transactionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(child: Text('Lỗi: $error')),
          data: (allItems) {
            final items = _walletFilter == null
                ? allItems
                : allItems
                    .where((item) => item.walletName == _walletFilter)
                    .toList();
            final monthItems = items.where((item) {
              final date = item.transaction.date;
              return date.year == _focusedDay.year &&
                  date.month == _focusedDay.month;
            }).toList();
            final income = monthItems
                .where(
                    (item) => item.transaction.type == TransactionType.income)
                .fold<double>(0, (sum, item) => sum + item.transaction.amount);
            final expense = monthItems
                .where(
                    (item) => item.transaction.type == TransactionType.expense)
                .fold<double>(0, (sum, item) => sum + item.transaction.amount);
            final todayExpense = allItems
                .where((item) =>
                    _sameDate(item.transaction.date, DateTime.now()) &&
                    item.transaction.type == TransactionType.expense)
                .fold<double>(0, (sum, item) => sum + item.transaction.amount);

            return Stack(
              children: [
                RefreshIndicator(
                  onRefresh: () async => _refresh(),
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                        sliver: SliverList.list(children: [
                          _buildGreeting(user, todayExpense),
                          const SizedBox(height: 20),
                          _buildModeAndTools(context),
                          const SizedBox(height: 18),
                          Row(children: [
                            Expanded(
                              child: _AmountCard(
                                label: 'Chi',
                                amount: _amount(expense),
                                icon: Icons.north_east_rounded,
                                color: const Color(0xFFFF6B72),
                                hidden: _hideAmounts,
                                onEye: () => setState(
                                  () => _hideAmounts = !_hideAmounts,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _AmountCard(
                                label: 'Thu',
                                amount: _amount(income),
                                icon: Icons.south_west_rounded,
                                color: const Color(0xFF68D17A),
                                hidden: _hideAmounts,
                                onEye: () => setState(
                                  () => _hideAmounts = !_hideAmounts,
                                ),
                              ),
                            ),
                          ]),
                          const SizedBox(height: 16),
                          walletsAsync.maybeWhen(
                            data: (wallets) => _buildWalletFilters(wallets),
                            orElse: () => const SizedBox(height: 44),
                          ),
                          const SizedBox(height: 16),
                          _buildMonthSelector(),
                          const SizedBox(height: 14),
                          if (_monthMode)
                            _buildCalendar(items)
                          else
                            _buildDayList(items),
                          const SizedBox(height: 130),
                        ]),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 24,
                  bottom: 112,
                  child: FloatingActionButton.large(
                    heroTag: 'home_add_transaction',
                    onPressed: () => _startQuickTransaction(),
                    backgroundColor: const Color(0xFF6EADE5),
                    foregroundColor: Colors.white,
                    child: const Icon(Icons.add, size: 38),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildGreeting(dynamic user, double todayExpense) {
    final hour = DateTime.now().hour;
    final greeting = hour < 11
        ? 'Chào buổi sáng ☀️'
        : hour < 18
            ? 'Chúc ngày tốt lành 🌤️'
            : 'Chúc ngủ ngon 🌙';
    final hasAvatar = user?.avatarPath != null && user.avatarPath!.isNotEmpty;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(greeting,
              style:
                  const TextStyle(color: AppTheme.textSecondary, fontSize: 17)),
          const SizedBox(height: 4),
          Text(user?.fullName ?? 'Bạn',
              style: const TextStyle(
                  fontSize: 32, fontWeight: FontWeight.w900, height: 1.1)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF1C3321),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.eco_rounded, color: Color(0xFF79D58B), size: 15),
              const SizedBox(width: 5),
              Text(
                todayExpense == 0
                    ? 'Hôm nay chưa chi tiêu'
                    : 'Hôm nay đã chi ${FormatUtils.formatCurrency(todayExpense)}',
                style: const TextStyle(
                    color: Color(0xFF79D58B),
                    fontSize: 12,
                    fontWeight: FontWeight.w700),
              ),
            ]),
          ),
        ]),
      ),
      GestureDetector(
        onTap: () => context.push(RouteNames.profile),
        child: CircleAvatar(
          radius: 29,
          backgroundColor: AppTheme.cardColor,
          backgroundImage: hasAvatar ? FileImage(File(user.avatarPath!)) : null,
          child: hasAvatar
              ? null
              : Text(
                  (user?.fullName?.isNotEmpty ?? false)
                      ? user.fullName[0].toUpperCase()
                      : 'B',
                  style: const TextStyle(fontSize: 21),
                ),
        ),
      ),
    ]);
  }

  Widget _buildModeAndTools(BuildContext context) {
    return Row(children: [
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C20),
          borderRadius: BorderRadius.circular(26),
        ),
        child: Row(children: [
          _ModeButton(
            label: 'Ngày',
            selected: !_monthMode,
            onTap: () => setState(() => _monthMode = false),
          ),
          _ModeButton(
            label: 'Tháng',
            selected: _monthMode,
            icon: Icons.grid_view_rounded,
            onTap: () => setState(() => _monthMode = true),
          ),
        ]),
      ),
      const Spacer(),
      _RoundTool(
        icon: Icons.search_rounded,
        onTap: () => context.push(RouteNames.transactions),
      ),
      const SizedBox(width: 9),
      _RoundTool(
        icon: _hideAmounts
            ? Icons.visibility_off_rounded
            : Icons.visibility_rounded,
        onTap: () => setState(() => _hideAmounts = !_hideAmounts),
      ),
      const SizedBox(width: 9),
      _RoundTool(
        icon: Icons.tune_rounded,
        onTap: () => context.push(RouteNames.settings),
      ),
    ]);
  }

  Widget _buildWalletFilters(List<dynamic> wallets) {
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _WalletChip(
            label: 'Tất cả',
            icon: Icons.receipt_long_rounded,
            selected: _walletFilter == null,
            onTap: () => setState(() => _walletFilter = null),
          ),
          ...wallets.map((wallet) => Padding(
                padding: const EdgeInsets.only(left: 9),
                child: _WalletChip(
                  label: wallet.name,
                  icon: wallet.name.toLowerCase().contains('bank')
                      ? Icons.account_balance_rounded
                      : Icons.account_balance_wallet_rounded,
                  selected: _walletFilter == wallet.name,
                  onTap: () => setState(() => _walletFilter = wallet.name),
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildMonthSelector() {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C20),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(children: [
        IconButton(
          onPressed: () => setState(() {
            _focusedDay = DateTime(_focusedDay.year, _focusedDay.month - 1);
          }),
          icon: const Icon(Icons.chevron_left_rounded,
              color: Color(0xFF6EADE5), size: 30),
        ),
        Expanded(
          child: Text('tháng ${_focusedDay.month} ${_focusedDay.year}',
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        ),
        IconButton(
          onPressed: () => setState(() {
            _focusedDay = DateTime(_focusedDay.year, _focusedDay.month + 1);
          }),
          icon: const Icon(Icons.chevron_right_rounded,
              color: Color(0xFF6EADE5), size: 30),
        ),
      ]),
    );
  }

  Widget _buildCalendar(List<dynamic> items) {
    final byDay = <DateTime, List<dynamic>>{};
    for (final item in items) {
      final date = item.transaction.date;
      final key = DateTime(date.year, date.month, date.day);
      byDay.putIfAbsent(key, () => []).add(item);
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 18),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B1F),
        borderRadius: BorderRadius.circular(22),
      ),
      child: TableCalendar<dynamic>(
        firstDay: DateTime.utc(2020, 1, 1),
        lastDay: DateTime.utc(2035, 12, 31),
        focusedDay: _focusedDay,
        selectedDayPredicate: (day) => _sameDate(day, _selectedDay),
        onDaySelected: (selected, focused) {
          setState(() {
            _selectedDay = selected;
            _focusedDay = focused;
          });
          final key = DateTime(selected.year, selected.month, selected.day);
          if ((byDay[key]?.isNotEmpty ?? false)) {
            unawaited(_openDayGallery(selected));
          }
        },
        onPageChanged: (focused) => setState(() => _focusedDay = focused),
        eventLoader: (day) =>
            byDay[DateTime(day.year, day.month, day.day)] ?? const [],
        headerVisible: false,
        rowHeight: 72,
        daysOfWeekHeight: 34,
        availableGestures: AvailableGestures.horizontalSwipe,
        daysOfWeekStyle: const DaysOfWeekStyle(
          weekdayStyle: TextStyle(color: AppTheme.textSecondary),
          weekendStyle: TextStyle(color: AppTheme.textSecondary),
        ),
        calendarStyle: const CalendarStyle(outsideDaysVisible: false),
        calendarBuilders: CalendarBuilders(
          defaultBuilder: (context, day, focused) => _CalendarDay(
              day: day,
              items: byDay[DateTime(day.year, day.month, day.day)] ?? const []),
          todayBuilder: (context, day, focused) => _CalendarDay(
            day: day,
            items: byDay[DateTime(day.year, day.month, day.day)] ?? const [],
            today: true,
          ),
          selectedBuilder: (context, day, focused) => _CalendarDay(
            day: day,
            items: byDay[DateTime(day.year, day.month, day.day)] ?? const [],
            selected: true,
          ),
          outsideBuilder: (_, __, ___) => const SizedBox.shrink(),
          markerBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      ),
    );
  }

  Widget _buildDayList(List<dynamic> items) {
    final selected = items
        .where((item) => _sameDate(item.transaction.date, _selectedDay))
        .toList();
    return Container(
      constraints: const BoxConstraints(minHeight: 310),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B1F),
        borderRadius: BorderRadius.circular(22),
      ),
      child: selected.isEmpty
          ? const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.event_note_rounded,
                    size: 54, color: AppTheme.textSecondary),
                SizedBox(height: 12),
                Text('Ngày này chưa có giao dịch',
                    style: TextStyle(color: AppTheme.textSecondary)),
              ]),
            )
          : Column(
              children: selected.map((item) {
                final transaction = item.transaction;
                final income = transaction.type == TransactionType.income;
                return ListTile(
                  onTap: () async {
                    await context.push(RouteNames.addTransaction,
                        extra: transaction);
                    _refresh();
                  },
                  leading: CircleAvatar(
                    backgroundColor: (income
                            ? const Color(0xFF68D17A)
                            : const Color(0xFFFF6B72))
                        .withValues(alpha: .15),
                    child: Icon(income ? Icons.south_west : Icons.north_east,
                        color: income
                            ? const Color(0xFF68D17A)
                            : const Color(0xFFFF6B72)),
                  ),
                  title: Text(item.categoryName ?? 'Khác'),
                  subtitle: Text(item.walletName ?? 'Ví'),
                  trailing: Text(
                    '${income ? '+' : '-'}${_amount(transaction.amount)}',
                    style: TextStyle(
                        color: income
                            ? const Color(0xFF68D17A)
                            : const Color(0xFFFF6B72),
                        fontWeight: FontWeight.w800),
                  ),
                );
              }).toList(),
            ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton(
      {required this.label,
      required this.selected,
      required this.onTap,
      this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF29292F) : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label,
                style: TextStyle(
                    color: selected ? Colors.white : AppTheme.textSecondary,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500)),
            if (icon != null) ...[
              const SizedBox(width: 6),
              Icon(icon, size: 16, color: Colors.white),
            ],
          ]),
        ),
      );
}

class _RoundTool extends StatelessWidget {
  const _RoundTool({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onTap,
        icon: Icon(icon, color: const Color(0xFF6EADE5)),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFF1C1C20),
          minimumSize: const Size(46, 46),
        ),
      );
}

class _AmountCard extends StatelessWidget {
  const _AmountCard(
      {required this.label,
      required this.amount,
      required this.icon,
      required this.color,
      required this.hidden,
      required this.onEye});
  final String label;
  final String amount;
  final IconData icon;
  final Color color;
  final bool hidden;
  final VoidCallback onEye;

  @override
  Widget build(BuildContext context) => Container(
        height: 86,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF29292E),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(children: [
          CircleAvatar(
              radius: 20,
              backgroundColor: color,
              child: Icon(icon, color: Colors.white, size: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(amount,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w900)),
                  Text(label,
                      style: const TextStyle(color: AppTheme.textSecondary)),
                ]),
          ),
          IconButton(
            onPressed: onEye,
            visualDensity: VisualDensity.compact,
            icon: Icon(hidden ? Icons.visibility_off : Icons.visibility,
                color: Colors.white60, size: 20),
          ),
        ]),
      );
}

class _WalletChip extends StatelessWidget {
  const _WalletChip(
      {required this.label,
      required this.icon,
      required this.selected,
      required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF6EADE5) : const Color(0xFF1C1C20),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(children: [
            Icon(icon,
                size: 18, color: selected ? Colors.white : Colors.white54),
            const SizedBox(width: 7),
            Text(label,
                style: TextStyle(
                    color: selected ? Colors.white : AppTheme.textSecondary,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
          ]),
        ),
      );
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay(
      {required this.day,
      required this.items,
      this.today = false,
      this.selected = false});
  final DateTime day;
  final List<dynamic> items;
  final bool today;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final hasItems = items.isNotEmpty;
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final dayDate = DateTime(day.year, day.month, day.day);
    final isFuture = dayDate.isAfter(todayDate);
    final photoPath =
        hasItems ? items.first.transaction.photoPath as String? : null;
    final hasPhoto = photoPath != null && photoPath.isNotEmpty;
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(
        width: 42,
        height: 42,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected
              ? const Color(0xFF6EADE5)
              : hasItems
                  ? const Color(0xFF333339)
                  : Colors.transparent,
          border: !hasItems
              ? Border.all(color: Colors.white.withValues(alpha: .12))
              : null,
        ),
        child: hasPhoto
            ? Image.file(File(photoPath), fit: BoxFit.cover)
            : Center(
                child: hasItems
                    ? Text('${items.length}',
                        style: const TextStyle(fontWeight: FontWeight.w800))
                    : isFuture
                        ? const SizedBox.shrink()
                        : Icon(Icons.add,
                            size: 20,
                            color: Colors.white.withValues(alpha: .22)),
              ),
      ),
      const SizedBox(height: 3),
      Text('${day.day}',
          style: TextStyle(
              fontSize: 12,
              color: selected || today
                  ? const Color(0xFF6EADE5)
                  : hasItems
                      ? Colors.white
                      : Colors.white38,
              fontWeight:
                  selected || today ? FontWeight.w800 : FontWeight.w400)),
      if (today)
        const Text('•', style: TextStyle(color: Color(0xFF6EADE5), height: .5)),
    ]);
  }
}

class _DayGalleryScreen extends ConsumerStatefulWidget {
  const _DayGalleryScreen({required this.day, required this.onAdd});

  final DateTime day;
  final Future<void> Function() onAdd;

  @override
  ConsumerState<_DayGalleryScreen> createState() => _DayGalleryScreenState();
}

class _DayGalleryScreenState extends ConsumerState<_DayGalleryScreen> {
  int _selected = 0;
  bool _adding = false;

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(transactionsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(FormatUtils.formatDate(widget.day)),
        actions: [
          IconButton(
            onPressed: _adding ? null : _add,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: transactionsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Lỗi: $error')),
        data: (allItems) {
          final items = allItems
              .where((item) =>
                  item.transaction.date.year == widget.day.year &&
                  item.transaction.date.month == widget.day.month &&
                  item.transaction.date.day == widget.day.day)
              .toList();
          if (items.isEmpty) {
            return Center(
              child: FilledButton.icon(
                onPressed: _adding ? null : _add,
                icon: const Icon(Icons.camera_alt_rounded),
                label: const Text('Thêm giao dịch bằng ảnh'),
              ),
            );
          }
          if (_selected >= items.length) _selected = items.length - 1;
          final selected = items[_selected];
          final photoPath = selected.transaction.photoPath;
          final totalExpense = items
              .where((item) => item.transaction.type == TransactionType.expense)
              .fold<double>(0, (sum, item) => sum + item.transaction.amount);

          return Stack(
            children: [
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                children: [
                  Text(
                    '− ${FormatUtils.formatCurrency(totalExpense)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFFF6B72),
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 94,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 9),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final path = item.transaction.photoPath;
                        return GestureDetector(
                          onTap: () => setState(() => _selected = index),
                          child: Container(
                            width: 116,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1D1D21),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: index == _selected
                                    ? const Color(0xFF6EADE5)
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (path != null && path.isNotEmpty)
                                  Image.file(File(path), fit: BoxFit.cover)
                                else
                                  const Icon(Icons.receipt_long_rounded),
                                Positioned(
                                  left: 4,
                                  right: 4,
                                  bottom: 4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Text(
                                      '${item.transaction.type == TransactionType.expense ? '-' : '+'}${FormatUtils.formatCurrency(item.transaction.amount)}',
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    height: 520,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1D1D21),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (photoPath != null && photoPath.isNotEmpty)
                          Image.file(File(photoPath), fit: BoxFit.cover)
                        else
                          const Center(
                            child: Icon(
                              Icons.receipt_long_rounded,
                              size: 76,
                              color: Colors.white24,
                            ),
                          ),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: .85),
                                ],
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${selected.transaction.type == TransactionType.expense ? '−' : '+'} ${FormatUtils.formatCurrency(selected.transaction.amount)}',
                                  style: TextStyle(
                                    color: selected.transaction.type ==
                                            TransactionType.expense
                                        ? const Color(0xFFFF6B72)
                                        : const Color(0xFF79D58B),
                                    fontSize: 28,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (selected.transaction.note?.isNotEmpty ??
                                    false)
                                  Text(
                                    selected.transaction.note!,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 16,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(
                right: 22,
                bottom: 28,
                child: FloatingActionButton(
                  onPressed: _adding ? null : _add,
                  child: _adding
                      ? const CircularProgressIndicator()
                      : const Icon(Icons.add_rounded),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _add() async {
    setState(() => _adding = true);
    await widget.onAdd();
    if (mounted) setState(() => _adding = false);
  }
}
