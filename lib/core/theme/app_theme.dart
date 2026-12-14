import 'package:flutter/material.dart';

/// Semantic colors extension for consistent modern status & financial UI.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final Color success;
  final Color successBg;
  final Color warning;
  final Color warningBg;
  final Color danger;
  final Color dangerBg;
  final Color info;
  final Color infoBg;
  final Color cardBorder;
  final Color subtleSurface;

  const AppSemanticColors({
    required this.success,
    required this.successBg,
    required this.warning,
    required this.warningBg,
    required this.danger,
    required this.dangerBg,
    required this.info,
    required this.infoBg,
    required this.cardBorder,
    required this.subtleSurface,
  });

  static const light = AppSemanticColors(
    success: Color(0xFF059669),
    successBg: Color(0xFFECFDF5),
    warning: Color(0xFFD97706),
    warningBg: Color(0xFFFFFBEB),
    danger: Color(0xFFE11D48),
    dangerBg: Color(0xFFFFF1F2),
    info: Color(0xFF2563EB),
    infoBg: Color(0xFFEFF6FF),
    cardBorder: Color(0xFFE2E8F0),
    subtleSurface: Color(0xFFF8FAFC),
  );

  static const dark = AppSemanticColors(
    success: Color(0xFF34D399),
    successBg: Color(0xFF064E3B),
    warning: Color(0xFFFBBF24),
    warningBg: Color(0xFF451A03),
    danger: Color(0xFFFB7185),
    dangerBg: Color(0xFF4C0519),
    info: Color(0xFF60A5FA),
    infoBg: Color(0xFF1E3A5F),
    cardBorder: Color(0xFF233040),
    subtleSurface: Color(0xFF192431),
  );

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? successBg,
    Color? warning,
    Color? warningBg,
    Color? danger,
    Color? dangerBg,
    Color? info,
    Color? infoBg,
    Color? cardBorder,
    Color? subtleSurface,
  }) {
    return AppSemanticColors(
      success: success ?? this.success,
      successBg: successBg ?? this.successBg,
      warning: warning ?? this.warning,
      warningBg: warningBg ?? this.warningBg,
      danger: danger ?? this.danger,
      dangerBg: dangerBg ?? this.dangerBg,
      info: info ?? this.info,
      infoBg: infoBg ?? this.infoBg,
      cardBorder: cardBorder ?? this.cardBorder,
      subtleSurface: subtleSurface ?? this.subtleSurface,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      successBg: Color.lerp(successBg, other.successBg, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoBg: Color.lerp(infoBg, other.infoBg, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      subtleSurface: Color.lerp(subtleSurface, other.subtleSurface, t)!,
    );
  }
}

extension AppThemeX on BuildContext {
  AppSemanticColors get appColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}

ThemeData buildAppTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final semantic = dark ? AppSemanticColors.dark : AppSemanticColors.light;

  final baseScheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF0D9488),
    brightness: brightness,
  );

  final colors = baseScheme.copyWith(
    primary: dark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488),
    onPrimary: dark ? const Color(0xFF042F2E) : Colors.white,
    primaryContainer: dark ? const Color(0xFF134E4A) : const Color(0xFFCCFBF1),
    onPrimaryContainer:
        dark ? const Color(0xFF99F6E4) : const Color(0xFF0F514A),
    secondary: dark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
    onSecondary: dark ? const Color(0xFF0B1F3A) : Colors.white,
    secondaryContainer:
        dark ? const Color(0xFF1E3A5F) : const Color(0xFFDBEAFE),
    onSecondaryContainer:
        dark ? const Color(0xFFBFDBFE) : const Color(0xFF1E40AF),
    surface: dark ? const Color(0xFF131C26) : Colors.white,
    onSurface: dark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
    onSurfaceVariant:
        dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
    surfaceContainerLowest:
        dark ? const Color(0xFF0E1620) : const Color(0xFFF8FAFC),
    surfaceContainerLow:
        dark ? const Color(0xFF17222F) : const Color(0xFFF1F5F9),
    surfaceContainer:
        dark ? const Color(0xFF1D2939) : const Color(0xFFE2E8F0),
    outline: dark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
    outlineVariant: semantic.cardBorder,
    error: semantic.danger,
    errorContainer: semantic.dangerBg,
    onErrorContainer: dark ? const Color(0xFFFECDD3) : const Color(0xFF9F1239),
  );

  final corners = BorderRadius.circular(12);
  final fieldBorder = OutlineInputBorder(
    borderRadius: corners,
    borderSide: BorderSide(color: colors.outlineVariant),
  );
  final buttonShape = RoundedRectangleBorder(borderRadius: corners);
  final base = ThemeData(useMaterial3: true, colorScheme: colors);

  final textTheme = base.textTheme.copyWith(
    headlineMedium: base.textTheme.headlineMedium?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.5,
      color: colors.onSurface,
    ),
    headlineSmall: base.textTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      color: colors.onSurface,
    ),
    titleLarge: base.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
      color: colors.onSurface,
    ),
    titleMedium: base.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      color: colors.onSurface,
    ),
    titleSmall: base.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
      color: colors.onSurface,
    ),
    bodyMedium: base.textTheme.bodyMedium?.copyWith(
      color: colors.onSurface,
      height: 1.4,
    ),
    bodySmall: base.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
      height: 1.35,
    ),
    labelLarge: base.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
    ),
  );

  return base.copyWith(
    extensions: [semantic],
    textTheme: textTheme,
    scaffoldBackgroundColor:
        dark ? const Color(0xFF0B1117) : const Color(0xFFF4F6F9),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: dark ? 0 : 0.6,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: semantic.cardBorder),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: semantic.cardBorder,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 1.8),
      ),
      errorBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: colors.error, width: 1.4),
      ),
      focusedErrorBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: colors.error, width: 1.8),
      ),
      hintStyle: TextStyle(color: colors.onSurfaceVariant, fontSize: 13.5),
      labelStyle: TextStyle(
        color: colors.onSurfaceVariant,
        fontWeight: FontWeight.w500,
        fontSize: 13.5,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        elevation: 0,
        shape: buttonShape,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        elevation: 0,
        shape: buttonShape,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: buttonShape,
        side: BorderSide(color: colors.outline),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      side: BorderSide(color: semantic.cardBorder),
      selectedColor: colors.primaryContainer,
      backgroundColor: colors.surface,
      labelStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        side: WidgetStatePropertyAll(BorderSide(color: semantic.cardBorder)),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.primaryContainer;
          }
          return colors.surfaceContainerLowest;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.onPrimaryContainer;
          }
          return colors.onSurfaceVariant;
        }),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: colors.primaryContainer,
      elevation: 0,
      height: 70,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected ? colors.onPrimaryContainer : colors.onSurfaceVariant,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => textTheme.labelSmall?.copyWith(
          fontSize: 11.5,
          color: states.contains(WidgetState.selected)
              ? colors.primary
              : colors.onSurfaceVariant,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w600,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: colors.surface,
      indicatorColor: colors.primaryContainer,
      selectedIconTheme: IconThemeData(
        color: colors.onPrimaryContainer,
        size: 22,
      ),
      unselectedIconTheme: IconThemeData(
        color: colors.onSurfaceVariant,
        size: 22,
      ),
      selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
        color: colors.primary,
        fontWeight: FontWeight.w800,
      ),
      unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
        color: colors.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 4,
    ),
  );
}
