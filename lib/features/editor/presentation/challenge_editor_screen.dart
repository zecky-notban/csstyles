import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/routes.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../core/widgets/teacher_pin_gate.dart';
import '../../../data/providers.dart';
import '../../code_editor/domain/clue_scaffold.dart';
import '../../code_editor/presentation/code_editor_screen.dart';
import '../../content/application/content_providers.dart';
import '../../content/application/level_status.dart';
import '../../content/domain/challenge_content.dart';
import '../../evaluation/presentation/widgets/evaluation_service.dart';
import '../../exam/application/exam_mode_controller.dart';
import '../../gamification/application/gamification_controller.dart';
import '../../gamification/domain/gamification.dart';
import '../../profiles/domain/student_profile.dart';
import '../../progress/application/active_attempt_controller.dart';
import '../../progress/application/box_usage_controller.dart';
import '../../progress/application/progress_providers.dart';
import '../../progress/domain/active_attempt.dart';
import '../../progress/domain/box_progress.dart';
import '../../progress/domain/level_box_usage.dart';
import '../../session/application/session_controller.dart';

const String _introText =
    'HTML holds the content of a web page. CSS controls how it looks — '
    'colors, size and spacing. Changing the CSS changes the design, but the '
    'HTML content stays the same.';

const List<String> _cssTrivia = <String>[
  'CSS stands for Cascading Style Sheets.',
  'color changes the text color. background-color changes the background.',
  'padding is space inside an element. margin is space outside it.',
  'border-radius rounds corners. A big value makes a pill shape.',
  'font-size sets the text size. font-weight makes text bold.',
  'text-align: center puts text in the middle.',
  'display: flex lines items up in a row.',
  '#id targets one element, but .class targets a group.',
  'opacity makes an element see-through.',
  'letter-spacing adds space between letters.',
  'line-height controls the space between lines of text.',
];

class ChallengeEditorScreen extends ConsumerStatefulWidget {
  const ChallengeEditorScreen({
    required this.levelNumber,
    required this.boxId,
    super.key,
  });

  final int levelNumber;
  final String boxId;

  @override
  ConsumerState<ChallengeEditorScreen> createState() =>
      _ChallengeEditorScreenState();
}

class _ChallengeEditorScreenState extends ConsumerState<ChallengeEditorScreen> {
  late final ExamModeController _exam = ref.read(
    examModeControllerProvider.notifier,
  );

  String? _startedBoxId;

  /// Set once the tile is submitted or given up, so a rebuild during the pop
  /// animation cannot start a fresh attempt on a finished tile.
  bool _finished = false;
  bool _saving = false;
  bool _clueBusy = false;
  bool _confirmingGiveUp = false;

  DateTime? _attemptStartedAt;
  bool _correctReached = false;

  bool get _attemptActive => _attemptStartedAt != null && !_correctReached;

  ChallengeLevel? _level;
  MysteryBox? _box;
  StudentProfile? _student;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<ContentLibrary> content = ref.watch(
      contentLibraryProvider,
    );
    final StudentProfile? student = ref.watch(sessionProvider).value;
    final bool pinReady =
        ref.watch(teacherPinConfiguredProvider).value ?? false;
    final GamificationState gamification =
        ref.watch(gamificationProvider).value ?? const GamificationState();
    final AsyncValue<List<BoxProgress>> progressState = ref.watch(
      studentProgressProvider,
    );
    final List<BoxProgress> progress =
        progressState.value ?? const <BoxProgress>[];
    final LevelBoxUsage usage =
        ref.watch(boxUsageProvider).value?[widget.levelNumber] ??
        LevelBoxUsage.empty(widget.levelNumber);

    if (!pinReady) {
      return Scaffold(
        appBar: AppBar(),
        body: const SafeArea(child: TeacherPinGate()),
      );
    }

