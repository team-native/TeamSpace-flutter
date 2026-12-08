import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:teamspace/core/network/api_client.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/models/approval_models.dart';
import 'package:teamspace/data/repositories/approval_repository.dart';
import 'package:teamspace/data/repositories/home_repository.dart';
import 'package:teamspace/shared/widgets/attachment_list_card.dart';
import 'package:teamspace/shared/widgets/state_views.dart';
import '../app/router.dart';

/// 결재 검토 (받은 결재)
/// - GET  /approvals/{id}              (extra 로 결재 id 문자열을 받아요)
/// - POST /approvals/{id}/comments     '의견 남기기'
/// - POST /approvals/{id}/reject       '반려' (사유 필수)
/// - POST /approvals/{id}/approve      '승인하기'
/// - 지금 내 차례가 아니면 승인 · 반려를 누를 때 알려줘요 (서버도 403)
class ApprovalReviewDetailScreen extends StatefulWidget {
  const ApprovalReviewDetailScreen({super.key, this.approvalId});

  final String? approvalId;

  @override
  State<ApprovalReviewDetailScreen> createState() => _ApprovalReviewDetailScreenState();
}

class _ApprovalReviewDetailScreenState extends State<ApprovalReviewDetailScreen> {
  static final DateFormat _dayFmt = DateFormat('yyyy.MM.dd');
  static final DateFormat _mdFmt = DateFormat('MM.dd');

  final TextEditingController _commentController = TextEditingController();
  bool _rejectDialogOpen = false; // 💡 '반려' 버튼 연타로 다이얼로그가 중복으로 뜨는 걸 막아요

  bool _started = false;
  String? _id;
  Approval? _approval;
  String _myId = '';
  String _authorDept = '';
  bool _isLoading = true;
  bool _isWorking = false;
  String? _errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final extra = GoRouterState.of(context).extra;
    _id = widget.approvalId ??
        (extra is String && extra.isNotEmpty
            ? extra
            : extra is Map && extra['approvalId'] != null
            ? '${extra['approvalId']}'
            : null);
    _load();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  // ───────────────────────── 데이터 ─────────────────────────

