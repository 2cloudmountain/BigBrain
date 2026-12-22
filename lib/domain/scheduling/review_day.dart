/// Default maximum number of new cards introduced per local calendar day.
/// Will become a user setting in a later step.
const int defaultNewCardsPerDay = 20;

/// Start (inclusive) and end (exclusive) of one local calendar day, in UTC.
///
/// The database stores every timestamp in UTC, while "today" depends on the
/// phone's local midnight. Both the review session and the Fiches tab badge
/// use [ReviewDay] so they always count the exact same cards.
class ReviewDay {
  const ReviewDay._({
    required this.start,
    required this.end,
    required this.localYear,
    required this.localMonth,
    required this.localDay,
  });

  /// Returns the local calendar day containing [instant], with [start] and
  /// [end] converted to UTC for database queries.
  factory ReviewDay.of(DateTime instant) {
    final local = instant.toLocal();
    return ReviewDay._(
      start: DateTime(local.year, local.month, local.day).toUtc(),
      end: DateTime(local.year, local.month, local.day + 1).toUtc(),
      localYear: local.year,
      localMonth: local.month,
      localDay: local.day,
    );
  }

  /// Local midnight starting this day, in UTC (inclusive lower bound).
  final DateTime start;

  /// Local midnight starting the next day, in UTC (exclusive upper bound).
  final DateTime end;

  /// Local calendar year of this day.
  final int localYear;

  /// Local calendar month (1..12) of this day.
  final int localMonth;

  /// Local calendar day of month (1..31) of this day.
  final int localDay;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReviewDay &&
          start == other.start &&
          end == other.end &&
          localYear == other.localYear &&
          localMonth == other.localMonth &&
          localDay == other.localDay;

  @override
  int get hashCode => Object.hash(start, end, localYear, localMonth, localDay);

  @override
  String toString() =>
      'ReviewDay($localYear-$localMonth-$localDay, start: $start, end: $end)';
}
