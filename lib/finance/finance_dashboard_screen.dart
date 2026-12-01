import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../app/router.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/models/finance_models.dart';
import 'package:teamspace/data/repositories/finance_repository.dart';
import 'package:teamspace/data/repositories/home_repository.dart';
import 'package:teamspace/shared/widgets/state_views.dart';

Color _parseHex(String hex, Color fallback) {
  var value = hex.trim();
  if (value.isEmpty) return fallback;
  value = value.replaceFirst('#', '');
  if (value.length == 6) value = 'FF$value';
  final parsed = int.tryParse(value, radix: 16);
  return parsed == null ? fallback : Color(parsed);
}

class FinanceDashboardScreen extends StatefulWidget {
  const FinanceDashboardScreen({super.key});

  @override
  State<FinanceDashboardScreen> createState() => _FinanceDashboardScreenState();
}

class _FinanceDashboardScreenState extends State<FinanceDashboardScreen> {
  static final NumberFormat _money = NumberFormat.decimalPattern('ko_KR');
  static final DateFormat _timeFmt = DateFormat('HH:mm');

  FinanceSummary? _summary;
  bool _isLoading = true;
  String? _errorMessage;
  bool _canManage = false; // Admin · FA만 재무 설정 수정 가능

  @override
  void initState() {
    super.initState();
    _load();
    _loadPermission();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final summary = await FinanceRepository.instance.getSummary();
      if (!mounted) return;
      hasFinancePermission = summary.canViewDetails;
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

  Future<void> _loadPermission() async {
    try {
      final me = await HomeRepository.instance.getMe();
      if (!mounted) return;
      setState(() => _canManage = me.hasRole('admin') || me.hasRole('fa'));
    } on ApiException {
      // 권한 조회에 실패해도 대시보드는 그대로 보여주고, 설정 아이콘만 숨겨요.
    }
  }

  Future<void> _openSettingsForm() async {
    final changed = await context.push<bool>(AppRoutes.financeSettingsForm);
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFF6F7F9);
    const primaryBlue = Color(0xFF3182F6);
    const textDark = Color(0xFF191F28);
    const textGrey = Color(0xFF868991);
    const textGrey2 = Color(0xFF4E5968);

    final summary = _summary;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        title: const Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '재무',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: textDark,
            ),
          ),
        ),
        actions: [
          if (_canManage)
            IconButton(
              icon: const Icon(Icons.settings_outlined, color: textDark, size: 22),
              onPressed: _openSettingsForm,
            ),
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F3F3),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Text(
                  summary?.period ?? '이번 달',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: textGrey2,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: textGrey2,
                  size: 16,
                ),
              ],
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Padding(
        padding: EdgeInsets.all(20),
        child: SkeletonList(count: 4),
      )
          : _errorMessage != null
          ? ErrorStateView(
        title: '재무 정보를 불러오지 못했어요',
        message: _errorMessage,
        onRetry: _load,
      )
          : RefreshIndicator(
        onRefresh: _load,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. 이번 달 외주 수금액 풀 배분 카드
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.all(Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x1E000D1A),
                      blurRadius: 14,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: const [
                            CircleAvatar(
                              radius: 3,
                              backgroundColor: primaryBlue,
                            ),
                            SizedBox(width: 6),
                            Text(
                              '이번 달 외주 수금액',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: textGrey2,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F3F3),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            '은행 연동',
                            style: TextStyle(
                              fontSize: 10,
                              color: textGrey,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          _money.format(summary?.figures.externalReceipts ?? 0),
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.bold,
                            color: textDark,
                            letterSpacing: -1.02,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          '원',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: textDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '확정 · 예정 수금을 세 개의 풀로 자동 배분해요',
                      style: TextStyle(
                        fontSize: 12,
                        color: textGrey,
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (summary != null && summary.pools.isNotEmpty) ...[
                      // 분할 프로그레스 바
                      // 💡 세 구간을 하나로 붙어 보이는 막대가 아니라, 각 풀마다
                      // 알약 모양으로 떨어뜨리고 안쪽은 풀 색 → 옅은 색 그라데이션으로
                      // 바꿨어요. 배분 비율 계산(flex)은 그대로예요.
                      SizedBox(
                        height: 7,
                        child: Row(
                          children: [
                            for (var i = 0; i < summary.pools.length; i++) ...[
                              if (i > 0) const SizedBox(width: 2),
                              Expanded(
                                flex: (summary.pools[i].ratio * 10).round().clamp(1, 1000),
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    gradient: LinearGradient(
                                      begin: Alignment.centerLeft,
                                      end: Alignment.centerRight,
                                      colors: [
                                        _parseHex(summary.pools[i].colorHex, primaryBlue),
                                        Color.lerp(
                                          _parseHex(summary.pools[i].colorHex, primaryBlue),
                                          Colors.white,
                                          0.5,
                                        )!,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      for (var i = 0; i < summary.pools.length; i++) ...[
                        if (i > 0) const SizedBox(height: 14),
                        _buildPoolRow(
                          dotColor: _parseHex(summary.pools[i].colorHex, primaryBlue),
                          label: summary.pools[i].label,
                          amount: '${_money.format(summary.pools[i].amount)}원',
                          percent: '${summary.pools[i].ratio}%',
                        ),
                      ],
                    ] else
                      const Text(
                        '설정된 풀 배분 정보가 없어요.',
                        style: TextStyle(fontSize: 12, color: textGrey),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // 2. 돈의 흐름을 요약했어요 섹션
              const Text(
                '돈의 흐름을 요약했어요',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: textDark,
                  letterSpacing: -0.15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                summary?.lastSyncedAt != null
                    ? '은행 입금 반영 · ${_timeFmt.format(summary!.lastSyncedAt!.toLocal())}'
                    : '은행 입금 반영 정보가 아직 없어요',
                style: const TextStyle(
                  fontSize: 12,
                  color: textGrey,
                ),
              ),
              const SizedBox(height: 10),

              // 지금 사용할 수 있는 금액 카드
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [Color(0xFF1A6FE8), Color(0xFF56A1FF)],
                  ),
                  borderRadius: BorderRadius.all(Radius.circular(22)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x333182F6),
                      blurRadius: 12,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text(
                          '지금 사용할 수 있는 금액',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white70,
                          ),
                        ),
                        Text(
                          '운영풀 기준',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          _money.format(summary?.figures.available ?? 0),
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          '원',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    // ⚠️ 레퍼런스에 있는 "지난달보다 12.8% 늘었어요" 문구는 넣지 않았어요.
                    // FinanceSummaryFigures에 전월 대비 변동률 데이터가 없어서, 숫자를
                    // 지어내지 않으려고 뺐어요. 서버에서 해당 수치를 내려주면 추가할게요.
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 이번 달 들어온 돈 & 나간 돈 Row
              Row(
                children: [
                  // 이번 달 나간 돈 카드
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        if (hasFinancePermission) {
                          context.push(AppRoutes.collectionHistory);
                        } else {
                          context.push(AppRoutes.financeNoPermission);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.all(Radius.circular(18)),
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x12000D1A),
                              blurRadius: 7,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '이번 달 들어온 돈',
                              style: TextStyle(
                                fontSize: 11,
                                color: textGrey,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '+${_money.format(summary?.figures.monthlyRevenue ?? 0)}원',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF4CC38A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // 이번 달 나간 돈 카드
                  Expanded(
                    child: GestureDetector(
                      onTap: () => context.push(AppRoutes.collectionHistory),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.all(Radius.circular(18)),
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x12000D1A),
                              blurRadius: 7,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '이번 달 나간 돈',
                              style: TextStyle(
                                fontSize: 11,
                                color: textGrey,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '-${_money.format(summary?.figures.monthlyExpense ?? 0)}원',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFFF6B6B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 3. 서브 메뉴 리스트 카드 (월별 흐름 / 돈의 구성 / 이번 달 수금 현황)
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.all(Radius.circular(22)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x12000D1A),
                      blurRadius: 7,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildMenuItem(
                      title: '월별 흐름',
                      onTap: () => context.push(AppRoutes.monthlyTrend),
                    ),
                    const Divider(height: 1, color: Color(0xFFE5E8EB)),
                    _buildMenuItem(
                      title: '돈의 구성',
                      onTap: () => context.push(AppRoutes.composition),
                    ),
                    const Divider(height: 1, color: Color(0xFFE5E8EB)),
                    _buildMenuItem(
                      title: '이번 달 수금 현황',
                      onTap: () {
                        if (hasFinancePermission) {
                          context.push(AppRoutes.collectionHistory);
                        } else {
                          context.push(AppRoutes.financeNoPermission);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. 권한 안내 배너
              // 💡 밋밋한 텍스트 한 줄이었는데, 옅은 하늘색 알약 배경을 넣어
              // 카드처럼 보이게 바꿨어요. (문구·동작은 그대로)
              GestureDetector(
                onTap: () => context.push(AppRoutes.permissionInfo),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F6FE),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 14,
                        color: textGrey,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        hasFinancePermission
                            ? '재정 정보는 권한별로 공개 범위가 달라요 · 내 권한: 재정 열람'
                            : '재정 정보는 권한별로 공개 범위가 달라요 · 내 권한: 구성원',
                        style: const TextStyle(
                          fontSize: 11,
                          color: textGrey,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 5. 결재 안건 올리기 버튼
              Container(
                width: double.infinity,
                height: 54,
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(18)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x334C94FF),
                      blurRadius: 10,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: () => context.push(AppRoutes.approvalTypeSelect),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4C94FF),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Text(
                        '결재 안건 올리기',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(width: 6),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPoolRow({
    required Color dotColor,
    required String label,
    required String amount,
    required String percent,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            CircleAvatar(radius: 4, backgroundColor: dotColor),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.normal,
                color: Color(0xFF4E5968),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Text(
              amount,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF4E5968),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              percent,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF868991),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMenuItem({
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.bold,
          color: Color(0xFF191F28),
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: Color(0xFF868991),
        size: 22,
      ),
    );
  }
}