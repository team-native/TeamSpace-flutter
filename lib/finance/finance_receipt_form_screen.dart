import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/models/finance_models.dart';
import 'package:teamspace/data/repositories/finance_repository.dart';

/// 수금 등록 · 수정
/// - POST  /admin/finance/receipts         (수금 등록, Admin · FA만 가능)
/// - PATCH /admin/finance/receipts/{id}    (수금 상태 수정, Admin · FA만 가능)
/// extra 로 FinanceReceipt를 받으면 수정 모드, 없으면 새 등록 모드예요.
class FinanceReceiptFormScreen extends StatefulWidget {
  const FinanceReceiptFormScreen({super.key, this.receipt});

  final FinanceReceipt? receipt;

  @override
  State<FinanceReceiptFormScreen> createState() => _FinanceReceiptFormScreenState();
}

class _FinanceReceiptFormScreenState extends State<FinanceReceiptFormScreen> {
  static const _statusOptions = ['입금 완료', '입금 대기', '청구 완료', '연체'];

  late final TextEditingController _clientController;
  late final TextEditingController _projectController;
  late final TextEditingController _amountController;
  late String _status;
  DateTime? _date;
  bool _isSaving = false;

  bool get _isEdit => widget.receipt != null;

  @override
  void initState() {
    super.initState();
    final r = widget.receipt;
    _clientController = TextEditingController(text: r?.client ?? '');
    _projectController = TextEditingController(text: r?.project ?? '');
    _amountController = TextEditingController(text: r?.amount != null ? '${r!.amount}' : '');
    _status = (r != null && _statusOptions.contains(r.status)) ? r.status : _statusOptions.first;
    _date = r != null ? DateTime.tryParse(r.date) : DateTime.now();
  }

  @override
  void dispose() {
    _clientController.dispose();
    _projectController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _fmtDate(DateTime? d) {
    if (d == null) return '선택';
    return '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    final client = _clientController.text.trim();
    final project = _projectController.text.trim();
    final amountText = _amountController.text.trim();
    if (client.isEmpty) return _toast('거래처를 입력해 주세요.');
    if (project.isEmpty) return _toast('프로젝트를 입력해 주세요.');
    final amount = int.tryParse(amountText.replaceAll(',', ''));
    if (amount == null || amount < 0) return _toast('금액을 올바르게 입력해 주세요.');
    if (_date == null) return _toast('날짜를 선택해 주세요.');

    final dateStr =
        '${_date!.year.toString().padLeft(4, '0')}-${_date!.month.toString().padLeft(2, '0')}-${_date!.day.toString().padLeft(2, '0')}';

    setState(() => _isSaving = true);
    try {
      if (_isEdit) {
        await FinanceRepository.instance.patchReceipt(widget.receipt!.id, {
          'client': client,
          'project': project,
          'amount': amount,
          'status': _status,
          'date': dateStr,
        });
        if (!mounted) return;
        _toast('수금 내역을 수정했어요.');
      } else {
        await FinanceRepository.instance.createReceipt(
          client: client,
          project: project,
          amount: amount,
          status: _status,
          date: dateStr,
        );
        if (!mounted) return;
        _toast('수금 내역을 등록했어요.');
      }
      context.pop(true);
    } on ApiException catch (e) {
      _toast(e.isForbidden ? '수금 등록 · 수정 권한이 없어요.' : e.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFF6F7F9);
    const textDark = Color(0xFF191F28);
    const primaryBlue = Color(0xFF3182F6);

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
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.fromBorderSide(
                  BorderSide(color: Color(0xFFE5E8EB)),
                ),
              ),
              child: const Icon(Icons.chevron_left_rounded, color: textDark, size: 18),
            ),
          ),
        ),
        title: Text(
          _isEdit ? '수금 내역 수정' : '수금 등록',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textDark),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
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
                  const Text('거래처', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _clientController,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                      hintText: '예: ㈜ 팀스페이스',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('프로젝트', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _projectController,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('금액', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                      suffixText: '원',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('상태', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFE5E8EB)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _status,
                        isExpanded: true,
                        items: _statusOptions
                            .map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 13))))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _status = v);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('날짜', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _pickDate,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFE5E8EB)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_fmtDate(_date), style: const TextStyle(fontSize: 13, color: textDark)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryBlue,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _isSaving
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
                    : Text(
                  _isEdit ? '수정 저장' : '등록',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}