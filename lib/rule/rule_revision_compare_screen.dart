import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/models/rule_models.dart';
import 'package:teamspace/data/repositories/rule_repository.dart';
import 'package:teamspace/shared/widgets/state_views.dart';
import '../app/router.dart';
import 'package:teamspace/shared/styles/app_shadows.dart';

/// 개정 전후 비교
/// - GET /docs/{slug}                   → 현재(최신) 내용
/// - GET /docs/{slug}/history            → 개정 이력 목록(최신순)
/// - GET /docs/{slug}/history?version=   → 직전 버전의 스냅샷(이전 내용)
/// - POST /docs/{slug}/read              → 읽음 확인
class RuleRevisionCompareScreen extends StatefulWidget {
  const RuleRevisionCompareScreen({super.key});

  @override
  State<RuleRevisionCompareScreen> createState() =>
      _RuleRevisionCompareScreenState();
}

class _RuleRevisionCompareScreenState extends State<RuleRevisionCompareScreen> {
  bool _started = false;
  String _id = ''; // = doc의 slug

  bool _isLoading = true;
  String? _errorMessage;
  RuleItem? _current;
  RuleItem? _previous;
  RuleRevisionEntry? _latestChange;
  bool _isReadConfirmed = false;
  bool _isMarkingRead = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _id = GoRouterState.of(context).uri.queryParameters['id'] ?? '';
    _load();
  }

  Future<void> _load() async {
    if (_id.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = '규칙 정보를 찾을 수 없어요.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final current = await RuleRepository.instance.getRule(_id);
      final history = await RuleRepository.instance.getRuleHistory(_id);
      RuleItem? previous;
      RuleRevisionEntry? latestChange;
      if (history.isNotEmpty) {
        latestChange = history.first; // 최신순이라 맨 앞이 바로 직전 버전이에요
        if (latestChange.ver.isNotEmpty) {
          previous = await RuleRepository.instance.getRuleRevisionSnapshot(_id, latestChange.ver);
        }
      }
      if (!mounted) return;
      setState(() {
        _current = current;
        _previous = previous;
        _latestChange = latestChange;
        _isLoading = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _confirmRead() async {
    if (_isMarkingRead || _id.isEmpty) return;
    setState(() => _isMarkingRead = true);
    try {
      await RuleRepository.instance.markRuleRead(_id);
      if (!mounted) return;
      setState(() {
        _isReadConfirmed = true;
        _isMarkingRead = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('개정 내용 읽음 확인이 완료되었어요.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isMarkingRead = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  List<String> _paragraphs(String text) => text
      .split(RegExp(r'\n+'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFF8FAFC);
    const primaryBlue = Color(0xFF3182F6);
    const textDark = Color(0xFF111827);
    const textSub = Color(0xFF64748B);
    const textLightGrey = Color(0xFF94A3B8);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    onTap: () => context.pop(),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: AppShadows.card,
                      ),
                      child: const Icon(
                        Icons.chevron_left_rounded,
                        color: textDark,
                        size: 24,
                      ),
                    ),
                  ),
                  const Text(
                    '개정 전후 비교',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                  const SizedBox(width: 36),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Padding(
                padding: EdgeInsets.all(20),
                child: SkeletonList(count: 4),
              )
                  : _errorMessage != null
                  ? ErrorStateView(
                title: '불러오지 못했어요',
                message: _errorMessage,
                onRetry: _load,
              )
                  : _buildBody(primaryBlue, textDark, textSub, textLightGrey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(Color primaryBlue, Color textDark, Color textSub, Color textLightGrey) {
    final current = _current;
    final previous = _previous;
    final change = _latestChange;

    if (current == null) {
      return const EmptyStateView(
        icon: Icons.description_outlined,
        title: '규칙 정보를 찾을 수 없어요',
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            previous == null ? '최초 등록 · 읽음 미확인' : '중요 · 읽음 미확인',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: primaryBlue,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            current.title.isNotEmpty ? current.title : '제목 없음',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: textDark,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          if (previous != null)
            Row(
              children: [
                Text(
                  previous.version.isNotEmpty ? previous.version : '이전',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textSub),
                ),
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_rounded, size: 14, color: textLightGrey),
                const SizedBox(width: 8),
                Text(
                  current.version.isNotEmpty ? current.version : '현재',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: primaryBlue),
                ),
              ],
            )
          else
            Text(
              current.version.isNotEmpty ? current.version : 'v1.0',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: primaryBlue),
            ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              children: [
                _buildMetaRow('시행일', current.effectiveDate.isNotEmpty ? current.effectiveDate : '정보 없음', textLightGrey, textDark),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: Color(0xFFF1F5F9)),
                ),
                _buildMetaRow('최근 개정일', current.revisedDate.isNotEmpty ? current.revisedDate : '정보 없음', textLightGrey, textDark),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: Color(0xFFF1F5F9)),
                ),
                _buildMetaRow('담당 부서', current.department.isNotEmpty ? current.department : '정보 없음', textLightGrey, textDark),
                if (change != null && change.note.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: Color(0xFFF1F5F9)),
                  ),
                  Text(
                    change.note,
                    style: TextStyle(fontSize: 12, color: textLightGrey),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (previous == null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('아직 개정 이력이 없어요.', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  for (final p in _paragraphs(current.content)) ...[
                    Text(p, style: TextStyle(fontSize: 13, color: textSub, height: 1.45)),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '이전 · ${previous.version.isNotEmpty ? previous.version : '이전 버전'}',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: textSub),
                        ),
                        const SizedBox(height: 6),
                        for (final p in _paragraphs(previous.content)) ...[
                          Text(p, style: TextStyle(fontSize: 13, color: textSub, height: 1.45)),
                          const SizedBox(height: 6),
                        ],
                        if (previous.content.trim().isEmpty)
                          Text('이전 본문 기록이 없어요.', style: TextStyle(fontSize: 13, color: textLightGrey)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '최신 · ${current.version.isNotEmpty ? current.version : '현재 버전'}',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: primaryBlue),
                        ),
                        const SizedBox(height: 6),
                        for (final p in _paragraphs(current.content)) ...[
                          Text(p, style: TextStyle(fontSize: 13, color: textDark, height: 1.45)),
                          const SizedBox(height: 6),
                        ],
                        if (current.content.trim().isEmpty)
                          Text('본문이 아직 등록되지 않았어요.', style: TextStyle(fontSize: 13, color: textLightGrey)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              onPressed: () => context.push('${AppRoutes.ruleDetail}?id=${current.id}'),
              style: OutlinedButton.styleFrom(
                backgroundColor: const Color(0xFFF1F5F9),
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                '전체 본문 보기',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: textDark),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: AppShadows.card,
            ),
            child: ElevatedButton(
              onPressed: _isReadConfirmed || _isMarkingRead ? null : _confirmRead,
              style: ElevatedButton.styleFrom(
                backgroundColor: _isReadConfirmed ? const Color(0xFFE2E8F0) : primaryBlue,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _isMarkingRead
                  ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
                  : Text(
                _isReadConfirmed ? '읽음 확인 완료됨' : '개정 내용 읽음 확인',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: _isReadConfirmed ? textSub : Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildMetaRow(String label, String value, Color labelColor, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: labelColor)),
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: valueColor)),
      ],
    );
  }
}