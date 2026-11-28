String _deux(int n) => n.toString().padLeft(2, '0');

/// Date et heure en heure locale, format français.
String formatDateTime(DateTime utc) {
  final d = utc.toLocal();
  return '${_deux(d.day)}/${_deux(d.month)}/${d.year} '
      '${_deux(d.hour)}:${_deux(d.minute)}';
}

String formatDate(DateTime utc) {
  final d = utc.toLocal();
  return '${_deux(d.day)}/${_deux(d.month)}/${d.year}';
}

String formatSize(int octets) {
  if (octets < 1024) {
    return '$octets o';
  }
  return '${(octets / 1024).round()} Ko';
}