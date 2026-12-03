import 'package:css_mystery_game/services/startup_service.dart';

class FakeStartupRunner implements StartupRunner {
  FakeStartupRunner(this.report);

  StartupReport report;
  int runs = 0;

  @override
  Future<StartupReport> run() async {
    runs += 1;
    return report;
  }
}

const StartupReport healthyStartupReport = StartupReport(
  platformLabel: 'test platform',
  checks: <StartupCheck>[
    StartupCheck(
      name: 'Asset bundle',
      status: StartupCheckStatus.passed,
      detail: 'All assets available.',
    ),
    StartupCheck(
      name: 'App-private storage',
      status: StartupCheckStatus.passed,
      detail: 'Storage is writable.',
    ),
    StartupCheck(
      name: 'Platform',
      status: StartupCheckStatus.passed,
      detail: 'test platform',
    ),
  ],
);

const StartupReport failedStartupReport = StartupReport(
  platformLabel: 'test platform',
  checks: <StartupCheck>[
    StartupCheck(
      name: 'App-private storage',
      status: StartupCheckStatus.failed,
      detail: 'Storage is not writable.',
    ),
  ],
);