    return content.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (Object error, StackTrace stackTrace) => Scaffold(
        appBar: AppBar(),
        body: AppErrorView(
          title: 'Challenge could not be loaded',
          message: 'The bundled level file could not be read.',
          details: '$error',
          onRetry: () => ref.invalidate(contentLibraryProvider),
          retryLabel: 'Reload content',
        ),
      ),
      data: (ContentLibrary library) {
        final ChallengeLevel? level = library.level(widget.levelNumber);
        final MysteryBox? box = level?.box(widget.boxId);
        if (level == null || box == null) {
          return Scaffold(
            appBar: AppBar(),
            body: AppErrorView(
              title: 'Challenge not found',
              message:
                  'This tile is not in the installed content. It may have been '
                  'renamed or removed.',
              onRetry: () => ref.invalidate(contentLibraryProvider),
              retryLabel: 'Reload content',
            ),
          );
        }
        if (student == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (progressState.hasValue &&
            !isLevelUnlocked(
              levelNumber: level.number,
              progress: progress,
              library: library,
            )) {
          return Scaffold(
            appBar: AppBar(),
            body: AppErrorView(
              title: 'Level locked',
              message:
                  'Solve $kTilesToUnlockNextLevel tiles in Level '
                  '${level.number - 1} to unlock this level.',
              onRetry: () => context.go(AppRoutes.levels),
              retryLabel: 'Back to the level map',
            ),
          );
        }

        if (usage.isAbandoned(box.id)) {
          return Scaffold(
            appBar: AppBar(),
            body: AppErrorView(
              title: 'Tile given up',
              message:
                  'This tile was given up earlier, so it cannot be opened '
                  'again. Pick another tile in this level.',
              onRetry: () => context.go(AppRoutes.levelPath(level.number)),
              retryLabel: 'Back to the tiles',
            ),
          );
        }

        _level = level;
        _box = box;
        _student = student;

        _startAttemptOnce(level: level, box: box, student: student);

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (bool didPop, Object? result) async {
            if (didPop) {
              return;
            }
            if (!_attemptActive) {
              context.pop();
              return;
            }
            if (_confirmingGiveUp) {
              return;
            }
            _confirmingGiveUp = true;
            final bool giveUp = await _confirmGiveUp();
            _confirmingGiveUp = false;
            if (!giveUp || !context.mounted) {
              return;
            }
            await _giveUp();
            if (context.mounted) {
              context.pop();
            }
          },
          child: CodeEditorScreen(
            levelNumber: level.number,
            boxId: box.id,
            starterHtml: box.starterHtml,
            starterCss: box.starterCss,
            checks: box.checks,
            boxTitle: box.title,
            brief: box.brief,
            instructions: box.instructions,
            passingScore: box.passingScore,
            xp: gamification.xp,
            clue: box.clue,
            clueProperties: gamification.cluePropertiesFor(
              level.number,
              box.id,
            ),
            clueValues: gamification.clueValuesFor(level.number, box.id),
            onBuyClue: (ClueOffer offer) =>
                _buyClue(box: box, student: student, offer: offer),
            onChecksPassed: () => _correctReached = true,
            onSubmit: (EvaluationResult result) => _submit(
              level: level,
              box: box,
              student: student,
              result: result,
            ),
          ),
        );
      },
    );
  }

  void _startAttemptOnce({
    required ChallengeLevel level,
    required MysteryBox box,
    required StudentProfile student,
  }) {
    if (_finished || _startedBoxId == box.id) {
      return;
    }
    _startedBoxId = box.id;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _finished || !_isCurrentRoute) {
        return;
      }

      final ActiveAttemptController attempts = ref.read(
        activeAttemptControllerProvider,
      );
      ActiveAttempt? existing = await attempts.read(student.id);
      if (!mounted || _finished) {
        return;
      }

      // An attempt left behind on a box that was already cleared is stale: it
      // must not block the boxes the student still has to solve.
      if (existing != null) {
        final BoxProgress? cleared = await ref
            .read(progressRepositoryProvider)
            .find(
              studentId: student.id,
              levelNumber: existing.levelNumber,
              boxId: existing.boxId,
            );
        if (!mounted) {
          return;
        }
        if (cleared?.completed ?? false) {
          await attempts.clear(student.id);
          if (!mounted) {
            return;
          }
          existing = null;
        }
      }

      // A tile that is already cleared is never opened again: no new attempt,
      // no give-up and no trivia on a finished tile.
      final BoxProgress? alreadyCleared = await ref
          .read(progressRepositoryProvider)
          .find(
            studentId: student.id,
            levelNumber: level.number,
            boxId: box.id,
          );
      if (!mounted || _finished) {
        return;
      }
      if (alreadyCleared?.completed ?? false) {
        if (existing != null &&
            existing.levelNumber == level.number &&
            existing.boxId == box.id) {
          await attempts.clear(student.id);
        }
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You already cleared this tile.')),
        );
        context.pop();
        return;
      }

      if (existing != null &&
          (existing.levelNumber != level.number || existing.boxId != box.id)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Finish or give up the tile you already opened before starting '
              'another one.',
            ),
          ),
        );
        if (existing.locked) {
          context.go(AppRoutes.levelPath(existing.levelNumber));
        } else {
          context.pushReplacement(
            AppRoutes.editorPath(existing.levelNumber, existing.boxId),
          );
        }
        return;
      }

      ActiveAttempt? attempt = existing;
      if (attempt == null) {
        attempt = await attempts.start(
          studentId: student.id,
          levelNumber: level.number,
          boxId: box.id,
        );
        if (!mounted) {
          if (attempt != null) {
            await attempts.clear(student.id);
          }
          return;
        }
        if (attempt == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'This tile is locked. Unlock it or give it up first.',
              ),
            ),
          );
          context.pop();
          return;
        }
      }

      final bool allowed = await ref
          .read(boxUsageControllerProvider)
          .markOpened(
            studentId: student.id,
            levelNumber: level.number,
            boxId: box.id,
          );
      if (!allowed) {
        if (existing == null) {
          await attempts.clear(student.id);
        }
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This tile cannot be opened. Pick another tile in this level.',
            ),
          ),
        );
        context.pop();
        return;
      }
      if (!mounted) {
        return;
      }

      _attemptStartedAt = attempt.startedAt;

      if (existing == null) {
        final int xpBefore = ref.read(gamificationProvider).value?.xp ?? 0;
        final XpUpdate? openUpdate = await ref
            .read(gamificationControllerProvider)
            .openBox(
              studentId: student.id,
              levelNumber: level.number,
              boxId: box.id,
            );
        if (!mounted) {
          return;
        }
        if (openUpdate != null) {
          final int gained = openUpdate.state.xp - xpBefore;
          _showXp(
            gained > 0
                ? '+$gained XP · First tile opened'
                : 'Mystery tile opened',
            openUpdate,
          );
        }

        await _showBoxTip(studentId: student.id);
        if (!mounted) {
          return;
        }
      }

      unawaited(
        _exam.startAttempt(
          studentId: student.id,
          levelNumber: level.number,
          boxId: box.id,
        ),
      );
    });
  }

  bool get _isCurrentRoute {
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    return route == null || route.isCurrent;
  }

  Future<void> _showBoxTip({required String studentId}) async {
    // The editor may already be popping back to the tile field after a finish;
    // never drop a dialog on top of the level screen.
    if (!mounted || _finished || !_isCurrentRoute) {
      return;
    }
    final GamificationState state =
        ref.read(gamificationProvider).value ?? const GamificationState();
    final bool firstTime = !state.introSeen;
    final String message = firstTime
        ? _introText
        : _cssTrivia[Random().nextInt(_cssTrivia.length)];
    final ThemeData theme = Theme.of(context);

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        icon: Icon(
          firstTime ? Icons.school_rounded : Icons.lightbulb_rounded,
          size: 32,
          color: theme.colorScheme.primary,
        ),
        title: Text(firstTime ? 'HTML & CSS' : 'CSS Trivia'),
        content: Text(
          message,
          style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );

    if (firstTime) {
      await ref
          .read(gamificationControllerProvider)
          .markIntroSeen(studentId: studentId);
    }
  }

  Future<bool> _buyClue({
    required MysteryBox box,
    required StudentProfile student,
    required ClueOffer offer,
  }) async {
    if (_clueBusy) {
      return false;
    }
    final ChallengeLevel? level = _level;
    if (level == null) {
      return false;
    }
    _clueBusy = true;
    try {
      final GamificationState state =
          ref.read(gamificationProvider).value ?? const GamificationState();

      final bool alreadyBought = offer.isValue
          ? state.hasClueValue(level.number, box.id, offer.property)
          : state.hasClueProperty(level.number, box.id, offer.property);
      if (alreadyBought) {
        return true;
      }

      const int cost = Xp.clueCost;
      if (state.xp < cost) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'You need $cost XP to buy this clue. Earn XP by opening tiles and '
              'solving challenges.',
            ),
          ),
        );
        return false;
      }

      final bool confirmed = await _confirmCluePurchase(
        currentXp: state.xp,
        cost: cost,
      );
      if (!confirmed || !mounted) {
        return false;
      }

      final XpUpdate? update = await ref
          .read(gamificationControllerProvider)
          .buyClue(
            studentId: student.id,
            levelNumber: level.number,
            boxId: box.id,
            property: offer.property,
            valueClue: offer.isValue,
          );
      if (!mounted) {
        return false;
      }
      if (update == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('That clue could not be bought. Try again.'),
          ),
        );
        return false;
      }
      _showXp('-$cost XP · Clue unlocked', update);
      return true;
    } finally {
      _clueBusy = false;
    }
  }

  Future<bool> _confirmCluePurchase({
    required int currentXp,
    required int cost,
  }) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        icon: const Icon(Icons.lightbulb_outline_rounded, size: 32),
        title: const Text('Buy a clue?'),
        content: Text(
          'Costs $cost XP. You have $currentXp XP. Want to continue?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Buy clue'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  void _showXp(String message, XpUpdate update) {
    if (!mounted) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(message)));
    for (final Achievement achievement in update.newAchievements) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('🏆 Achievement: ${achievement.title}'),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<bool> _confirmGiveUp() async {
    final ChallengeLevel? level = _level;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        icon: const Icon(Icons.logout_rounded, size: 32),
        title: const Text('Give up this tile?'),
        content: Text(
          'You can choose another tile, but you cannot reopen this one. '
          'This counts as one of your $kMaxBoxesPerLevel give-ups in '
          '${level == null ? 'this level' : 'Level ${level.number}'}. '
          'No teacher PIN is needed to give up.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep solving'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Give up'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _giveUp() async {
    final ChallengeLevel? level = _level;
    final MysteryBox? box = _box;
    final StudentProfile? student = _student;
    _finished = true;
    await _exam.endAttempt();
    if (level == null || box == null || student == null) {
      return;
    }
    await ref
        .read(boxUsageControllerProvider)
        .markAbandoned(
          studentId: student.id,
          levelNumber: level.number,
          boxId: box.id,
        );
    await ref.read(activeAttemptControllerProvider).clear(student.id);
  }

  Future<void> _submit({
    required ChallengeLevel level,
    required MysteryBox box,
    required StudentProfile student,
    required EvaluationResult result,
  }) async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);

    try {
      await ref
          .read(progressRepositoryProvider)
          .markCompleted(
            studentId: student.id,
            levelNumber: level.number,
            boxId: box.id,
          );
      await _exam.endAttempt();
      await ref.read(activeAttemptControllerProvider).clear(student.id);
      // Keep [_startedBoxId] set and mark the tile finished so the rebuilds
      // caused by the progress and XP updates cannot open a second attempt on
      // the tile that was just cleared.
      _finished = true;

      final DateTime? startedAt = _attemptStartedAt;
      final Duration elapsed = startedAt == null
          ? Duration.zero
          : DateTime.now().difference(startedAt);
      final int xpBefore = ref.read(gamificationProvider).value?.xp ?? 0;
      final XpUpdate? update = await ref
          .read(gamificationControllerProvider)
          .completeChallenge(
            studentId: student.id,
            levelNumber: level.number,
            boxId: box.id,
            levelBoxCount: level.boxes.length,
            elapsed: elapsed,
            usedHex: result.usedHex,
          );

      if (!mounted) {
        return;
      }
      if (update == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This tile was already cleared.')),
        );
        context.pop();
        return;
      }
      final int gained = update.state.xp - xpBefore;
      final bool bonusPaid = gained >= Xp.correctTile + Xp.threeTileBonus;
      _showXp(
        'Tile solved! +${Xp.correctTile} XP'
        '${bonusPaid ? ' + 3-tile bonus ${Xp.threeTileBonus} XP' : ''}',
        update,
      );
      context.pop();
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save the attempt: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }
}
