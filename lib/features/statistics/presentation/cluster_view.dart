import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../dashboard/providers/app_data_providers.dart';
import '../../../../core/theme/app_theme.dart';

class ClusterView extends ConsumerWidget {
  const ClusterView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final breakdownAsync = ref.watch(categoryBreakdownProvider);

    return breakdownAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Lỗi: $e')),
      data: (data) {
        if (data.isEmpty) {
          return const Center(
              child: Text('Chưa có dữ liệu giao dịch',
                  style: TextStyle(color: AppTheme.textSecondary)));
        }

        // Tạo giao diện bong bóng giả lập (mock layout)
        return SizedBox(
          height: 350,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Vẽ các vòng tròn đứt nét làm nền
              Positioned.fill(
                child: CustomPaint(
                  painter: _DashedCirclesPainter(),
                ),
              ),

              // Bubble Trung tâm (ví dụ: Ăn uống)
              _buildBubble(
                label: 'Ăn uống',
                amount: '2.3M',
                color: AppTheme.accentBlue,
                size: 110,
                x: 0,
                y: -30,
              ),

              // Bubble 2 (Ví dụ: Di chuyển)
              _buildBubble(
                label: 'Di chuyển',
                amount: '544K',
                color: AppTheme.accentGreen,
                size: 80,
                x: -90,
                y: 50,
              ),

              // Bubble 3 (Ví dụ: Mua sắm)
              _buildBubble(
                label: 'Mua sắm',
                amount: '1.1M',
                color: Colors.pinkAccent,
                size: 90,
                x: 90,
                y: 60,
              ),

              // Bubble 4 (Ví dụ: Nhà cửa)
              _buildBubble(
                label: 'Công việc',
                amount: '88K',
                color: Colors.purpleAccent,
                size: 70,
                x: -60,
                y: -120,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBubble({
    required String label,
    required String amount,
    required Color color,
    required double size,
    required double x,
    required double y,
  }) {
    return Transform.translate(
      offset: Offset(x, y),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppTheme.cardColor,
          shape: BoxShape.circle,
          border: Border.all(color: color.withValues(alpha: 0.5), width: 2),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.1),
              blurRadius: 10,
              spreadRadius: 2,
            )
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.category, color: color, size: size * 0.25),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                  color: color,
                  fontSize: size * 0.12,
                  fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            Text(
              amount,
              style: TextStyle(
                  color: AppTheme.textSecondary, fontSize: size * 0.1),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedCirclesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final center = Offset(size.width / 2, size.height / 2);

    // Draw simple circles instead of dashed for performance in this mock
    canvas.drawCircle(center, 80, paint);
    canvas.drawCircle(center, 140, paint);
    canvas.drawCircle(center, 200, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
