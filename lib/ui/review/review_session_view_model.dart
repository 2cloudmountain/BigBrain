import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/models/card.dart' as model;
import '../../domain/models/review_grade.dart';
import '../../domain/scheduling/review_day.dart';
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

/// Everything [ReviewSessionViewModel.undoLastAnswer] needs.
typedef _LastAnswer = ({
  /// The card with its review state from before the answer.
  model.Card card,
  ReviewGrade grade,
  int reviewId,
  bool isFirstAnswer,
  bool isFirstFailure,
});

/// ViewModel of a spaced repetition review session.
///
/// Loads due cards (due before the end of the local calendar day) followed by
/// new cards up to the daily limit of the settings, keeps the queue in
/// memory, and saves each answer through [CardRepository.saveReview].
class ReviewSessionViewModel extends ChangeNotifier {
  /// Starts loading the session queue right away.
  ///
  /// - [subjectId]: when null, reviews cards across all subjects; otherwise
  ///   only that subject's cards.
  /// - [courseIds]: when given, only the cards of these courses.
  /// - [clock]: returns the current instant (defaults to [DateTime.now],
  ///   overridden in tests to control time).
  ReviewSessionViewModel(
    this._cardRepository,
    this._scheduler,
    this._settings, {
    this.subjectId,
    this.courseIds,
    this.clock = DateTime.now,
  }) {
    _load();
  }

  final CardRepository _cardRepository;
  final Scheduler _scheduler;
  final SettingsRepository _settings;

  /// Optional subject filter, or null for all subjects.
  final int? subjectId;

  /// Optional filter on one or several courses, or null for all of them.
  final List<int>? courseIds;

  /// Clock used to compute "today" and timestamps (defaults to [DateTime.now]).
  final DateTime Function() clock;

  final Queue<model.Card> _queue = Queue<model.Card>();
  final Set<int> _reviewedCardIds = <int>{};

  /// Cards graded "again" at least once during this session.
  final Set<int> _failedCardIds = <int>{};
  final Map<ReviewGrade, int> _gradeCounts = {
    for (final grade in ReviewGrade.values) grade: 0,
  };

  ReviewSessionState _state = ReviewSessionState.loading;
  bool _isSaving = false;
  bool _isQuestionShownAgain = false;

  /// What is needed to cancel the last answer, or null if there is nothing to
  /// cancel (no answer yet, already cancelled, or card suspended or deleted).
  _LastAnswer? _lastAnswer;
  String? _saveError;
  int _totalAnswers = 0;
  bool _isNewCardLimitReached = false;
  bool _isDisposed = false;

  /// True if the session is empty only because the daily limit of new cards
  /// is reached: some are left for tomorrow.
  bool get isNewCardLimitReached => _isNewCardLimitReached;

  /// Current lifecycle state of the session.
  ReviewSessionState get state => _state;

  /// True while an answer is being written to the database.
  bool get isSaving => _isSaving;

  /// Error message from the last failed save (for a SnackBar), or null.
  String? get saveError => _saveError;

  /// Card currently on screen, or null when the queue is empty.
  model.Card? get currentCard => _queue.isEmpty ? null : _queue.first;

  /// Side of the current card to show. On the answer step, the user can turn
  /// the card back to read the question again before grading.
  bool get isBackVisible =>
      _state == ReviewSessionState.answer && !_isQuestionShownAgain;

  /// True if the last answer can be cancelled with [undoLastAnswer].
  bool get canUndoLastAnswer => _lastAnswer != null && !_isSaving;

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
  /// Ignored while [isSaving] is true.
  void showAnswer() {
    if (_state != ReviewSessionState.question || _isSaving) return;
    _state = ReviewSessionState.answer;
    _isQuestionShownAgain = false;
    notifyListeners();
  }

