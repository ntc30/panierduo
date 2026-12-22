import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';

class AppearanceState {
  const AppearanceState({
    this.palette = AppThemePalette.emerald,
    this.background = AppBackgroundStyle.plain,
  });

  final AppThemePalette palette;
  final AppBackgroundStyle background;

  AppearanceState copyWith({
    AppThemePalette? palette,
    AppBackgroundStyle? background,
  }) =>
      AppearanceState(
        palette: palette ?? this.palette,
        background: background ?? this.background,
      );
}

final appearanceProvider =
    NotifierProvider<AppearanceController, AppearanceState>(
  AppearanceController.new,
);

class AppearanceController extends Notifier<AppearanceState> {
  static const _paletteKey = 'panierduo_theme_palette_v1';
  static const _bgKey = 'panierduo_bg_style_v1';
  bool _loaded = false;

  @override
  AppearanceState build() {
    if (!_loaded) {
      _loaded = true;
      Future.microtask(_load);
    }
    return const AppearanceState();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final palette = AppThemePalette.fromName(prefs.getString(_paletteKey));
    final bg = AppBackgroundStyle.fromName(prefs.getString(_bgKey));
    state = AppearanceState(palette: palette, background: bg);
  }

  void setPalette(AppThemePalette palette) {
    state = state.copyWith(palette: palette);
    unawaited(_save(_paletteKey, palette.name));
  }

  void setBackground(AppBackgroundStyle style) {
    state = state.copyWith(background: style);
    unawaited(_save(_bgKey, style.name));
  }

  Future<void> _save(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }
}
