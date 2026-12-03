import 'package:flutter/foundation.dart';

@immutable
class StudentProfile {
  const StudentProfile({
    required this.id,
    required this.displayName,
    required this.createdAt,
    this.lastActiveAt,
  });

  final String id;
  final String displayName;
  final DateTime createdAt;
  final DateTime? lastActiveAt;

  String get initial {
    final String trimmed = displayName.trim();
    if (trimmed.isEmpty) {
      return '?';
    }
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  String get firstName {
    final String trimmed = displayName.trim();
    if (trimmed.isEmpty) {
      return displayName;
    }
    return trimmed.split(' ').first;
  }

  StudentProfile copyWith({String? displayName, DateTime? lastActiveAt}) {
    return StudentProfile(
      id: id,
      displayName: displayName ?? this.displayName,
      createdAt: createdAt,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StudentProfile &&
        other.id == id &&
        other.displayName == displayName &&
        other.createdAt == createdAt &&
        other.lastActiveAt == lastActiveAt;
  }

  @override
  int get hashCode => Object.hash(id, displayName, createdAt, lastActiveAt);

  @override
  String toString() => 'StudentProfile($id, $displayName)';
}
