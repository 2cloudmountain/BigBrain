import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/scheduling/review_day.dart';

/// ViewModel of the bottom-bar shell: watches how many cards are ready to
/// review today so the Fiches tab can display a live badge.
class ShellViewModel extends ChangeNotifier {
  ShellViewModel(
    this._cardRepository,
    SettingsRepository settings, {
    this.clock = DateTime.now,
  }) {
    _currentDay = ReviewDay.of(clock());
    _limitSubscription = settings.watchNewCardsPerDay().listen((limit) {
      _newCardsPerDay = limit;
      _subscribe();
    }, onError: _onError);
  }

  final CardRepository _cardRepository;

  /// Clock used to compute today's local day bounds (overridden in tests).
  final DateTime Function() clock;

  /// Daily cap on newly introduced cards, null until it has been read.
  int? _newCardsPerDay;

  late final StreamSubscription<int> _limitSubscription;
  StreamSubscription<int>? _subscription;
  late ReviewDay _currentDay;
  int _reviewCount = 0;
  bool _isDisposed = false;

  /// Number of cards to review today (0 hides the badge).
  int get reviewCount => _reviewCount;

  /// Re-subscribes with fresh day bounds if the review day has changed
  /// (for instance when the user reopens the app the next morning).
  void refreshIfDayChanged() {
    if (_isDisposed) return;
    final today = ReviewDay.of(clock());
    if (today == _currentDay) return;
    _currentDay = today;
    _subscribe();
  }

  void _subscribe() {
    final limit = _newCardsPerDay;
    if (_isDisposed || limit == null) return;
    _subscription?.cancel();
    _subscription = _cardRepository
        .watchReviewCount(
          startOfToday: _currentDay.start,
          endOfToday: _currentDay.end,
          newCardsPerDay: limit,
        )
        .listen(_onCount, onError: _onError);
  }

  void _onCount(int count) {
    if (_isDisposed) return;
    // Each answer gives a count: a session may have gone past 4 in the morning.
    // This one is then for the day before.
    if (ReviewDay.of(clock()) != _currentDay) return refreshIfDayChanged();
    final safeCount = count < 0 ? 0 : count;
    if (_reviewCount == safeCount) return;
    _reviewCount = safeCount;
    notifyListeners();
  }

  void _onError(Object error) {
    debugPrint('ShellViewModel: $error');
    if (_isDisposed) return;
    // Hide the badge on database errors rather than crashing the shell.
    if (_reviewCount == 0) return;
    _reviewCount = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _limitSubscription.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}
