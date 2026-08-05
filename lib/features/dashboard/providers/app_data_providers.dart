import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_constants.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/utils/format_utils.dart';
import '../../../models/budget_model.dart';
import '../../../models/category_model.dart';
import '../../../models/finance_item_model.dart';
import '../../../models/saving_goal_model.dart';
import '../../../models/transaction_model.dart';
import '../../../models/wallet_model.dart';
import '../../../models/wallet_transfer_model.dart';
import '../../auth/providers/auth_provider.dart';

/// Provider danh sách giao dịch
final transactionsProvider =
    FutureProvider.autoDispose<List<TransactionWithDetails>>((ref) async {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return [];
  return ref.read(transactionRepositoryProvider).getAllWithDetails(user.id);
});

/// Provider bộ lọc giao dịch
final transactionFilterProvider = StateProvider<TransactionFilter>((ref) {
  return const TransactionFilter();
});

class TransactionFilter {
  const TransactionFilter({
    this.query,
    this.type,
    this.categoryId,
    this.walletId,
    this.startDate,
    this.endDate,
  });

  final String? query;
  final TransactionType? type;
  final String? categoryId;
  final String? walletId;
  final DateTime? startDate;
  final DateTime? endDate;

  TransactionFilter copyWith({
    String? query,
    TransactionType? type,
    String? categoryId,
    String? walletId,
    DateTime? startDate,
    DateTime? endDate,
    bool clearType = false,
    bool clearCategory = false,
    bool clearWallet = false,
  }) {
    return TransactionFilter(
      query: query ?? this.query,
      type: clearType ? null : (type ?? this.type),
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      walletId: clearWallet ? null : (walletId ?? this.walletId),
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
    );
  }
}

final filteredTransactionsProvider =
    FutureProvider.autoDispose<List<TransactionWithDetails>>((ref) async {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return [];

  final filter = ref.watch(transactionFilterProvider);
  return ref.read(transactionRepositoryProvider).search(
        userId: user.id,
        query: filter.query,
        type: filter.type,
        categoryId: filter.categoryId,
        walletId: filter.walletId,
        startDate: filter.startDate,
        endDate: filter.endDate,
      );
});

/// Provider tổng quan dashboard
final dashboardSummaryProvider =
    FutureProvider.autoDispose<DashboardSummary>((ref) async {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) {
    return const DashboardSummary(
      totalIncome: 0,
      totalExpense: 0,
      balance: 0,
      walletBalance: 0,
    );
  }

  final repo = ref.read(transactionRepositoryProvider);
  final walletRepo = ref.read(walletRepositoryProvider);
  final now = DateTime.now();
  final start = FormatUtils.startOfMonth(now);
  final end = FormatUtils.endOfMonth(now);

  final income = await repo.getTotalByType(
    userId: user.id,
    type: TransactionType.income,
    start: start,
    end: end,
  );
  final expense = await repo.getTotalByType(
    userId: user.id,
    type: TransactionType.expense,
    start: start,
    end: end,
  );
  final walletBalance = await walletRepo.getTotalBalance(user.id);

  return DashboardSummary(
    totalIncome: income,
    totalExpense: expense,
    balance: income - expense,
    walletBalance: walletBalance,
  );
});

class DashboardSummary {
  const DashboardSummary({
    required this.totalIncome,
    required this.totalExpense,
    required this.balance,
    required this.walletBalance,
  });

  final double totalIncome;
  final double totalExpense;
  final double balance;
  final double walletBalance;
}

/// Provider biểu đồ chi tiêu theo danh mục
final categoryBreakdownProvider =
    FutureProvider.autoDispose<Map<String, double>>((ref) async {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return {};

  final now = DateTime.now();
  return ref.read(transactionRepositoryProvider).getCategoryBreakdown(
        userId: user.id,
        type: TransactionType.expense,
        start: FormatUtils.startOfMonth(now),
        end: FormatUtils.endOfMonth(now),
      );
});

/// Provider ví
final walletsProvider =
    FutureProvider.autoDispose<List<WalletModel>>((ref) async {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return [];
  return ref.read(walletRepositoryProvider).getAll(user.id);
});

final financeItemsProvider =
    FutureProvider.autoDispose<List<FinanceItemModel>>((ref) async {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return [];
  return ref.read(financeRepositoryProvider).getAll(user.id);
});

final walletTransfersProvider =
    FutureProvider.autoDispose<List<WalletTransferModel>>((ref) async {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return [];
  return ref.read(walletRepositoryProvider).getTransfers(user.id);
});

/// Provider danh mục
final categoriesProvider =
    FutureProvider.autoDispose<List<CategoryModel>>((ref) async {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return [];
  return ref.read(categoryRepositoryProvider).getAll(user.id);
});

/// Provider ngân sách
final budgetsProvider =
    FutureProvider.autoDispose<List<BudgetWithSpent>>((ref) async {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return [];
  return ref.read(budgetRepositoryProvider).getAllWithSpent(user.id);
});

/// Provider mục tiêu tiết kiệm
final savingGoalsProvider =
    FutureProvider.autoDispose<List<SavingGoalModel>>((ref) async {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return [];
  return ref.read(savingGoalRepositoryProvider).getAll(user.id);
});

/// Provider kỳ báo cáo
final reportPeriodProvider =
    StateProvider<ReportPeriod>((ref) => ReportPeriod.month);

/// Provider dữ liệu báo cáo
final reportDataProvider = FutureProvider.autoDispose<ReportData>((ref) async {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) {
    return const ReportData(totalIncome: 0, totalExpense: 0, transactions: []);
  }

  final period = ref.watch(reportPeriodProvider);
  final now = DateTime.now();
  late DateTime start;
  late DateTime end;

  switch (period) {
    case ReportPeriod.day:
      start = FormatUtils.startOfDay(now);
      end = FormatUtils.endOfDay(now);
    case ReportPeriod.week:
      start = FormatUtils.startOfWeek(now);
      end = FormatUtils.endOfWeek(now);
    case ReportPeriod.month:
      start = FormatUtils.startOfMonth(now);
      end = FormatUtils.endOfMonth(now);
    case ReportPeriod.year:
      start = FormatUtils.startOfYear(now);
      end = FormatUtils.endOfYear(now);
  }

  final repo = ref.read(transactionRepositoryProvider);
  final income = await repo.getTotalByType(
    userId: user.id,
    type: TransactionType.income,
    start: start,
    end: end,
  );
  final expense = await repo.getTotalByType(
    userId: user.id,
    type: TransactionType.expense,
    start: start,
    end: end,
  );
  final transactions = await repo.search(
    userId: user.id,
    startDate: start,
    endDate: end,
  );

  return ReportData(
    totalIncome: income,
    totalExpense: expense,
    transactions: transactions,
    start: start,
    end: end,
  );
});

class ReportData {
  const ReportData({
    required this.totalIncome,
    required this.totalExpense,
    required this.transactions,
    this.start,
    this.end,
  });

  final double totalIncome;
  final double totalExpense;
  final List<TransactionWithDetails> transactions;
  final DateTime? start;
  final DateTime? end;

  double get balance => totalIncome - totalExpense;
}
