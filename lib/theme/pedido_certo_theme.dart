import 'package:flutter/material.dart';

/// Design system Macro Sigma-H (Style Guide / Figma).
/// Paleta oficial: navy, verde, ciano, lima (logo Macro Sigma-H).
class PedidoCertoTheme {
  PedidoCertoTheme._();

  /// Logo principal (PNG com fundo escuro — usar sobre fundos navy/escuros ou marca d'água).
  static const String logoAsset = 'assets/branding/macro_sigma_h_logo.png';

  // --- Paleta Macro Sigma-H (logo) ---
  static const Color brandNavy = Color(0xFF002D62);
  static const Color brandGreen = Color(0xFF009B4D);
  static const Color brandCyan = Color(0xFF00AEEF);
  static const Color brandLime = Color(0xFF39B54A);

  // --- Aliases de interface (compatível com telas existentes) ---
  /// Primária: navy (cabeçalhos, sidebar, ícones de marca).
  static const Color primaryBlue = brandNavy;
  static const Color primaryBlueDark = Color(0xFF001A3D);
  /// Acento secundário: ciano (gráficos, destaques).
  static const Color tealAccent = brandCyan;
  static const Color white = Color(0xFFFFFFFF);
  static const Color scaffoldBackground = Color(0xFFF0F4F8);
  static const Color mediumGray = Color(0xFFE0E0E0);
  static const Color borderGray = Color(0xFFD1D9E0);
  static const Color labelGray = Color(0xFF4B5563);
  static const Color successGreen = brandGreen;
  static const Color warningOrange = Color(0xFFFF9800);
  static const Color errorRed = Color(0xFFF44336);

  // --- Espaçamentos (XS: 4, S: 8, M: 16, L: 24, XL: 32) ---
  static const double spacingXS = 4;
  static const double spacingS = 8;
  static const double spacingM = 16;
  static const double spacingL = 24;
  static const double spacingXL = 32;

  // --- Raios (cards 8px, inputs 8px) ---
  static const double radiusCard = 8;
  static const double radiusInput = 8;

  /// Breakpoint para layout em coluna (sidebar abaixo do conteúdo). Abaixo disso use Column.
  static const double breakpointSidebarStack = 700;
  /// Largura mínima sugerida para sidebar (calendário, painéis). Use para evitar overflow.
  static const double sidebarMinContentWidth = 200;

  static ThemeData get theme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.light(
        primary: brandNavy,
        onPrimary: white,
        primaryContainer: brandNavy.withValues(alpha: 0.12),
        onPrimaryContainer: brandNavy,
        secondary: brandGreen,
        onSecondary: white,
        surface: white,
        onSurface: const Color(0xFF1F2937),
        surfaceContainerHighest: scaffoldBackground,
        onSurfaceVariant: labelGray,
        outline: borderGray,
        error: errorRed,
        onError: white,
        tertiary: brandCyan,
      ),
      scaffoldBackgroundColor: scaffoldBackground,

      // AppBar: branco, texto navy (marca).
      appBarTheme: const AppBarTheme(
        backgroundColor: white,
        foregroundColor: brandNavy,
        elevation: 1,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        shadowColor: Color(0x1A000000),
        titleTextStyle: TextStyle(
          color: brandNavy,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: IconThemeData(color: brandNavy, size: 24),
      ),

      // Tipografia: Roboto (padrão Flutter) — Headline 20/500, Title 16/600, Body 14/400, Caption 12/400
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
          color: brandNavy,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
          color: brandNavy,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          letterSpacing: 0,
          color: Color(0xFF374151),
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          letterSpacing: 0,
          color: Color(0xFF6B7280),
        ),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
      ),

      // Cards: branco, borda cinza, 8px radius, elevação suave
      cardTheme: CardThemeData(
        color: white,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: const BorderSide(color: borderGray, width: 1),
        ),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
      ),

      // Inputs: bordas 8px, focus Primary Blue 2px
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(radiusInput)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: borderGray),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: brandGreen, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: errorRed),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: errorRed, width: 2),
        ),
        labelStyle: const TextStyle(color: labelGray, fontSize: 14, fontWeight: FontWeight.w500),
        hintStyle: TextStyle(color: Colors.grey.shade600, fontSize: 14),
      ),

      // Botão principal: verde marca (CTA).
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandGreen,
          foregroundColor: white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusInput)),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: brandNavy,
          side: const BorderSide(color: brandNavy),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusInput)),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: brandNavy,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
      ),

      dividerTheme: const DividerThemeData(color: mediumGray, thickness: 1),
      dividerColor: mediumGray,

      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFFF3F4F6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusInput)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),

      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: spacingM, vertical: spacingS),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusCard)),
      ),
    );
  }

  /// Cores para badges de status (Style Guide).
  static Color statusColor(String status) {
    final s = status.toLowerCase();
    if (s.contains('aprovad') || s.contains('vigente') || s.contains('ativo')) return successGreen;
    if (s.contains('pendente') || s.contains('em análise')) return warningOrange;
    if (s.contains('rejeitad') || s.contains('cancelad') || s.contains('atrasad')) return errorRed;
    if (s.contains('progresso')) return brandCyan;
    return labelGray; // inativo, vencido
  }
}
