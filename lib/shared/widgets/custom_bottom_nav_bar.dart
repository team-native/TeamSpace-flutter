import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../app/router.dart';

class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final Function(int)? onTap;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    this.onTap,
  });

  void _handleTap(BuildContext context, int index) {
    // 이미 현재 선택된 탭을 다시 누른 경우 불필요한 재이동 방지
    if (currentIndex == index) return;

    if (onTap != null) {
      onTap!(index);
    } else {
      switch (index) {
        case 0:
          context.go(AppRoutes.home);
          break;
        case 1:
          context.go(AppRoutes.financeDashboard);
          break;
        case 2:
          context.go(AppRoutes.approvalList);
          break;
        case 3:
          context.go(AppRoutes.documentList);
          break;
        case 4:
          context.go(AppRoutes.workspace);
          break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF2F80ED);
    const textGrey = Color(0xFF9CA3AF);

    // 💡 '재무' 아이콘은 Material 기본 아이콘 중엔 축(L자)이 있는 꺾은선 그래프가 없어서,
    // 시안과 똑같이 보이도록 CustomPaint로 직접 그렸어요. 나머지는 outline 계열로 맞췄어요.
    final List<_NavItem> items = [
      _NavItem(
        label: '홈',
        iconBuilder: (color) => Icon(Icons.home_outlined, size: 20, color: color),
      ),
      _NavItem(
        label: '재무',
        iconBuilder: (color) => _FinanceChartIcon(size: 20, color: color),
      ),
      _NavItem(
        label: '결재',
        iconBuilder: (color) =>
            Icon(Icons.assignment_turned_in_outlined, size: 20, color: color),
      ),
      _NavItem(
        label: '문서함',
        iconBuilder: (color) => Icon(Icons.folder_outlined, size: 20, color: color),
      ),
      _NavItem(
        label: '내 공간',
        iconBuilder: (color) => Icon(Icons.person_outline, size: 20, color: color),
      ),
    ];

    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: 16,
        top: 4,
      ),
      child: SafeArea(
        top: false,
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(items.length, (index) {
              final isSelected = currentIndex == index;
              final item = items[index];
              final iconColor = isSelected ? Colors.white : textGrey;

              return Expanded(
                child: GestureDetector(
                  onTap: () => _handleTap(context, index),
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: isSelected
                        ? BoxDecoration(
                      color: primaryBlue,
                      borderRadius: BorderRadius.circular(24),
                    )
                        : null,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        item.iconBuilder(iconColor),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: iconColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final String label;
  final Widget Function(Color color) iconBuilder;

  _NavItem({required this.label, required this.iconBuilder});
}

/// 축(L자) + 꺾은선(저점 → 작은 봉우리 → 살짝 하강 → 큰 봉우리) 형태의 '재무' 아이콘.
/// Material 기본 아이콘 세트엔 이 모양이 없어서 직접 그렸어요.
class _FinanceChartIcon extends StatelessWidget {
  final double size;
  final Color color;

  const _FinanceChartIcon({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _FinanceChartPainter(color: color),
    );
  }
}

class _FinanceChartPainter extends CustomPainter {
  final Color color;

  _FinanceChartPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width * 0.1
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // 축 (세로선 + 가로선, L자 모양)
    canvas.drawLine(Offset(w * 0.16, h * 0.06), Offset(w * 0.16, h * 0.88), paint);
    canvas.drawLine(Offset(w * 0.16, h * 0.88), Offset(w * 0.94, h * 0.88), paint);

    // 꺾은선 그래프: 저점 → 작은 봉우리 → 살짝 하강 → 큰 봉우리
    final path = Path()
      ..moveTo(w * 0.30, h * 0.70)
      ..lineTo(w * 0.50, h * 0.46)
      ..lineTo(w * 0.62, h * 0.56)
      ..lineTo(w * 0.86, h * 0.20);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _FinanceChartPainter oldDelegate) =>
      oldDelegate.color != color;
}