import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../repositories/auth_repository.dart';
import '../../repositories/budget_repository.dart';
import '../../repositories/category_repository.dart';
import '../../repositories/finance_repository.dart';
import '../../repositories/saving_goal_repository.dart';
import '../../repositories/transaction_repository.dart';
import '../../repositories/wallet_repository.dart';
import '../services/database_service.dart';
import '../services/location_service.dart';
import '../services/calculator_service.dart';
import '../services/quick_transaction_service.dart';

// --- Dependency Injection ---

final databaseServiceProvider = Provider<DatabaseService>((ref) {
  return DatabaseService.instance;
});

final locationServiceProvider = Provider<LocationService>((ref) {
  return const LocationService();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(databaseServiceProvider));
});

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  return WalletRepository(ref.watch(databaseServiceProvider));
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(databaseServiceProvider));
});

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  return FinanceRepository(ref.watch(databaseServiceProvider));
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(databaseServiceProvider));
});

final calculatorServiceProvider = Provider<CalculatorService>((ref) {
  return const CalculatorService();
});

final quickTransactionServiceProvider =
    Provider<QuickTransactionService>((ref) {
  return QuickTransactionService(ref.watch(transactionRepositoryProvider));
});

final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepository(
    ref.watch(databaseServiceProvider),
    ref.watch(transactionRepositoryProvider),
  );
});

final savingGoalRepositoryProvider = Provider<SavingGoalRepository>((ref) {
  return SavingGoalRepository(ref.watch(databaseServiceProvider));
});
