/// Hằng số toàn ứng dụng
class AppConstants {
  AppConstants._();

  static const String appName = 'Money Habits';
  static const String dbName = 'expense_manager.db';
  static const int dbVersion = 7;
  static const String currencySymbol = '₫';
  static const String defaultLocale = 'vi_VN';

  // SharedPreferences keys
  static const String keyOnboardingDone = 'onboarding_done';
  static const String keyLoggedInUserId = 'logged_in_user_id';
  static const String keyThemeMode = 'theme_mode';
  static const String keyNotificationsEnabled = 'notifications_enabled';
  static const String keyCurrency = 'currency';
}

/// Loại giao dịch
enum TransactionType { income, expense }

extension TransactionTypeX on TransactionType {
  String get label => this == TransactionType.income ? 'Thu nhập' : 'Chi tiêu';

  String get dbValue => name;
}

/// Khoảng thời gian báo cáo
enum ReportPeriod { day, week, month, year }

extension ReportPeriodX on ReportPeriod {
  String get label {
    switch (this) {
      case ReportPeriod.day:
        return 'Ngày';
      case ReportPeriod.week:
        return 'Tuần';
      case ReportPeriod.month:
        return 'Tháng';
      case ReportPeriod.year:
        return 'Năm';
    }
  }
}
