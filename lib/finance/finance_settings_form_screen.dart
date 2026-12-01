import 'package:flutter/material.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/repositories/finance_repository.dart';
import 'package:teamspace/shared/widgets/state_views.dart';

String _str(dynamic v) => v?.toString() ?? '';

Color _parseHex(String hex, Color fallback) {
  var value = hex.trim();
  if (value.isEmpty) return fallback;
  value = value.replaceFirst('#', '');
  if (value.length == 6) value = 'FF$value';
  final parsed = int.tryParse(value, radix: 16);
  return parsed == null ? fallback : Color(parsed);
}

/// 풀 하나를 화면에서 편집하기 위한 입력 컨트롤러 묶음.
class _PoolDraft {
  final TextEditingController id;
  final TextEditingController label;
  final TextEditingController amount;
  final TextEditingController ratio;
  final TextEditingController color;
  final TextEditingController note;

  _PoolDraft({
    required String id,
    required String label,
    required String amount,
    required String ratio,
    required String color,
    required String note,
  })  : id = TextEditingController(text: id),
        label = TextEditingController(text: label),
        amount = TextEditingController(text: amount),
        ratio = TextEditingController(text: ratio),
        color = TextEditingController(text: color),
        note = TextEditingController(text: note);

  factory _PoolDraft.fromJson(Map<String, dynamic> json) => _PoolDraft(
    id: _str(json['id']),
    label: _str(json['label']),
    amount: _str(json['amount'].toString() == 'null' ? '0' : json['amount']),
    ratio: _str(json['ratio'].toString() == 'null' ? '0' : json['ratio']),
    color: _str(json['color']).isEmpty ? '#3182f6' : _str(json['color']),
    note: _str(json['note']),
  );

  factory _PoolDraft.empty() => _PoolDraft(
    id: '',
    label: '',
    amount: '0',
    ratio: '0',
    color: '#3182f6',
    note: '',
  );

  void dispose() {
    id.dispose();
    label.dispose();
    amount.dispose();
    ratio.dispose();
    color.dispose();
    note.dispose();
  }
}

/// 재무 설정 등록 · 수정 (Admin · FA만 가능)
/// - GET /admin/finance/settings → {pools, flow, notices}
/// - PATCH /admin/finance/settings → 보낸 키만 그대로 교체돼요 (부분 수정 아님, 전체 배열을 통째로 보내요)
/// 💡 flow(월별 수입·지출)는 수금·지출 내역에서 자동으로 계산돼서 이 화면에서는 다루지 않아요.
class FinanceSettingsFormScreen extends StatefulWidget {
  const FinanceSettingsFormScreen({super.key});

  @override
  State<FinanceSettingsFormScreen> createState() => _FinanceSettingsFormScreenState();
}

