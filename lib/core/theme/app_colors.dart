import 'package:flutter/material.dart';

/// Central palette for Lokal POS — warm restaurant POS, clean and modern.
class AppColors {
  AppColors._();

  static const Color background = Color(0xFFF6F5F2);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF0EEEA);

  static const Color primary = Color(0xFF1C1917);
  static const Color onPrimary = Color(0xFFFFFFFF);

  static const Color accent = Color(0xFFE85D04);
  static const Color accentSoft = Color(0xFFFFF4ED);
  static const Color onAccent = Color(0xFFFFFFFF);

  static const Color success = Color(0xFF16A34A);
  static const Color successSoft = Color(0xFFECFDF3);
  static const Color onSuccess = Color(0xFFFFFFFF);

  static const Color info = Color(0xFF2563EB);
  static const Color infoSoft = Color(0xFFEFF6FF);

  static const Color kitchen = Color(0xFF0D9488);
  static const Color kitchenSoft = Color(0xFFECFDF9);

  static const Color border = Color(0xFFE7E5E4);
  static const Color borderStrong = Color(0xFFD6D3D1);

  static const Color textPrimary = Color(0xFF1C1917);
  static const Color textSecondary = Color(0xFF78716C);
  static const Color textTertiary = Color(0xFFA8A29E);

  static const Color error = Color(0xFFDC2626);
  static const Color errorSoft = Color(0xFFFEF2F2);

  static const Color disabled = Color(0xFFD6D3D1);
  static const Color disabledText = Color(0xFFA8A29E);

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF97316), Color(0xFFEA580C)],
  );

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF292524), Color(0xFF1C1917)],
  );
}

