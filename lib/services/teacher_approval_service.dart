import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../core/constants/app_constants.dart';
import '../features/settings/domain/settings_repository.dart';
import 'lifecycle_service.dart';

enum ApprovalStatus { pending, approved, rejected }

class TeacherApprovalRequest {
  const TeacherApprovalRequest({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.levelNumber,
    required this.boxId,
    required this.boxTitle,
    required this.interruptions,
    required this.createdAt,
    required this.status,
    this.decidedAt,
    this.decidedBy,
  });

  final String id;
  final String studentId;
  final String studentName;
  final int levelNumber;
  final String boxId;
  final String boxTitle;

  final int interruptions;

  final DateTime createdAt;
  final ApprovalStatus status;
  final DateTime? decidedAt;
  final String? decidedBy;

  bool get isPending => status == ApprovalStatus.pending;

  TeacherApprovalRequest copyWith({
    ApprovalStatus? status,
    DateTime? decidedAt,
    String? decidedBy,
  }) {
    return TeacherApprovalRequest(
      id: id,
      studentId: studentId,
      studentName: studentName,
      levelNumber: levelNumber,
      boxId: boxId,
      boxTitle: boxTitle,
      interruptions: interruptions,
      createdAt: createdAt,
      status: status ?? this.status,
      decidedAt: decidedAt ?? this.decidedAt,
      decidedBy: decidedBy ?? this.decidedBy,
    );
  }

  factory TeacherApprovalRequest.fromJson(Map<String, dynamic> json) {
    return TeacherApprovalRequest(
      id: json['id'] as String? ?? '',
      studentId: json['studentId'] as String? ?? '',
      studentName: json['studentName'] as String? ?? 'Student',
      levelNumber: json['levelNumber'] as int? ?? 1,
      boxId: json['boxId'] as String? ?? '',
      boxTitle: json['boxTitle'] as String? ?? '',
      interruptions: json['interruptions'] as int? ?? 0,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      status: switch (json['status'] as String?) {
        'approved' => ApprovalStatus.approved,
        'rejected' => ApprovalStatus.rejected,
        _ => ApprovalStatus.pending,
      },
      decidedAt: DateTime.tryParse(json['decidedAt'] as String? ?? ''),
      decidedBy: json['decidedBy'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'studentId': studentId,
      'studentName': studentName,
      'levelNumber': levelNumber,
      'boxId': boxId,
      'boxTitle': boxTitle,
      'interruptions': interruptions,
      'createdAt': createdAt.toIso8601String(),
      'status': status.name,
      'decidedAt': decidedAt?.toIso8601String(),
      'decidedBy': decidedBy,
    };
  }
}

class TeacherApprovalService {
  TeacherApprovalService(this._settings);

  final SettingsRepository _settings;

  static const String pinHashKey = 'teacher_pin_hash';
  static const String requestsKey = 'teacher_approval_requests';

  static const String _salt = 'css_mystery_teacher_salt_v1';

  static const int _maxStoredRequests = 50;

  static String hashPin(String pin) {
    final List<int> digest = sha256.convert(utf8.encode('$pin$_salt')).bytes;
    return base64.encode(digest);
  }

  static bool verifyHash(String pin, String storedHash) =>
      hashPin(pin) == storedHash;

  static bool isValidPinFormat(String pin) => RegExp(r'^\d{6}$').hasMatch(pin);

  static String generatePin([Random? random]) {
    final Random source = random ?? Random.secure();
    return List<String>.generate(
      6,
      (int index) => source.nextInt(10).toString(),
    ).join();
  }

  Future<bool> hasPin() async => true;

  Future<void> setPin(String pin) async {
    if (!isValidPinFormat(pin)) {
      throw ArgumentError.value(pin, 'pin', 'must be exactly six digits');
    }
  }