class _FinanceSettingsFormScreenState extends State<FinanceSettingsFormScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  final List<_PoolDraft> _pools = [];
  final List<TextEditingController> _notices = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final p in _pools) {
      p.dispose();
    }
    for (final n in _notices) {
      n.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final settings = await FinanceRepository.instance.getFinanceSettings();

      for (final p in _pools) {
        p.dispose();
      }
      for (final n in _notices) {
        n.dispose();
      }
      _pools.clear();
      _notices.clear();

      final poolsJson = settings['pools'];
      if (poolsJson is List && poolsJson.isNotEmpty) {
        for (final p in poolsJson) {
          if (p is Map) {
            _pools.add(_PoolDraft.fromJson(Map<String, dynamic>.from(p)));
          }
        }
      }
      if (_pools.isEmpty) {
        // 설정이 아직 없는 조직을 위한 기본값(서버의 기본 3개 풀과 동일해요)
        _pools.addAll([
          _PoolDraft.fromJson({'id': 'operation', 'label': '운영풀', 'amount': 0, 'ratio': 60, 'color': '#3182f6', 'note': '운영 자금'}),
          _PoolDraft.fromJson({'id': 'reserve', 'label': '적립풀', 'amount': 0, 'ratio': 30, 'color': '#7c5cff', 'note': '예비 자금'}),
          _PoolDraft.fromJson({'id': 'dividend', 'label': '배당풀', 'amount': 0, 'ratio': 10, 'color': '#ff8a3d', 'note': '참여자 배당'}),
        ]);
      }

      final noticesJson = settings['notices'];
      if (noticesJson is List) {
        for (final n in noticesJson) {
          if (n is Map) {
            final text = n['text'] ?? n['title'] ?? n['content'];
            _notices.add(TextEditingController(text: _str(text)));
          } else {
            _notices.add(TextEditingController(text: _str(n)));
          }
        }
      }

      if (!mounted) return;
      setState(() => _isLoading = false);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    }
  }

  void _addPool() {
    setState(() => _pools.add(_PoolDraft.empty()));
  }

  void _removePool(int index) {
    setState(() {
      _pools[index].dispose();
      _pools.removeAt(index);
    });
  }

  void _addNotice() {
    setState(() => _notices.add(TextEditingController()));
  }

  void _removeNotice(int index) {
    setState(() {
      _notices[index].dispose();
      _notices.removeAt(index);
    });
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _submit() async {
    // 간단한 유효성 검사
    for (var i = 0; i < _pools.length; i++) {
      final pool = _pools[i];
      if (pool.id.text.trim().isEmpty || pool.label.text.trim().isEmpty) {
        _toast('${i + 1}번째 풀의 아이디와 이름을 입력해 주세요.');
        return;
      }
      if (int.tryParse(pool.amount.text.trim()) == null || int.parse(pool.amount.text.trim()) < 0) {
        _toast('${pool.label.text} 금액은 0 이상의 숫자로 입력해 주세요.');
        return;
      }
      if (num.tryParse(pool.ratio.text.trim()) == null) {
        _toast('${pool.label.text} 비율은 숫자로 입력해 주세요.');
        return;
      }
    }

    final ratioSum = _pools.fold<num>(0, (sum, p) => sum + (num.tryParse(p.ratio.text.trim()) ?? 0));
    if (_pools.isNotEmpty && ratioSum != 100) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('비율 합계 확인'),
          content: Text('풀 비율의 합이 $ratioSum%예요. 100%가 아니어도 저장할까요?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('취소')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('그대로 저장')),
          ],
        ),
      );
      if (proceed != true) return;
    }

    setState(() => _isSaving = true);
    try {
      final payload = {
        'pools': _pools
            .map((p) => {
          'id': p.id.text.trim(),
          'label': p.label.text.trim(),
          'amount': int.parse(p.amount.text.trim()),
          'ratio': num.parse(p.ratio.text.trim()),
          'color': p.color.text.trim().isEmpty ? '#3182f6' : p.color.text.trim(),
          'note': p.note.text.trim(),
        })
            .toList(),
        'notices': _notices.map((n) => n.text.trim()).where((t) => t.isNotEmpty).toList(),
      };
      await FinanceRepository.instance.patchFinanceSettings(payload);
      if (!mounted) return;
      _toast('재무 설정을 저장했어요.');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isForbidden) {
        _toast('재무 설정을 수정할 권한이 없어요.');
      } else {
        _toast(e.message);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  InputDecoration _decoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF8B95A1)),
      enabledBorder: null,
      border: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFE5E8EB))),
      focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF3182F6), width: 1.5)),
      contentPadding: const EdgeInsets.symmetric(vertical: 10),
    );
  }

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFF6F7F9);
    const textDark = Color(0xFF191F28);
    const textGrey = Color(0xFF8B95A1);
    const primaryBlue = Color(0xFF3182F6);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: textDark),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '재무 설정',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textDark),
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: _isLoading || _isSaving ? null : _submit,
            child: _isSaving
                ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
                : const Text(
              '저장',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: primaryBlue),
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
        title: '재무 설정을 불러오지 못했어요',
        message: _errorMessage,
        onRetry: _load,
      )
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 풀 배분 섹션
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '풀 배분',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: textDark),
                ),
                TextButton.icon(
                  onPressed: _addPool,
                  icon: const Icon(Icons.add_rounded, size: 18, color: primaryBlue),
                  label: const Text('풀 추가', style: TextStyle(fontSize: 13, color: primaryBlue)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              '수금액을 자동으로 나눠 담는 풀이에요 (예: 운영풀 60% · 적립풀 30% · 배당풀 10%)',
              style: TextStyle(fontSize: 12, color: textGrey),
            ),
            const SizedBox(height: 12),

            for (var i = 0; i < _pools.length; i++) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.all(Radius.circular(18)),
                  boxShadow: [
                    BoxShadow(color: Color(0x0A000D1A), blurRadius: 10, offset: Offset(0, 6)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 8,
                          backgroundColor: _parseHex(_pools[i].color.text, primaryBlue),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _pools[i].label.text.isEmpty ? '풀 ${i + 1}' : _pools[i].label.text,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Color(0xFFD65A4E)),
                          onPressed: () => _removePool(i),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _pools[i].id,
                            decoration: _decoration('아이디', hint: 'operation'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _pools[i].label,
                            decoration: _decoration('이름', hint: '운영풀'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _pools[i].ratio,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _decoration('비율(%)'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _pools[i].amount,
                            keyboardType: TextInputType.number,
                            decoration: _decoration('금액(원)'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _pools[i].color,
                            decoration: _decoration('색상', hint: '#3182f6'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _pools[i].note,
                            decoration: _decoration('메모', hint: '운영 자금'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (_pools.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('풀이 없어요. 위의 "풀 추가"로 만들어 보세요.', style: TextStyle(fontSize: 12, color: textGrey)),
              ),

            const SizedBox(height: 12),
            const Divider(color: Color(0xFFE5E8EB)),
            const SizedBox(height: 20),

            // 공지 섹션
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '재무 공지',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: textDark),
                ),
                TextButton.icon(
                  onPressed: _addNotice,
                  icon: const Icon(Icons.add_rounded, size: 18, color: primaryBlue),
                  label: const Text('공지 추가', style: TextStyle(fontSize: 13, color: primaryBlue)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              '재정 권한이 있는 구성원에게만 보이는 짧은 공지예요',
              style: TextStyle(fontSize: 12, color: textGrey),
            ),
            const SizedBox(height: 12),

            for (var i = 0; i < _notices.length; i++) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.all(Radius.circular(18)),
                  boxShadow: [
                    BoxShadow(color: Color(0x0A000D1A), blurRadius: 10, offset: Offset(0, 6)),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _notices[i],
                        decoration: _decoration('공지 ${i + 1}', hint: '예: 이번 달 급여는 25일에 지급돼요'),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Color(0xFFD65A4E)),
                      onPressed: () => _removeNotice(i),
                    ),
                  ],
                ),
              ),
            ],
            if (_notices.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('등록된 공지가 없어요.', style: TextStyle(fontSize: 12, color: textGrey)),
              ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}