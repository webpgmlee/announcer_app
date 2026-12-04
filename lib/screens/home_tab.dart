// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analysis/language.dart';
import '../data/challenge_repository.dart';
import '../data/models.dart';
import '../data/practice_state.dart';
import '../data/twisters.dart';
import '../providers.dart';
import '../theme.dart';
import '../analysis/practice_week.dart';
import '../widgets/logo.dart';
import '../widgets/practice_week_strip.dart';
import '../widgets/script_browser.dart';
import 'perfect_diction_screen.dart';
import 'practice_calendar_screen.dart';
import 'practice_pick_screen.dart';
import 'recordings_screen.dart';
import 'script_manage_screen.dart';
import 'settings_screen.dart';

/// 메인 메뉴의 홈 탭: 로고, 이번 주 연습 캘린더, 발음연습(크게), 원고관리·녹음관리, 퍼펙트딕션.
/// 카드를 누르면 그 화면이 열리고, 오른쪽 위 버튼은 설정을 연다.
class HomeTab extends ConsumerWidget {
  const HomeTab({super.key});

  static void _open(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SafeArea(
      child: _FitToScreen(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        children: [
          Row(
            children: [
              const Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Wordmark(height: 32),
                ),
              ),
              const SizedBox(width: 12),
              // 사람 모양 "사용자 설정" 아이콘. 라이트는 흰 동그라미, 다크는 어두운 동그라미.
              _CircleButton(
                tooltip: '설정',
                icon: Icons.manage_accounts_outlined,
                background: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF2E2D2B)
                    : Colors.white,
                bordered: true,
                onTap: () => _open(context, const SettingsScreen()),
              ),
            ],
          ),
          const SizedBox(height: 18),
          PracticeWeekStrip(
            week: practiceWeek([
              for (final s
                  in ref.watch(allSessionsProvider).value ??
                      const <PracticeSession>[])
                s.createdAt,
            ], DateTime.now()),
            onTap: () => _open(context, const PracticeCalendarScreen()),
          ),
          const SizedBox(height: 14),
          const _PracticeHero(),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ScriptsCard(
                    onTap: () => _open(context, const ScriptManageScreen()),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _RecordingsCard(
                    onTap: () => _open(context, const RecordingsScreen()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _PerfectCard(
            onTap: () => _open(context, const PerfectDictionScreen()),
          ),
        ],
      ),
    );
  }
}

/// 흰 동그라미 아이콘 버튼 (오른쪽 위 설정, 카드의 화살표).
class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.size = 48,
    this.iconColor,
    this.background,
    this.bordered = false,
  });
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final double size;
  final Color? iconColor;
  final Color? background;

  /// 배경색을 줘도 얇은 테두리를 그린다.
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final button = Material(
      color: background ?? p.surface,
      shape: CircleBorder(
        side: BorderSide(
          color: background == null || bordered ? p.line : Colors.transparent,
        ),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.46, color: iconColor ?? p.ink),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}

/// 테두리만 있는 동그라미 안의 아이콘 (카드 왼쪽 위).
class _IconBadge extends StatelessWidget {
  const _IconBadge(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 48,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: context.palette.line),
    ),
    child: Icon(icon, size: 22, color: context.palette.ink),
  );
}

/// 둥근 카드 바탕.
class _Card extends StatelessWidget {
  const _Card({required this.onTap, required this.child, this.padding = 18});
  final VoidCallback onTap;
  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: EdgeInsets.all(padding), child: child),
      ),
    );
  }
}

/// 연습 중인 원고 수와, 가장 최근에 연습한 연습 중 원고.
({int count, Script? last}) _practicing(WidgetRef ref) {
  final scripts = ref.watch(scriptsProvider).value ?? const <Script>[];
  final stats = ref.watch(practiceStatsProvider).value ?? const {};
  Script? last;
  DateTime? lastAt;
  var count = 0;
  for (final s in scripts) {
    final st = stats[s.id];
    if (!isPracticing(s, st)) continue;
    count++;
    if (lastAt == null || st!.last.isAfter(lastAt)) {
      last = s;
      lastAt = st!.last;
    }
  }
  return (count: count, last: last);
}

