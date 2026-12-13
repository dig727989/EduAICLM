import 'package:flutter/material.dart';

/// Paleta cromática y tokens geométricos de EduAICLM.
class AppColors {
  AppColors._();

  // Fondos principales y superficies
  static const Color scaffoldBackground = Color(0xFF12151A);
  static const Color cardSurface = Color(0xFF1E222B);
  static const Color cardBorder = Color(0xFF2A2F3D);
  static const Color sunkenSurface = Color(0xFF0D0F12);
  static const Color listDivider = Color(0xFF262B36);

  // Degradado principal (Azul Índigo Vibrante -> Cian Eléctrico)
  static const Color primaryIndigo = Color(0xFF5B5FEF);
  static const Color primaryCyan = Color(0xFF00D2FF);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryIndigo, primaryCyan],
  );

  // Acento secundario (Neon Mint)
  static const Color neonMint = Color(0xFF3EE08F);
  static const Color onNeonMint = Color(0xFF0D0F12);

  // Alerta de sesión caducada (Ámbar)
  static const Color amberWarning = Color(0xFFF59E0B);

  // Estados neutros / entregados
  static const Color deliveredRing = Color(0xFF555D6E);

  // Tipografía
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF8E95A5);

  // Radios de borde del sistema de diseño
  static const double navButtonRadius = 14.0;
  static const double cardRadius = 16.0;
  static const double pillRadius = 24.0;
}
