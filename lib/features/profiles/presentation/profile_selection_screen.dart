import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/routes.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/game_theme.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/animations.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../data/providers.dart';
import '../../exam/application/exam_mode_controller.dart';
import '../../gamification/application/gamification_controller.dart';
import '../../progress/application/active_attempt_controller.dart';
import '../../progress/application/box_usage_controller.dart';
import '../../progress/application/progress_providers.dart';
import '../../session/application/session_controller.dart';
import '../application/profile_providers.dart';
import '../domain/student_profile.dart';
import 'profile_name_dialog.dart';

enum _ProfileAction { rename, delete }

class ProfileSelectionScreen extends ConsumerStatefulWidget {
  const ProfileSelectionScreen({super.key});

  @override
  ConsumerState<ProfileSelectionScreen> createState() =>
      _ProfileSelectionScreenState();
}

class _ProfileSelectionScreenState
    extends ConsumerState<ProfileSelectionScreen> {
  bool _busy = false;

  Future<void> _createProfile() async {
    final List<StudentProfile> profiles =
        ref.read(studentsProvider).value ?? const <StudentProfile>[];

    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => ProfileNameDialog(
        title: 'New profile',
        actionLabel: 'Create',
        existingNames: profiles
            .map((StudentProfile profile) => profile.displayName)
            .toList(growable: false),
      ),
    );

    if (name == null || !mounted) {
      return;
    }

    await _guarded(() async {
      final StudentProfile created = await ref
          .read(studentRepositoryProvider)
          .create(displayName: name);
      await ref.read(sessionProvider.notifier).select(created);
      if (!mounted) {
        return;
      }
      context.go(AppRoutes.dashboard);
    });
  }

  Future<void> _selectProfile(StudentProfile profile) async {
    await _guarded(() async {
      await ref.read(sessionProvider.notifier).select(profile);
      if (!mounted) {
        return;
      }
      context.go(AppRoutes.dashboard);
    });
  }

  Future<void> _renameProfile(StudentProfile profile) async {
    final List<StudentProfile> others =
        (ref.read(studentsProvider).value ?? const <StudentProfile>[])
            .where((StudentProfile other) => other.id != profile.id)
            .toList(growable: false);

    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => ProfileNameDialog(
        title: 'Rename profile',
        actionLabel: 'Save',
        initialName: profile.displayName,
        existingNames: others
            .map((StudentProfile other) => other.displayName)
            .toList(growable: false),
      ),
    );

    if (name == null || !mounted) {
      return;
    }

    await _guarded(() async {
      await ref
          .read(studentRepositoryProvider)
          .rename(id: profile.id, displayName: name);
      await ref.read(sessionProvider.notifier).refreshActiveProfile();
      _showMessage('Profile renamed to $name.');
    });
  }

  Future<void> _deleteProfile(StudentProfile profile) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete profile?'),
          content: Text(
            '"${profile.displayName}" and everything stored for this profile '
            'will be removed from this device. This cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    await _guarded(() async {
      // Wipe everything keyed to this profile so a new profile that reuses the
      // same id can never inherit XP, locks, or teacher requests.
      await ref.read(progressRepositoryProvider).resetForStudent(profile.id);
      await ref
          .read(gamificationControllerProvider)
          .resetForStudent(profile.id);
      await ref.read(boxUsageControllerProvider).resetForStudent(profile.id);
      await ref
          .read(activeAttemptControllerProvider)
          .resetForStudent(profile.id);
      await ref.read(teacherApprovalServiceProvider).forgetStudent(profile.id);
      await ref
          .read(examModeControllerProvider.notifier)
          .forgetStudent(profile.id);

      await ref.read(studentRepositoryProvider).delete(profile.id);
      if (ref.read(sessionProvider).value?.id == profile.id) {
        await ref.read(sessionProvider.notifier).signOut();
      }
      _showMessage('Profile deleted.');
    });
  }

  Future<void> _guarded(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await action();
    } on AppFailure catch (failure) {
      _showMessage(failure.message);
    } catch (error) {
      _showMessage('Something went wrong. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<StudentProfile>> profiles = ref.watch(
      studentsProvider,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Profiles')),
      body: SafeArea(
        top: false,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: profiles.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (Object error, StackTrace stackTrace) => AppErrorView(
                  title: 'Profiles could not be loaded',
                  message:
                      'The local database is not responding. Your existing '
                      'profiles have not been changed.',
                  details: '$error\n\n$stackTrace',
                  onRetry: () => ref.invalidate(studentsProvider),
                  retryLabel: 'Reload profiles',
                ),
                data: (List<StudentProfile> items) => _buildContent(items),
              ),
            ),
            if (_busy)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(minHeight: 3),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(List<StudentProfile> profiles) {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: context.isCompact ? 16 : 32,
        vertical: 24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              FadeSlideIn(
                child: _ProfileHeader(
                  showCreate: profiles.isNotEmpty,
                  onCreate: _busy ? null : _createProfile,
                ),
              ),
              const SizedBox(height: 24),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: profiles.isEmpty
                    ? FadeSlideIn(
                        key: const ValueKey<String>('empty'),
                        delay: const Duration(milliseconds: 120),
                        child: _EmptyProfiles(
                          onCreate: _busy ? null : _createProfile,
                        ),
                      )
                    : _ProfileGrid(
                        key: const ValueKey<String>('grid'),
                        profiles: profiles,
                        enabled: !_busy,
                        onSelect: _selectProfile,
                        onRename: _renameProfile,
                        onDelete: _deleteProfile,
                      ),
              ),
              const SizedBox(height: 24),
              FadeSlideIn(
                delay: const Duration(milliseconds: 240),
                child: const _PrivacyNote(),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.showCreate, this.onCreate});

  final bool showCreate;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    final Widget identity = Column(
      crossAxisAlignment: context.isCompact
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          "Who's playing?",
          textAlign: context.isCompact ? TextAlign.center : TextAlign.start,
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'Pick a local profile. Each player keeps a separate progress '
          'history on this device.',
          textAlign: context.isCompact ? TextAlign.center : TextAlign.start,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final Widget createButton = FilledButton.icon(
      onPressed: onCreate,
      icon: const Icon(Icons.person_add_alt_1_rounded),
      label: const Text('New profile'),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: context.isCompact
            ? Column(
                children: <Widget>[
                  const AppLogo(size: 72),
                  const SizedBox(height: 18),
                  identity,
                  if (showCreate) ...<Widget>[
                    const SizedBox(height: 20),
                    SizedBox(width: double.infinity, child: createButton),
                  ],
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  const AppLogo(size: 76),
                  const SizedBox(width: 22),
                  Expanded(child: identity),
                  if (showCreate) ...<Widget>[
                    const SizedBox(width: 20),
                    createButton,
                  ],
                ],
              ),
      ),
    );
  }
}

