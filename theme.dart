import 'package:flutter/material.dart';

/// ডার্ক থিমের রং। UI-এর সব জায়গায় এখান থেকেই নেওয়া হবে।
const Color kBg = Color(0xFF0E1014);
const Color kSurface = Color(0xFF171A21);
const Color kSurface2 = Color(0xFF1F232C);
const Color kBorder = Color(0xFF2A2F3A);
const Color kText = Color(0xFFEEF0F4);
const Color kMuted = Color(0xFF8B93A7);
const Color kAccent = Color(0xFF7C9CFF);
const Color kOk = Color(0xFF6EE7A8);
const Color kWarn = Color(0xFFF5C46B);
const Color kBad = Color(0xFFF08A8A);

/// বিষয়ের জন্য বাছাই করার রং।
const List<int> kSubjectColors = [
  0xFF7C9CFF, 0xFF6EE7A8, 0xFFF5C46B, 0xFFF08A8A,
  0xFFB69CFF, 0xFF6ED3E7, 0xFFFFA07A, 0xFFA3E635,
];

ThemeData buildDarkTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: kBg,
    colorScheme: const ColorScheme.dark(
      primary: kAccent,
      surface: kSurface,
      onSurface: kText,
      onPrimary: kBg,
    ),
    cardColor: kSurface,
    dividerColor: kBorder,
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: kSurface,
      indicatorColor: kAccent.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 11, color: kMuted),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: kBg,
      foregroundColor: kText,
      elevation: 0,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? kBg : kMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? kAccent : kSurface2,
      ),
    ),
  );
}

ThemeData buildLightTheme() {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: kAccent),
    useMaterial3: true,
  );
}
