import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';

final AsyncNotifierProvider<ThemeModeController, ThemeMode> themeModeProvider =
    AsyncNotifierProvider<ThemeModeController, ThemeMode>(
      ThemeModeController.new,
    );

class ThemeModeController extends AsyncNotifier<ThemeMode> {
  @override
  Future<ThemeMode> build() {
    return ref.watch(appPreferencesProvider).readThemeMode();
  }

  Future<void> select(ThemeMode mode) async {
    final ThemeMode previous = state.value ?? ThemeMode.system;
    if (previous == mode) {
      return;
    }

    state = AsyncData<ThemeMode>(mode);
    try {
      await ref.read(appPreferencesProvider).writeThemeMode(mode);
    } catch (error, stackTrace) {
      state = AsyncData<ThemeMode>(previous);
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}
