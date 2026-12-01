import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import '../app/router.dart';
import 'login_expired_dialog.dart'; // 💡 만료 팝업 모듈 임포트
import '../core/network/api_exception.dart';
import '../data/repositories/auth_repository.dart';

class LoginScreen extends StatefulWidget {
  final bool isExpired; // 💡 로그인 만료로 인한 진입 여부

  const LoginScreen({
    super.key,
    this.isExpired = true,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _keepLoggedIn = true;
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // 💡 로그인 만료 진입 시 렌더링 후 만료 팝업 자동 노출
    if (widget.isExpired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        showLoginExpiredDialog(context);
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('이메일과 비밀번호를 입력해 주세요.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await AuthRepository.instance.login(
        email: email,
        password: password,
        keepLoggedIn: _keepLoggedIn,
      );
      if (!mounted) return;
      context.go(AppRoutes.home);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// POST /auth/password-reset-requests
  /// 서버는 가입 여부와 상관없이 accepted를 돌려줘서, 안내 문구도 "가입된 이메일이라면"으로 써요
  Future<void> _sendPasswordReset(String email) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await AuthRepository.instance.requestPasswordReset(email);
      messenger.showSnackBar(
        SnackBar(
          content: Text('가입된 이메일이라면 $email (으)로 재설정 링크를 보내드렸어요.'),
        ),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  void _showFindPasswordDialog(BuildContext context) {
    final TextEditingController resetEmailController = TextEditingController();

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 44),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.13),
                  blurRadius: 60,
                  offset: const Offset(0, 24),
                  spreadRadius: -4,
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                  child: Column(
                    children: [
                      const Text(
                        '비밀번호 찾기',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191F28),
                          letterSpacing: -0.16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '가입한 이메일로 재설정 링크를 보내드려요.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF4E5968),
                          letterSpacing: -0.065,
                        ),
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: resetEmailController,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(fontSize: 14, color: Color(0xFF191F28)),
                        decoration: InputDecoration(
                          hintText: 's00000@gsm.hs.kr',
                          hintStyle: const TextStyle(
                            color: Color(0xFF8B95A1),
                            fontSize: 14,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF6F7F9),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, thickness: 1, color: Color(0xFFE5E8EB)),
                SizedBox(
                  height: 52,
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => Navigator.pop(dialogContext),
                          child: const Center(
                            child: Text(
                              '취소',
                              style: TextStyle(
                                fontSize: 15,
                                color: Color(0xFF4E5968),
                                fontWeight: FontWeight.normal,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: Color(0xFFE5E8EB),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            final email = resetEmailController.text.trim();
                            if (email.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('가입한 이메일을 입력해 주세요.'),
                                ),
                              );
                              return;
                            }
                            Navigator.pop(dialogContext);
                            _sendPasswordReset(email);
                          },
                          child: const Center(
                            child: Text(
                              '보내기',
                              style: TextStyle(
                                fontSize: 15,
                                color: Color(0xFF3182F6),
                                fontWeight: FontWeight.bold,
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

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 32),

              // 1. 브랜드 로고
              SvgPicture.asset(
                'assets/images/logo-lockup.svg',
                height: 28,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const Row(
                  );
                },
              ),

              const SizedBox(height: 36),

              // 2. 타이틀 & 서브타이틀
              const Text(
                '다시 만나서 반가워요.',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: inkColor,
                  letterSpacing: -0.56,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '승인된 Native 계정으로 로그인해 주세요.',
                style: TextStyle(
                  fontSize: 15,
                  color: ink2Color,
                ),
              ),

              const SizedBox(height: 36),

              // 3. 이메일 입력 필드
              const Text(
                '이메일',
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
                  hintText: 'name@native.team',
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

              // 4. 비밀번호 입력 필드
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
                  hintText: '비밀번호를 입력하세요',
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
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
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

              const SizedBox(height: 14),

              // 5. 로그인 상태 유지 & 비밀번호 찾기
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _keepLoggedIn = !_keepLoggedIn;
                      });
                    },
                    child: Row(
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: Checkbox(
                            value: _keepLoggedIn,
                            activeColor: primaryBlue,
                            checkColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                            ),
                            side: const BorderSide(color: Color(0xFFD1D5DB), width: 1.5),
                            onChanged: (val) {
                              setState(() {
                                _keepLoggedIn = val ?? false;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          '로그인 상태 유지',
                          style: TextStyle(
                            fontSize: 13,
                            color: ink2Color,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _showFindPasswordDialog(context),
                    child: const Text(
                      '비밀번호 찾기',
                      style: TextStyle(
                        fontSize: 13,
                        color: textGreyColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 120),

              // 6. 로그인 버튼
              Container(
                width: double.infinity,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: primaryBlue.withOpacity(0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleLogin,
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
                    '로그인',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // 7. 계정 요청 링크
              Center(
                child: GestureDetector(
                  onTap: () {
                    context.push(AppRoutes.accountRequest);
                  },
                  child: RichText(
                    text: const TextSpan(
                      text: '계정이 없으신가요? ',
                      style: TextStyle(
                        fontSize: 14,
                        color: textGreyColor,
                      ),
                      children: [
                        TextSpan(
                          text: '인하우스 계정 요청하기',
                          style: TextStyle(
                            color: primaryBlue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}