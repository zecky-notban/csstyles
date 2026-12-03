import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../data/repositories/drift_progress_repository.dart';
import '../../profiles/domain/student_profile.dart';
import '../../session/application/session_controller.dart';
import '../domain/box_progress.dart';
import '../domain/progress_repository.dart';

final Provider<ProgressRepository> progressRepositoryProvider =
    Provider<ProgressRepository>((Ref ref) {
      return DriftProgressRepository(ref.watch(databaseProvider));
    });

final StreamProvider<List<BoxProgress>> studentProgressProvider =
    StreamProvider<List<BoxProgress>>((Ref ref) {
      final StudentProfile? student = ref.watch(sessionProvider).value;
      if (student == null) {
        return Stream<List<BoxProgress>>.value(const <BoxProgress>[]);
      }
      return ref.watch(progressRepositoryProvider).watchForStudent(student.id);
    });
