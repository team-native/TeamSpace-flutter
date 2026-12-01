import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/models/finance_models.dart';
import 'package:teamspace/data/repositories/finance_repository.dart';
import 'package:teamspace/shared/widgets/state_views.dart';

Color _parseHex(String hex, Color fallback) {
  var value = hex.trim();
  if (value.isEmpty) return fallback;
  value = value.replaceFirst('#', '');
  if (value.length == 6) value = 'FF$value';
  final parsed = int.tryParse(value, radix: 16);
  return parsed == null ? fallback : Color(parsed);
}

String _defaultDesc(String poolId) {
  switch (poolId) {
    case 'operation':
      return '지금 사용할 수 있는 운영 자금';
    case 'reserve':
      return '다음 프로젝트를 위해 모아두는 자금';
    case 'dividend':
      return '기여도에 따라 배분되는 비율';
    default:
      return '자동으로 배분되는 자금';
  }
}

class FinanceCompositionScreen extends StatefulWidget {
  const FinanceCompositionScreen({super.key});

  @override
  State<FinanceCompositionScreen> createState() => _FinanceCompositionScreenState();
}

class _FinanceCompositionScreenState extends State<FinanceCompositionScreen> {
  FinanceSummary? _summary;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final summary = await FinanceRepository.instance.getSummary();
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFF6F7F9);
    const textDark = Color(0xFF191F28);
    const textGrey = Color(0xFF8B95A1);

    final pools = _summary?.pools ?? const <FinanceSummaryPool>[];
    final totalRatio = pools.fold<num>(0, (sum, p) => sum + p.ratio);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: Center(
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.fromBorderSide(
                  BorderSide(color: Color(0xFFE5E8EB)),
                ),
              ),
              child: const Icon(
                Icons.chevron_left_rounded,
                color: textDark,
                size: 20,
              ),
            ),
          ),
        ),
        title: const Text(
          '돈의 구성',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textDark,
          ),
        ),
      ),
      body: _isLoading
          ? const Padding(
        padding: EdgeInsets.all(20),
        child: SkeletonList(count: 3),
      )
          : _errorMessage != null
          ? ErrorStateView(
        title: '구성 정보를 불러오지 못했어요',
        message: _errorMessage,
        onRetry: _load,
      )
          : RefreshIndicator(
        onRefresh: _load,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                  boxShadow: [
                    BoxShadow(color: Color(0x0A000D1A), blurRadius: 6, offset: Offset(0, 2)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 💡 "몫 배분" → "풀 배분", "나누고" → "나뉘고"로 문구만 레퍼런스에 맞췄어요.
                    const Text(
                      '풀 배분',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: textGrey,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '들어온 돈은\n이렇게 나뉘고 있어요',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: textDark,
                        height: 1.4,
                        letterSpacing: -0.15,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // 도넛 차트
                    if (pools.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: EmptyStateView(
                          icon: Icons.pie_chart_outline_rounded,
                          title: '설정된 풀 배분 정보가 없어요',
                        ),
                      )
                    else ...[
                      Center(
                        child: SizedBox(
                          width: 160,
                          height: 160,
                          child: Stack(
                            children: [
                              CustomPaint(
                                size: const Size(160, 160),
                                painter: DonutChartPainter(
                                  segments: [
                                    for (final pool in pools)
                                      _Segment(
                                        ratio: totalRatio <= 0 ? 0 : pool.ratio / totalRatio,
                                        color: _parseHex(pool.colorHex, const Color(0xFF3182F6)),
                                      ),
                                  ],
                                ),
                              ),
                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${totalRatio.round()}%',
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: textDark,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    const Text(
                                      '자동 배분',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF8B95A1),
                                        fontWeight: FontWeight.normal,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (var i = 0; i < pools.length; i++) ...[
                        if (i > 0) const Divider(height: 1, color: Color(0xFFE5E8EB)),
                        _buildLegendRow(
                          accentColor: _parseHex(pools[i].colorHex, const Color(0xFF3182F6)),
                          title: pools[i].label,
                          desc: pools[i].note.isNotEmpty ? pools[i].note : _defaultDesc(pools[i].id),
                          percentage: '${pools[i].ratio}%',
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegendRow({
    required Color accentColor,
    required String title,
    required String desc,
    required String percentage,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191F28),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF8B95A1),
                  ),
                ),
              ],
            ),
          ),
          Text(
            percentage,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: accentColor,
            ),
          ),
        ],
      ),
    );
  }
}

class DonutChartPainter extends CustomPainter {
  final List<_Segment> segments;

  DonutChartPainter({required this.segments});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 14;
    const strokeWidth = 22.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    const gap = 0.06;

    double currentAngle = -pi / 2;

    // 💡 단색 호 + 평평한 끝 → 풀 색에서 옅은 색으로 번지는 그라데이션 호로 바꿨어요.
    // (각도·비율 계산 로직은 그대로)
    //
    // ⚠️ 수정 1: 처음엔 SweepGradient + 캔버스 회전으로 구현했는데, 그 방식이 각도
    // 계산을 꼬아서 운영풀(파랑)이 실제 비율보다 훨씬 크게, 배당풀(주황)은 훨씬
    // 작게 그려지는 버그가 있었어요. 그래서 각도 계산 없이, 각 구간의 시작점·끝점
    // 좌표를 직접 구해서 그 두 점을 잇는 직선 그라데이션(ui.Gradient.linear)을
    // 쓰는 방식으로 바꿨어요. 호를 그리는 각도(startAngle·sweep) 자체는 그대로라
    // 비율은 항상 정확해요.
    //
    // ⚠️ 수정 2: 끝을 StrokeCap.round(둥근 끝)로 했더니, 이 반지름(약 70px)·선
    // 굵기(22px) 기준으로 둥근 캡이 튀어나오는 각도(약 9도)가 구간 사이 간격(gap,
    // 약 3.4도)보다 훨씬 커서, 옆 구간의 둥근 끝이 간격을 덮어버려 흰 틈이 안 보이고
    // 색도 섞여 보였어요. 그래서 StrokeCap.butt(각진 끝)로 바꿔서, 레퍼런스처럼
    // 구간 사이에 얇고 또렷한 흰 간격이 보이게 했어요.
    for (final segment in segments) {
      if (segment.ratio <= 0) continue;
      final sweep = (2 * pi * segment.ratio) - gap;
      final clampedSweep = sweep < 0 ? 0.0 : sweep;
      final startAngle = currentAngle + (gap / 2);
      final endAngle = startAngle + clampedSweep;

      final startPoint = Offset(
        center.dx + radius * cos(startAngle),
        center.dy + radius * sin(startAngle),
      );
      final endPoint = Offset(
        center.dx + radius * cos(endAngle),
        center.dy + radius * sin(endAngle),
      );

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt
        ..shader = ui.Gradient.linear(
          startPoint,
          endPoint,
          [
            segment.color,
            Color.lerp(segment.color, Colors.white, 0.45)!,
          ],
        );

      canvas.drawArc(
        rect,
        startAngle,
        clampedSweep,
        false,
        paint,
      );

      currentAngle += (2 * pi * segment.ratio);
    }
  }

  @override
  bool shouldRepaint(covariant DonutChartPainter oldDelegate) => oldDelegate.segments != segments;
}

class _Segment {
  final double ratio;
  final Color color;
  _Segment({required this.ratio, required this.color});
}