import 'dart:async';

import 'package:flutter/services.dart';

import '../features/content/data/challenge_content_loader.dart';
import '../features/content/domain/challenge_content.dart';
import 'platform/platform_support.dart';

enum StartupCheckStatus { passed, warning, failed }

class StartupCheck {
  const StartupCheck({
    required this.name,
    required this.status,
    required this.detail,
  });

  final String name;
  final StartupCheckStatus status;
  final String detail;

  bool get isFailure => status == StartupCheckStatus.failed;

  bool get isWarning => status == StartupCheckStatus.warning;
}

class StartupReport {
  const StartupReport({required this.checks, required this.platformLabel});

  final List<StartupCheck> checks;
  final String platformLabel;

  bool get hasFailures => checks.any((StartupCheck check) => check.isFailure);

  int get passedCount => checks
      .where((StartupCheck check) => check.status == StartupCheckStatus.passed)
      .length;

  List<StartupCheck> get failedChecks => checks
      .where((StartupCheck check) => check.isFailure)
      .toList(growable: false);

  int get warningCount =>
      checks.where((StartupCheck check) => check.isWarning).length;

  List<StartupCheck> get warnings => checks
      .where((StartupCheck check) => check.isWarning)
      .toList(growable: false);
}

abstract interface class StartupRunner {
  Future<StartupReport> run();
}

class StartupService implements StartupRunner {
  const StartupService();

  static const Duration _checkTimeout = Duration(seconds: 8);

  @override
  Future<StartupReport> run() async {
    final List<StartupCheck> checks = <StartupCheck>[
      await _runCheck('Asset bundle', _checkAssets),
      await _checkContent(),
      await _runCheck('App-private storage', _checkStorage),
      _checkPlatform(),
    ];

    return StartupReport(checks: checks, platformLabel: platformLabel());
  }

  Future<StartupCheck> _runCheck(
    String name,
    Future<String> Function() body,
  ) async {
    try {
      final String detail = await body().timeout(_checkTimeout);
      return StartupCheck(
        name: name,
        status: StartupCheckStatus.passed,
        detail: detail,
      );
    } on TimeoutException {
      return StartupCheck(
        name: name,
        status: StartupCheckStatus.failed,
        detail:
            'The check did not finish within ${_checkTimeout.inSeconds} '
            'seconds.',
      );
    } catch (error) {
      return StartupCheck(
        name: name,
        status: StartupCheckStatus.failed,
        detail: '${error.runtimeType}: $error',
      );
    }
  }

  Future<StartupCheck> _checkContent() async {
    try {
      final ContentLibrary library = await const ChallengeContentLoader(
        BundledContentSource(),
      ).load().timeout(_checkTimeout);

      if (library.issues.isNotEmpty) {
        final ContentIssue first = library.issues.first;
        return StartupCheck(
          name: 'Challenge content',
          status: StartupCheckStatus.warning,
          detail:
              '${library.issues.length} pack(s) skipped. '
              '${first.summary}: ${first.message}',
        );
      }

      if (library.isEmpty) {
        return const StartupCheck(
          name: 'Challenge content',
          status: StartupCheckStatus.warning,
          detail: 'No challenge packs are installed yet.',
        );
      }

      return StartupCheck(
        name: 'Challenge content',
        status: StartupCheckStatus.passed,
        detail:
            '${library.installedLevelCount} level pack(s) and '
            '${library.boxCount} tiles validated.',
      );
    } on TimeoutException {
      return StartupCheck(
        name: 'Challenge content',
        status: StartupCheckStatus.warning,
        detail:
            'Content validation did not finish within '
            '${_checkTimeout.inSeconds} seconds.',
      );
    } catch (error) {
      return StartupCheck(
        name: 'Challenge content',
        status: StartupCheckStatus.warning,
        detail: '${error.runtimeType}: $error',
      );
    }
  }

  Future<String> _checkAssets() async {
    final AssetManifest manifest = await AssetManifest.loadFromAssetBundle(
      rootBundle,
    );
    final List<String> assets = manifest.listAssets();

    if (assets.isEmpty) {
      throw StateError('The asset bundle is empty.');
    }

    final int bundledLevels = List<int>.generate(6, (int index) => index + 1)
        .where(
          (int level) => assets.any(
            (String asset) =>
                asset.startsWith('assets/challenges/level_$level/'),
          ),
        )
        .length;

    if (bundledLevels < 6) {
      return '${assets.length} assets available. '
          '$bundledLevels of 6 level folders are declared.';
    }
    return '${assets.length} assets available, including all six level '
        'folders.';
  }

  Future<String> _checkStorage() => probeStorage();

  StartupCheck _checkPlatform() {
    return StartupCheck(
      name: 'Platform',
      status: StartupCheckStatus.passed,
      detail: platformLabel(),
    );
  }
}
