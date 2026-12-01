import 'package:flutter/material.dart';

/// 앱 전체에서 카드 · 버튼에 공통으로 쓰는 그림자 스타일.
/// 화면마다 BoxShadow를 따로 적지 말고 이 값을 가져다 쓰면
/// 그림자 느낌을 한곳에서 통일/관리할 수 있어요.
class AppShadows {
  AppShadows._();

  /// 기본 카드 그림자 (home_screen의 결재 카드에 쓰던 값과 동일)
  static List<BoxShadow> get card => [
    BoxShadow(
      color: Colors.black.withOpacity(0.03),
      blurRadius: 10,
      offset: const Offset(0, 2),
    ),
  ];
}