import 'dart:math';

String generateLocalId(String prefix) {
  final Random random = Random.secure();
  final String suffix = List<String>.generate(
    4,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  final String time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  return '${prefix}_${time}_$suffix';
}

String normalizeDisplayName(String raw) {
  return raw.trim().replaceAll(RegExp(r'\s+'), ' ');
}
