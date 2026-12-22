import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../data/repositories/card_repository.dart';
import '../../domain/models/card.dart' as model;
import '../../domain/models/review_grade.dart';
import '../../domain/scheduling/scheduler.dart';

/// Current step of a review session.
enum ReviewSessionState {
  /// Loading due and new cards from the database.
  loading,

  /// Loading the session failed.
  error,

  /// Nothing to review right now.
  empty,

  /// Showing the front (question) of the current card.
  question,

  /// Showing the back (answer) of the current card and the 4 grade buttons.
  answer,

  /// Every card in the queue has been answered (summary screen).
  finished,
}

/// ViewModel of a spaced repetition review session.
///
/// Loads due cards (due before the end of the local calendar day) followed by
/// new cards up to the daily limit ([newCardsPerDay]), keeps the queue in
/// memory, and saves each answer through [CardRepository.saveReview].
class ReviewSessionViewModel extends ChangeNotifier {
  /// Starts loading the session queue right away.
  ///
  /// - [subjectId]: when null, reviews cards across all subjects; otherwise
  ///   only that subject's cards.
  /// - [clock]: returns the current instant (defaults to [DateTime.now],
  ///   overridden in tests to control time).
  /// - [newCardsPerDay]: maximum number of new cards introduced per local day
  ///   (fixed at 20 for now; will become a user setting in a later step).
  ReviewSessionViewModel(
    this._cardRepository,
    this._scheduler, {
    this.subjectId,
    this.clock = DateTime.now,
    this.newCardsPerDay = 20,
  }) {
    _load();
  }

  final CardRepository _cardRepository;
  final Scheduler _scheduler;

  /// Optional subject filter, or null for all subjects.
  final int? subjectId;

  /// Clock used to compute "today" and timestamps (defaults to [DateTime.now]).
  final DateTime Function() clock;

  /// Daily cap on newly introduced cards (will become a setting later).
  final int newCardsPerDay;

  final Queue<model.Card> _queue = Queue<model.Card>();
  final Set<int> _reviewedCardIds = <int>{};
  final Map<ReviewGrade, int> _gradeCounts = {
    for (final grade in ReviewGrade.values) grade: 0,
  };

  ReviewSessionState _state = ReviewSessionState.loading;
  bool _isSaving = false;
  String? _saveError;
  int _totalAnswers = 0;
  bool _isDisposed = false;

  /// Current lifecycle state of the session.
  ReviewSessionState get state => _state;

  /// True while an answer is being written to the database.
  bool get isSaving => _isSaving;

  /// Error message from the last failed save (for a SnackBar), or null.
  String? get saveError => _saveError;

  /// Card currently on screen, or null when the queue is empty.
  model.Card? get currentCard => _queue.isEmpty ? null : _queue.first;

  /// Number of cards left in the queue, including the current card.
  int get remaining => _queue.length;

  /// Number of distinct cards answered at least once during this session.
  int get distinctCardsReviewed => _reviewedCardIds.length;

  /// Total number of answers given during this session (counting repeats of
  /// cards marked "again").
  int get totalAnswers => _totalAnswers;

  /// Read-only count of answers per [ReviewGrade].
  Map<ReviewGrade, int> get gradeCounts => Map.unmodifiable(_gradeCounts);

  /// Clears the last save error after the UI has shown it.
  void clearSaveError() {
    if (_saveError == null) return;
    _saveError = null;
    notifyListeners();
  }

  /// Flips the current card from question to answer.
  void showAnswer() {
    if (_state != ReviewSessionState.question) return;
    _state = ReviewSessionState.answer;
    notifyListeners();
  }

  /// Computes the next interval (in days) that [grade] would give to the
  /// current card right now, without saving anything.
  ///
  /// Used to display previews like "Bien" / "6 j" on the answer buttons before
  /// the user chooses.
  int previewIntervalDays(ReviewGrade grade) {
    final card = currentCard;
    if (card == null) {
      throw StateError('No current card to preview.');
    }
    return _scheduler.schedule(card.reviewState, grade, clock()).intervalDays;
  }

  /// Records the user's [grade] for the current card and advances the queue.
  ///
  /// Only runs in [ReviewSessionState.answer] and ignores concurrent calls
  /// while [isSaving] is true (prevents double taps).
  ///
  /// If [grade] is [ReviewGrade.again], the card is put back at the end of the
  /// queue with its updated [ReviewState] so it is asked again later in the
  /// same session.
  ///
  /// If saving fails, the card stays on screen in [ReviewSessionState.answer]
  /// and [saveError] is set so the UI can show a SnackBar.
  Future<void> answer(ReviewGrade grade) async {
    if (_state != ReviewSessionState.answer || _isSaving) return;

    final card = _queue.first;
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    final now = clock();
    final newState = _scheduler.schedule(card.reviewState, grade, now);

    try {
      await _cardRepository.saveReview(
        card: card,
        newState: newState,
        grade: grade,
        reviewedAt: now,
      );
    } catch (error) {
      debugPrint('ReviewSessionViewModel.answer: $error');
      if (_isDisposed) return;
      _isSaving = false;
      _saveError = "Impossible d'enregistrer la réponse.";
      notifyListeners();
      return;
    }

    if (_isDisposed) return;

    _reviewedCardIds.add(card.id);
    _totalAnswers++;
    _gradeCounts[grade] = (_gradeCounts[grade] ?? 0) + 1;

    _queue.removeFirst();
    if (grade == ReviewGrade.again) {
      _queue.addLast(card.copyWith(reviewState: newState));
    }

    _isSaving = false;
    _state = _queue.isEmpty
        ? ReviewSessionState.finished
        : ReviewSessionState.question;
    notifyListeners();
  }

  Future<void> _load() async {
    try {
      // "Today" is the phone's local calendar day, converted to UTC for the
      // database queries (all dates in SQLite are stored in UTC).
      final localNow = clock().toLocal();
      final startOfToday = DateTime(
        localNow.year,
        localNow.month,
        localNow.day,
      ).toUtc();
      final endOfToday = DateTime(
        localNow.year,
        localNow.month,
        localNow.day + 1,
      ).toUtc();

      final dueCards = await _cardRepository.getDueCards(
        subjectId: subjectId,
        before: endOfToday,
      );
      final introducedToday = await _cardRepository.countNewCardsReviewedSince(
        startOfToday,
      );
      final remainingNew = math.max(0, newCardsPerDay - introducedToday);
      final newCards = remainingNew > 0
          ? await _cardRepository.getNewCards(
              subjectId: subjectId,
              limit: remainingNew,
            )
          : const <model.Card>[];

      if (_isDisposed) return;

      _queue
        ..clear()
        ..addAll(dueCards)
        ..addAll(newCards);

      _state = _queue.isEmpty
          ? ReviewSessionState.empty
          : ReviewSessionState.question;
    } catch (error) {
      debugPrint('ReviewSessionViewModel._load: $error');
      if (_isDisposed) return;
      _state = ReviewSessionState.error;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
