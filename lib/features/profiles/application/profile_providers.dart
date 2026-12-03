import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../domain/student_profile.dart';

final StreamProvider<List<StudentProfile>> studentsProvider =
    StreamProvider<List<StudentProfile>>((Ref ref) {
      return ref.watch(studentRepositoryProvider).watchAll();
    });
