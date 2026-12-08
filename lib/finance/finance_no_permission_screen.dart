import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../app/router.dart';
import '../shared/widgets/custom_bottom_nav_bar.dart';
import '../shared/widgets/state_views.dart';
import '../core/network/api_exception.dart';
import '../data/models/project_models.dart';
import '../data/repositories/project_repository.dart';

/// 재정 권한 없는 사람용 화면
/// - GET /finance/public-summary (금액은 안 보여주고, 서버가 가진 전체 구조는 같아요)
/// - GET /projects (금액 없이도 볼 수 있는 프로젝트 목록 · 상태)
/// 💡 금액은 설계상 끝까지 마스킹해요. "이번 달 입금" 건수는 재정 권한 없이는 서버가 안 줘서
///    진행 중/신규 수주 두 통계만 실데이터로 채우고, 입금 건수는 예시값으로 남겨 둬요.
class FinanceNoPermissionScreen extends StatefulWidget {
  const FinanceNoPermissionScreen({super.key});

  @override
  State<FinanceNoPermissionScreen> createState() => _FinanceNoPermissionScreenState();
}

class _FinanceNoPermissionScreenState extends State<FinanceNoPermissionScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Project> _projects = const [];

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
      final page = await ProjectRepository.instance.getProjects(limit: 50, sort: 'recent');
      if (!mounted) return;
      setState(() {
        _projects = page.items;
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
    const primaryBlue = Color(0xFF3182F6);
    const textDark = Color(0xFF191F28);
    const textGrey = Color(0xFF4E5968);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: Center(
          child: GestureDetector(
            onTap: () {
              // 💡 이전 스택이 있으면 뒤로가기, 없으면 홈 화면으로 안전하게 이동
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(AppRoutes.home);
              }
            },
            child: Container(
              width: 34,
              height: 34,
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
                size: 18,
              ),
            ),
          ),
        ),
        title: const Text(
          '재무',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textDark,
          ),
        ),
      ),
      body: SafeArea(child: _buildBody(context, primaryBlue, textDark, textGrey)),

      // 5. 공통 BottomNavBar 적용
      bottomNavigationBar: const CustomBottomNavBar(currentIndex: 1),
    );
  }

  Widget _buildBody(
    BuildContext context,
    Color primaryBlue,
    Color textDark,
    Color textGrey,
  ) {
    if (_isLoading) {
      return const Padding(padding: EdgeInsets.all(20), child: SkeletonList(count: 4));
    }
    if (_errorMessage != null) {
      return ErrorStateView(title: '불러오지 못했어요', message: _errorMessage, onRetry: _load);
    }

    final inProgress = _projects.where((p) => p.status == ProjectStatusText.inProgress).length;
    final now = DateTime.now();
    final newThisMonth = _projects
        .where((p) => p.start != null && p.start!.year == now.year && p.start!.month == now.month)
        .length;
    final rows = _projects.take(3).toList();

    return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // 1. 재정 권한 안내 상단 대표 카드
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.all(Radius.circular(20)),
                boxShadow: [
                  BoxShadow(color: Color(0x0A000D1A), blurRadius: 10, offset: Offset(0, 6)),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEEF1F6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lock_outline_rounded,
                      color: Color(0xFF4E5968),
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '금액은 재정 권한이 있는\n팀원에게만 보여요',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: textDark,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '프로젝트 진행 현황과 건수는\n권한 없이도 확인할 수 있어요.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: textGrey,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 2. 3연속 현황 요약 카드
            Row(
              children: [
                Expanded(
                  child: _buildSummaryCard(
                    title: '진행 중인\n프로젝트',
                    value: '$inProgress건',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSummaryCard(
                    title: '이번 달\n신규 수주',
                    value: '$newThisMonth건',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSummaryCard(
                    title: '이번 달 입금',
                    value: '-건',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 3. 프로젝트별 금액 (마스킹 금액) 카드
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.all(Radius.circular(20)),
                boxShadow: [
                  BoxShadow(color: Color(0x0A000D1A), blurRadius: 10, offset: Offset(0, 6)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '프로젝트별 금액',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        '표시할 프로젝트가 없어요.',
                        style: TextStyle(fontSize: 13, color: Color(0xFF8B95A1)),
                      ),
                    )
                  else
                    for (int i = 0; i < rows.length; i++) ...[
                      if (i > 0) const Divider(height: 24, color: Color(0xFFE5E8EB)),
                      _buildProjectRow(
                        title: rows[i].name,
                        badgeText: rows[i].status,
                        isCompleted: rows[i].isCompleted,
                        maskedAmount: '***,***원',
                      ),
                    ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 4. 재무 열람 권한 문의하기 외곽선 버튼
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                onPressed: () => context.push(AppRoutes.permissionInfo),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFC9D6F5), width: 1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  '재무 열람 권한 문의하기',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: primaryBlue,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.all(Radius.circular(20)),
        boxShadow: [
          BoxShadow(color: Color(0x0A000D1A), blurRadius: 10, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF4E5968),
              height: 1.3,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF191F28),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectRow({
    required String title,
    required String badgeText,
    required bool isCompleted,
    required String maskedAmount,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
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
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isCompleted
                      ? const Color(0xFFF2F2F1)
                      : const Color(0xFFF1F6FE),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isCompleted
                        ? const Color(0xFF2E9A69)
                        : const Color(0xFF3182F6),
                  ),
                ),
              ),
            ],
          ),
        ),
        Text(
          maskedAmount,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Color(0xFF4E5968),
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}