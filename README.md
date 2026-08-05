# Money Habits

Ứng dụng quản lý thói quen chi tiêu cá nhân xây dựng bằng **Flutter**, tuân thủ **Clean Architecture** với **Riverpod**, **SQLite (sqflite)**, **Material Design 3**.

## Tính năng

- Splash & Onboarding
- Đăng nhập, đăng ký, quên mật khẩu (xác thực local)
- Dashboard: tổng thu, tổng chi, số dư, biểu đồ tròn
- CRUD giao dịch (thu/chi) với swipe delete
- CRUD danh mục, ví tiền
- Báo cáo theo ngày/tuần/tháng/năm
- Tìm kiếm và lọc giao dịch
- Ngân sách theo danh mục + cảnh báo
- Mục tiêu tiết kiệm
- Thông báo cục bộ
- Hồ sơ người dùng
- Cài đặt (Light/Dark mode)
- Backup/Restore JSON
- Export PDF, Excel, CSV

## Cấu trúc thư mục

```
lib/
├── core/
│   ├── config/          # Hằng số, enum
│   ├── providers/       # Dependency Injection (Riverpod)
│   ├── services/        # Database, Export, Backup, Notification
│   ├── theme/           # Material 3 theme
│   ├── utils/           # Format, Auth helpers
│   └── widgets/         # Shimmer, Empty state, Common widgets
├── features/
│   ├── auth/
│   ├── splash/
│   ├── onboarding/
│   ├── dashboard/
│   ├── transactions/
│   ├── statistics/
│   ├── wallets/
│   ├── categories/
│   ├── budget/
│   ├── saving_goals/
│   ├── profile/
│   └── settings/
├── models/
├── repositories/
└── routes/
```

## Yêu cầu

- Flutter SDK >= 3.2.0
- Dart >= 3.2.0

## Cài đặt & chạy

```bash
cd expense_manager

# Tạo cấu trúc platform (Android/iOS) nếu chưa có — bắt buộc lần đầu
flutter create . --org com.moneyhabits

# Cài dependencies
flutter pub get

# Chạy ứng dụng
flutter run
```

> **Lưu ý:** Thư mục `android/` và `ios/` được tạo bởi lệnh `flutter create`. Nếu chưa cài Flutter SDK, tải tại [flutter.dev](https://flutter.dev/docs/get-started/install).

## Chạy test

```bash
flutter test
```

## Packages chính

| Package | Mục đích |
|---------|----------|
| flutter_riverpod | State management |
| go_router | Navigation |
| sqflite | SQLite database |
| fl_chart | Biểu đồ |
| google_fonts | Typography |
| flutter_slidable | Swipe actions |
| pdf / excel | Export báo cáo |
| flutter_local_notifications | Thông báo cục bộ |

## Kiến trúc

```
Presentation (UI) → Providers (Riverpod) → Repositories → Database (SQLite)
```

- **Repository Pattern**: Tách biệt logic dữ liệu khỏi UI
- **Dependency Injection**: Riverpod providers inject repositories
- **Clean Architecture**: Models, Repositories, Features tách layer rõ ràng

## Ghi chú

- Dữ liệu lưu cục bộ trên thiết bị (SQLite + SharedPreferences)
- Mật khẩu được hash SHA-256 trước khi lưu
- Đăng ký tài khoản mới sẽ tự tạo danh mục và ví mặc định
