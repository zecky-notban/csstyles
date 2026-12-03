import 'package:css_mystery_game/core/constants/app_constants.dart';
import 'package:css_mystery_game/features/settings/domain/settings_repository.dart';
import 'package:css_mystery_game/services/teacher_approval_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySettings implements SettingsRepository {
  final Map<String, String> values = <String, String>{};

  @override
  Stream<String?> watch(String key) => Stream<String?>.value(values[key]);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }
}

void main() {
  late _MemorySettings settings;
  late TeacherApprovalService service;

  setUp(() {
    settings = _MemorySettings();
    service = TeacherApprovalService(settings);
  });

  group('PIN handling', () {
    test('hashes deterministically and differently per PIN', () {
      expect(
        TeacherApprovalService.hashPin('123456'),
        TeacherApprovalService.hashPin('123456'),
      );
      expect(
        TeacherApprovalService.hashPin('123456'),
        isNot(TeacherApprovalService.hashPin('123457')),
      );
    });

    test('uses a fixed PIN and stores nothing', () async {
      await service.setPin('123456');

      expect(
        settings.values.containsKey(TeacherApprovalService.pinHashKey),
        isFalse,
      );
      expect(await service.hasPin(), isTrue);
    });

    test('verifies the fixed PIN and rejects a wrong one', () async {
      expect(await service.verifyPin(AppConstants.teacherPin), isTrue);
      expect(await service.verifyPin('000000'), isFalse);
      expect(await service.hasPin(), isTrue);
    });

    test('rejects malformed PINs', () async {
      expect(service.setPin('12345'), throwsArgumentError);
      expect(service.setPin('1234567'), throwsArgumentError);
      expect(service.setPin('12345a'), throwsArgumentError);

      expect(TeacherApprovalService.isValidPinFormat('123456'), isTrue);
      expect(TeacherApprovalService.isValidPinFormat('12345'), isFalse);
      expect(TeacherApprovalService.generatePin().length, 6);
    });

    test('the fixed PIN cannot be cleared', () async {
      await service.clearPin();

      expect(await service.hasPin(), isTrue);
      expect(await service.verifyPin(AppConstants.teacherPin), isTrue);
    });
  });

  group('approval queue', () {
    Future<TeacherApprovalRequest> createRequest({
      String studentId = 'student-1',
      int interruptions = 2,
    }) {
      return service.createRequest(
        studentId: studentId,
        studentName: 'Ada',
        levelNumber: 1,
        boxId: 'box_1',
        boxTitle: 'Color code',
        interruptions: interruptions,
      );
    }

    test('stores a new request as pending', () async {
      final TeacherApprovalRequest request = await createRequest();

      expect(request.isPending, isTrue);
      expect(request.interruptions, 2);

      final List<TeacherApprovalRequest> pending = await service
          .pendingRequests();
      expect(pending.length, 1);
      expect(pending.single.studentName, 'Ada');
      expect(pending.single.boxTitle, 'Color code');
    });

    test('approving moves the request out of the pending list', () async {
      final TeacherApprovalRequest request = await createRequest();

      await service.decide(
        requestId: request.id,
        approved: true,
        teacherName: 'Teacher',
      );

      expect(await service.pendingRequests(), isEmpty);
      final TeacherApprovalRequest decided = (await service.requests()).single;
      expect(decided.status, ApprovalStatus.approved);
      expect(decided.decidedBy, 'Teacher');
      expect(decided.decidedAt, isNotNull);
    });

    test('rejecting is recorded', () async {
      final TeacherApprovalRequest request = await createRequest();

      await service.decide(
        requestId: request.id,
        approved: false,
        teacherName: 'Teacher',
      );

      expect((await service.requests()).single.status, ApprovalStatus.rejected);
    });

    test('deciding an unknown request throws', () async {
      expect(
        service.decide(
          requestId: 'missing',
          approved: true,
          teacherName: 'Teacher',
        ),
        throwsArgumentError,
      );
    });

    test('keeps separate requests for separate students', () async {
      await createRequest(studentId: 'student-1');
      await createRequest(studentId: 'student-2');

      final List<TeacherApprovalRequest> pending = await service
          .pendingRequests();
      expect(pending.length, 2);
    });

    test('a corrupt queue does not throw', () async {
      await settings.write(TeacherApprovalService.requestsKey, 'not json');

      expect(await service.pendingRequests(), isEmpty);
    });
  });
}
