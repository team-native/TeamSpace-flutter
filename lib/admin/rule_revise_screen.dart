import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/models/rule_models.dart';
import 'package:teamspace/data/repositories/admin_repository.dart';
import 'package:teamspace/shared/styles/app_shadows.dart';

/// 규칙 개정 (Admin) — 규칙 상세 화면의 [개정] 버튼에서 extra: RuleItem?으로 진입
/// (rule이 null이면 "새 규칙" 등록, 있으면 그 규칙을 "개정"해요)
/// POST /admin/docs {slug, title, category, type: 'RULE', version, copy, note, effectiveAt}
/// slug가 이미 있으면 서버가 자동으로 개정 처리해요(이전 버전은 이력으로 저장).
class RuleReviseScreen extends StatefulWidget {
  const RuleReviseScreen({super.key, this.rule});

  final RuleItem? rule;

  @override
  State<RuleReviseScreen> createState() => _RuleReviseScreenState();
}

class _RuleReviseScreenState extends State<RuleReviseScreen> {
  late bool _isNew = widget.rule == null;

  late final TextEditingController _slugController;
  late final TextEditingController _titleController;
  late final TextEditingController _categoryController;
  late final TextEditingController _versionController;
  late final TextEditingController _noteController;
  late final TextEditingController _copyController;
  DateTime? _effectiveAt;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    _slugController = TextEditingController(text: rule?.id ?? '');
    _titleController = TextEditingController(text: rule?.title ?? '');
    _categoryController = TextEditingController(text: rule?.category ?? '');
    _versionController = TextEditingController();
    _noteController = TextEditingController();
    _copyController = TextEditingController(text: rule?.content ?? '');
  }

  @override
  void dispose() {
    _slugController.dispose();
    _titleController.dispose();
    _categoryController.dispose();
    _versionController.dispose();
    _noteController.dispose();
    _copyController.dispose();
    super.dispose();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _fmtDate(DateTime? d) {
    if (d == null) return '선택 안 함';
    return '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> _pickEffectiveDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _effectiveAt ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _effectiveAt = picked);
  }

  Future<void> _submit() async {
    final slug = _slugController.text.trim();
    final title = _titleController.text.trim();
    final copy = _copyController.text.trim();
    if (slug.isEmpty) {
      _toast('규칙 slug를 입력해 주세요.');
      return;
    }
    if (title.isEmpty) {
      _toast('제목을 입력해 주세요.');
      return;
    }
    setState(() => _isSaving = true);
    try {
      String? effectiveAtStr;
      if (_effectiveAt != null) {
        final d = _effectiveAt!;
        effectiveAtStr =
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      }
      await AdminRepository.instance.reviseDoc(
        slug: slug,
        title: title,
        category: _categoryController.text.trim(),
        version: _versionController.text.trim().isEmpty ? null : _versionController.text.trim(),
        copy: copy,
        note: _noteController.text.trim(),
        effectiveAt: effectiveAtStr,
      );
      if (!mounted) return;
      _toast(_isNew ? '규칙을 등록했어요.' : '규칙을 개정했어요.');
      context.pop(true);
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFF6F7F9);
    const textDark = Color(0xFF111827);
    const textGrey = Color(0xFF6B7280);
    final currentVersion = widget.rule?.version ?? '';

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: Center(
          child: GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: const Icon(Icons.chevron_left_rounded, color: textDark, size: 24),
            ),
          ),
        ),
        title: const Text('규칙 개정', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textDark)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                _modeChip('새 규칙', _isNew, () {
                  if (widget.rule != null) return;
                  setState(() => _isNew = true);
                }),
                const SizedBox(width: 8),
                _modeChip('개정', !_isNew, () {
                  if (widget.rule == null) return;
                  setState(() => _isNew = false);
                }),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: AppShadows.card),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('slug', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _slugController,
                    enabled: _isNew,
                    decoration: InputDecoration(
                      hintText: 'club-dues-rule',
                      border: const OutlineInputBorder(),
                      isDense: true,
                      filled: !_isNew,
                      fillColor: const Color(0xFFF1F5F9),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('제목', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('분류', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _categoryController,
                    decoration: const InputDecoration(
                      hintText: '총무 규정',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('버전', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (!_isNew && currentVersion.isNotEmpty) ...[
                        Text(currentVersion, style: const TextStyle(fontSize: 13, color: textGrey)),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 14, color: textGrey),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: TextField(
                          controller: _versionController,
                          decoration: const InputDecoration(
                            hintText: '비워두면 자동으로 올라가요',
                            border: OutlineInputBorder(),
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('변경 내용', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteController,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: '분기 회비 납부 기한을 분기 첫 주 금요일로 바꿔요.',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('조문 내용', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _copyController,
                    minLines: 5,
                    maxLines: 12,
                    decoration: const InputDecoration(
                      hintText: '제3조 (목적)\n이 규정은 동아리 회비의 납부 기준과 사용 기준을 정한다.',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('시행일 (선택)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _pickEffectiveDate,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_fmtDate(_effectiveAt), style: const TextStyle(fontSize: 13, color: textDark)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _isNew
                        ? '등록하면 구성원들에게 새 규칙 알림이 가요.'
                        : '개정하면 이전 버전은 변경 내역에 남고, 구성원들에게 알림이 가요.',
                    style: const TextStyle(fontSize: 11, color: textGrey),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: AppShadows.card,
              ),
              child: ElevatedButton(
                onPressed: _isSaving ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: textDark,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isSaving
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
                    : Text(
                  _isNew ? '등록하기' : '개정 등록',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeChip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF111827) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: selected ? Colors.white : const Color(0xFF6B7280),
          ),
        ),
      ),
    );
  }
}