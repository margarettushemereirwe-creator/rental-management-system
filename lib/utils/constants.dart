import 'package:flutter/material.dart';

/// User-facing strings.
abstract final class AppStrings {
  static const String appName = 'MRMS';
  static const String appFullName = 'Mobile Rental Management System';
}

/// Spacing and radii used across screens.
abstract final class AppSizes {
  static const double paddingSmall = 8;
  static const double paddingMedium = 16;
  static const double paddingLarge = 24;
  static const double paddingXLarge = 32;
  static const double borderRadius = 14;
  static const double borderRadiusSmall = 10;
}

/// Brand and semantic colors.
abstract final class AppColors {
  static const Color primary = Color(0xFF1B5E20);
  static const Color secondary = Color(0xFF2E7D32);
  static const Color accent = Color(0xFFFF9800);
  /// Page / scaffold background.
  static const Color background = Color(0xFFF5F7F6);
  /// Cards, sheets, fields, drawer body.
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF5F6B67);
  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFF9A825);
  static const Color error = Color(0xFFC62828);
}

/// Typography helpers (theme still applies Poppins via [ThemeData.textTheme]).
abstract final class AppTextStyles {
  static const TextStyle heading1 = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.bold,
    height: 1.2,
  );
  static const TextStyle heading2 = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.bold,
    height: 1.25,
  );
  static const TextStyle heading3 = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );
  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.normal,
    height: 1.4,
  );
  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.normal,
    height: 1.4,
  );
  static const TextStyle bodySmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.normal,
    height: 1.35,
  );
  static const TextStyle button = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
  );
}

/// Keys for [SharedPreferences] used by PesaPal flow.
abstract final class PesaPalPrefsKeys {
  static const String pendingPaymentId = 'pesapal_pending_payment_id';
}
