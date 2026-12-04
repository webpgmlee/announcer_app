// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../account/account_config.dart';
import '../account/account_controller.dart';
import '../data/challenge_repository.dart';
import '../data/models.dart';
import '../data/twisters.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/sign_in_buttons.dart';
import 'privacy_policy_screen.dart';

/// 설정: 계정(로그인·백업), 내 연습 요약(마이), 화면 테마(기기 설정에 맞춤·라이트·다크), 개인정보.
/// 메인 화면 오른쪽 위 설정 버튼으로 연다.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _themes = [
    (
      ThemeMode.system,
      '기기 설정에 맞춤',
      '폰의 라이트·다크 설정을 따라요',
      Icons.phone_android_rounded,
    ),
    (ThemeMode.light, '라이트', '밝은 바탕', Icons.light_mode_outlined),
    (ThemeMode.dark, '다크', '어두운 바탕', Icons.dark_mode_outlined),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final sessions =
        ref.watch(allSessionsProvider).value ?? const <PracticeSession>[];
    final practiced = sessions.map((s) => s.scriptId).toSet().length;
    final best =
        ref.watch(challengeBestProvider).value ??
        const <String, ChallengeBest>{};
    final stars = twisters.fold(
      0,
      (a, t) => a + (best[twisterKey(t.id)]?.stars ?? 0),
    );
    final mode = ref.watch(themeModeProvider);

    // 계정 안내 글은 아래에 잠깐 띄우고, 로그인 직후 원격 백업이 있으면 합칠지 묻는다.
    ref.listen(accountProvider, (prev, next) {
      final msg = next.message;
      if (msg != null && msg != prev?.message) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
        ref.read(accountProvider.notifier).clearMessage();
      }
      if (next.askRestore && !(prev?.askRestore ?? false)) {
        _askRestore(context, ref);
      }
    });

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
      child: Text(
        title,
        style: TextStyle(
          color: p.muted,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    Widget stat(Widget value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.border),
        ),
        child: Column(
          children: [
            DefaultTextStyle.merge(
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500),
              child: value,
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 12, color: p.muted)),
          ],
        ),
      ),
    );

    // 카드 하나에 여러 줄을 담는다 (줄 사이는 얇은 선).
    Widget group(List<Widget> rows) => Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 56, color: p.line),
            rows[i],
          ],
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          section('계정'),
          const _AccountSection(),
          section('내 연습'),
          Row(
            children: [
              stat(Text('${sessions.length}'), '녹음'),
              const SizedBox(width: 10),
              stat(Text('$practiced'), '연습한 원고'),
              const SizedBox(width: 10),
              stat(
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '★ ',
                        style: TextStyle(color: p.blue),
                      ),
                      TextSpan(text: '$stars'),
                    ],
                  ),
                ),
                '모은 별',
              ),
            ],
          ),
          section('화면 테마'),
          group([
            for (final (m, label, hint, icon) in _themes)
              ListTile(
                key: ValueKey('theme-${m.name}'),
                shape: const RoundedRectangleBorder(),
                leading: Icon(icon, color: p.ink),
                title: Text(label),
                subtitle: Text(hint, style: TextStyle(color: p.muted)),
                trailing: m == mode
                    ? Icon(Icons.check_circle_rounded, color: p.blue)
                    : Icon(Icons.circle_outlined, color: p.line),
                onTap: () => ref.read(themeModeProvider.notifier).set(m),
              ),
          ]),
          section('개인정보'),
          group([
            ListTile(
              shape: const RoundedRectangleBorder(),
              leading: Icon(Icons.lock_outline_rounded, color: p.ink),
              title: const Text('음성 인식은 폰 안에서만 처리해요.'),
              subtitle: Text(
                '로그인하면 원고와 연습 기록(글·수치)을 내 계정 백업에 저장해요. 녹음 파일은 "녹음 파일도 백업"을 켰을 때만 올려요.',
                style: TextStyle(color: p.muted),
              ),
            ),
            ListTile(
              shape: const RoundedRectangleBorder(),
              leading: Icon(Icons.policy_outlined, color: p.ink),
              title: const Text('개인정보처리방침'),
              trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PrivacyPolicyScreen(),
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  static Future<void> _askRestore(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: const Text('백업을 불러와 이 폰 기록과 합칠까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('나중에'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('합치기'),
          ),
        ],
      ),
    );
    final n = ref.read(accountProvider.notifier);
    ok == true ? await n.restore() : await n.declineRestore();
  }
}

/// 설정 맨 위 계정 칸: 로그인 전에는 로그인 버튼, 로그인 뒤에는 이름·마지막 백업과 백업 버튼.
class _AccountSection extends ConsumerWidget {
  const _AccountSection();

  static String _time(DateTime t) =>
      '${t.month.toString().padLeft(2, '0')}.${t.day.toString().padLeft(2, '0')} '
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final s = ref.watch(accountProvider);
    final config = ref.watch(accountConfigProvider);
    final n = ref.read(accountProvider.notifier);

    final card = BoxDecoration(
      color: p.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: p.border),
    );

    if (!s.signedIn) {
      return Container(
        decoration: card,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '로그인하면 원고와 연습 기록을 내 계정에 백업해요. 녹음 파일은 원할 때만 올려요.',
              style: TextStyle(color: p.muted, height: 1.5),
            ),
            const SizedBox(height: 14),
            for (final provider in AuthProvider.values) ...[
              SignInButton(
                provider: provider,
                ready: config.isReady(provider) && !s.busy,
                onTap: () => n.signIn(provider),
              ),
              const SizedBox(height: 8),
            ],
            if (s.busy) const LinearProgressIndicator(),
          ],
        ),
      );
    }

    final photo = s.photoUrl;
    return Container(
      decoration: card,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: p.line,
                foregroundImage: photo == null || photo.isEmpty
                    ? null
                    : NetworkImage(photo),
                child: Icon(Icons.person_outline_rounded, color: p.muted),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${(s.name ?? '').isEmpty ? '내 계정' : s.name} · ${s.provider!.label}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.lastBackupAt == null
                          ? '아직 백업하지 않았어요'
                          : '마지막 백업 ${_time(s.lastBackupAt!)}',
                      style: TextStyle(fontSize: 13, color: p.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: s.busy ? null : n.backupNow,
                  icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                  label: const Text('지금 백업'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: s.busy ? null : n.restore,
                  icon: const Icon(Icons.cloud_download_outlined, size: 18),
                  label: const Text('백업 불러오기'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              key: const ValueKey('audio-backup'),
              contentPadding: EdgeInsets.zero,
              value: s.audioBackup,
              onChanged: s.busy ? null : n.setAudioBackup,
              title: const Text('녹음 파일도 백업'),
              subtitle: Text(
                '녹음 원본(1분에 약 2MB)도 올리고, 다른 폰에서 받아 다시 들어요. Wi-Fi가 아니면 데이터가 들어요.',
                style: TextStyle(fontSize: 13, color: p.muted, height: 1.4),
              ),
            ),
          ),
          if (s.busy) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              TextButton(
                onPressed: s.busy ? null : n.signOut,
                child: const Text('로그아웃'),
              ),
              const Spacer(),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: p.red),
                onPressed: s.busy ? null : () => _confirmDelete(context, ref),
                child: const Text('백업 지우기'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: const Text('계정 백업을 지울까요? 이 폰 기록은 그대로 남아요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('지우기'),
          ),
        ],
      ),
    );
    if (ok == true) await ref.read(accountProvider.notifier).deleteBackup();
  }
}
