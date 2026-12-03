import 'dart:async';

enum LifecycleEventType {
  applicationPaused,
  applicationResumed,
  applicationInactive,
  applicationComplete,
  challengeEntered,
  challengeExited,
  interruptionDetected,
  teacherApprovalRequested,
  teacherApprovalGranted,
  teacherApprovalRejected,
}

class LifecycleEvent {
  final LifecycleEventType type;

  final DateTime timestamp;

  final Map<String, dynamic>? details;

  final String? attemptId;

  final String? challengeId;

  LifecycleEvent({
    required this.type,
    required this.timestamp,
    this.details,
    this.attemptId,
    this.challengeId,
  });

  factory LifecycleEvent.fromMap({
    required LifecycleEventType type,
    DateTime? timestamp,
    Map<String, dynamic>? details,
    String? attemptId,
    String? challengeId,
  }) {
    return LifecycleEvent(
      type: type,
      timestamp: timestamp ?? DateTime.now(),
      details: details,
      attemptId: attemptId,
      challengeId: challengeId,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type.toString().split('.').last,
      'timestamp': timestamp.toIso8601String(),
      'details': details,
      'attemptId': attemptId,
      'challengeId': challengeId,
    };
  }
}

class ExamLifecycleService {
  String? _activeAttemptId;

  String? _activeChallengeId;

  bool _examModeActive = false;

  String? get activeAttemptId => _activeAttemptId;

  String? get activeChallengeId => _activeChallengeId;

  final StreamController<LifecycleEvent> _eventController =
      StreamController<LifecycleEvent>.broadcast();

  Stream<LifecycleEvent> get lifecycleEvents => _eventController.stream;

  bool get examModeActive => _examModeActive;

  void setExamMode(bool active) {
    _examModeActive = active;
    _eventController.add(
      LifecycleEvent(
        type: active
            ? LifecycleEventType.challengeEntered
            : LifecycleEventType.challengeExited,
        timestamp: DateTime.now(),
      ),
    );
  }

  void recordChallengeEntered({
    required String attemptId,
    required String challengeId,
    required String boxId,
  }) {
    _activeAttemptId = attemptId;
    _activeChallengeId = challengeId;
    _eventController.add(
      LifecycleEvent(
        type: LifecycleEventType.challengeEntered,
        timestamp: DateTime.now(),
        attemptId: attemptId,
        challengeId: challengeId,
        details: {'boxId': boxId},
      ),
    );
  }

  void recordChallengeExited({
    required String attemptId,
    required String challengeId,
    required String boxId,
    required bool wasInterrupted,
  }) {
    _activeAttemptId = attemptId;
    _activeChallengeId = challengeId;
    _eventController.add(
      LifecycleEvent(
        type: LifecycleEventType.challengeExited,
        timestamp: DateTime.now(),
        attemptId: attemptId,
        challengeId: challengeId,
        details: {'boxId': boxId, 'wasInterrupted': wasInterrupted},
      ),
    );
  }

  void recordInterruption({
    required String attemptId,
    required String challengeId,
    required String boxId,
    required DateTime timestamp,
  }) {
    _activeAttemptId = attemptId;
    _activeChallengeId = challengeId;
    _eventController.add(
      LifecycleEvent(
        type: LifecycleEventType.interruptionDetected,
        timestamp: timestamp,
        attemptId: attemptId,
        challengeId: challengeId,
        details: {'boxId': boxId, 'timestamp': timestamp.toIso8601String()},
      ),
    );
  }

  void recordApprovalRequested({
    required String attemptId,
    required String studentId,
    required String challengeId,
    required String boxId,
  }) {
    _eventController.add(
      LifecycleEvent(
        type: LifecycleEventType.teacherApprovalRequested,
        timestamp: DateTime.now(),
        attemptId: attemptId,
        challengeId: challengeId,
        details: {'boxId': boxId},
      ),
    );
  }

  void recordApprovalGranted({
    required String attemptId,
    required String studentId,
    required String challengeId,
    required String boxId,
  }) {
    _eventController.add(
      LifecycleEvent(
        type: LifecycleEventType.teacherApprovalGranted,
        timestamp: DateTime.now(),
        attemptId: attemptId,
        challengeId: challengeId,
        details: {'boxId': boxId},
      ),
    );
  }

  void recordApprovalRejected({
    required String attemptId,
    required String studentId,
    required String challengeId,
    required String boxId,
  }) {
    _eventController.add(
      LifecycleEvent(
        type: LifecycleEventType.teacherApprovalRejected,
        timestamp: DateTime.now(),
        attemptId: attemptId,
        challengeId: challengeId,
        details: {'boxId': boxId},
      ),
    );
  }

  void dispose() {
    _eventController.close();
  }
}

class ExamLifecycle {
  static final ExamLifecycleService _instance = ExamLifecycleService();

  static bool get examModeActive => _instance.examModeActive;

  static void setExamMode(bool active) {
    _instance.setExamMode(active);
  }

  static void recordChallengeEntered({
    required String attemptId,
    required String challengeId,
    required String boxId,
  }) {
    _instance.recordChallengeEntered(
      attemptId: attemptId,
      challengeId: challengeId,
      boxId: boxId,
    );
  }

  static void recordChallengeExited({
    required String attemptId,
    required String challengeId,
    required String boxId,
    required bool wasInterrupted,
  }) {
    _instance.recordChallengeExited(
      attemptId: attemptId,
      challengeId: challengeId,
      boxId: boxId,
      wasInterrupted: wasInterrupted,
    );
  }

  static void recordInterruption({
    required String attemptId,
    required String challengeId,
    required String boxId,
    required DateTime timestamp,
  }) {
    _instance.recordInterruption(
      attemptId: attemptId,
      challengeId: challengeId,
      boxId: boxId,
      timestamp: timestamp,
    );
  }

  static void recordApprovalRequested({
    required String attemptId,
    required String studentId,
    required String challengeId,
    required String boxId,
  }) {
    _instance.recordApprovalRequested(
      attemptId: attemptId,
      studentId: studentId,
      challengeId: challengeId,
      boxId: boxId,
    );
  }

  static void recordApprovalGranted({
    required String attemptId,
    required String studentId,
    required String challengeId,
    required String boxId,
  }) {
    _instance.recordApprovalGranted(
      attemptId: attemptId,
      studentId: studentId,
      challengeId: challengeId,
      boxId: boxId,
    );
  }

  static void recordApprovalRejected({
    required String attemptId,
    required String studentId,
    required String challengeId,
    required String boxId,
  }) {
    _instance.recordApprovalRejected(
      attemptId: attemptId,
      studentId: studentId,
      challengeId: challengeId,
      boxId: boxId,
    );
  }

  static void dispose() {
    _instance.dispose();
  }
}
