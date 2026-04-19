import 'package:flutter/material.dart';

/// Tema visual SisLiminar (sidebar escura, azuis institucionais).
abstract final class SisLiminarTheme {
  static const Color sidebarBg = Color(0xFF1a2332);
  static const Color sidebarActive = Color(0xFF2563EB);
  static const Color pageBg = Color(0xFFF3F4F6);
  static const Color primaryBlue = Color(0xFF2196F3);
  static const Color success = Color(0xFF10b981);
  static const Color danger = Color(0xFFef4444);
  static const Color warning = Color(0xFFeab308);
  static const Color purple = Color(0xFF9333ea);
  /// Texto sobre fundos escuros (SnackBar, botões).
  static const Color onDark = Color(0xFFF8FAFC);
  /// Borda sutil em cartões e divisões.
  static const Color outline = Color(0xFFE2E8F0);
  /// Superfície elevada (cartões sobre [pageBg]).
  static const Color surface = Color(0xFFFFFFFF);

  static const double radiusLg = 16;
  static const double radiusMd = 12;
  static const double radiusSm = 8;

  /// Sombra suave para cartões do dashboard (Material leve).
  static List<BoxShadow> cardShadow = [
    BoxShadow(
      color: const Color(0xFF0F172A).withValues(alpha: 0.06),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ];
}
