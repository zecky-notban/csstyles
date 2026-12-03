const List<String> _monthNames = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatLastPlayed(DateTime? value, {DateTime? now}) {
  if (value == null) {
    return 'Not played yet';
  }

  final DateTime local = value.toLocal();
  final DateTime current = (now ?? DateTime.now()).toLocal();
  final Duration difference = current.difference(local);

  if (difference.isNegative || difference.inMinutes < 1) {
    return 'Active just now';
  }
  if (difference.inMinutes < 60) {
    return 'Active ${difference.inMinutes}m ago';
  }
  if (difference.inHours < 24) {
    return 'Active ${difference.inHours}h ago';
  }
  if (difference.inDays < 7) {
    return 'Active ${difference.inDays}d ago';
  }
  return 'Active ${_monthNames[local.month - 1]} ${local.day}';
}

String formatShortDate(DateTime value) {
  final DateTime local = value.toLocal();
  return '${_monthNames[local.month - 1]} ${local.day}, ${local.year}';
}
