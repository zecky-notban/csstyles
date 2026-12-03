import 'package:css_mystery_game/services/startup_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StartupReport', () {
    test('reports a healthy workspace', () {
      const StartupReport report = StartupReport(
        platformLabel: 'test',
        checks: <StartupCheck>[
          StartupCheck(
            name: 'Asset bundle',
            status: StartupCheckStatus.passed,
            detail: 'Assets available.',
          ),
          StartupCheck(
            name: 'App-private storage',
            status: StartupCheckStatus.passed,
            detail: 'Writable.',
          ),
        ],
      );

      expect(report.hasFailures, isFalse);
      expect(report.failedChecks, isEmpty);
      expect(report.passedCount, 2);
    });

    test('separates failures from warnings', () {
      const StartupReport report = StartupReport(
        platformLabel: 'test',
        checks: <StartupCheck>[
          StartupCheck(
            name: 'Asset bundle',
            status: StartupCheckStatus.passed,
            detail: 'Assets available.',
          ),
          StartupCheck(
            name: 'Level content',
            status: StartupCheckStatus.warning,
            detail: 'No boxes yet.',
          ),
          StartupCheck(
            name: 'App-private storage',
            status: StartupCheckStatus.failed,
            detail: 'Not writable.',
          ),
        ],
      );

      expect(report.hasFailures, isTrue);
      expect(report.passedCount, 1);
      expect(report.warningCount, 1);
      expect(report.warnings.single.name, 'Level content');
      expect(report.failedChecks, hasLength(1));
      expect(report.failedChecks.single.name, 'App-private storage');
      expect(report.failedChecks.single.isFailure, isTrue);
    });
  });
}