/// 파란 발음연습 카드. 누르면 원고 고르기, 화살표는 최근 연습 원고로 바로 이어하기.
class _PracticeHero extends ConsumerWidget {
  const _PracticeHero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:count, :last) = _practicing(ref);
    void pick() => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const PracticePickScreen()));
    const white = Colors.white;
    return Material(
      key: const ValueKey('practice-hero'),
      // 다크 테마에서도 흰 글씨가 또렷하도록 진한 파랑을 그대로 쓴다.
      color: AppColors.light.blue,
      borderRadius: BorderRadius.circular(32),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      child: InkWell(
        onTap: pick,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.mic_none_rounded,
                          size: 16,
                          color: white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          count > 0 ? '연습 중 $count' : '새 연습',
                          style: const TextStyle(color: white, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  _CircleButton(
                    tooltip: last == null ? '원고 고르기' : '이어하기',
                    icon: Icons.arrow_forward_rounded,
                    background: white,
                    iconColor: const Color(0xFF1B1B1B),
                    onTap: last == null
                        ? pick
                        : () => openRecordPage(context, ref, last),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '발음연습',
                          style: TextStyle(
                            color: white,
                            fontSize: 30,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          last == null
                              ? '원고를 골라 바로 녹음'
                              : '이어하기 · ${displayTitle(last.title)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: white.withValues(alpha: 0.85),
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const _HeroWave(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 발음연습 카드 오른쪽 아래의 흰 파형 장식 (가운데 막대만 진하게).
class _HeroWave extends StatelessWidget {
  const _HeroWave();

  static const _levels = [0.3, 0.55, 0.45, 0.75, 1.0, 0.6, 0.8, 0.45, 0.3];
  static const _center = 4;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < _levels.length; i++)
          Container(
            width: i == _center ? 6 : 5,
            height: 56 * _levels[i],
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: i == _center ? 1 : 0.45),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    ),
  );
}

/// 카드 위쪽: 아이콘 동그라미 + 오른쪽 꺾쇠, 제목, 설명.
class _CardHead extends StatelessWidget {
  const _CardHead({
    required this.icon,
    required this.title,
    required this.description,
  });
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _IconBadge(icon),
            const Spacer(),
            Icon(Icons.chevron_right_rounded, color: p.muted),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(description, style: TextStyle(fontSize: 13, color: p.muted)),
      ],
    );
  }
}

/// 큰 숫자 + 작은 단위 ("14개", "338음절/분").
class _BigNumber extends StatelessWidget {
  const _BigNumber(this.value, this.unit);
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: value,
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w400,
            letterSpacing: -1.5,
            height: 1.1,
          ),
        ),
        TextSpan(
          text: ' $unit',
          style: TextStyle(fontSize: 13, color: context.palette.muted),
        ),
      ],
    ),
  );
}

