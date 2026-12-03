// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'home_tab.dart';

/// 시작 화면 다음의 메인 화면. 카드를 누르면 발음연습·원고관리·녹음관리·퍼펙트딕션이 열리고,
/// 오른쪽 위 설정 버튼으로 설정(내 연습, 화면 테마)을 연다.
class HomeMenu extends StatelessWidget {
  const HomeMenu({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(body: HomeTab());
}
