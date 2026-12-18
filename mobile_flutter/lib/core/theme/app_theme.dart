import 'package:flutter/material.dart';

class AppTheme {
  static const Color bg = Color(0xFFF6F7F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceActive = Color(0xFF111214);
  static const Color border = Color(0xFFE5E7EB);
  static const Color accent = Color(0xFFFACC15); // Vàng tia sét kiểu banner trong ảnh
  static const Color textPrimary = Color(0xFF111214);
  static const Color textMuted = Color(0xFF6B7280);

  // Alias giữ tương thích với các file/widget cũ
  static const Color accentAmber = Color(0xFFD97706);
  static const Color accentCyan = Color(0xFF111214);
  static const Color accentDanger = Color(0xFFDC2626);

  static ThemeData get editorTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.light(
        primary: surfaceActive,
        secondary: accent,
        surface: surface,
        error: accentDanger,
      ),
      dividerColor: border,
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: border),
        ),
      ),
    );
  }

  static ThemeData get darkTheme => editorTheme;
}