class _ScriptsCard extends ConsumerWidget {
  const _ScriptsCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final scripts = ref.watch(scriptsProvider).value ?? const <Script>[];
    final levels = [
      for (var l = 1; l <= 3; l++)
        scripts.where((s) => s.difficulty == l).length,
    ];
    final leveled = levels.fold(0, (a, b) => a + b);
    return _Card(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHead(
            icon: Icons.description_outlined,
            title: '원고관리',
            description: '원고와 폴더 정리',
          ),
          const SizedBox(height: 12),
          _BigNumber('${scripts.length}', '개'),
          const SizedBox(height: 14),
          SizedBox(
            height: 8,
            child: leveled == 0
                ? Container(
                    decoration: BoxDecoration(
                      color: p.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  )
                : Row(
                    children: [
                      for (var i = 0; i < 3; i++)
                        if (levels[i] > 0)
                          Expanded(
                            flex: levels[i],
                            child: Container(
                              margin: const EdgeInsets.only(right: 4),
                              decoration: BoxDecoration(
                                color: p.levelBar(i + 1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              leveled == 0
                  ? '원고를 붙여넣어 시작해요'
                  : '초급 ${levels[0]} · 중급 ${levels[1]} · 고급 ${levels[2]}',
              maxLines: 1,
              style: TextStyle(fontSize: 13, color: p.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordingsCard extends ConsumerWidget {
  const _RecordingsCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final sessions =
        ref.watch(allSessionsProvider).value ?? const <PracticeSession>[];
    final scripts = {
      for (final s in ref.watch(scriptsProvider).value ?? const <Script>[])
        s.id: s,
    };
    // 가장 최근 녹음과 같은 언어의 최근 7회 (단위가 섞이지 않게).
    final known = sessions
        .where((s) => scripts.containsKey(s.scriptId))
        .toList();
    final lang = known.isEmpty
        ? ScriptLanguage.ko
        : scripts[known.first.scriptId]!.lang;
    final recent = known
        .where((s) => scripts[s.scriptId]!.lang == lang)
        .take(7)
        .toList()
        .reversed
        .toList();
    final target = ref.watch(paceProvider(lang)).value ?? lang.pace.defaultPace;
    return _Card(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHead(
            icon: Icons.graphic_eq_rounded,
            title: '녹음관리',
            description: '지난 연습 녹음',
          ),
          const SizedBox(height: 12),
          if (recent.isEmpty)
            _BigNumber('0', '회')
          else
            _BigNumber(
              '${recent.last.syllablesPerMinute.round()}',
              lang.rateLabel,
            ),
          const SizedBox(height: 10),
          SizedBox(
            height: 30,
            width: double.infinity,
            child: CustomPaint(
              painter: _Sparkline(
                [for (final s in recent) s.syllablesPerMinute],
                line: p.blue,
                band: p.blue.withValues(alpha: 0.08),
              ),
            ),
          ),
          const SizedBox(height: 10),
          // 좁은 폰에서도 한 줄로 (줄바꿈되면 카드가 길어져 메인 화면이 넘친다).
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              recent.isEmpty
                  ? '아직 녹음이 없어요'
                  : '목표 ${target.round()} · 최근 ${recent.length}회',
              maxLines: 1,
              style: TextStyle(fontSize: 13, color: p.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// 최근 빠르기 꺾은선 (마지막 점 강조).
class _Sparkline extends CustomPainter {
  const _Sparkline(this.values, {required this.line, required this.band});
  final List<double> values;
  final Color line;
  final Color band;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, size.height * 0.2, size.width, size.height * 0.6),
        const Radius.circular(4),
      ),
      Paint()..color = band,
    );
    if (values.isEmpty) return;
    final lo = values.reduce((a, b) => a < b ? a : b);
    final hi = values.reduce((a, b) => a > b ? a : b);
    final span = hi - lo;
    Offset at(int i) => Offset(
      values.length == 1
          ? size.width - 4
          : 4 + (size.width - 8) * i / (values.length - 1),
      span == 0
          ? size.height / 2
          : size.height * (0.8 - 0.6 * (values[i] - lo) / span),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(at(values.length - 1), 3.5, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_Sparkline old) =>
      old.values != values || old.line != line;
}

class _PerfectCard extends ConsumerWidget {
  const _PerfectCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final best =
        ref.watch(challengeBestProvider).value ??
        const <String, ChallengeBest>{};
    final stars = twisters.fold(
      0,
      (a, t) => a + (best[twisterKey(t.id)]?.stars ?? 0),
    );
    final all = twisters.length * 3;
    return _Card(
      onTap: onTap,
      padding: 16,
      child: Row(
        children: [
          const _IconBadge(Icons.record_voice_over_outlined),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '퍼펙트딕션',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '입풀기 딕션 챌린지, 별 모으기',
                    maxLines: 1,
                    style: TextStyle(fontSize: 13, color: p.muted),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '★',
                            style: TextStyle(color: p.blue),
                          ),
                          TextSpan(text: ' $stars / $all'),
                        ],
                      ),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: all == 0 ? 0 : stars / all,
                          minHeight: 5,
                          color: p.blue,
                          backgroundColor: p.line,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          _CircleButton(
            icon: Icons.arrow_forward_rounded,
            iconColor: p.blue,
            size: 52,
            onTap: onTap,
          ),
        ],
      ),
    );
  }
}

/// 메인 화면을 스크롤 없이 한 화면에 담는다. 화면이 넉넉하면 그대로 두고,
/// 갤럭시처럼 아래 내비게이션 바가 있어 높이가 모자라면 모두 같은 비율로 조금 줄인다.
class _FitToScreen extends StatelessWidget {
  const _FitToScreen({required this.padding, required this.children});
  final EdgeInsets padding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => Align(
      // 줄어들 때도 가운데에 둔다.
      alignment: Alignment.topCenter,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: c.maxWidth,
          child: Padding(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    ),
  );
}
