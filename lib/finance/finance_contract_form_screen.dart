import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/models/finance_models.dart';
import 'package:teamspace/data/repositories/finance_repository.dart';

/// 계약 정보 등록 · 수정
/// - POST  /admin/finance/contracts            (계약 정보 등록, Admin · FA만 가능, 프로젝트당 1건)
/// - PATCH /admin/finance/contracts/{project}   (계약 정보 수정, Admin · FA만 가능)
///
/// extra 로 FinanceContract를 받으면 수정 모드(프로젝트는 고정), 없으면 새 등록 모드예요.
/// 등록 모드에서는 project(프로젝트 식별자)를 직접 입력해야 해요.
class FinanceContractFormScreen extends StatefulWidget {
  const FinanceContractFormScreen({super.key, this.contract, this.initialProject});

  final FinanceContract? contract;
  /// 등록 모드에서 프로젝트를 미리 알고 있을 때(예: 수금 내역에서 진입) 채워 넣는 값이에요.
  final String? initialProject;

  @override
  State<FinanceContractFormScreen> createState() => _FinanceContractFormScreenState();
}

class _FinanceContractFormScreenState extends State<FinanceContractFormScreen> {
  late final TextEditingController _projectController;
  late final TextEditingController _clientController;
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _amountController;
  late final TextEditingController _pmController;
  late final TextEditingController _participantsController;
  bool _vatIncluded = false;
  DateTime? _contractDate;
  DateTime? _startDate;
  DateTime? _deliveredDate;
  DateTime? _paidDate;
  bool _isSaving = false;

  bool get _isEdit => widget.contract != null;

  @override
  void initState() {
    super.initState();
    final c = widget.contract;
    _projectController = TextEditingController(text: c?.project ?? widget.initialProject ?? '');
    _clientController = TextEditingController(text: c?.client ?? '');
    _titleController = TextEditingController(text: c != null && c.title != c.project ? c.title : '');
    _descriptionController = TextEditingController(text: c?.description ?? '');
    _amountController = TextEditingController(text: c?.amount != null ? '${c!.amount}' : '');
    _pmController = TextEditingController(text: c?.pm ?? '');
    _participantsController = TextEditingController(text: c?.participants != null ? '${c!.participants}' : '');
    _vatIncluded = c?.vatIncluded ?? false;
    _contractDate = _parse(c?.contractDate);
    _startDate = _parse(c?.startDate);
    _deliveredDate = _parse(c?.deliveredDate);
    _paidDate = _parse(c?.paidDate);
  }

  DateTime? _parse(String? s) => (s == null || s.isEmpty) ? null : DateTime.tryParse(s);

  @override
  void dispose() {
    _projectController.dispose();
    _clientController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _amountController.dispose();
    _pmController.dispose();
    _participantsController.dispose();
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

  String? _isoDate(DateTime? d) {
    if (d == null) return null;
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> _pickDate(DateTime? current, void Function(DateTime?) onPicked) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => onPicked(picked));
  }

  Future<void> _submit() async {
    final project = _projectController.text.trim();
    if (project.isEmpty) return _toast('프로젝트 식별자를 입력해 주세요.');

    final amountText = _amountController.text.trim();
    final amount = amountText.isEmpty ? null : int.tryParse(amountText.replaceAll(',', ''));
    if (amountText.isNotEmpty && amount == null) return _toast('계약 금액을 올바르게 입력해 주세요.');

    final participantsText = _participantsController.text.trim();
    final participants = participantsText.isEmpty ? null : int.tryParse(participantsText);
    if (participantsText.isNotEmpty && participants == null) return _toast('참여 인원을 올바르게 입력해 주세요.');

    final payload = <String, dynamic>{
      'project': project,
      'client': _clientController.text.trim(),
      if (_titleController.text.trim().isNotEmpty) 'title': _titleController.text.trim(),
      'description': _descriptionController.text.trim(),
      if (amount != null) 'amount': amount,
      'vatIncluded': _vatIncluded,
      'pm': _pmController.text.trim(),
      if (participants != null) 'participants': participants,
      if (_isoDate(_contractDate) != null) 'contractDate': _isoDate(_contractDate),
      if (_isoDate(_startDate) != null) 'startDate': _isoDate(_startDate),
      if (_isoDate(_deliveredDate) != null) 'deliveredDate': _isoDate(_deliveredDate),
      if (_isoDate(_paidDate) != null) 'paidDate': _isoDate(_paidDate),
    };

    setState(() => _isSaving = true);
    try {
      if (_isEdit) {
        await FinanceRepository.instance.patchContract(widget.contract!.project, payload);
        if (!mounted) return;
        _toast('계약 정보를 수정했어요.');
      } else {
        await FinanceRepository.instance.createContract(payload);
        if (!mounted) return;
        _toast('계약 정보를 등록했어요.');
      }
      context.pop(true);
    } on ApiException catch (e) {
      if (e.isForbidden) {
        _toast('계약 정보 등록 · 수정 권한이 없어요.');
      } else if (e.isConflict) {
        _toast('해당 프로젝트의 계약 정보가 이미 등록되어 있어요.');
      } else {
        _toast(e.message);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFF6F7F9);
    const textDark = Color(0xFF191F28);
    const textGrey = Color(0xFF4E5968);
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
          _isEdit ? '계약 정보 수정' : '계약 정보 등록',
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
                  const Text('프로젝트 식별자', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 4),
                  Text(
                    _isEdit ? '등록 후에는 바꿀 수 없어요.' : '수금 내역의 프로젝트명과 똑같이 입력해야 매칭돼요.',
                    style: const TextStyle(fontSize: 11, color: textGrey),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _projectController,
                    enabled: !_isEdit,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('거래처', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _clientController,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('계약명 (선택)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 4),
                  const Text('비워 두면 프로젝트 식별자가 제목으로 보여요.', style: TextStyle(fontSize: 11, color: textGrey)),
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
                  const Text('설명 · 요약', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _descriptionController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('계약 금액', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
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
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Switch(
                        value: _vatIncluded,
                        onChanged: (v) => setState(() => _vatIncluded = v),
                        activeColor: primaryBlue,
                      ),
                      const Text('부가세 포함', style: TextStyle(fontSize: 13, color: textDark)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('담당 PM', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _pmController,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('참여 인원', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _participantsController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                isDense: true,
                                suffixText: '명',
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildDateRow('계약일', _contractDate, (d) => _contractDate = d),
                  const SizedBox(height: 12),
                  _buildDateRow('시작일', _startDate, (d) => _startDate = d),
                  const SizedBox(height: 12),
                  _buildDateRow('납품일', _deliveredDate, (d) => _deliveredDate = d),
                  const SizedBox(height: 12),
                  _buildDateRow('대금 지급일', _paidDate, (d) => _paidDate = d),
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

  Widget _buildDateRow(String label, DateTime? value, void Function(DateTime?) onPicked) {
    const textDark = Color(0xFF191F28);
    return Row(
      children: [
        SizedBox(
          width: 86,
          child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textDark)),
        ),
        Expanded(
          child: GestureDetector(
            onTap: () => _pickDate(value, onPicked),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE5E8EB)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_fmtDate(value), style: const TextStyle(fontSize: 13, color: textDark)),
                  if (value != null)
                    GestureDetector(
                      onTap: () => setState(() => onPicked(null)),
                      child: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF8B95A1)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}