import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/config/app_constants.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/transaction_model.dart';
import '../../../models/wallet_model.dart';
import '../../dashboard/providers/app_data_providers.dart';

class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key, this.showAppBar = true});

  final bool showAppBar;

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  ReportPeriod _period = ReportPeriod.month;
  DateTime _anchor = DateTime.now();
  String? _walletId;
  int _selectedView = 0;
  bool _comparisonExpanded = true;
  int _comparisonMonths = 3;

  DateTimeRange get _range {
    switch (_period) {
      case ReportPeriod.week:
        final start = FormatUtils.startOfWeek(_anchor);
        return DateTimeRange(start: start, end: FormatUtils.endOfWeek(_anchor));
      case ReportPeriod.year:
        return DateTimeRange(
          start: FormatUtils.startOfYear(_anchor),
          end: FormatUtils.endOfYear(_anchor),
        );
      case ReportPeriod.day:
        return DateTimeRange(
          start: FormatUtils.startOfDay(_anchor),
          end: FormatUtils.endOfDay(_anchor),
        );
      case ReportPeriod.month:
        return DateTimeRange(
          start: FormatUtils.startOfMonth(_anchor),
          end: FormatUtils.endOfMonth(_anchor),
        );
    }
  }

  void _changePeriod(ReportPeriod period) {
    setState(() {
      _period = period;
      _anchor = DateTime.now();
    });
    ref.read(reportPeriodProvider.notifier).state = period;
  }

  void _movePeriod(int direction) {
    setState(() {
      switch (_period) {
        case ReportPeriod.week:
          _anchor = _anchor.add(Duration(days: 7 * direction));
        case ReportPeriod.month:
          _anchor = DateTime(_anchor.year, _anchor.month + direction, 1);
        case ReportPeriod.year:
          _anchor = DateTime(_anchor.year + direction, 1, 1);
        case ReportPeriod.day:
          _anchor = _anchor.add(Duration(days: direction));
      }
    });
  }

  String get _periodLabel {
    final range = _range;
    switch (_period) {
      case ReportPeriod.week:
        return '${FormatUtils.formatDate(range.start)} - ${FormatUtils.formatDate(range.end)}';
      case ReportPeriod.year:
        return 'năm ${_anchor.year}';
      case ReportPeriod.day:
        return FormatUtils.formatDate(_anchor);
      case ReportPeriod.month:
        return 'tháng ${_anchor.month} ${_anchor.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(transactionsProvider);
    final walletsAsync = ref.watch(walletsProvider);

    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: const Text('Thống kê')) : null,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(transactionsProvider);
            ref.invalidate(walletsProvider);
          },
          child: transactionsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => _ScrollableMessage('Lỗi: $error'),
            data: (allTransactions) => walletsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _ScrollableMessage('Lỗi: $error'),
              data: (wallets) {
                final range = _range;
                final transactions = allTransactions.where((item) {
                  final transaction = item.transaction;
                  final inRange = !transaction.date.isBefore(range.start) &&
                      !transaction.date.isAfter(range.end);
                  return inRange &&
                      (_walletId == null || transaction.walletId == _walletId);
                }).toList();

                final income = _total(transactions, TransactionType.income);
                final expense = _total(transactions, TransactionType.expense);
                final walletTransactions = allTransactions.where((item) {
                  return _walletId == null ||
                      item.transaction.walletId == _walletId;
                }).toList();

                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    20,
                    widget.showAppBar ? 14 : 28,
                    20,
                    widget.showAppBar ? 40 : 120,
                  ),
                  children: [
                    _PeriodSegment(
                      period: _period,
                      onChanged: _changePeriod,
                    ),
                    const SizedBox(height: 22),
                    _PeriodNavigator(
                      label: _periodLabel,
                      onPrevious: () => _movePeriod(-1),
                      onNext: () => _movePeriod(1),
                    ),
                    const SizedBox(height: 18),
                    _WalletFilters(
                      wallets: wallets,
                      selectedId: _walletId,
                      onSelected: (id) => setState(() => _walletId = id),
                    ),
                    const SizedBox(height: 18),
                    _SummarySection(income: income, expense: expense),
                    const SizedBox(height: 18),
                    _ComparisonSection(
                      transactions: walletTransactions,
                      anchor: _anchor,
                      months: _comparisonMonths,
                      expanded: _comparisonExpanded,
                      onToggle: () => setState(
                        () => _comparisonExpanded = !_comparisonExpanded,
                      ),
                      onMonthsChanged: (value) =>
                          setState(() => _comparisonMonths = value),
                    ),
                    const SizedBox(height: 18),
                    _ViewSegment(
                      selected: _selectedView,
                      onChanged: (value) =>
                          setState(() => _selectedView = value),
                    ),
                    const SizedBox(height: 16),
                    _StatisticsContent(
                      transactions: transactions,
                      mapView: _selectedView == 1,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  double _total(
    List<TransactionWithDetails> transactions,
    TransactionType type,
  ) =>
      transactions
          .where((item) => item.transaction.type == type)
          .fold(0, (sum, item) => sum + item.transaction.amount);
}

class _PeriodSegment extends StatelessWidget {
  const _PeriodSegment({required this.period, required this.onChanged});

  final ReportPeriod period;
  final ValueChanged<ReportPeriod> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        height: 54,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFF1D1D21),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
            _SegmentItem(
              label: 'Tuần',
              selected: period == ReportPeriod.week,
              onTap: () => onChanged(ReportPeriod.week),
            ),
            _SegmentItem(
              label: 'Tháng',
              selected: period == ReportPeriod.month,
              onTap: () => onChanged(ReportPeriod.month),
            ),
            _SegmentItem(
              label: 'Năm',
              selected: period == ReportPeriod.year,
              onTap: () => onChanged(ReportPeriod.year),
            ),
          ],
        ),
      );
}

