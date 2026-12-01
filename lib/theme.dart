// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// 앱의 색. 라이트는 시안의 색(스펙 3.6), 다크는 같은 느낌을 어두운 바탕에 옮긴 것.
/// 화면에서는 `context.palette.ink`처럼 지금 테마의 색을 꺼내 쓴다.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.ink,
    required this.onInk,
    required this.faint,
    required this.muted,
    required this.line,
    required this.border,
    required this.unfilled,
    required this.red,
    required this.blue,
    required this.emphasis,
    required this.memo,
    required this.memoText,
    required this.okChip,
    required this.okChipText,
  });

  final Color background;
  final Color surface;

  /// 글자와 진한 바탕(버튼, 선택된 칩). 다크에서는 밝은 색이 된다.
  final Color ink;

  /// [ink] 바탕 위의 글자·아이콘.
  final Color onInk;
  final Color faint;
  final Color muted;
  final Color line;

  /// 메인 화면을 뺀 화면의 테두리 (카드, 입력칸, 칩, 메뉴). 라이트는 연한 회색, 다크는 흰색.
  final Color border;

  /// 노래방 진행에서 아직 읽지 않은 글자.
  final Color unfilled;
  final Color red;
  final Color blue;
  final Color emphasis;
  final Color memo;
  final Color memoText;
  final Color okChip;
  final Color okChipText;

  static const light = AppColors(
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFF7F7F5),
    ink: Color(0xFF1B1B1B),
    onInk: Color(0xFFFFFFFF),
    faint: Color(0xFFB3AFA8),
    muted: Color(0xFF8A867F),
    line: Color(0xFFE6E4E0),
    border: Color(0xFFE2E2E2),
    unfilled: Color(0xFFC9C5BE),
    red: Color(0xFFE5483B),
    blue: Color(0xFF3B5BFD),
    emphasis: Color(0xFFCCD5FF),
    memo: Color(0xFFFDE3E1),
    memoText: Color(0xFFC0392B),
    okChip: Color(0xFFE3F1DF),
    okChipText: Color(0xFF2E6B2A),
  );

  static const dark = AppColors(
    background: Color(0xFF141414),
    surface: Color(0xFF1E1E1D),
    ink: Color(0xFFF2F0EA),
    onInk: Color(0xFF141414),
    faint: Color(0xFF5F5C57),
    muted: Color(0xFF9C988F),
    line: Color(0xFF34322E),
    border: Color(0xFFFFFFFF),
    unfilled: Color(0xFF55524D),
    red: Color(0xFFFF5B4E),
    blue: Color(0xFF6F87FF),
    emphasis: Color(0xFF2B3B6B),
    memo: Color(0xFF4A2724),
    memoText: Color(0xFFFF9C91),
    okChip: Color(0xFF1F3A1E),
    okChipText: Color(0xFF9AD596),
  );

  /// 난이도 색: 파랑의 진하기로 단계를 나타낸다 (초급 옅게 → 고급 진하게).
  ({Color bg, Color fg}) level(int level) {
    final strong = AppColors.light.blue;
    return switch (level) {
      1 => (bg: blue.withValues(alpha: 0.12), fg: blue),
      2 => (bg: blue.withValues(alpha: 0.32), fg: ink == AppColors.light.ink ? const Color(0xFF1E36B8) : ink),
      _ => (bg: strong, fg: Colors.white),
    };
  }

  /// 난이도 막대 색 (메인 화면 원고관리 카드): 초급 옅게 → 고급 진하게.
  Color levelBar(int level) => switch (level) {
        1 => blue.withValues(alpha: 0.3),
        2 => blue.withValues(alpha: 0.6),
        _ => blue,
      };

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color m(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      background: m(background, other.background),
      surface: m(surface, other.surface),
      ink: m(ink, other.ink),
      onInk: m(onInk, other.onInk),
      faint: m(faint, other.faint),
      muted: m(muted, other.muted),
      line: m(line, other.line),
      border: m(border, other.border),
      unfilled: m(unfilled, other.unfilled),
      red: m(red, other.red),
      blue: m(blue, other.blue),
      emphasis: m(emphasis, other.emphasis),
      memo: m(memo, other.memo),
      memoText: m(memoText, other.memoText),
      okChip: m(okChip, other.okChip),
      okChipText: m(okChipText, other.okChipText),
    );
  }
}

extension AppColorsOf on BuildContext {
  /// 지금 테마의 앱 색. 테마에 없으면(테스트용 맨 MaterialApp) 라이트 색.
  AppColors get palette =>
      Theme.of(this).extension<AppColors>() ?? AppColors.light;
}

/// 라이트/다크 테마 (시안: 둥근 카드, 파란 강조, 큰 제목). 글꼴은 시스템 고딕.
ThemeData buildTheme([Brightness brightness = Brightness.light]) {
  final p = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
  // 강조(버튼, 선택, 진행)는 파랑. 다크에서도 흰 글씨가 또렷한 진한 파랑을 쓴다.
  final accent = AppColors.light.blue;
  final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: brightness)
      .copyWith(
        primary: accent,
        onPrimary: Colors.white,
        secondary: accent,
        surface: p.background,
        onSurface: p.ink,
        error: p.red,
        outline: p.border,
        outlineVariant: p.line,
        surfaceContainerHighest: p.surface,
        surfaceContainerHigh: p.surface,
        surfaceContainer: p.surface,
        surfaceContainerLow: p.surface,
      );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    extensions: [p],
  );
  final text = base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink);
  RoundedRectangleBorder rounded(double r, {bool border = false}) => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(r),
        side: border ? BorderSide(color: p.border) : BorderSide.none,
      );
  OutlineInputBorder field(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: c),
      );
  return base.copyWith(
    scaffoldBackgroundColor: p.background,
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 64,
      titleSpacing: 20,
      titleTextStyle: text.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w600, color: p.ink),
      iconTheme: IconThemeData(color: p.ink),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: rounded(24, border: true),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.ink,
      shape: rounded(20),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      showDragHandle: true,
      dragHandleColor: p.line,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      shape: rounded(28),
      titleTextStyle: text.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w600),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      shape: rounded(18, border: true),
      elevation: 3,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.ink,
      contentTextStyle: TextStyle(color: p.onInk),
      shape: rounded(16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 48),
        textStyle: text.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        minimumSize: const Size(64, 44),
        side: BorderSide(color: p.border),
        shape: const StadiumBorder(),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: brightness == Brightness.dark ? p.blue : accent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      border: field(p.border),
      enabledBorder: field(p.border),
      focusedBorder: field(accent),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      hintStyle: TextStyle(color: p.faint),
      labelStyle: TextStyle(color: p.muted),
      prefixIconColor: p.muted,
    ),
    dividerTheme: DividerThemeData(color: p.line, space: 1),
    // 선택된 칩은 파란 바탕에 흰 글씨, 나머지는 카드색 바탕에 얇은 테두리.
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      selectedColor: accent,
      side: BorderSide(color: p.border),
      shape: const StadiumBorder(),
      labelStyle: text.labelLarge?.copyWith(color: p.ink),
      secondaryLabelStyle: text.labelLarge?.copyWith(color: Colors.white),
      checkmarkColor: Colors.white,
      iconTheme: IconThemeData(color: p.ink, size: 16),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: accent,
      foregroundColor: Colors.white,
      elevation: 2,
      shape: const StadiumBorder(),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.ink,
      unselectedLabelColor: p.muted,
      indicatorColor: accent,
      dividerColor: p.line,
      labelStyle: text.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: accent, linearTrackColor: p.line),
    textTheme: text,
  );
}
