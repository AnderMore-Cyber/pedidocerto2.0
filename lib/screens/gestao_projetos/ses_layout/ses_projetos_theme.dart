import 'package:flutter/material.dart';

/// Paleta alinhada ao mock SES Projetos (sidebar azul escuro, conteúdo claro).
abstract final class SesProjetosTheme {
  static const Color sidebarBg = Color(0xFF1a237e);
  static const Color sidebarActive = Color(0xFF3949ab);
  static const Color headerHero = Color(0xFF1a2b5a);
  static const Color pageBg = Color(0xFFF3F4F6);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color textOnDark = Color(0xFFF5F5F5);
  static const Color accentOrange = Color(0xFFFF9800);
  static const Color success = Color(0xFF2E7D32);
  static const Color danger = Color(0xFFC62828);

  static ThemeData sidebarListTileTheme(ThemeData base) {
    return base.copyWith(
      listTileTheme: ListTileThemeData(
        selectedColor: Colors.white,
        iconColor: Colors.white70,
        textColor: textOnDark,
        selectedTileColor: Colors.white12,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