class _SegmentItem extends StatelessWidget {
  const _SegmentItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(25),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF6EADE5) : Colors.transparent,
              borderRadius: BorderRadius.circular(25),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : Colors.white54,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
        ),
      );
}

class _PeriodNavigator extends StatelessWidget {
  const _PeriodNavigator({
    required this.label,
    required this.onPrevious,
    required this.onNext,
  });

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          _CircleArrow(icon: Icons.chevron_left_rounded, onTap: onPrevious),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
            ),
          ),
          _CircleArrow(icon: Icons.chevron_right_rounded, onTap: onNext),
        ],
      );
}

class _CircleArrow extends StatelessWidget {
  const _CircleArrow({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onTap,
        icon: Icon(icon, size: 30),
        color: Colors.white60,
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFF1D1D21),
          fixedSize: const Size(52, 52),
        ),
      );
}

class _WalletFilters extends StatelessWidget {
  const _WalletFilters({
    required this.wallets,
    required this.selectedId,
    required this.onSelected,
  });

  final List<WalletModel> wallets;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 43,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            _WalletChip(
              label: 'Tất cả',
              icon: Icons.receipt_long_rounded,
              selected: selectedId == null,
              onTap: () => onSelected(null),
            ),
            ...wallets.map(
              (wallet) => Padding(
                padding: const EdgeInsets.only(left: 8),
                child: _WalletChip(
                  label: wallet.name,
                  icon: wallet.name.toLowerCase().contains('bank')
                      ? Icons.account_balance_rounded
                      : Icons.account_balance_wallet_rounded,
                  selected: selectedId == wallet.id,
                  onTap: () => onSelected(wallet.id),
                ),
              ),
            ),
          ],
        ),
      );
}