  Future<bool> verifyPin(String pin) async {
    final String value = pin.trim();
    // TEMPORARY: the cheat PIN is accepted like the teacher PIN. Remove it
    // together with AppConstants.cheatPin.
    return value == AppConstants.teacherPin || value == AppConstants.cheatPin;
  }

  Future<void> clearPin() async {}

  Future<List<TeacherApprovalRequest>> requests() async {
    final String? raw = await _settings.read(requestsKey);
    if (raw == null || raw.isEmpty) {
      return const <TeacherApprovalRequest>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const <TeacherApprovalRequest>[];
      }
      final List<TeacherApprovalRequest> list = decoded
          .whereType<Map<String, dynamic>>()
          .map(TeacherApprovalRequest.fromJson)
          .toList();
      list.sort(
        (TeacherApprovalRequest a, TeacherApprovalRequest b) =>
            b.createdAt.compareTo(a.createdAt),
      );
      return list;
    } catch (_) {
      return const <TeacherApprovalRequest>[];
    }
  }

  Future<List<TeacherApprovalRequest>> pendingRequests() async {
    final List<TeacherApprovalRequest> all = await requests();
    return all
        .where((TeacherApprovalRequest request) => request.isPending)
        .toList(growable: false);
  }

  Future<TeacherApprovalRequest> createRequest({
    required String studentId,
    required String studentName,
    required int levelNumber,
    required String boxId,
    required String boxTitle,
    int interruptions = 0,
  }) async {
    final TeacherApprovalRequest request = TeacherApprovalRequest(
      id: 'req_${DateTime.now().microsecondsSinceEpoch}',
      studentId: studentId,
      studentName: studentName,
      levelNumber: levelNumber,
      boxId: boxId,
      boxTitle: boxTitle,
      interruptions: interruptions,
      createdAt: DateTime.now(),
      status: ApprovalStatus.pending,
    );

    final List<TeacherApprovalRequest> all = <TeacherApprovalRequest>[
      request,
      ...await requests(),
    ];
    await _write(all.take(_maxStoredRequests).toList(growable: false));

    ExamLifecycle.recordApprovalRequested(
      attemptId: request.id,
      studentId: studentId,
      challengeId: boxId,
      boxId: boxId,
    );

    return request;
  }

  Future<void> forgetStudent(String studentId) async {
    final List<TeacherApprovalRequest> all = await requests();
    final List<TeacherApprovalRequest> kept = all
        .where(
          (TeacherApprovalRequest request) => request.studentId != studentId,
        )
        .toList(growable: false);
    if (kept.length == all.length) {
      return;
    }
    await _write(kept);
  }

  Future<void> decide({
    required String requestId,
    required bool approved,
    required String teacherName,
  }) async {
    final List<TeacherApprovalRequest> all = await requests();
    final int index = all.indexWhere(
      (TeacherApprovalRequest request) => request.id == requestId,
    );
    if (index < 0) {
      throw ArgumentError.value(requestId, 'requestId', 'unknown request');
    }

    final TeacherApprovalRequest decided = all[index].copyWith(
      status: approved ? ApprovalStatus.approved : ApprovalStatus.rejected,
      decidedAt: DateTime.now(),
      decidedBy: teacherName,
    );

    final List<TeacherApprovalRequest> updated = <TeacherApprovalRequest>[
      ...all,
    ]..[index] = decided;
    await _write(updated);

    if (approved) {
      ExamLifecycle.recordApprovalGranted(
        attemptId: decided.id,
        studentId: decided.studentId,
        challengeId: decided.boxId,
        boxId: decided.boxId,
      );
    } else {
      ExamLifecycle.recordApprovalRejected(
        attemptId: decided.id,
        studentId: decided.studentId,
        challengeId: decided.boxId,
        boxId: decided.boxId,
      );
    }
  }

  Future<void> _write(List<TeacherApprovalRequest> requests) {
    return _settings.write(
      requestsKey,
      jsonEncode(
        requests
            .map((TeacherApprovalRequest request) => request.toJson())
            .toList(),
      ),
    );
  }
}
