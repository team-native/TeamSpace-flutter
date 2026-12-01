import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../app/router.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/models/finance_models.dart';
import 'package:teamspace/data/repositories/finance_repository.dart';
import 'package:teamspace/data/repositories/home_repository.dart';
import 'package:teamspace/shared/widgets/state_views.dart';

const List<Color> _avatarBgColors = [
  Color(0xFFF1F6FE),
  Color(0xFFF2F4F6),
  Color(0xFFFDF5F0),
  Color(0xFFF5F3FD),
];
const List<Color> _avatarTextColors = [
  Color(0xFF3182F6),
  Color(0xFF4E5968),
  Color(0xFFE9A07A),
  Color(0xFF8B80E9),
];

class FinanceCollectionHistoryScreen extends StatefulWidget {
  const FinanceCollectionHistoryScreen({super.key});

  @override
  State<FinanceCollectionHistoryScreen> createState() =>
      _FinanceCollectionHistoryScreenState();
}

class _FinanceCollectionHistoryScreenState
    extends State<FinanceCollectionHistoryScreen> {
  static final NumberFormat _money = NumberFormat.decimalPattern('ko_KR');

  int _selectedTabIndex = 0; // 0: 전체, 1: 수금 완료, 2: 수금 예정

  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;

  final List<int> _years = [2023, 2024, 2025, 2026, 2027, 2028];
  final List<int> _months = List.generate(12, (index) => index + 1);

  List<FinanceReceipt> _items = const [];
  FinanceReceiptTotals? _totals;
  bool _isLoading = true;
  String? _errorMessage;
  bool _canManage = false; // Admin · FA만 수금 등록 · 수정 가능

  @override
  void initState() {
    super.initState();
    _load();
    _loadPermission();
  }

  Future<void> _loadPermission() async {
    try {
      final me = await HomeRepository.instance.getMe();
      if (!mounted) return;
      setState(() => _canManage = me.hasRole('admin') || me.hasRole('fa'));
    } on ApiException {
      // 권한 조회에 실패해도 목록은 그대로 보여주고, 등록 버튼만 숨겨요.
    }
  }

  Future<void> _openReceiptForm({FinanceReceipt? receipt}) async {
    final changed = await context.push<bool>(
      AppRoutes.financeReceiptForm,
      extra: receipt,
    );
    if (changed == true) _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final from = '$_selectedYear-01-01';
      final to = '$_selectedYear-12-31';

      final firstPage = await FinanceRepository.instance.getReceipts(
        from: from,
        to: to,
        limit: 100,
      );
      final items = [...firstPage.items];
      var cursor = firstPage.nextCursor;
      for (var i = 0; i < 4 && cursor != null; i++) {
        final page = await FinanceRepository.instance.getReceipts(
          from: from,
          to: to,
          cursor: cursor,
          limit: 100,
        );
        items.addAll(page.items);
        cursor = page.nextCursor;
      }

      if (!mounted) return;
      setState(() {
        _items = items;
        _totals = firstPage.totals;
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

  // 04-4 기간 선택 (iOS Wheel Picker) 바텀 시트 호출
  void _showDatePickerBottomSheet(BuildContext context) {
    int tempYear = _selectedYear;
    int tempMonth = _selectedMonth;

    final initialYearIndex = _years.indexOf(_selectedYear);
    final initialMonthIndex = _months.indexOf(_selectedMonth);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return Container(
          height: 340,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // 1. 드래그 핸들 바
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // 2. 상단 헤더 (취소 / 기간 선택 / 완료)
              Padding(
                padding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Text(
                        '취소',
                        style: TextStyle(
                          fontSize: 15,
                          color: Color(0xFF4E5968),
                        ),
                      ),
                    ),
                    const Text(
                      '기간 선택',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191F28),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        final yearChanged = tempYear != _selectedYear;
                        setState(() {
                          _selectedYear = tempYear;
                          _selectedMonth = tempMonth;
                        });
                        Navigator.pop(context);
                        if (yearChanged) _load();
                      },
                      child: const Text(
                        '완료',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF3182F6),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE5E8EB)),

              // 3. iOS 휠 피커 영역 (연도 / 월 세로 분리)
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // 중앙 하이라이트 블루 라운드 배경
                    Container(
                      height: 44,
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: BoxDecoration(
                        color: const Color(0x143182F6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),

                    Row(
                      children: [
                        // 연도 피커
                        Expanded(
                          child: CupertinoPicker(
                            itemExtent: 44,
                            scrollController: FixedExtentScrollController(
                              initialItem: initialYearIndex >= 0
                                  ? initialYearIndex
                                  : 0,
                            ),
                            selectionOverlay: const SizedBox.shrink(),
                            onSelectedItemChanged: (int index) {
                              tempYear = _years[index];
                            },
                            children: _years.map((year) {
                              return Center(
                                child: Text(
                                  '$year년',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF191F28),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),

                        // 세로 구분선
                        Container(
                          width: 1,
                          height: 180,
                          color: const Color(0xFFE5E8EB),
                        ),

                        // 월 피커
                        Expanded(
                          child: CupertinoPicker(
                            itemExtent: 44,
                            scrollController: FixedExtentScrollController(
                              initialItem: initialMonthIndex >= 0
                                  ? initialMonthIndex
                                  : 0,
                            ),
                            selectionOverlay: const SizedBox.shrink(),
                            onSelectedItemChanged: (int index) {
                              tempMonth = _months[index];
                            },
                            children: _months.map((month) {
                              return Center(
                                child: Text(
                                  '$month월',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF191F28),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFF6F7F9);
    const textDark = Color(0xFF191F28);
    const textGrey = Color(0xFF8B95A1);

    final filteredItems = _items.where((item) {
      if (_selectedTabIndex == 1) return item.isCollected;
      if (_selectedTabIndex == 2) return !item.isCollected;
      return true;
    }).toList();

    final Map<String, List<FinanceReceipt>> groupedItems = {};
    for (var item in filteredItems) {
      final label = item.monthLabel.isNotEmpty ? item.monthLabel : '기타';
      groupedItems.putIfAbsent(label, () => []).add(item);
    }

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
          '수금 내역',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textDark,
          ),
        ),
        // 3단 필터 버튼 클릭 시 피커 바텀시트 호출 (Admin · FA는 '수금 등록' 버튼도 함께 보여요)
        actions: [
          if (_canManage)
            Center(
              child: GestureDetector(
                onTap: () => _openReceiptForm(),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border:
                    Border.all(color: const Color(0xFFE5E8EB), width: 1),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: textDark,
                    size: 22,
                  ),
                ),
              ),
            ),
          Center(
            child: GestureDetector(
              onTap: () => _showDatePickerBottomSheet(context),
              child: Container(
                margin: const EdgeInsets.only(right: 16),
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border:
                  Border.all(color: const Color(0xFFE5E8EB), width: 1),
                ),
                child: const Icon(
                  Icons.filter_list_rounded,
                  color: textDark,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Padding(
        padding: EdgeInsets.all(20),
        child: SkeletonList(count: 5),
      )
          : _errorMessage != null
          ? ErrorStateView(
        title: '수금 내역을 불러오지 못했어요',
        message: _errorMessage,
        onRetry: _load,
      )
          : RefreshIndicator(
        onRefresh: _load,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 탭 필터 영역
              Row(
                children: [
                  _buildTabChip(0, '전체'),
                  const SizedBox(width: 8),
                  _buildTabChip(1, '수금 완료'),
                  const SizedBox(width: 8),
                  _buildTabChip(2, '수금 예정'),
                ],
              ),
              const SizedBox(height: 16),

              // 누적 수주 요약 카드 (선택된 연도 동적 연동)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.all(Radius.circular(16)),
                  boxShadow: [
                    BoxShadow(color: Color(0x0A000D1A), blurRadius: 6, offset: Offset(0, 2)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$_selectedYear년 누적 수주',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.normal,
                        color: Color(0xFF4E5968),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          _money.format(_totals?.totalOrder ?? 0),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: textDark,
                            letterSpacing: -0.44,
                          ),
                        ),
                        const SizedBox(width: 3),
                        const Text(
                          '원',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: textDark,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (groupedItems.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: EmptyStateView(
                    icon: Icons.receipt_long_rounded,
                    title: '수금 내역이 없어요',
                    description: '선택한 기간에 해당하는 수금 내역이 없어요.',
                  ),
                )
              else
              // 월별 카테고리 그룹
                ...groupedItems.entries.map((entry) {
                  final month = entry.key;
                  final items = entry.value;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 4, top: 8, bottom: 8),
                        child: Text(
                          month,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: textGrey,
                          ),
                        ),
                      ),
                      Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.all(Radius.circular(20)),
                          boxShadow: [
                            BoxShadow(color: Color(0x0A000D1A), blurRadius: 8, offset: Offset(0, 2)),
                          ],
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: items.length,
                          separatorBuilder: (context, index) => const Divider(
                            height: 1,
                            color: Color(0xFFE5E8EB),
                            indent: 16,
                            endIndent: 16,
                          ),
                          itemBuilder: (context, index) {
                            return _buildHistoryRow(context, items[index]);
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabChip(int index, String label) {
    final isSelected = _selectedTabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTabIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF3182F6) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: isSelected
              ? null
              : Border.all(color: const Color(0xFFE5E8EB), width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? Colors.white : const Color(0xFF4E5968),
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryRow(BuildContext context, FinanceReceipt item) {
    final isCompleted = item.isCollected;
    final colorIndex = item.project.isNotEmpty
        ? item.project.codeUnitAt(0) % _avatarBgColors.length
        : 0;
    final initial = item.project.isNotEmpty
        ? item.project.substring(0, 1).toUpperCase()
        : '?';
    final dateLabel = item.date.length >= 10 ? item.date.substring(5).replaceFirst('-', '.') : item.date;
    final amountLabel = item.amount == null || item.amountInvalid
        ? '금액 확인 필요'
        : '${_money.format(item.amount)}원';

    return InkWell(
      onTap: () => context.push(
        '${AppRoutes.orderDetail}?project=${Uri.encodeComponent(item.project)}',
        extra: item,
      ),
      onLongPress: _canManage ? () => _openReceiptForm(receipt: item) : null,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _avatarBgColors[colorIndex],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  initial,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: _avatarTextColors[colorIndex],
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
                    item.project.isNotEmpty ? item.project : '프로젝트 미지정',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191F28),
                      letterSpacing: -0.14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isCompleted
                              ? const Color(0xFFF2F2F1)
                              : const Color(0xFFFDF5F0),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          item.status.isNotEmpty ? item.status : '상태 미확인',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isCompleted
                                ? const Color(0xFF2E9A69)
                                : const Color(0xFFE9A07A),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        dateLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF8B95A1),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amountLabel,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191F28),
                    letterSpacing: -0.28,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.client.isNotEmpty ? item.client : '클라이언트 미지정',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF8B95A1),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}