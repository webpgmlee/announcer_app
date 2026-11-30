// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/diction_wave.dart';
import '../widgets/theme_sheet.dart';
import 'perfect_diction_screen.dart';
import 'practice_pick_screen.dart';
import 'recordings_screen.dart';
import 'script_manage_screen.dart';

/// 시작 화면 다음의 메인 메뉴: 발음연습 / 원고관리 / 녹음관리 / 퍼펙트딕션.
class HomeMenu extends StatelessWidget {
  const HomeMenu({super.key});

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final cards = [
      _MenuCard(
        label: '발음연습',
        description: '원고를 골라 바로 녹음',
        icon: Icons.mic_none,
        onTap: () => _open(context, const PracticePickScreen()),
      ),
      _MenuCard(
        label: '원고관리',
        description: '원고와 폴더 정리',
        icon: Icons.article_outlined,
        onTap: () => _open(context, const ScriptManageScreen()),
      ),
      _MenuCard(
        label: '녹음관리',
        description: '지난 연습 녹음',
        icon: Icons.graphic_eq,
        onTap: () => _open(context, const RecordingsScreen()),
      ),
      _MenuCard(
        label: '퍼펙트딕션',
        description: '딕션 챌린지, 별 모으기',
        icon: Icons.auto_awesome_outlined,
        onTap: () => _open(context, const PerfectDictionScreen()),
      ),
    ];

    // 가로 화면처럼 높이가 낮으면 로고를 한 줄로 줄여 메뉴 카드에 자리를 준다.
    final compact = MediaQuery.sizeOf(context).height < 600;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  DictionWaveBanner(compact: compact),
                  const Positioned(top: -8, right: -8, child: ThemeButton()),
                ],
              ),
              SizedBox(height: compact ? 14 : 20),
              Expanded(
                // 카드 두 줄이 화면 높이 안에 모두 들어가도록 비율을 맞춘다 (가로 화면 포함).
                child: LayoutBuilder(
                  builder: (context, c) {
                    const gap = 14.0;
                    final cellW = (c.maxWidth - gap) / 2;
                    final cellH = (c.maxHeight - gap) / 2;
                    return GridView.count(
                      crossAxisCount: 2,
                      mainAxisSpacing: gap,
                      crossAxisSpacing: gap,
                      childAspectRatio: (cellW / cellH).clamp(0.6, 3.0),
                      physics: const NeverScrollableScrollPhysics(),
                      children: cards,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.label,
    required this.description,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final String description;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: context.palette.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: context.palette.line),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: context.palette.ink,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: context.palette.background),
            ),
            const Spacer(),
            Text(
              label,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w600,
                color: context.palette.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              description,
              style: TextStyle(fontSize: 13, color: context.palette.muted),
            ),
          ],
        ),
      ),
    ),
  );
}
