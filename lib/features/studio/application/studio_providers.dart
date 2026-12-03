import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../profiles/domain/student_profile.dart';
import '../../session/application/session_controller.dart';
import '../domain/studio_draft.dart';

String _studioKey(String studentId) => 'studio_$studentId';

final AsyncNotifierProvider<StudioDraftController, StudioDraft>
studioDraftProvider = AsyncNotifierProvider<StudioDraftController, StudioDraft>(
  StudioDraftController.new,
);

/// Loads and saves the student's studio page per profile.
class StudioDraftController extends AsyncNotifier<StudioDraft> {
  @override
  Future<StudioDraft> build() async {
    final StudentProfile? student = ref.watch(sessionProvider).value;
    if (student == null) {
      return StudioDraft.sample;
    }
    final String? raw = await ref
        .watch(settingsRepositoryProvider)
        .read(_studioKey(student.id));
    return StudioDraft.decode(raw);
  }

  Future<void> save(StudioDraft draft) async {
    final StudentProfile? student = ref.read(sessionProvider).value;
    if (student == null) {
      return;
    }
    await ref
        .read(settingsRepositoryProvider)
        .write(_studioKey(student.id), jsonEncode(draft.toJson()));
    state = AsyncData<StudioDraft>(draft);
  }

  Future<void> reset() => save(StudioDraft.sample);
}
