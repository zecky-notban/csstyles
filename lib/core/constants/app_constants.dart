abstract final class AppConstants {
  static const String appName = 'Mystery Tiles';
  static const String tagline = 'Crack the tile. Code the answer.';

  static const String teacherPin = '731905';

  // TEMPORARY cheat for testing: this PIN is accepted anywhere the teacher PIN
  // is asked for and grants [cheatXp]. Remove it after testing.
  static const String cheatPin = '012605';
  static const int cheatXp = 9999;

  static const Duration minimumSplashDuration = Duration(milliseconds: 1100);

  static const double compactBreakpoint = 600;
  static const double expandedBreakpoint = 1024;
  static const double maxContentWidth = 960;

  static const List<String> platformNotes = <String>[
    'Everything runs offline. There is no backend, cloud account, telemetry, '
        'or CDN dependency.',
    'Windows builds require the Microsoft Edge WebView2 Runtime. It is '
        'preinstalled on Windows 11 and current Windows 10.',
    'Windows and iOS builds must be produced on their native build hosts. '
        'This Linux workstation cannot verify those binaries.',
    'Clipboard restrictions are a deterrent, not a guarantee. System '
        'clipboards, input methods, and external devices can bypass them.',
  ];
}