  /// Called when the card is tapped: shows the answer, then switches between
  /// the answer and the question. The grade buttons stay available.
  void flipCard() {
    if (_state != ReviewSessionState.answer) return showAnswer();
    if (_isSaving) return;
    _isQuestionShownAgain = !_isQuestionShownAgain;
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
    final newState = _scheduler.schedule(
      card.reviewState,
      grade,
      now,
      alreadyFailed: _failedCardIds.contains(card.id),
    );

    final int reviewId;
    try {
      reviewId = await _cardRepository.saveReview(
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

    // Set.add returns true if the card was not in the set yet.
    final isFirstAnswer = _reviewedCardIds.add(card.id);
    final isFirstFailure =
        grade == ReviewGrade.again && _failedCardIds.add(card.id);
    _lastAnswer = (
      card: card,
      grade: grade,
      reviewId: reviewId,
      isFirstAnswer: isFirstAnswer,
      isFirstFailure: isFirstFailure,
    );
    _totalAnswers++;
    _gradeCounts[grade] = _gradeCounts[grade]! + 1;

    _removeCardFromQueue(card.id);
    if (grade == ReviewGrade.again) {
      _queue.addLast(card.copyWith(reviewState: newState));
    }

    _isSaving = false;
    _state = _queue.isEmpty
        ? ReviewSessionState.finished
        : ReviewSessionState.question;
    notifyListeners();
  }

  /// Cancels the last answer: the card gets back the review state it had
  /// before, and returns on screen with its answer, ready to be graded again.
  ///
  /// Also works from the summary screen. Only the last answer can be
  /// cancelled. Returns null on success, or a French error message.
  Future<String?> undoLastAnswer() async {
    final last = _lastAnswer;
    if (last == null || _isSaving) return null;
    _isSaving = true;
    notifyListeners();

    try {
      await _cardRepository.undoReview(
        reviewId: last.reviewId,
        cardBefore: last.card,
      );
    } catch (error) {
      debugPrint('ReviewSessionViewModel.undoLastAnswer: $error');
      if (!_isDisposed) {
        _isSaving = false;
        notifyListeners();
      }
      return "Impossible d'annuler la note.";
    }
    if (_isDisposed) return null;

    if (last.isFirstAnswer) _reviewedCardIds.remove(last.card.id);
    if (last.isFirstFailure) _failedCardIds.remove(last.card.id);
    _gradeCounts[last.grade] = _gradeCounts[last.grade]! - 1;
    _totalAnswers--;
    _lastAnswer = null;

    // After "again", the card is also at the end of the queue.
    _removeCardFromQueue(last.card.id);
    _queue.addFirst(last.card);
    _isSaving = false;
    _state = ReviewSessionState.answer;
    _isQuestionShownAgain = false;
    notifyListeners();
    return null;
  }

  /// Shows the new content of [edited], a card just saved by the card editor.
  ///
  /// Only the content is replaced, in the queue and in the last answer: the
  /// review states, the order and the current step stay the same.
  void applyEdit(model.Card edited) {
    model.Card update(model.Card card) => card.id != edited.id
        ? card
        : card.copyWith(
            type: edited.type,
            context: edited.context,
            front: edited.front,
            back: edited.back,
            flag: edited.flag,
          );

    final updated = _queue.map(update).toList();
    _queue
      ..clear()
      ..addAll(updated);
    final last = _lastAnswer;
    if (last != null) {
      _lastAnswer = (
        card: update(last.card),
        grade: last.grade,
        reviewId: last.reviewId,
        isFirstAnswer: last.isFirstAnswer,
        isFirstFailure: last.isFirstFailure,
      );
    }
    notifyListeners();
  }

  /// Suspends the current card in the database and removes it from the queue.
  ///
  /// Does not count as an answer. Ignored while [isSaving] is true or when no
  /// card is on screen. Returns the suspended card on success (for Undo), or a
  /// French error message on failure (leaving the card in place).
  Future<({model.Card? card, String? error})> suspendCurrentCard() async {
    if ((_state != ReviewSessionState.question &&
            _state != ReviewSessionState.answer) ||
        _isSaving ||
        _queue.isEmpty) {
      return (card: null, error: null);
    }

    final card = _queue.first;
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    try {
      await _cardRepository.setSuspended(card.id, true);
    } catch (error) {
      debugPrint('ReviewSessionViewModel.suspendCurrentCard: $error');
      if (!_isDisposed) {
        _isSaving = false;
        notifyListeners();
      }
      return (card: null, error: 'Impossible de suspendre la fiche.');
    }

    if (_isDisposed) {
      return (card: card, error: null);
    }

    _forgetLastAnswerOf(card.id);
    _removeCardFromQueue(card.id);
    _isSaving = false;
    _state = _nextStateAfterRemoval();
    notifyListeners();
    return (card: card, error: null);
  }

  /// Reactivates a card suspended during this session and puts it back at the
  /// end of the queue with its current review state.
  ///
  /// Safe to call while another save is in flight or after [dispose] (for
  /// instance when the user taps "Annuler" after closing the review screen).
  Future<String?> undoSuspend(model.Card card) async {
    try {
      await _cardRepository.setSuspended(card.id, false);
    } catch (error) {
      debugPrint('ReviewSessionViewModel.undoSuspend: $error');
      return 'Impossible de réactiver la fiche.';
    }

    if (_isDisposed) return null;

    _requeueCard(card.copyWith(suspended: false));
    return null;
  }

  /// Deletes the current card (and its review history) from the database and
  /// removes it from the queue.
  ///
  /// Does not count as an answer. Ignored while [isSaving] is true or when no
  /// card is on screen. Returns the deleted snapshot and card on success (for
  /// Undo), or a French error message on failure (leaving the card in place).
  Future<({DeletedCard? deleted, model.Card? card, String? error})>
  deleteCurrentCard() async {
    if ((_state != ReviewSessionState.question &&
            _state != ReviewSessionState.answer) ||
        _isSaving ||
        _queue.isEmpty) {
      return (deleted: null, card: null, error: null);
    }

    final card = _queue.first;
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    final DeletedCard deleted;
    try {
      deleted = await _cardRepository.deleteCard(card.id);
    } catch (error) {
      debugPrint('ReviewSessionViewModel.deleteCurrentCard: $error');
      if (!_isDisposed) {
        _isSaving = false;
        notifyListeners();
      }
      return (
        deleted: null,
        card: null,
        error: 'Impossible de supprimer la fiche.',
      );
    }

    if (_isDisposed) {
      return (deleted: deleted, card: card, error: null);
    }

    _forgetLastAnswerOf(card.id);
    _removeCardFromQueue(card.id);
    _isSaving = false;
    _state = _nextStateAfterRemoval();
    notifyListeners();
    return (deleted: deleted, card: card, error: null);
  }

  /// Restores a card deleted during this session (with its review history) and
  /// puts it back at the end of the queue with its current review state.
  ///
  /// Safe to call while another save is in flight or after [dispose].
  Future<String?> undoDelete(DeletedCard deleted, model.Card card) async {
    try {
      await _cardRepository.restoreCard(deleted);
    } catch (error) {
      debugPrint('ReviewSessionViewModel.undoDelete: $error');
      return 'Impossible de restaurer la fiche.';
    }

    if (_isDisposed) return null;

    _requeueCard(card);
    return null;
  }

  /// Removes the specific [cardId] from [_queue] instead of blindly calling
  /// `removeFirst`, so no concurrent queue update can ever drop the wrong card.
  void _removeCardFromQueue(int cardId) {
    if (_queue.isEmpty) return;
    if (_queue.first.id == cardId) {
      _queue.removeFirst();
      return;
    }
    final remaining = _queue.where((c) => c.id != cardId).toList();
    _queue
      ..clear()
      ..addAll(remaining);
  }

  /// To call after [cardId] was suspended or deleted: its last answer can no
  /// longer be cancelled.
  void _forgetLastAnswerOf(int cardId) {
    if (_lastAnswer?.card.id == cardId) _lastAnswer = null;
  }

  ReviewSessionState _nextStateAfterRemoval() {
    if (_queue.isNotEmpty) return ReviewSessionState.question;
    return _totalAnswers > 0
        ? ReviewSessionState.finished
        : ReviewSessionState.empty;
  }

  void _requeueCard(model.Card card) {
    if (!_queue.any((c) => c.id == card.id)) {
      _queue.addLast(card);
    }
    if (_state == ReviewSessionState.finished ||
        _state == ReviewSessionState.empty) {
      _state = ReviewSessionState.question;
    }
    notifyListeners();
  }

  Future<void> _load() async {
    try {
      final today = ReviewDay.of(clock());

      final dueCards = await _cardRepository.getDueCards(
        subjectId: subjectId,
        courseIds: courseIds,
        before: today.end,
      );
      final newCardsPerDay = await _settings.getNewCardsPerDay();
      final introducedToday = await _cardRepository
          .countNewCardsReviewedBetween(today.start, today.end);
      final remainingNew = math.max(0, newCardsPerDay - introducedToday);
      final newCards = remainingNew > 0
          ? await _cardRepository.getNewCards(
              subjectId: subjectId,
              courseIds: courseIds,
              limit: remainingNew,
            )
          : const <model.Card>[];
      final isLimitReached =
          dueCards.isEmpty &&
          remainingNew == 0 &&
          (await _cardRepository.getNewCards(
            subjectId: subjectId,
            courseIds: courseIds,
            limit: 1,
          )).isNotEmpty;

      if (_isDisposed) return;

      _queue
        ..clear()
        ..addAll(dueCards)
        ..addAll(newCards);

      _isNewCardLimitReached = isLimitReached;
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
