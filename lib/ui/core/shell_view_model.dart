import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/card_repository.dart';
import '../../domain/scheduling/review_day.dart';

/// ViewModel of the bottom-bar shell: watches how many cards are ready to
/// review today so the Fiches tab can display a live badge.
class ShellViewModel extends ChangeNotifier {
  ShellViewModel(
    this._cardRepository, {
    this.clock = DateTime.now,
    this.newCardsPerDay = defaultNewCardsPerDay,
  }) {
    _subscribe(ReviewDay.of(clock()));
  }

  final CardRepository _cardRepository;

  /// Clock used to compute today's local day bounds (overridden in tests).
  final DateTime Function() clock;

  /// Daily cap on newly introduced cards.
  final int newCardsPerDay;

  StreamSubscription<int>? _subscription;
  late ReviewDay _currentDay;
  int _reviewCount = 0;
  bool _isDisposed = false;

  /// Number of cards to review today (0 hides the badge).
  int get reviewCount => _reviewCount;

  /// Re-subscribes with fresh day bounds if the local calendar day has changed
  /// (for instance when the user reopens the app after midnight).
  void refreshIfDayChanged() {
    if (_isDisposed) return;
    final today = ReviewDay.of(clock());
    if (today == _currentDay) return;
    _subscribe(today);
  }

  void _subscribe(ReviewDay day) {
    _subscription?.cancel();
    _currentDay = day;
    _subscription = _cardRepository
        .watchReviewCount(
          startOfToday: day.start,
          endOfToday: day.end,
          newCardsPerDay: newCardsPerDay,
        )
        .listen(_onCount, onError: _onError);
  }

  void _onCount(int count) {
    if (_isDisposed) return;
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
    _subscription?.cancel();
    super.dispose();
  }
}
