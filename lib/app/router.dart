import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/routes.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/editor/presentation/challenge_editor_screen.dart';
import '../features/gamification/presentation/achievements_screen.dart';
import '../features/levels/presentation/box_instructions_screen.dart';
import '../features/levels/presentation/level_boxes_screen.dart';
import '../features/levels/presentation/level_selection_screen.dart';
import '../features/profiles/domain/student_profile.dart';
import '../features/profiles/presentation/profile_selection_screen.dart';
import '../features/session/application/session_controller.dart';
import '../features/startup/presentation/splash_screen.dart';
import '../features/studio/presentation/studio_screen.dart';
import '../features/teacher/presentation/teacher_screen.dart';
import 'route_error_screen.dart';

final Provider<GoRouter> routerProvider = Provider<GoRouter>((Ref ref) {
  final ValueNotifier<int> refresh = ValueNotifier<int>(0);
  ref.listen<AsyncValue<StudentProfile?>>(sessionProvider, (
    AsyncValue<StudentProfile?>? previous,
    AsyncValue<StudentProfile?> next,
  ) {
    refresh.value++;
  });
  ref.onDispose(refresh.dispose);

  final GoRouter router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) {
      final String location = state.matchedLocation;
      if (location == AppRoutes.splash) {
        return null;
      }

      final AsyncValue<StudentProfile?> session = ref.read(sessionProvider);
      if (session.isLoading || session.hasError) {
        return AppRoutes.splash;
      }
      if (session.value == null && location != AppRoutes.profiles) {
        return AppRoutes.profiles;
      }
      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.splash,
        name: AppRoutes.splashName,
        builder: (BuildContext context, GoRouterState state) =>
            const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.profiles,
        name: AppRoutes.profilesName,
        builder: (BuildContext context, GoRouterState state) =>
            const ProfileSelectionScreen(),
      ),
      GoRoute(
        path: AppRoutes.dashboard,
        name: AppRoutes.dashboardName,
        builder: (BuildContext context, GoRouterState state) =>
            const DashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.levels,
        name: AppRoutes.levelsName,
        builder: (BuildContext context, GoRouterState state) =>
            const LevelSelectionScreen(),
      ),
      GoRoute(
        path: AppRoutes.levelPattern,
        name: AppRoutes.levelName,
        builder: (BuildContext context, GoRouterState state) {
          final int? level = int.tryParse(
            state.pathParameters['levelNumber'] ?? '',
          );
          if (level == null) {
            return const RouteErrorScreen(error: 'That level does not exist.');
          }
          return LevelBoxesScreen(levelNumber: level);
        },
      ),
      GoRoute(
        path: AppRoutes.boxInstructionsPattern,
        name: AppRoutes.boxInstructionsName,
        builder: (BuildContext context, GoRouterState state) {
          final int? level = int.tryParse(
            state.pathParameters['levelNumber'] ?? '',
          );
          final String? boxId = state.pathParameters['boxId'];
          if (level == null || boxId == null || boxId.isEmpty) {
            return const RouteErrorScreen(
              error: 'That challenge does not exist.',
            );
          }
          return BoxInstructionsScreen(levelNumber: level, boxId: boxId);
        },
      ),
      GoRoute(
        path: AppRoutes.editorPattern,
        name: AppRoutes.editorRouteName,
        builder: (BuildContext context, GoRouterState state) {
          final int? level = int.tryParse(
            state.pathParameters['levelNumber'] ?? '',
          );
          final String? boxId = state.pathParameters['boxId'];
          if (level == null || boxId == null || boxId.isEmpty) {
            return const RouteErrorScreen(
              error: 'That challenge does not exist.',
            );
          }
          return ChallengeEditorScreen(levelNumber: level, boxId: boxId);
        },
      ),
      GoRoute(
        path: AppRoutes.achievements,
        name: AppRoutes.achievementsName,
        builder: (BuildContext context, GoRouterState state) =>
            const AchievementsScreen(),
      ),
      GoRoute(
        path: AppRoutes.studio,
        name: AppRoutes.studioName,
        builder: (BuildContext context, GoRouterState state) =>
            const StudioScreen(),
      ),
      GoRoute(
        path: AppRoutes.teacher,
        name: AppRoutes.teacherName,
        builder: (BuildContext context, GoRouterState state) =>
            const TeacherScreen(),
      ),
    ],
    errorBuilder: (BuildContext context, GoRouterState state) {
      return RouteErrorScreen(error: state.error?.toString());
    },
  );

  ref.onDispose(router.dispose);
  return router;
});
