import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Accent émeraude moderne, haute lisibilité en rayon
  static const Color primary = Color(0xFF10B981);
  static const Color primaryDark = Color(0xFF059669);
  static const Color primarySoftDark = Color(0xFF123026);
  static const Color primarySoftLight = Color(0xFFD1FAE5);

  // Dark Mode (par défaut)
  static const Color darkBg = Color(0xFF0B0F14);
  static const Color darkSurface = Color(0xFF131922);
  static const Color darkSurfaceElevated = Color(0xFF1B2330);
  static const Color darkBorder = Color(0xFF253042);
  static const Color darkText = Color(0xFFF3F6FA);
  static const Color darkTextMuted = Color(0xFF94A3B8);

  // Light Mode
  static const Color lightBg = Color(0xFFF5F7FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFEEF2F6);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightText = Color(0xFF0F172A);
  static const Color lightTextMuted = Color(0xFF64748B);

  // Statuts
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);
  static const Color info = Color(0xFF38BDF8);

  /// Convertit une couleur hex (#RRGGBB) en Color.
  static Color fromHex(String hex, {Color fallback = const Color(0xFF64748B)}) {
    final clean = hex.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }

  /// Convertit une Color en hexadécimal majuscule #RRGGBB.
  static String toHex(Color color) {
    final r = (color.r * 255.0).round().clamp(0, 255);
    final g = (color.g * 255.0).round().clamp(0, 255);
    final b = (color.b * 255.0).round().clamp(0, 255);
    return '#${r.toRadixString(16).padLeft(2, '0')}'
            '${g.toRadixString(16).padLeft(2, '0')}'
            '${b.toRadixString(16).padLeft(2, '0')}'
        .toUpperCase();
  }
}
