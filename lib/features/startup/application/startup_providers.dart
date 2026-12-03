import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/startup_service.dart';

final Provider<StartupRunner> startupRunnerProvider = Provider<StartupRunner>(
  (Ref ref) => const StartupService(),
);

final FutureProvider<StartupReport> startupReportProvider =
    FutureProvider<StartupReport>((Ref ref) {
      return ref.watch(startupRunnerProvider).run();
    });
