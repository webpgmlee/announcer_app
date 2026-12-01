// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analysis/language.dart';
import '../data/challenge_repository.dart';
import '../data/models.dart';
import '../data/twisters.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/script_browser.dart';
import 'challenge_screen.dart';

/// 퍼펙트딕션: 딕션 챌린지(발음이 어려운 문장 1~3단계, 별을 모아 다음 단계)와 원고관리의 원고로 도전한다.
class PerfectDictionScreen extends ConsumerWidget {
  const PerfectDictionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final best =
        ref.watch(challengeBestProvider).value ??
        const <String, ChallengeBest>{};
    final twisterStars = {
      for (final t in twisters) t.id: best[twisterKey(t.id)]?.stars ?? 0,
    };
    final collected = twisterStars.values.fold(0, (a, b) => a + b);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('퍼펙트딕션'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '★', style: TextStyle(color: context.palette.blue)),
                    TextSpan(text: ' $collected / ${twisters.length * 3}'),
                  ]),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: '딕션 챌린지'),
              Tab(text: '원고'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _TwisterList(best: best, stars: twisterStars),
            _MyScripts(best: best),
          ],
        ),
      ),
    );
  }
}

Future<void> _openChallenge(
  BuildContext context,
  WidgetRef ref, {
  required String key,
  required String title,
  required String body,
  required double pace,
  ScriptLanguage language = ScriptLanguage.ko,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChallengeScreen(
        challengeKey: key,
        title: title,
        body: body,
        pace: pace,
        language: language,
      ),
    ),
  );
  ref.invalidate(challengeBestProvider);
}

class _TwisterList extends ConsumerWidget {
  const _TwisterList({required this.best, required this.stars});
  final Map<String, ChallengeBest> best;
  final Map<String, int> stars;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final children = <Widget>[const _WarmUpIntro()];
    for (final stage in [1, 2, 3]) {
      final open = stageUnlocked(stage, stars);
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$stage단계 · 목표 ${stagePace(stage).round()}음절/분',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: context.palette.muted,
                ),
              ),
              if (!open)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _LockNotice(
                    '${stage - 1}단계에서 별 $starsToUnlock개를 모으면 열려요 '
                    '(지금 ${starsInStage(stage - 1, stars)}개)',
                  ),
                ),
            ],
          ),
        ),
      );
      for (final t in twisters.where((t) => t.stage == stage)) {
        final b = best[twisterKey(t.id)];
        children.add(
          _ChallengeCard(
            title: t.title,
            preview: t.body,
            best: b,
            locked: !open,
            onTap: () {
              if (!open) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(content: Text('앞 단계에서 별을 5개 모아 주세요')),
                  );
                return;
              }
              _openChallenge(
                context,
                ref,
                key: twisterKey(t.id),
                title: t.title,
                body: t.body,
                pace: stagePace(stage),
              );
            },
          ),
        );
      }
    }
    return ListView(
      key: const ValueKey('twister-list'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: children,
    );
  }
}

class _MyScripts extends ConsumerWidget {
  const _MyScripts({required this.best});
  final Map<String, ChallengeBest> best;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scripts = ref.watch(scriptsProvider).value ?? const <Script>[];
    if (scripts.isEmpty) {
      return Center(
        child: Text(
          '원고관리에서 원고를 추가해 주세요',
          style: TextStyle(color: context.palette.muted),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        for (final s in scripts)
          _ChallengeCard(
            title: displayTitle(s.title),
            preview: s.body.trim().split('\n').first,
            best: best[scriptKey(s.id!)],
            onTap: () async {
              final pace = await ref
                  .read(settingsRepositoryProvider)
                  .pace(s.lang);
              if (!context.mounted) return;
              await _openChallenge(
                context,
                ref,
                key: scriptKey(s.id!),
                title: displayTitle(s.title),
                body: s.body,
                pace: pace,
                language: s.lang,
              );
            },
          ),
      ],
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.title,
    required this.preview,
    required this.onTap,
    this.best,
    this.locked = false,
  });
  final String title;
  final String preview;
  final ChallengeBest? best;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stars = best?.stars ?? 0;
    return Opacity(
      opacity: locked ? 0.45 : 1,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: context.palette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: context.palette.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.palette.muted,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  // 잠긴 도전은 별 대신 동그라미 자물쇠를 보여준다.
                  if (locked)
                    const _LockBadge()
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < 3; i++)
                              Icon(
                                i < stars
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                size: 20,
                                color: i < stars
                                    ? context.palette.blue
                                    : context.palette.line,
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          best == null ? '-' : '${best!.score}',
                          style: TextStyle(
                            fontSize: 13,
                            color: context.palette.muted,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 잠긴 도전 카드 오른쪽의 동그라미 자물쇠.
class _LockBadge extends StatelessWidget {
  const _LockBadge();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('lock-badge'),
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: context.palette.background,
      border: Border.all(color: context.palette.border),
    ),
    child: Icon(Icons.lock_rounded, size: 18, color: context.palette.muted),
  );
}

/// 단계 제목 아래의 잠금 안내 (자물쇠 + 여는 조건).
class _LockNotice extends StatelessWidget {
  const _LockNotice(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
      decoration: BoxDecoration(
        color: p.blue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_rounded, size: 15, color: p.blue),
          const SizedBox(width: 6),
          Flexible(
            child: Text(text, style: TextStyle(fontSize: 13, color: p.blue)),
          ),
        ],
      ),
    );
  }
}

/// 딕션 챌린지 맨 위의 "입풀기" 설명.
class _WarmUpIntro extends StatelessWidget {
  const _WarmUpIntro();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      key: const ValueKey('warm-up-intro'),
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: p.blue.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.blue),
            child: const Icon(Icons.record_voice_over_outlined, size: 20, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('입풀기', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  '방송 전에 혀와 입술을 풀듯, 소리가 비슷해 꼬이기 쉬운 문장을 '
                  '정해진 속도에 맞춰 또박또박 읽어 보세요. 입이 풀리면 실제 원고도 '
                  '더 또렷하게 읽혀요.',
                  style: TextStyle(fontSize: 14, height: 1.5, color: p.ink),
                ),
                const SizedBox(height: 8),
                Text(
                  '딕션 점수에 따라 별을 최대 3개 받고, 앞 단계에서 별 5개를 모으면 '
                  '다음 단계가 열려요.',
                  style: TextStyle(fontSize: 13, height: 1.5, color: p.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
