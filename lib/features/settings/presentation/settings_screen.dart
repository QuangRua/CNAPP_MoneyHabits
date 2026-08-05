import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_constants.dart';
import '../../../core/services/backup_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/theme_provider.dart';

/// Màn hình cài đặt
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: ListView(
        children: [
          const _SectionHeader(title: 'Giao diện'),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: const Text('Chế độ tối'),
            trailing: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                    value: ThemeMode.light, icon: Icon(Icons.light_mode)),
                ButtonSegment(
                    value: ThemeMode.dark, icon: Icon(Icons.dark_mode)),
                ButtonSegment(
                    value: ThemeMode.system, icon: Icon(Icons.settings)),
              ],
              selected: {themeMode},
              onSelectionChanged: (s) {
                ref.read(themeModeProvider.notifier).setThemeMode(s.first);
              },
            ),
          ),
          const _SectionHeader(title: 'Thông báo'),
          FutureBuilder<bool>(
            future: NotificationService.instance.isEnabled(),
            builder: (context, snapshot) {
              final enabled = snapshot.data ?? true;
              return SwitchListTile(
                secondary: const Icon(Icons.notifications_outlined),
                title: const Text('Thông báo cục bộ'),
                subtitle: const Text('Cảnh báo vượt ngân sách'),
                value: enabled,
                onChanged: (v) async {
                  await NotificationService.instance.setEnabled(v);
                  if (context.mounted) {
                    (context as Element).markNeedsBuild();
                  }
                },
              );
            },
          ),
          const _SectionHeader(title: 'Dữ liệu'),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: const Text('Sao lưu dữ liệu'),
            subtitle: const Text('Xuất file JSON backup'),
            onTap: () async {
              try {
                final file = await BackupService.instance.createBackup();
                await BackupService.instance.shareBackup(file);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Sao lưu thành công')),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Lỗi: $e')),
                  );
                }
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.restore_outlined),
            title: const Text('Khôi phục dữ liệu'),
            subtitle: const Text('Import từ file backup JSON'),
            onTap: () async {
              final result = await FilePicker.pickFiles(
                type: FileType.custom,
                allowedExtensions: ['json'],
              );
              if (result != null && result.files.single.path != null) {
                try {
                  await BackupService.instance.restoreFromFile(
                    File(result.files.single.path!),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Khôi phục thành công')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Lỗi: $e')),
                    );
                  }
                }
              }
            },
          ),
          const _SectionHeader(title: 'Ứng dụng'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Phiên bản'),
            subtitle: Text(AppConstants.appName),
            trailing: Text('1.0.0'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}
