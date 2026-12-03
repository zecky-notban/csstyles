abstract final class AppRoutes {
  static const String splash = '/';
  static const String splashName = 'splash';

  static const String profiles = '/profiles';
  static const String profilesName = 'profiles';

  static const String dashboard = '/dashboard';
  static const String dashboardName = 'dashboard';

  static const String levels = '/levels';
  static const String levelsName = 'levels';

  static const String levelPattern = '/levels/:levelNumber';
  static const String levelName = 'level';

  static const String boxInstructionsPattern =
      '/levels/:levelNumber/boxes/:boxId';
  static const String boxInstructionsName = 'box-instructions';

  static const String editorPattern =
      '/levels/:levelNumber/boxes/:boxId/editor';
  static const String editorRouteName = 'challenge-editor';

  static const String achievements = '/achievements';
  static const String achievementsName = 'achievements';

  static const String studio = '/studio';
  static const String studioName = 'studio';

  static const String teacher = '/teacher';
  static const String teacherName = 'teacher';

  static String levelPath(int levelNumber) => '/levels/$levelNumber';

  static String boxInstructionsPath(int levelNumber, String boxId) =>
      '/levels/$levelNumber/boxes/$boxId';

  static String editorPath(int levelNumber, String boxId) =>
      '/levels/$levelNumber/boxes/$boxId/editor';
}
