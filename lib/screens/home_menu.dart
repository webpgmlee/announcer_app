// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme.dart';
import 'home_tab.dart';
import 'my_screen.dart';
import 'perfect_diction_screen.dart';
import 'recordings_screen.dart';
import 'script_manage_screen.dart';

/// 시작 화면 다음의 메인 화면: 아래 탭 막대로 홈 / 원고관리 / 녹음관리 / 퍼펙트딕션 / 마이를 오간다.
/// 발음연습은 홈의 파란 카드에서 시작한다.
class HomeMenu extends StatefulWidget {
  const HomeMenu({super.key});

  @override
  State<HomeMenu> createState() => _HomeMenuState();
}

class _NavItem {
  const _NavItem(this.label, this.icon);
  final String label;
  final IconData icon;
}

const _items = [
  _NavItem('홈', Icons.home_outlined),
  _NavItem('원고관리', Icons.description_outlined),
  _NavItem('녹음관리', Icons.graphic_eq_rounded),
  _NavItem('퍼펙트딕션', Icons.record_voice_over_outlined),
  _NavItem('마이', Icons.person_outline_rounded),
];

class _HomeMenuState extends State<HomeMenu> {
  int _index = 0;

  /// 한 번 연 탭만 만든다 (처음부터 모든 탭의 목록을 읽지 않게).
  final _opened = <int>{0};

  void _select(int i) => setState(() {
        _index = i;
        _opened.add(i);
      });

  Widget _tab(int i) => switch (i) {
        0 => HomeTab(onSelectTab: _select),
        1 => const ScriptManageScreen(),
        2 => const RecordingsScreen(),
        3 => const PerfectDictionScreen(),
        _ => const MyScreen(),
      };

  @override
  Widget build(BuildContext context) => PopScope(
        // 다른 탭에서 뒤로 가기를 누르면 앱을 닫지 않고 홈으로 돌아간다.
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _select(0);
        },
        child: Scaffold(
          body: IndexedStack(
            index: _index,
            children: [
              for (var i = 0; i < _items.length; i++)
                _opened.contains(i) ? _tab(i) : const SizedBox.shrink(),
            ],
          ),
          bottomNavigationBar: _BottomBar(index: _index, onSelect: _select),
        ),
      );
}

/// 둥근 알약 모양의 아래 탭 막대. 고른 탭은 흰 동그라미로 띄운다.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(34),
            border: Border.all(color: p.line),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (var i = 0; i < _items.length; i++)
                Tooltip(
                  message: _items[i].label,
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: _items[i].label,
                    child: InkResponse(
                      key: ValueKey('nav-$i'),
                      onTap: () => onSelect(i),
                      radius: 28,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == index
                              ? (Theme.of(context).brightness == Brightness.dark
                                  ? const Color(0xFF2E2D2B)
                                  : Colors.white)
                              : Colors.transparent,
                          boxShadow: i == index
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 12,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: Icon(
                          _items[i].icon,
                          color: i == index ? p.ink : p.muted,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
