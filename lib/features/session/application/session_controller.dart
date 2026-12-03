import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../profiles/domain/student_profile.dart';

final AsyncNotifierProvider<SessionController, StudentProfile?>
sessionProvider = AsyncNotifierProvider<SessionController, StudentProfile?>(
  SessionController.new,
);

class SessionController extends AsyncNotifier<StudentProfile?> {
  @override
  Future<StudentProfile?> build() async {
    final String? activeId = await ref
        .watch(appPreferencesProvider)
        .readActiveStudentId();

    if (activeId == null) {
      return null;
    }

    final StudentProfile? profile = await ref
        .watch(studentRepositoryProvider)
        .findById(activeId);

    if (profile == null) {
      await ref.read(appPreferencesProvider).writeActiveStudentId(null);
      return null;
    }

    return profile;
  }

  Future<StudentProfile> select(StudentProfile profile) async {
    final StudentProfile updated = await ref
        .read(studentRepositoryProvider)
        .markActive(profile.id);

    await ref.read(appPreferencesProvider).writeActiveStudentId(updated.id);
    state = AsyncData<StudentProfile?>(updated);
    return updated;
  }

  Future<void> signOut() async {
    await ref.read(appPreferencesProvider).writeActiveStudentId(null);
    state = const AsyncData<StudentProfile?>(null);
  }

  Future<void> refreshActiveProfile() async {
    final StudentProfile? current = state.value;
    if (current == null) {
      return;
    }
    final StudentProfile? updated = await ref
        .read(studentRepositoryProvider)
        .findById(current.id);
    state = AsyncData<StudentProfile?>(updated);
  }
}
