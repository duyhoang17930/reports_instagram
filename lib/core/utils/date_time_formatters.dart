String formatIsoDateTime(String? isoString) {
  if (isoString == null || isoString.isEmpty) {
    return 'Never';
  }

  final parsed = DateTime.tryParse(isoString)?.toLocal();
  if (parsed == null) {
    return 'Unknown';
  }

  final month = parsed.month.toString().padLeft(2, '0');
  final day = parsed.day.toString().padLeft(2, '0');
  final year = parsed.year.toString();
  final hour = parsed.hour.toString().padLeft(2, '0');
  final minute = parsed.minute.toString().padLeft(2, '0');

  return '$month/$day/$year $hour:$minute';
}
