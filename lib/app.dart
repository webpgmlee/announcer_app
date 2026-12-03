// material_ui 패키지로 옮기기 전까지 프레임워크의 material을 쓴다.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'account/account_controller.dart';
import 'providers.dart';
import 'screens/home_menu.dart';
import 'screens/splash_screen.dart';
import 'theme.dart';

export 'providers.dart';

class AnnouncerApp extends ConsumerStatefulWidget {
  const AnnouncerApp({super.key});

  @override
  ConsumerState<AnnouncerApp> createState() => _AnnouncerAppState();
}

class _AnnouncerAppState extends ConsumerState<AnnouncerApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // 계정 상태를 만들어 두면, 전에 로그인했을 때 창 없이 다시 로그인한다.
    ref.read(accountProvider);
    // 앱이 뒤로 가면(다른 앱으로, 화면 끔) 바뀐 기록을 계정에 백업한다. 로그인 전에는 아무것도 하지 않는다.
    _lifecycle = AppLifecycleListener(
      onPause: () => ref.read(accountProvider.notifier).autoBackup(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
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
