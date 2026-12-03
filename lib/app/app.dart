import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/app_background.dart';
import '../features/progress/presentation/attempt_lock_overlay.dart';
import '../features/settings/application/theme_controller.dart';
import 'lifecycle_watcher.dart';
import 'router.dart';

class CssMysteryGameApp extends ConsumerWidget {
  const CssMysteryGameApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GoRouter router = ref.watch(routerProvider);
    final ThemeMode themeMode =
        ref.watch(themeModeProvider).value ?? ThemeMode.system;

    return AppLifecycleWatcher(
      child: MaterialApp.router(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        routerConfig: router,

        builder: (BuildContext context, Widget? child) => AppBackground(
          child: AttemptLockGate(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}
