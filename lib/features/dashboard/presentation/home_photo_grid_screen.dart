import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'dart:io';

import '../../../../core/utils/format_utils.dart';
import '../../../../core/theme/app_theme.dart';
import '../providers/app_data_providers.dart';

class HomePhotoGridScreen extends ConsumerWidget {
  const HomePhotoGridScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionsProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.circle, size: 8, color: AppTheme.accentGreen),
                      const SizedBox(width: 8),
                      Text(
                        'MONEY TRACKER • 01 / 05',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Snap it.',
                    style: Theme.of(context).textTheme.displayLarge,
                  ),
                  RichText(
                    text: TextSpan(
                      style: Theme.of(context).textTheme.displayLarge,
                      children: const [
                        TextSpan(text: 'Track '),
                        TextSpan(
                          text: 'every',
                          style: TextStyle(color: AppTheme.accentBlue),
                        ),
                      ],
                    ),
                  ),
                  RichText(
                    text: TextSpan(
                      style: Theme.of(context).textTheme.displayLarge,
                      children: const [
                        TextSpan(text: 'money', style: TextStyle(color: AppTheme.accentGreen)),
                        TextSpan(text: '.'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Photo-first expense logging. Every receipt, coffee, and grocery run — all in one tap.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            Expanded(
              child: transactionsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Lỗi: $e')),
                data: (items) {
                  if (items.isEmpty) {
                    return const Center(child: Text('Chưa có dữ liệu'));
                  }
                  return MasonryGridView.count(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final t = item.transaction;
                      
                      // Hiển thị ảnh nếu có, ngược lại hiển thị màu danh mục
                      final hasPhoto = t.photoPath != null && t.photoPath!.isNotEmpty;

                      return Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: AppTheme.cardColor,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          children: [
                            if (hasPhoto)
                              Image.file(
                                File(t.photoPath!),
                                fit: BoxFit.cover,
                                width: double.infinity,
                                // Random height for masonry effect
                                height: 100.0 + (index % 3) * 40,
                                errorBuilder: (_, __, ___) => Container(
                                  height: 120,
                                  color: Colors.grey.withValues(alpha: 0.2),
                                  child: const Icon(Icons.broken_image, color: Colors.white54),
                                ),
                              )
                            else
                              Container(
                                height: 120,
                                color: Colors.primaries[index % Colors.primaries.length].withValues(alpha: 0.3),
                                child: Center(
                                  child: Icon(
                                    Icons.receipt_long,
                                    color: Colors.white.withValues(alpha: 0.5),
                                    size: 32,
                                  ),
                                ),
                              ),
                            
                            // Price overlay
                            Positioned(
                              left: 8,
                              bottom: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.6),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  FormatUtils.formatCurrency(t.amount),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