class _WalletChip extends StatelessWidget {
  const _WalletChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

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
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF6EADE5) : const Color(0xFF1D1D21),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected
                  ? const Color(0xFF6EADE5)
                  : Colors.white.withValues(alpha: .08),
            ),
          ),
          child: Row(
            children: [
              Icon(icon,
                  size: 18, color: selected ? Colors.white : Colors.white54),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white60,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({required this.income, required this.expense});

  final double income;
  final double expense;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _SummaryCard(
                  label: 'Thu nhập',
                  amount: income,
                  icon: Icons.south_west_rounded,
                  color: const Color(0xFF79D58B),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SummaryCard(
                  label: 'Chi tiêu',
                  amount: expense,
                  icon: Icons.north_east_rounded,
                  color: const Color(0xFFFF6B72),
                  outlined: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
            decoration: BoxDecoration(
              color: const Color(0xFF1D1D21),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Số dư', style: TextStyle(color: Colors.white60)),
                const SizedBox(height: 3),
                Text(
                  '${income - expense >= 0 ? '+' : ''}${FormatUtils.formatCurrency(income - expense)}',
                  style: TextStyle(
                    color: income - expense >= 0
                        ? const Color(0xFF79D58B)
                        : const Color(0xFFFF6B72),
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.amount,
    required this.icon,
    required this.color,
    this.outlined = false,
  });

  final String label;
  final double amount;
  final IconData icon;
  final Color color;
  final bool outlined;

  @override
  Widget build(BuildContext context) => Container(
        height: 82,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1D1D21),
          borderRadius: BorderRadius.circular(18),
          border:
              outlined ? Border.all(color: color.withValues(alpha: .55)) : null,
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: color.withValues(alpha: .18),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(color: color.withValues(alpha: .9))),
                  Text(
                    FormatUtils.formatCurrency(amount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: outlined ? color : Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _ComparisonSection extends StatelessWidget {
  const _ComparisonSection({
    required this.transactions,
    required this.anchor,
    required this.months,
    required this.expanded,
    required this.onToggle,
    required this.onMonthsChanged,
  });

  final List<TransactionWithDetails> transactions;
  final DateTime anchor;
  final int months;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<int> onMonthsChanged;

  @override
  Widget build(BuildContext context) {
    final monthStarts = List.generate(
      months,
      (index) => DateTime(anchor.year, anchor.month - months + index + 1, 1),
    );
    final values = monthStarts.map((month) {
      double income = 0;
      double expense = 0;
      for (final item in transactions) {
        final date = item.transaction.date;
        if (date.year != month.year || date.month != month.month) continue;
        if (item.transaction.type == TransactionType.income) {
          income += item.transaction.amount;
        } else {
          expense += item.transaction.amount;
        }
      }
      return (income: income, expense: expense);
    }).toList();
    final maxValue = values.fold<double>(
      0,
      (max, item) => [max, item.income, item.expense].reduce(
        (a, b) => a > b ? a : b,
      ),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1D1D21),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'So sánh theo tháng',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Thu nhập và chi tiêu qua các kỳ',
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: Colors.white54,
                ),
              ],
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final value in [3, 6, 9]) ...[
                  _MonthOption(
                    label: '$value tháng',
                    selected: months == value,
                    onTap: () => onMonthsChanged(value),
                  ),
                  if (value != 9) const SizedBox(width: 6),
                ],
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 190,
              child: maxValue <= 0
                  ? const Center(
                      child: Text(
                        'Chưa có dữ liệu so sánh',
                        style: TextStyle(color: Colors.white38),
                      ),
                    )
                  : BarChart(
                      BarChartData(
                        maxY: maxValue * 1.25,
                        alignment: BarChartAlignment.spaceAround,
                        gridData: FlGridData(
                          drawVerticalLine: false,
                          getDrawingHorizontalLine: (_) => FlLine(
                            color: Colors.white.withValues(alpha: .06),
                            strokeWidth: 1,
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, meta) {
                                final index = value.toInt();
                                if (index < 0 || index >= monthStarts.length) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 7),
                                  child: Text(
                                    'T${monthStarts[index].month}',
                                    style: const TextStyle(
                                      color: Colors.white38,
                                      fontSize: 10,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: List.generate(values.length, (index) {
                          final item = values[index];
                          return BarChartGroupData(
                            x: index,
                            barsSpace: 3,
                            barRods: [
                              BarChartRodData(
                                toY: item.income,
                                width: months > 6 ? 5 : 8,
                                color: const Color(0xFF79D58B),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              BarChartRodData(
                                toY: item.expense,
                                width: months > 6 ? 5 : 8,
                                color: const Color(0xFFFF6B72),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _LegendDot(color: Color(0xFF79D58B), label: 'Thu nhập'),
                SizedBox(width: 18),
                _LegendDot(color: Color(0xFFFF6B72), label: 'Chi tiêu'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MonthOption extends StatelessWidget {
  const _MonthOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF315A7C) : Colors.white10,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? const Color(0xFF8CC7F5) : Colors.white38,
              fontSize: 12,
            ),
          ),
        ),
      );
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(color: Colors.white38, fontSize: 11)),
        ],
      );
}

class _ViewSegment extends StatelessWidget {
  const _ViewSegment({required this.selected, required this.onChanged});

  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        height: 48,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFF1D1D21),
          borderRadius: BorderRadius.circular(25),
        ),
        child: Row(
          children: [
            _ViewItem(
              label: 'Danh mục',
              selected: selected == 0,
              onTap: () => onChanged(0),
            ),
            _ViewItem(
              label: 'Bản đồ',
              selected: selected == 1,
              onTap: () => onChanged(1),
            ),
          ],
        ),
      );
}

class _ViewItem extends StatelessWidget {
  const _ViewItem(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF6EADE5) : Colors.transparent,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : Colors.white60,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      );
}

class _StatisticsContent extends StatelessWidget {
  const _StatisticsContent({required this.transactions, required this.mapView});

  final List<TransactionWithDetails> transactions;
  final bool mapView;

  @override
  Widget build(BuildContext context) {
    final expenses = transactions
        .where((item) => item.transaction.type == TransactionType.expense)
        .toList();
    if (expenses.isEmpty && !mapView) return const _EmptyStatistics();

    final groups = <String, _CategoryTotal>{};
    for (final item in expenses) {
      final name = item.categoryName ?? 'Khác';
      final current = groups[name];
      groups[name] = _CategoryTotal(
        name: name,
        amount: (current?.amount ?? 0) + item.transaction.amount,
        icon: item.categoryIcon ?? 'category',
        color: item.categoryColor ?? '#6EADE5',
      );
    }
    final data = groups.values.toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));
    final total = data.fold<double>(0, (sum, item) => sum + item.amount);
    final located = expenses
        .where((item) =>
            item.transaction.latitude != null &&
            item.transaction.longitude != null)
        .toList();
    final mapCenter = located.isEmpty
        ? const LatLng(21.0285, 105.8542)
        : LatLng(
            located.first.transaction.latitude!,
            located.first.transaction.longitude!,
          );

    return Container(
      constraints: const BoxConstraints(minHeight: 310),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1D1D21),
        borderRadius: BorderRadius.circular(22),
      ),
      child: mapView
          ? SizedBox(
              height: 360,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(
                  children: [
                    FlutterMap(
                      options: MapOptions(
                        initialCenter: mapCenter,
                        initialZoom: located.isEmpty ? 5.5 : 14,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName:
                              'com.expensemanager.expense_manager',
                        ),
                        MarkerLayer(
                          markers: located.map((item) {
                            final color = parseColor(
                              item.categoryColor ?? '#6EADE5',
                            );
                            return Marker(
                              point: LatLng(
                                item.transaction.latitude!,
                                item.transaction.longitude!,
                              ),
                              width: 54,
                              height: 54,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF171719),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: color, width: 3),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black54,
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  iconFromName(
                                    item.categoryIcon ?? 'category',
                                  ),
                                  color: color,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                    if (located.isEmpty)
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          margin: const EdgeInsets.all(14),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xE6171719),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Text(
                            'Giao dịch mới sẽ tự lưu vị trí và xuất hiện tại đây',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                SizedBox(
                  height: 210,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          centerSpaceRadius: 56,
                          sectionsSpace: 3,
                          startDegreeOffset: -90,
                          sections: data.map((item) {
                            final ratio = item.amount / total;
                            return PieChartSectionData(
                              value: item.amount,
                              color: parseColor(item.color),
                              radius: 32,
                              showTitle: ratio >= .08,
                              title: '${(ratio * 100).round()}%',
                              titleStyle: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Chi tiêu',
                            style: TextStyle(color: Colors.white54),
                          ),
                          Text(
                            FormatUtils.formatCurrency(total),
                            style: const TextStyle(
                              color: Color(0xFFFF6B72),
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            '${expenses.length} giao dịch',
                            style: const TextStyle(
                              color: Colors.white38,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ...data.map((item) {
                  final ratio = item.amount / total;
                  final color = parseColor(item.color);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: color.withValues(alpha: .16),
                              child: Icon(iconFromName(item.icon),
                                  color: color, size: 19),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(item.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                            ),
                            Text(FormatUtils.formatCurrency(item.amount),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                          ],
                        ),
                        const SizedBox(height: 9),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 8,
                            backgroundColor:
                                Colors.white.withValues(alpha: .06),
                            valueColor: AlwaysStoppedAnimation(color),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
    );
  }
}

class _CategoryTotal {
  const _CategoryTotal({
    required this.name,
    required this.amount,
    required this.icon,
    required this.color,
  });

  final String name;
  final double amount;
  final String icon;
  final String color;
}

class _EmptyStatistics extends StatelessWidget {
  const _EmptyStatistics();

  @override
  Widget build(BuildContext context) => Container(
        height: 330,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF1D1D21),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.insert_chart_outlined_rounded,
                size: 58, color: Colors.white54),
            SizedBox(height: 15),
            Text('Chưa có dữ liệu',
                style: TextStyle(color: Colors.white54, fontSize: 20)),
          ],
        ),
      );
}

class _ScrollableMessage extends StatelessWidget {
  const _ScrollableMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.sizeOf(context).height * .7,
            child: Center(child: Text(message)),
          ),
        ],
      );
}