  Future<void> _load() async {
    final id = _id;
    if (id == null) {
      setState(() {
        _isLoading = false;
        _errorMessage = '어떤 결재인지 알 수 없어요. 목록에서 다시 들어와 주세요.';
      });
      return;
    }
    setState(() {
      _isLoading = _approval == null;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait<Object?>([
        ApprovalRepository.instance.getApproval(id),
        _safeMyId(),
      ]);
      if (!mounted) return;
      final approval = results[0] as Approval;
      setState(() {
        _approval = approval;
        _myId = results[1] as String;
        _isLoading = false;
      });
      _loadAuthorDept(approval.authorId);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.isNotFound ? '삭제되었거나 볼 수 없는 결재예요.' : e.message;
        _isLoading = false;
      });
    }
  }

  Future<String> _safeMyId() async {
    try {
      return '${(await HomeRepository.instance.getMe()).id}';
    } on ApiException {
      return '';
    }
  }

  /// '이름 · 부서' 의 부서 (못 찾으면 이름만)
  Future<void> _loadAuthorDept(String authorId) async {
    if (authorId.isEmpty) return;
    try {
      final data = await ApiClient.instance.get('/people/$authorId');
      final dept = data is Map ? '${data['dept'] ?? data['department'] ?? ''}' : '';
      if (mounted) setState(() => _authorDept = dept);
    } on ApiException {
      // 부서는 몰라도 괜찮아요
    }
  }

  bool get _isMyTurn {
    final a = _approval;
    if (a == null) return false;
    return _myId.isEmpty ? a.received : a.isMyTurn(_myId);
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _leave() {
    if (context.canPop()) {
      context.pop(true);
    } else {
      context.go(AppRoutes.approvalList);
    }
  }

  /// 의견 남기기 (전송 버튼)
  Future<void> _sendComment() async {
    FocusScope.of(context).unfocus();
    final text = _commentController.text.trim();
    if (text.isEmpty) return;
    try {
      await ApprovalRepository.instance.addComment(_approval!.id, text);
      if (!mounted) return;
      _commentController.clear();
      _toast('의견을 남겼어요. 요청자와 결재선의 다른 분들도 볼 수 있어요.');
    } on ApiException catch (e) {
      if (mounted) _toast(e.message);
    }
  }

  Future<void> _reject(String reason) async {
    setState(() => _isWorking = true);
    try {
      await ApprovalRepository.instance.reject(_approval!.id, reason);
      if (!mounted) return;
      _toast('반려했어요. ${_approval!.author} 님에게 사유가 전달돼요.');
      _leave();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isWorking = false);
      _toast(e.message);
      if (e.isConflict || e.isForbidden) _load();
    }
  }

  Future<void> _approve() async {
    setState(() => _isWorking = true);
    try {
      final next = _approval!.nextStepAfterCurrent;
      await ApprovalRepository.instance.approve(_approval!.id);
      if (!mounted) return;
      setState(() => _isWorking = false);
      _showApprovedSuccessDialog(context, next); // 05-10 처리 완료 팝업 띄우기
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isWorking = false);
      _toast(e.message);
      if (e.isConflict || e.isForbidden) _load();
    }
  }

  // ───────────────────────── 표시용 ─────────────────────────

  String _relative(DateTime? d) {
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 60) return '방금';
    if (diff.inHours < 24) return '${diff.inHours}시간 전';
    if (diff.inDays == 1) return '어제';
    return _mdFmt.format(d);
  }

  String _dateText(String v) {
    final d = DateTime.tryParse(v);
    return d == null ? (v.isEmpty ? '-' : v) : _dayFmt.format(d);
  }

  /// 종류별 상세 줄 (라벨, 값)
  List<(String, String)> _detailRows(Approval a) {
    final rows = switch (a.kind) {
      ApprovalKind.staffing => [
        ('프로젝트', a.project),
        ('필요 직군', a.staff.keys.join(', ')),
        ('인원', a.staff.isEmpty ? '' : '${a.staff.values.fold<int>(0, (s, v) => s + v)}명'),
        ('투입 기간', a.period),
      ],
      ApprovalKind.project => [
        ('프로젝트', a.project),
        ('요청 종류', a.type),
        ('희망 반영일', _dateText(a.useDate)),
        if (a.amountNumber.isNotEmpty) ('금액', '${a.amountNumber}원'),
      ],
      ApprovalKind.operations => [
        ('담당 부서', a.project),
        ('요청 분류', a.type),
        ('희망 처리일', _dateText(a.useDate)),
        if (a.amountNumber.isNotEmpty) ('예상 금액', '${a.amountNumber}원'),
      ],
      ApprovalKind.internal => <(String, String)>[],
      _ => [
        ('프로젝트', a.project),
        ('비용 유형', a.costType.isNotEmpty ? a.costType : a.type),
        ('금액', a.amountNumber.isEmpty ? '' : '${a.amountNumber}원'),
        ('사용 예정일', _dateText(a.useDate)),
      ],
    };
    return rows.map((r) => (r.$1, r.$2.isEmpty ? '-' : r.$2)).toList();
  }

  // ───────────────────────── 화면 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFF6F7F9);
    const textDark = Color(0xFF191F28);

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
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(AppRoutes.approvalList);
              }
            },
            child: Container(
              width: 32,
              height: 32,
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
                size: 16,
              ),
            ),
          ),
        ),
        title: const Text(
          '결재 검토',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textDark,
          ),
        ),
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    const bgColor = Color(0xFFF6F7F9);
    const primaryBlue = Color(0xFF3182F6);
    const textDark = Color(0xFF191F28);
    const textGrey = Color(0xFF4E5968);

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: SkeletonList(count: 4),
      );
    }
    final a = _approval;
    if (a == null) {
      return ErrorStateView(
        title: '결재를 불러오지 못했어요',
        message: _errorMessage,
        onRetry: _id == null ? () => context.pop() : _load,
        onBack: () => context.pop(),
      );
    }

    final requested = [
      if (_relative(a.createdAt).isNotEmpty) '${_relative(a.createdAt)} 요청',
      if (a.line.isNotEmpty) '결재선 ${a.stepPosition}/${a.line.length}',
    ].join(' · ');
    // 내 차례면 '결재 대기'(내 결정을 기다려요), 아니면 지금 상태
    final badge = _isMyTurn ? ApprovalStatus.waiting : a.status;
    final rows = _detailRows(a);

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. 상단 요청자 프로필 카드
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(color: Color(0x0A000D1A), blurRadius: 8, offset: Offset(0, 2)),
                      ],
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 20,
                          backgroundColor: Color(0xFFE5E8EB),
                          child: Icon(Icons.person_rounded, color: Color(0xFF8B95A1), size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                [a.author, if (_authorDept.isNotEmpty) _authorDept].join(' · '),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: textDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                requested,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: textGrey,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFDF5F0),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            badge,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFE9A07A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 2. 카테고리 태그 및 메인 타이틀
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F3FD),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      ApprovalKind.label(a.kind),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF8B80E9),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    a.title.isEmpty ? '(제목 없음)' : a.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: textDark,
                      height: 1.3,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 3. 상세 정보 카드
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(color: Color(0x0A000D1A), blurRadius: 8, offset: Offset(0, 2)),
                      ],
                    ),
                    child: Column(
                      children: [
                        for (final r in rows) ...[
                          _buildDetailRow(r.$1, r.$2, isBoldValue: true),
                          const SizedBox(height: 16),
                        ],
                        if (rows.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          const Divider(height: 1, color: Color(0xFFF2F4F6)),
                          const SizedBox(height: 16),
                        ],
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.kind == ApprovalKind.internal ? '본문' : '요청 사유',
                              style: const TextStyle(
                                fontSize: 13,
                                color: textGrey,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: Text(
                                a.reason.isEmpty ? '-' : a.reason,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: textDark,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 3-1. 첨부파일 섹션 — GET /uploads/{id}로 내려받아 기기 기본 뷰어로 열어요
                  if (a.files.isNotEmpty) ...[
                    AttachmentListCard(
                      title: '첨부',
                      files: a.files
                          .map((f) => AttachmentRef(id: f.id, url: f.url, filename: f.filename, sizeText: f.sizeText))
                          .toList(),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 4. 의견 남기기 입력 섹션
                  const Text(
                    '의견 남기기',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const [
                        BoxShadow(color: Color(0x0A000D1A), blurRadius: 8, offset: Offset(0, 2)),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _commentController,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _sendComment(),
                            decoration: const InputDecoration(
                              hintText: '검토 의견을 남겨주세요 (선택)',
                              hintStyle: TextStyle(fontSize: 13, color: Color(0xFF8B95A1)),
                              border: InputBorder.none,
                            ),
                            style: const TextStyle(fontSize: 14, color: textDark),
                          ),
                        ),
                        GestureDetector(
                          onTap: _sendComment,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: primaryBlue,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.send_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),

        // 5. 하단 액션 버튼 (반려 / 승인하기)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          color: bgColor,
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isWorking
                        ? null
                        : () => _isMyTurn
                        ? _showRejectReasonDialog(context)
                        : _toast('지금은 내 결재 차례가 아니에요.'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF2F4F6),
                      disabledBackgroundColor: const Color(0xFFF2F4F6),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      '반려',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFD65A4E),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  height: 52,
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                    boxShadow: [
                      BoxShadow(color: Color(0x403182F6), blurRadius: 6, offset: Offset(0, 4)),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: _isWorking
                        ? null
                        : () => _isMyTurn
                        ? _showApproveConfirmDialog(context)
                        : _toast('지금은 내 결재 차례가 아니에요.'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryBlue,
                      disabledBackgroundColor: primaryBlue,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _isWorking
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                    )
                        : const Text(
                      '승인하기',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isBoldValue = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF4E5968),
          ),
        ),
        const SizedBox(width: 16),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isBoldValue ? FontWeight.bold : FontWeight.normal,
              color: const Color(0xFF191F28),
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 05-8 반려 사유 입력 (iOS Alert) 팝업
  // ===========================================================================
  void _showRejectReasonDialog(BuildContext context) {
    // 💡 '반려' 버튼을 빠르게 두 번 누르면 다이얼로그가 두 개 겹쳐 뜨면서
    // 각자의 TextEditingController · 포커스가 충돌해 크래시가 났어요. 이미 떠 있으면 무시해요.
    if (_rejectDialogOpen) return;
    _rejectDialogOpen = true;

    final TextEditingController reasonController = TextEditingController();
    var showEmptyHint = false;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) => PopScope(
            // 💡 '취소'/'반려' 버튼은 pop 하기 전에 포커스를 먼저 풀어서 안전한데,
            // 시스템 뒤로가기(버튼·제스처)는 이 버튼들을 거치지 않고 바로 pop이 일어나서
            // TextField가 포커스를 쥔 채로 트리가 사라지며 _dependents.isEmpty 크래시가 났어요.
            // canPop을 false로 막고, 여기서도 똑같이 '포커스 해제 → pop' 순서로 직접 처리해요.
            // 💡 여기서 FocusScope.of(dialogContext)를 쓰면 그 호출 자체가 dialogContext에
            // 새 InheritedWidget 구독을 만드는데, 바로 다음 줄에서 그 dialogContext를
            // pop으로 지워버려서 구독 정리가 안 끝난 채로 Element가 사라져요.
            // 그게 바로 '_dependents.isEmpty' 크래시 원인이라, context에 의존하지 않는
            // FocusManager.instance로 바꿨어요.
            canPop: false,
            onPopInvokedWithResult: (didPop, result) {
              if (didPop) return;
              // 💡 unfocus()는 '해제 요청'만 하고, 실제 정리(텍스트 선택 툴바 오버레이 제거 등)는
              // 다음 프레임에 일어나요. 같은 프레임에서 바로 pop 해버리면 그 정리가 끝나기 전에
              // Element가 통째로 사라져서 똑같은 크래시가 날 수 있어, pop을 한 프레임 미뤄요.
              FocusManager.instance.primaryFocus?.unfocus();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              });
            },
            child: Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 36),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1A000000),
                      blurRadius: 24,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 24),
                    const Text(
                      '반려 사유',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191F28),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '요청자에게 사유가 그대로 전달돼요.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF4E5968),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F4F6),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: TextField(
                          controller: reasonController,
                          decoration: InputDecoration(
                            // 비워 두고 '반려'를 누르면 안내 문구가 빨간색으로 바뀌어요
                            hintText: showEmptyHint ? '반려 사유를 입력해 주세요' : '예) 예산 초과, 정보 부족',
                            hintStyle: TextStyle(
                              fontSize: 13,
                              color: showEmptyHint ? const Color(0xFFD65A4E) : const Color(0xFF8B95A1),
                            ),
                            border: InputBorder.none,
                          ),
                          style: const TextStyle(fontSize: 14, color: Color(0xFF191F28)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Divider(height: 1, color: Color(0xFFE5E8EB)),
                    SizedBox(
                      height: 52,
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                // 💡 포커스가 남아있는 채로 다이얼로그를 닫으면 크래시 날 수 있어서
                                // pop 하기 전에 먼저 포커스를 해제해요. (FocusScope.of(dialogContext)는
                                // 지금 지우려는 context에 구독을 새로 만들어서 크래시 나니 쓰지 않아요.)
                                // unfocus()의 실제 정리는 다음 프레임에 일어나서, pop도 한 프레임 미뤄요.
                                FocusManager.instance.primaryFocus?.unfocus();
                                WidgetsBinding.instance.addPostFrameCallback((_) {
                                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                                });
                              },
                              borderRadius: const BorderRadius.only(
                                bottomLeft: Radius.circular(24),
                              ),
                              child: const Center(
                                child: Text(
                                  '취소',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF4E5968),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 52,
                            color: const Color(0xFFE5E8EB),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                final reason = reasonController.text.trim();
                                if (reason.isEmpty) {
                                  setDialogState(() => showEmptyHint = true);
                                  return;
                                }
                                // 💡 여기도 마찬가지로 pop 전에 포커스부터 해제해요.
                                // (FocusScope.of(dialogContext) 대신 FocusManager.instance — 위와 동일한 이유)
                                // unfocus()의 실제 정리는 다음 프레임에 일어나서, pop도 한 프레임 미뤄요.
                                // _reject는 다이얼로그 바깥(요청자) 화면의 상태를 바꾸는 거라
                                // dialogContext pop과는 별개로, pop을 예약한 뒤 바로 이어서 호출해도 안전해요.
                                FocusManager.instance.primaryFocus?.unfocus();
                                WidgetsBinding.instance.addPostFrameCallback((_) {
                                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                                });
                                _reject(reason);
                              },
                              borderRadius: const BorderRadius.only(
                                bottomRight: Radius.circular(24),
                              ),
                              child: const Center(
                                child: Text(
                                  '반려',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF3182F6),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ).whenComplete(() {
      _rejectDialogOpen = false;
      reasonController.dispose();
    });
  }

  // ===========================================================================
  // 05-9 승인 확인 (iOS Alert) 팝업
  // ===========================================================================
  void _showApproveConfirmDialog(BuildContext context) {
    final next = _approval!.nextStepAfterCurrent;
    final nextLabel = next == null ? '' : (next.role.isEmpty ? next.who : '${next.who} (${next.role})');

    showDialog(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 36),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A000000),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 4),
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: Color(0xFFF2F4F6),
                  child: Icon(Icons.person, color: Color(0xFF8B95A1), size: 36),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F6FE),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    next == null ? '마지막 결재 단계' : '다음 결재자 $nextLabel',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF3182F6),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  '이 요청을 승인할까요?',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191F28),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  next == null
                      ? '승인하면 결재가 최종 승인되고\n${_approval!.author} 님에게 알림이 가요.'
                      : '승인하면 다음 결재자 $nextLabel 님에게\n자동으로 넘어가요.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF4E5968),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext); // 05-9 닫기
                      _approve(); // 승인 후 05-10 처리 완료 팝업
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF3182F6),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      '승인',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFFF2F4F6),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      '취소',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF4E5968),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // 05-10 처리 완료 (iOS Alert) 팝업
  // ===========================================================================
  void _showApprovedSuccessDialog(BuildContext context, ApprovalStep? next) {
    final author = _approval!.author;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 36),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A000000),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 28),
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFF3182F6),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  '승인했어요',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191F28),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  // 다음 결재자가 있으면 서버가 그분에게, 마지막이면 요청자에게 알림을 보내요
                  next == null ? '$author 님에게 결과를 알림으로 보냈어요.' : '${next.who} 님에게 결재가 넘어갔어요.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF4E5968),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F4F6),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 18,
                        backgroundColor: Color(0xFFE5E8EB),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            author,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF191F28),
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '결재 요청자',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF4E5968),
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F6FE),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '승인됨',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF3182F6),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                InkWell(
                  onTap: () {
                    Navigator.pop(dialogContext);
                    Future.microtask(() {
                      if (mounted) _leave();
                    });
                  },
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(24),
                    bottomRight: Radius.circular(24),
                  ),
                  child: Container(
                    width: double.infinity,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: Color(0xFF3182F6),
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(24),
                        bottomRight: Radius.circular(24),
                      ),
                    ),
                    child: const Center(
                      child: Text(
                        '확인',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}