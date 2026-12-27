/// Short text of a delay for the grade buttons: "10 min", "6 j", "1,5 mois" or
/// "2 ans". Rounded, as in Anki: the exact date is in the database.
String formatDelay(Duration delay) {
  const daysPerYear = 365;
  const daysPerMonth = daysPerYear / 12;
  if (delay < const Duration(hours: 1)) {
    return '${(delay.inSeconds / 60).round()} min';
  }
  if (delay < const Duration(days: 1)) return '${delay.inHours} h';
  final days = delay.inDays;
  if (days < daysPerMonth) return '$days j';
  if (days < daysPerYear) return '${_oneDecimal(days / daysPerMonth)} mois';
  final years = _oneDecimal(days / daysPerYear);
  // In French, the plural starts at 2: "1,5 an".
  return days / daysPerYear < 1.95 ? '$years an' : '$years ans';
}

/// "1,5", or "2" instead of "2,0".
String _oneDecimal(double value) {
  final text = value.toStringAsFixed(1);
  return text.endsWith('.0')
      ? text.substring(0, text.length - 2)
      : text.replaceFirst('.', ',');
}