class _ProfileGrid extends StatelessWidget {
  const _ProfileGrid({
    required this.profiles,
    required this.enabled,
    required this.onSelect,
    required this.onRename,
    required this.onDelete,
    super.key,
  });

  final List<StudentProfile> profiles;
  final bool enabled;
  final ValueChanged<StudentProfile> onSelect;
  final ValueChanged<StudentProfile> onRename;
  final ValueChanged<StudentProfile> onDelete;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth >= 860
            ? 3
            : constraints.maxWidth >= 560
            ? 2
            : 1;
        const double spacing = 16;
        final double cardWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: <Widget>[
            for (int index = 0; index < profiles.length; index++)
              FadeSlideIn(
                delay: Duration(milliseconds: 70 * index),
                offset: const Offset(0, 0.14),
                child: SizedBox(
                  width: cardWidth,
                  child: _ProfileCard(
                    profile: profiles[index],
                    enabled: enabled,
                    onSelect: () => onSelect(profiles[index]),
                    onRename: () => onRename(profiles[index]),
                    onDelete: () => onDelete(profiles[index]),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profile,
    required this.enabled,
    required this.onSelect,
    required this.onRename,
    required this.onDelete,
  });

  final StudentProfile profile;
  final bool enabled;
  final VoidCallback onSelect;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);

    return Card(
      child: InkWell(
        onTap: enabled ? onSelect : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 6, 14),
          child: Row(
            children: <Widget>[
              CircleAvatar(
                radius: 24,
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.onPrimaryContainer,
                child: Text(
                  profile.initial,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      profile.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatLastPlayed(profile.lastActiveAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: game.available,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<_ProfileAction>(
                enabled: enabled,
                tooltip: 'Profile options',
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: scheme.onSurfaceVariant,
                ),
                onSelected: (_ProfileAction action) {
                  switch (action) {
                    case _ProfileAction.rename:
                      onRename();
                    case _ProfileAction.delete:
                      onDelete();
                  }
                },
                itemBuilder: (BuildContext context) =>
                    <PopupMenuEntry<_ProfileAction>>[
                      const PopupMenuItem<_ProfileAction>(
                        value: _ProfileAction.rename,
                        child: _MenuItem(
                          icon: Icons.edit_outlined,
                          label: 'Rename',
                        ),
                      ),
                      PopupMenuItem<_ProfileAction>(
                        value: _ProfileAction.delete,
                        child: _MenuItem(
                          icon: Icons.delete_outline_rounded,
                          label: 'Delete',
                          color: scheme.error,
                        ),
                      ),
                    ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Text(label, style: color == null ? null : TextStyle(color: color)),
      ],
    );
  }
}

class _EmptyProfiles extends StatelessWidget {
  const _EmptyProfiles({this.onCreate});

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(
          children: <Widget>[
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.6),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.groups_2_outlined,
                size: 36,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            Text('No profiles yet', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Create the first local profile to start playing.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Create a profile'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Icon(
          Icons.lock_outline_rounded,
          size: 16,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'Profiles stay in this app\'s private storage on this device.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
