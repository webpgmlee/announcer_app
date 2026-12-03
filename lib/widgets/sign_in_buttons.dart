// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../account/account_config.dart';
import '../theme.dart';

/// 로그인 버튼 (각 회사의 버튼 색 안내를 따른다). 키가 없으면 흐리게 하고 "준비 중"을 붙인다.
class SignInButton extends StatelessWidget {
  const SignInButton({
    super.key,
    required this.provider,
    required this.ready,
    required this.onTap,
  });
  final AuthProvider provider;
  final bool ready;
  final VoidCallback onTap;

  static const _kakaoYellow = Color(0xFFFEE500);
  static const _kakaoText = Color(0xFF191919);
  static const _naverGreen = Color(0xFF03C75A);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (Color bg, Color fg, Widget mark) = switch (provider) {
      AuthProvider.kakao => (
        _kakaoYellow,
        _kakaoText,
        const Icon(Icons.chat_bubble_rounded, size: 18, color: _kakaoText),
      ),
      AuthProvider.naver => (
        _naverGreen,
        Colors.white,
        const Text(
          'N',
          style: TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      AuthProvider.google => (
        Colors.white,
        const Color(0xFF1F1F1F),
        const Text(
          'G',
          style: TextStyle(
            color: Color(0xFF4285F4),
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    };
    final label = '${provider.label}로 시작하기${ready ? '' : ' · 준비 중'}';
    return Opacity(
      opacity: ready ? 1 : 0.45,
      child: Material(
        color: bg,
        shape: StadiumBorder(
          side: provider == AuthProvider.google
              ? BorderSide(color: p.border)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('sign-in-${provider.name}'),
          onTap: ready ? onTap : null,
          child: SizedBox(
            height: 50,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                mark,
                const SizedBox(width: 10),
                Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
