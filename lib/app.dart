// material_ui 패키지로 옮기기 전까지 프레임워크의 material을 쓴다.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'screens/home_menu.dart';
import 'screens/splash_screen.dart';
import 'theme.dart';

export 'providers.dart';

class AnnouncerApp extends ConsumerWidget {
  const AnnouncerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'My Diction',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    themeMode: ref.watch(themeModeProvider),
    // 앱바가 없는 화면(메인 메뉴 등)에서도 상태 표시줄 아이콘이 바탕과 반대 색이 되게 한다.
    builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: child!,
    ),
    home: const SplashScreen(next: HomeMenu()),
  );
}
