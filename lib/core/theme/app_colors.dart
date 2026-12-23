import 'package:flutter/material.dart';

/// 6 thèmes de couleurs sélectionnables dans "Mon compte".
enum AppThemePalette {
  emerald(
    label: 'Émeraude',
    primaryDark: Color(0xFF10B981),
    onPrimaryDark: Color(0xFF042117),
    primaryContainerDark: Color(0xFF123026),
    onPrimaryContainerDark: Color(0xFF6EE7B7),
    primaryLight: Color(0xFF059669),
    primaryContainerLight: Color(0xFFD1FAE5),
    onPrimaryContainerLight: Color(0xFF065F46),
    secondaryDark: Color(0xFF38BDF8),
    secondaryLight: Color(0xFF0284C7),
  ),
  ocean(
    label: 'Océan',
    primaryDark: Color(0xFF0EA5E9),
    onPrimaryDark: Color(0xFF041D2D),
    primaryContainerDark: Color(0xFF0C2A3E),
    onPrimaryContainerDark: Color(0xFF7DD3FC),
    primaryLight: Color(0xFF0284C7),
    primaryContainerLight: Color(0xFFE0F2FE),
    onPrimaryContainerLight: Color(0xFF075985),
    secondaryDark: Color(0xFF2DD4BF),
    secondaryLight: Color(0xFF0D9488),
  ),
  indigo(
    label: 'Indigo',
    primaryDark: Color(0xFF818CF8),
    onPrimaryDark: Color(0xFF111033),
    primaryContainerDark: Color(0xFF1E1F47),
    onPrimaryContainerDark: Color(0xFFC7D2FE),
    primaryLight: Color(0xFF4F46E5),
    primaryContainerLight: Color(0xFFE0E7FF),
    onPrimaryContainerLight: Color(0xFF3730A3),
    secondaryDark: Color(0xFF38BDF8),
    secondaryLight: Color(0xFF0284C7),
  ),
  coral(
    label: 'Corail',
    primaryDark: Color(0xFFFB7185),
    onPrimaryDark: Color(0xFF2E0811),
    primaryContainerDark: Color(0xFF3B1520),
    onPrimaryContainerDark: Color(0xFFFECDD3),
    primaryLight: Color(0xFFE11D48),
    primaryContainerLight: Color(0xFFFFE4E6),
    onPrimaryContainerLight: Color(0xFF9F1239),
    secondaryDark: Color(0xFFFBBF24),
    secondaryLight: Color(0xFFD97706),
  ),
  amber(
    label: 'Ambre',
    primaryDark: Color(0xFFFBBF24),
    onPrimaryDark: Color(0xFF2B1A02),
    primaryContainerDark: Color(0xFF38270A),
    onPrimaryContainerDark: Color(0xFFFDE68A),
    primaryLight: Color(0xFFD97706),
    primaryContainerLight: Color(0xFFFEF3C7),
    onPrimaryContainerLight: Color(0xFF92400E),
    secondaryDark: Color(0xFF34D399),
    secondaryLight: Color(0xFF059669),
  ),
  lavender(
    label: 'Lavande',
    primaryDark: Color(0xFFC084FC),
    onPrimaryDark: Color(0xFF240B38),
    primaryContainerDark: Color(0xFF2F1845),
    onPrimaryContainerDark: Color(0xFFE9D5FF),
    primaryLight: Color(0xFF9333EA),
    primaryContainerLight: Color(0xFFF3E8FF),
    onPrimaryContainerLight: Color(0xFF6B21A8),
    secondaryDark: Color(0xFFF472B6),
    secondaryLight: Color(0xFFDB2777),
  );

  const AppThemePalette({
    required this.label,
    required this.primaryDark,
    required this.onPrimaryDark,
    required this.primaryContainerDark,
    required this.onPrimaryContainerDark,
    required this.primaryLight,
    required this.primaryContainerLight,
    required this.onPrimaryContainerLight,
    required this.secondaryDark,
    required this.secondaryLight,
  });

  final String label;
  final Color primaryDark;
  final Color onPrimaryDark;
  final Color primaryContainerDark;
  final Color onPrimaryContainerDark;
  final Color primaryLight;
  final Color primaryContainerLight;
  final Color onPrimaryContainerLight;
  final Color secondaryDark;
  final Color secondaryLight;

  static AppThemePalette fromName(String? name) {
    for (final p in AppThemePalette.values) {
      if (p.name == name) return p;
    }
    return AppThemePalette.emerald;
  }
}

/// Styles d'arrière-plan simples et design.
enum AppBackgroundStyle {
  plain('Uni'),
  glow('Lueur douce'),
  gradient('Dégradé'),
  dots('Points'),
  grid('Grille fine'),
  blobs('Formes douces'),
  fruits('Fruits'),
  veggies('Légumes'),
  nature('Nature');

  const AppBackgroundStyle(this.label);

  final String label;

  static AppBackgroundStyle fromName(String? name) {
    for (final b in AppBackgroundStyle.values) {
      if (b.name == name) return b;
    }
    return AppBackgroundStyle.plain;
  }
}

class AppColors {
  AppColors._();

  // Accent émeraude par défaut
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

  /// Palette de 12 couleurs proposées pour personnaliser chaque liste.
  static const List<String> listPalette = [
    '#10B981', // Émeraude
    '#22C55E', // Vert frais
    '#0EA5E9', // Océan
    '#3B82F6', // Bleu roi
    '#6366F1', // Indigo
    '#A855F7', // Lavande
    '#EC4899', // Magenta
    '#F43F5E', // Corail
    '#EF4444', // Rouge
    '#F97316', // Orange
    '#F59E0B', // Ambre
    '#64748B', // Ardoise
  ];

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
