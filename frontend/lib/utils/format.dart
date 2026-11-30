String relativeTime(DateTime time, [DateTime? now]) {
  final diff = (now ?? DateTime.now()).difference(time);
  if (diff.inSeconds < 45) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  return '${time.day}.${time.month}.${time.year % 100}';
}

String greeting(DateTime now) {
  final hour = now.hour;
  final part = hour >= 5 && hour < 11
      ? 'Morgen'
      : hour >= 11 && hour < 18
      ? 'Tag'
      : hour >= 18 && hour < 23
      ? 'Abend'
      : 'Nacht';
  return part == 'Nacht' ? 'Gute Nacht' : 'Guten $part';
}

int? parseCents(String text) {
  final cleaned = text.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (cleaned.isEmpty) return 0;
  final value = double.tryParse(cleaned);
  if (value == null || value < 0) return null;
  return (value * 100).round();
}

String centsToText(int cents) =>
    cents % 100 == 0 ? '${cents ~/ 100}' : (cents / 100).toStringAsFixed(2);
