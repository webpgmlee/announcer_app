// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../account/privacy_policy.dart';
import '../theme.dart';

/// 설정 > 개인정보처리방침.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('개인정보처리방침')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Text(privacyPolicyIntro, style: TextStyle(height: 1.6, color: p.ink)),
          for (final s in privacyPolicySections) ...[
            const SizedBox(height: 22),
            Text(
              s.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            SelectableText(s.body, style: TextStyle(height: 1.6, color: p.ink)),
          ],
        ],
      ),
    );
  }
}
