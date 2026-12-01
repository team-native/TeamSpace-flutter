import 'package:flutter/material.dart';

/// 💡 [피그마 01-6] 로그인 만료 안내 iOS Alert 다이얼로그
Future<void> showLoginExpiredDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false, // 배경 터치로 닫힘 방지
    builder: (BuildContext dialogContext) {
      const primaryBlue = Color(0xFF3182F6);
      const textDark = Color(0xFF191F28);
      const textSub = Color(0xFF8B95A1);

      return Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 36),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 상단 자물쇠 아이콘 배지
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEEF4FF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lock_outlined,
                      color: primaryBlue,
                      size: 22,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 타이틀
                  const Text(
                    '로그인이 만료됐어요',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),

                  // 안내 문구
                  const Text(
                    '보안을 위해 다시 로그인해 주세요.\n작성 중이던 내용은 저장되지 않았을 수 있어요.',
                    style: TextStyle(
                      fontSize: 14,
                      color: textSub,
                      height: 1.6,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0x0D191F28)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    '다시 로그인',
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
      );
    },
  );
}