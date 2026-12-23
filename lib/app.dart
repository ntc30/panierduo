import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/themed_background.dart';
import 'features/auth/screens/auth_screen.dart';
import 'features/auth/screens/household_onboarding_screen.dart';
import 'features/auth/state/auth_controller.dart';
import 'features/shell/appearance_controller.dart';
import 'features/shell/home_shell.dart';
import 'features/shopping/state/shopping_controller.dart';

class PanierDuoApp extends ConsumerWidget {
  const PanierDuoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDarkMode = ref.watch(
      shoppingControllerProvider.select((s) => s.snapshot.isDarkMode),
    );
    final appearance = ref.watch(appearanceProvider);
    final auth = ref.watch(authControllerProvider);

    Widget home;
    if (auth.isLoading) {
      home = const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    } else if (!auth.isAuthenticated) {
      home = const AuthScreen();
    } else if (auth.needsHouseholdOnboarding) {
      home = const HouseholdOnboardingScreen();
    } else {
      home = const HomeShell();
    }

    return MaterialApp(
      title: 'SmartPanier',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
        },
      ),
      theme: AppTheme.light(appearance.palette),
      darkTheme: AppTheme.dark(appearance.palette),
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: ThemedBackground(
        style: appearance.background,
        child: home,
      ),
    );
  }
}
