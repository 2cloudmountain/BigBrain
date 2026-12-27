/// Maximum number of new cards introduced per review day, until the
/// user chooses another one in the settings.
const int defaultNewCardsPerDay = 20;

/// Hour at which a new review day starts, like Anki: cards reviewed at 1 in the
/// morning still belong to the evening before.
const int reviewDayStartHour = 4;

/// Start (inclusive) and end (exclusive) of one review day, in UTC. It goes
/// from [reviewDayStartHour] to the same hour of the next day.
///
/// The database stores every timestamp in UTC, while "today" depends on the
/// phone's local time. Both the review session and the Fiches tab badge
/// use [ReviewDay] so they always count the exact same cards.
class ReviewDay {
  const ReviewDay._({
    required this.start,
    required this.end,
    required this.localYear,
    required this.localMonth,
    required this.localDay,
  });

  /// Returns the review day containing [instant], with [start] and [end]
  /// converted to UTC for database queries.
  factory ReviewDay.of(DateTime instant) {
    final local = instant.toLocal();
    // DateTime accepts day 0: it is the last day of the previous month.
    final day = DateTime(
      local.year,
      local.month,
      local.hour < reviewDayStartHour ? local.day - 1 : local.day,
    );
    DateTime startOf(int dayOfMonth) =>
        DateTime(day.year, day.month, dayOfMonth, reviewDayStartHour).toUtc();
    return ReviewDay._(
      start: startOf(day.day),
      end: startOf(day.day + 1),
      localYear: day.year,
      localMonth: day.month,
      localDay: day.day,
    );
  }

  /// Local start of this day, in UTC (inclusive lower bound).
  final DateTime start;

  /// Local start of the next day, in UTC (exclusive upper bound).
  final DateTime end;

  /// Local calendar year of this day.
  final int localYear;

  /// Local calendar month (1..12) of this day.
  final int localMonth;

  /// Local calendar day of month (1..31) of this day.
  final int localDay;

  /// Number of days from this one to [other], negative if [other] is before.
  /// Counted on the calendar: a day can last 23 or 25 hours.
  int daysUntil(ReviewDay other) => DateTime.utc(
    other.localYear,
    other.localMonth,
    other.localDay,
  ).difference(DateTime.utc(localYear, localMonth, localDay)).inDays;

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
