import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../app/router.dart';
import 'package:teamspace/app/departments.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/repositories/auth_repository.dart';

class AccountRequestScreen extends StatefulWidget {
  const AccountRequestScreen({super.key});

  @override
  State<AccountRequestScreen> createState() => _AccountRequestScreenState();
}

class _AccountRequestScreenState extends State<AccountRequestScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _majorController = TextEditingController();
  final TextEditingController _generationController = TextEditingController();
  final TextEditingController _commentController = TextEditingController();

  String? _selectedDepartment;
  bool _obscurePassword = true;
  bool _isLoading = false;

  // 서버가 받는 공식 부서 11개 (app/departments.dart)
  final List<String> _departments = Departments.official;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _majorController.dispose();
    _generationController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();

    if (name.isEmpty || email.isEmpty || _selectedDepartment == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('모든 필수 항목을 입력 및 선택해 주세요.')),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);

    try {
      // POST /auth/signup-requests
      await AuthRepository.instance.requestSignup(
        email: email,
        name: name,
        dept: _selectedDepartment!,
        password: _passwordController.text,
        major: _majorController.text.trim(),
        cohort: _generationController.text.trim(),
        message: _commentController.text.trim(),
      );

      if (!mounted) return;

      final now = DateTime.now();
      final formattedDate =
          '${now.year}. ${now.month.toString().padLeft(2, '0')}. ${now.day.toString().padLeft(2, '0')} '
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

      context.go(
        AppRoutes.requestSuccess,
        extra: {
          'name': name,
          'email': email,
          'department': _selectedDepartment!,
          'major': _majorController.text.trim(),
          'generation': _generationController.text.trim(),
          'comment': _commentController.text.trim(),
          'requestedAt': formattedDate,
        },
      );
    } on ApiException catch (e) {
      // 409: 이미 등록된 이메일 / 이미 검토 중인 요청, 422: 입력값 오류 등
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showDepartmentPicker(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 40),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            // 11개라 화면이 작으면 넘칠 수 있어서 높이를 제한하고 스크롤해요
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.7,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: _departments.asMap().entries.map((entry) {
                  final index = entry.key;
                  final dept = entry.value;
                  final isSelected = _selectedDepartment == dept;

                  return Column(
                    children: [
                      InkWell(
                        onTap: () {
                          setState(() {
                            _selectedDepartment = dept;
                          });
                          Navigator.pop(context);
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          color: isSelected ? const Color(0xFFF0F5FF) : Colors.white,
                          child: Row(
                            children: [
                              SizedBox(
                                width: 24,
                                child: isSelected
                                    ? const Icon(
                                  Icons.check_rounded,
                                  color: Color(0xFF3182F6),
                                  size: 18,
                                )
                                    : null,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                dept,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  color: isSelected
                                      ? const Color(0xFF3182F6)
                                      : const Color(0xFF191F28),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (index < _departments.length - 1)
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: Color(0xFFF6F7F9),
                        ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF3182F6);
    const inkColor = Color(0xFF191F28);
    const ink2Color = Color(0xFF4E5968);
    const fieldBgColor = Color(0xFFF6F7F9);
    const textGreyColor = Color(0xFF8B95A1);
    const noticeBgColor = Color(0xFFF1F6FE);
    const validGreen = Color(0xFF2E9A69);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),

              // 1. 원형 뒤로가기 버튼
              InkWell(
                onTap: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.login);
                  }
                },
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: fieldBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chevron_left_rounded,
                    color: inkColor,
                    size: 18,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // 2. ACCOUNT REQUEST 태그
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: primaryBlue,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'ACCOUNT REQUEST',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: primaryBlue,
                      letterSpacing: 0.22,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // 3. 타이틀 & 서브타이틀
              const Text(
                '인하우스 계정을\n요청할게요.',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: inkColor,
                  height: 1.4167,
                  letterSpacing: -0.48,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '운영진이 확인한 뒤 접근 권한을 열어드려요.',
                style: TextStyle(
                  fontSize: 14,
                  color: ink2Color,
                ),
              ),

              const SizedBox(height: 32),

              // 4. 이름 필드
              const Text(
                '이름',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: inkColor,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  hintText: '이름을 입력해 주세요',
                  hintStyle: const TextStyle(color: textGreyColor, fontSize: 15),
                  filled: true,
                  fillColor: fieldBgColor,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // 5. 학교 / 업무 이메일 필드
              const Text(
                '학교 / 업무 이메일',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: inkColor,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: '이메일을 입력해 주세요',
                  hintStyle: const TextStyle(color: textGreyColor, fontSize: 15),
                  filled: true,
                  fillColor: fieldBgColor,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: const Icon(
                    Icons.mail_outline_rounded,
                    color: textGreyColor,
                    size: 20,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // 6. 소속 부서 선택 필드 (커스텀 팝업)
              const Text(
                '소속 부서',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: inkColor,
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _showDepartmentPicker(context),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  decoration: BoxDecoration(
                    color: fieldBgColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _selectedDepartment ?? '부서를 선택해 주세요',
                        style: TextStyle(
                          fontSize: 15,
                          color: _selectedDepartment == null
                              ? textGreyColor
                              : inkColor,
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: textGreyColor,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // 7. 비밀번호 필드
              const Text(
                '비밀번호',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: inkColor,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  hintText: '••••••••••',
                  hintStyle: const TextStyle(color: textGreyColor, fontSize: 15),
                  filled: true,
                  fillColor: fieldBgColor,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: textGreyColor,
                      size: 20,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                ),
              ),

              const SizedBox(height: 8),

              const Row(
                children: [
                  Icon(
                    Icons.check_rounded,
                    color: validGreen,
                    size: 16,
                  ),
                  SizedBox(width: 4),
                  Text(
                    '영문 · 숫자 포함 8자 이상',
                    style: TextStyle(
                      fontSize: 12,
                      color: validGreen,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // 💡 8. 전공 (선택) & 기수 (선택) 가로배치 필드
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '전공 (선택)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: inkColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _majorController,
                          decoration: InputDecoration(
                            hintText: '예: 스마트IoT과',
                            hintStyle: const TextStyle(color: textGreyColor, fontSize: 14),
                            filled: true,
                            fillColor: fieldBgColor,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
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
                        const Text(
                          '기수 (선택)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: inkColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _generationController,
                          decoration: InputDecoration(
                            hintText: '예: 9기',
                            hintStyle: const TextStyle(color: textGreyColor, fontSize: 14),
                            filled: true,
                            fillColor: fieldBgColor,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // 💡 9. 하고 싶은 말 (선택) 필드 및 카운터
              const Text(
                '하고 싶은 말 (선택)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: inkColor,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _commentController,
                maxLines: 4,
                maxLength: 200,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontSize: 14, color: inkColor),
                decoration: InputDecoration(
                  hintText: '참여하고 싶은 프로젝트나 운영진에게 전할 말을 적어 주세요.',
                  hintStyle: const TextStyle(color: textGreyColor, fontSize: 14, height: 1.4),
                  filled: true,
                  fillColor: fieldBgColor,
                  contentPadding: const EdgeInsets.all(16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '${_commentController.text.length} / 200',
                  style: const TextStyle(
                    fontSize: 12,
                    color: textGreyColor,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // 10. 안내 카드
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: noticeBgColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      color: primaryBlue,
                      size: 16,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '요청 정보는 운영진(NativeOps)만 확인해요.\n승인되면 메일과 알림으로 알려드려요.',
                        style: TextStyle(
                          fontSize: 13,
                          color: primaryBlue,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 11. 계정 요청하기 버튼
              Container(
                width: double.infinity,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: primaryBlue.withOpacity(0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  )
                      : const Text(
                    '계정 요청하기',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // 12. 하단 로그인 전환 링크
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    '이미 계정이 있나요? ',
                    style: TextStyle(
                      fontSize: 14,
                      color: textGreyColor,
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(AppRoutes.login);
                      }
                    },
                    child: const Text(
                      '로그인',
                      style: TextStyle(
                        fontSize: 14,
                        color: primaryBlue,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}