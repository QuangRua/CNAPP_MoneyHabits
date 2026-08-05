import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_constants.dart';

/// Dịch vụ thông báo cục bộ
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _plugin.initialize(
      const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );

    _initialized = true;
  }

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.keyNotificationsEnabled) ?? true;
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keyNotificationsEnabled, enabled);
  }

  /// Gửi thông báo nhắc ngân sách vượt mức
  Future<void> showBudgetAlert({
    required String categoryName,
    required double spent,
    required double budget,
  }) async {
    if (!await isEnabled()) return;

    await _plugin.show(
      categoryName.hashCode,
      'Cảnh báo ngân sách',
      'Danh mục "$categoryName" đã chi ${spent.toStringAsFixed(0)} / ${budget.toStringAsFixed(0)} ₫',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'budget_channel',
          'Ngân sách',
          channelDescription: 'Thông báo vượt ngân sách',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  /// Nhắc nhở ghi chép chi tiêu hàng ngày
  Future<void> scheduleDailyReminder() async {
    if (!await isEnabled()) return;
    // Có thể mở rộng với timezone package cho lịch định kỳ
  }
}
