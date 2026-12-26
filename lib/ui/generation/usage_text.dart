/// "0,034 $". Three decimals: a step often costs only a few cents.
/// The space never breaks: the sign stays on the line of the amount.
String costText(double? dollars) => dollars == null
    ? 'coût inconnu'
    : '${dollars.toStringAsFixed(3).replaceFirst('.', ',')}\u00A0\$';

/// "45 s" or "2 min 05 s".
String durationText(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds % 60;
  return minutes == 0
      ? '$seconds s'
      : '$minutes min ${seconds.toString().padLeft(2, '0')} s';
}
