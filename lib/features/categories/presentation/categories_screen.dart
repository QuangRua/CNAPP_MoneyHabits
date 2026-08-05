import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/app_constants.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../models/category_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/providers/app_data_providers.dart';

/// Màn hình quản lý danh mục
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Danh mục'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Chi tiêu'),
              Tab(text: 'Thu nhập'),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () => _showCategoryDialog(context, ref),
            ),
          ],
        ),
        body: categoriesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Lỗi: $e')),
          data: (categories) {
            if (categories.isEmpty) {
              return EmptyStateWidget(
                icon: Icons.category_outlined,
                title: 'Chưa có danh mục',
                action: FilledButton(
                  onPressed: () => _showCategoryDialog(context, ref),
                  child: const Text('Thêm danh mục'),
                ),
              );
            }

            return TabBarView(
              children: [
                _CategoryList(
                  categories: categories
                      .where((c) => c.type == TransactionType.expense)
                      .toList(),
                  ref: ref,
                ),
                _CategoryList(
                  categories: categories
                      .where((c) => c.type == TransactionType.income)
                      .toList(),
                  ref: ref,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _showCategoryDialog(
    BuildContext context,
    WidgetRef ref, {
    CategoryModel? category,
    TransactionType type = TransactionType.expense,
  }) {
    final nameController = TextEditingController(text: category?.name ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(category == null ? 'Thêm danh mục' : 'Sửa danh mục'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(labelText: 'Tên danh mục'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () async {
              final user = ref.read(authStateProvider).valueOrNull;
              if (user == null) return;

              final model = CategoryModel(
                id: category?.id ?? const Uuid().v4(),
                userId: user.id,
                name: nameController.text,
                type: category?.type ?? type,
              );

              final repo = ref.read(categoryRepositoryProvider);
              if (category == null) {
                await repo.create(model);
              } else {
                await repo.update(model);
              }
              ref.invalidate(categoriesProvider);
              if (context.mounted) Navigator.pop(ctx);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }
}

class _CategoryList extends StatelessWidget {
  const _CategoryList({required this.categories, required this.ref});

  final List<CategoryModel> categories;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: categories.length,
      itemBuilder: (context, index) {
        final category = categories[index];
        final color = parseColor(category.color);
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(iconFromName(category.icon), color: color),
            ),
            title: Text(category.name),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await ref
                    .read(categoryRepositoryProvider)
                    .delete(category.id);
                ref.invalidate(categoriesProvider);
              },
            ),
          ),
        );
      },
    );
  }
}
