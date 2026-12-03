import 'student_profile.dart';

abstract interface class StudentRepository {
  Stream<List<StudentProfile>> watchAll();

  /// Reads every stored profile once.
  Future<List<StudentProfile>> readAll();

  Future<StudentProfile?> findById(String id);

  Future<StudentProfile> create({required String displayName});

  Future<StudentProfile> rename({
    required String id,
    required String displayName,
  });

  Future<void> delete(String id);

  Future<StudentProfile> markActive(String id);
}
