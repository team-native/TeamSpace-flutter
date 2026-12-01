import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/models/finance_models.dart';
import 'package:teamspace/data/repositories/finance_repository.dart';

class FinancePermissionInfoScreen extends StatefulWidget {
  const FinancePermissionInfoScreen({super.key});

  @override
  State<FinancePermissionInfoScreen> createState() => _FinancePermissionInfoScreenState();
}

class _FinancePermissionInfoScreenState extends State<FinancePermissionInfoScreen> {
  static final NumberFormat _money = NumberFormat.decimalPattern('ko_KR');
  static final DateFormat _dateFmt = DateFormat('yyyy.MM.dd');

  FinanceSummary? _summary;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final summary = await FinanceRepository.instance.getSummary();
      if (!mounted) return;
      setState(() => _summary = summary);
    } on ApiException {
      // 공개 요약은 보조 정보라, 못 불러와도 화면은 그대로 보여줘요.
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFF6F7F9);
    const primaryBlue = Color(0xFF3182F6);
    const textDark = Color(0xFF191F28);
    const textGrey = Color(0xFF8B95A1);

    final summary = _summary;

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
          'NativeLab 재정',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textDark,
          ),
        ),
        actions: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 16),
              width: 34,
              height: 34,
              child: const Icon(
                Icons.more_horiz_rounded,
                color: textDark,
                size: 18,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. 정보 확인과 권한 브레드크럼 & 뱃지
            const Text(
              '11 · 정보 확인과 권한',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: primaryBlue,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F6FE),
                borderRadius: BorderRadius.circular(100),
              ),
              child: const Text(
                '일반 구성원 · 공개 요약',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: primaryBlue,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 2. 타이틀 헤더
            const Text(
              '팀의 성과는 함께,\n민감 정보는 안전하게',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: textDark,
                height: 1.4,
                letterSpacing: -0.44,
              ),
            ),
            const SizedBox(height: 16),

            // 3. 안내 데모 정책 박스
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F6FE),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: primaryBlue,
                    size: 18,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '아래 공개 범위는 데모 정책이에요. 실제 재정 공개 기준은 운영 확정이 필요해요.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF4E5968),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 4. 구성원 공개 요약 카드
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.all(Radius.circular(20)),
                boxShadow: [
                  BoxShadow(color: Color(0x08000D1A), blurRadius: 16, offset: Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '구성원 공개 요약',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    summary != null && summary.period.isNotEmpty
                        ? '${summary.period} 수금 합계 · 공개 요약'
                        : '공개 요약',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF4E5968),
                      height: 1.65,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${_money.format(summary?.figures.externalReceipts ?? 0)}원',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const Divider(height: 28, color: Color(0xFFE5E8EB)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('이번 달 들어온 돈', style: TextStyle(fontSize: 13, color: textGrey)),
                      Text(
                        '${_money.format(summary?.figures.monthlyRevenue ?? 0)}원',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: textDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('확인일', style: TextStyle(fontSize: 13, color: textGrey)),
                      Text(
                        summary?.lastSyncedAt != null
                            ? _dateFmt.format(summary!.lastSyncedAt!.toLocal())
                            : '확인 전',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: textDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '누적 수주는 계약 기준이며, 실제 입금 합계나 사용 가능한 잔액과는 달라요.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF8B95A1),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 5. 현재 계정에서 제한된 정보 카드
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.all(Radius.circular(20)),
                boxShadow: [
                  BoxShadow(color: Color(0x08000D1A), blurRadius: 16, offset: Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '현재 계정에서 제한된 정보',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildRestrictedRow('계좌 정보', '***-****-****'),
                  const SizedBox(height: 12),
                  _buildRestrictedRow('계약 원문', '권한 필요'),
                  const SizedBox(height: 12),
                  _buildRestrictedRow('개별 배분금', '금액 비공개'),
                  const SizedBox(height: 16),
                  const Text(
                    '권한 밖 원문·계좌·개별 금액은 조회하거나 다운로드할 수 없어요. 비공개 숫자를 합계로 추정할 수 있는 세부 내역도 제공하지 않아요.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF8B95A1),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 6. 재정 알림 상자
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F6FE),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '재정 알림은 수주·입금만',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Icon(
                    Icons.notifications_none_rounded,
                    color: primaryBlue,
                    size: 24,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '새 수주와 입금 발생을 알려드려요. 출금·지출 푸시는 보내지 않아요. 알림에서도 계정의 공개 범위를 적용해요.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF4E5968),
                      height: 1.65,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 7. 하단 액션 버튼 영역
            Container(
              width: double.infinity,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFFF2F4F6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: ElevatedButton(
                onPressed: () => _toast('준비 중이에요.'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  '공개 범위 · 내 권한 확인',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF4E5968),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              height: 52,
              decoration: BoxDecoration(
                color: primaryBlue,
                borderRadius: BorderRadius.circular(14),
              ),
              child: ElevatedButton(
                onPressed: () => _toast('준비 중이에요.'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'FA에 접근 권한 문의',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildRestrictedRow(String title, String badgeText) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Icon(
              Icons.lock_outline_rounded,
              size: 16,
              color: Color(0xFF4E5968),
            ),
            const SizedBox(width: 10),
            Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.normal,
                color: Color(0xFF4E5968),
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F4F6),
            borderRadius: BorderRadius.circular(100),
          ),
          child: Text(
            badgeText,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Color(0xFF4E5968),
            ),
          ),
        ),
      ],
    );
  }
}