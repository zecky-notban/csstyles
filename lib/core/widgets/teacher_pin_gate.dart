import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../constants/routes.dart';
import '../theme/game_theme.dart';

class TeacherPinGate extends StatelessWidget {
  const TeacherPinGate({
    this.title = 'Teacher PIN needed',
    this.message =
        'No level can start until a teacher sets a six-digit PIN on this '
        'device. Tap below to create one.',
    super.key,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final GameTheme game = GameTheme.of(context);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                Icons.lock_outline_rounded,
                size: 72,
                color: game.inProgress,
              ),
              const SizedBox(height: 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: () => context.push(AppRoutes.teacher),
                icon: const Icon(Icons.admin_panel_settings_outlined),
                label: const Text('Set teacher PIN'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
