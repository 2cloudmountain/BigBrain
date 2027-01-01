import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/models/card.dart' as model;
import '../../domain/models/card_phase.dart';
import '../../domain/models/review_grade.dart';
import '../../domain/scheduling/leech.dart';
import '../../domain/scheduling/review_day.dart';
import '../../domain/scheduling/review_queue.dart';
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
});

/// ViewModel of a spaced repetition review session.
///
/// Loads the due cards (due before the end of the review day) and the new ones
/// up to the daily limit of the settings, keeps them in a [ReviewQueue], and
/// saves each answer through [CardRepository.saveReview]. If the session stays
/// open until another review day, the queue is filled again for that day.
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
  }) : _queueDay = ReviewDay.of(clock()) {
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

  final ReviewQueue _queue = ReviewQueue();

  /// Review day whose cards are in the queue.
  ReviewDay _queueDay;

  /// True if the queue was changed by "Annuler" or an edit. See [_fillQueue].
  bool _isQueueChanged = false;
  final Set<int> _reviewedCardIds = <int>{};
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

  /// True while an answer is being written to the database, or while the cards
  /// of a new day are being read.
  bool get isSaving => _isSaving;

  /// Error message from the last failed save (for a SnackBar), or null.
  String? get saveError => _saveError;

  /// Card currently on screen, or null when there is nothing left to show.
  model.Card? get currentCard => _queue.current;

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
  /// cards in their learning steps).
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

  /// Computes after how long [grade] would bring the current card back, without
  /// saving anything: minutes for a learning step, else whole days.
  ///
  /// Used to display previews like "Bien" / "6 j" on the answer buttons before
  /// the user chooses.
  Duration previewDelay(ReviewGrade grade) {
    final card = currentCard;
    if (card == null) {
      throw StateError('No current card to preview.');
    }
    final now = clock();
    final next = _scheduler.schedule(
      card.reviewState,
      grade,
      now,
      cardId: card.id,
    );
    return next.phase.hasSteps
        ? next.dueAt.difference(now)
        : Duration(days: next.intervalDays);
  }

  /// Records the user's [grade] for the current card and advances the queue.
  ///
  /// Only runs in [ReviewSessionState.answer] and ignores concurrent calls
  /// while [isSaving] is true (prevents double taps).
  ///
  /// If the card has learning steps left, it is put back in the queue with its
  /// updated state so it is asked again later in the same session. Its step is
  /// saved too: if the session is closed, the next one continues from there.
  ///
  /// If saving fails, the card stays on screen in [ReviewSessionState.answer]
  /// and [saveError] is set so the UI can show a SnackBar.
  ///
  /// Returns the card if the user must be told that it is always forgotten
  /// (see isLeechAlert), else null.
  Future<model.Card?> answer(ReviewGrade grade) async {
    if (_state != ReviewSessionState.answer || _isSaving) return null;

    final card = _queue.current!;
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    final now = clock();
    final newState = _scheduler.schedule(
      card.reviewState,
      grade,
      now,
      cardId: card.id,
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
      if (_isDisposed) return null;
      _isSaving = false;
      _saveError = "Impossible d'enregistrer la réponse.";
      notifyListeners();
      return null;
    }

    if (_isDisposed) return null;

    // Set.add returns true if the card was not in the set yet.
    final isFirstAnswer = _reviewedCardIds.add(card.id);
    _lastAnswer = (
      card: card,
      grade: grade,
      reviewId: reviewId,
      isFirstAnswer: isFirstAnswer,
    );
    _totalAnswers++;
    _gradeCounts[grade] = _gradeCounts[grade]! + 1;

    final hasLapsed = isLapse(card.reviewState.phase, grade);
    final answered = card.copyWith(
      reviewState: newState,
      lapses: hasLapsed ? card.lapses + 1 : card.lapses,
    );

    await _fillQueueIfDayChanged();
    if (_isDisposed) return null;

    _queue.remove(card.id);
    // A step that ends after the review day is for the next one.
    if (newState.phase.hasSteps &&
        newState.dueAt.isBefore(ReviewDay.of(clock()).end)) {
      _queue.addAnswered(answered, now);
    }
    _queue.showNext(clock());

    _isSaving = false;
    _state = _queue.current == null
        ? ReviewSessionState.finished
        : ReviewSessionState.question;
    notifyListeners();
    return hasLapsed && isLeechAlert(answered.lapses) ? answered : null;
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
    _gradeCounts[last.grade] = _gradeCounts[last.grade]! - 1;
    _totalAnswers--;
    _lastAnswer = null;

    await _fillQueueIfDayChanged();
    if (_isDisposed) return null;

    // Also removes the card from its new place in the queue, if it has one.
    _queue.showAgain(last.card);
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

    _isQueueChanged = true;
    _queue.updateCards(update);
    final last = _lastAnswer;
    if (last != null) {
      _lastAnswer = (
        card: update(last.card),
        grade: last.grade,
        reviewId: last.reviewId,
        isFirstAnswer: last.isFirstAnswer,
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
        _queue.current == null) {
      return (card: null, error: null);
    }

    final card = _queue.current!;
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
    await _fillQueueIfDayChanged();
    if (_isDisposed) return (card: card, error: null);

    _queue.remove(card.id);
    _isSaving = false;
    _state = _nextStateAfterRemoval();
    notifyListeners();
    return (card: card, error: null);
  }

  /// Suspends a card given back by [answer]. It is usually no longer on screen:
  /// the current card then stays there, on the same side.
  ///
  /// Returns how to cancel it, or a French error message. Both are null if it
  /// was ignored because of a save already running. Also works after [dispose]:
  /// the message can outlive the screen.
  Future<({Future<String?> Function()? undo, String? error})>
  suspendAnsweredCard(int cardId) async {
    if (!_isDisposed) {
      if (_isSaving) return (undo: null, error: null);
      _isSaving = true;
      notifyListeners();
    }

    try {
      await _cardRepository.setSuspended(cardId, true);
    } catch (error) {
      debugPrint('ReviewSessionViewModel.suspendAnsweredCard: $error');
      if (!_isDisposed) {
        _isSaving = false;
        notifyListeners();
      }
      return (undo: null, error: 'Impossible de suspendre la fiche.');
    }

    // Null if the card had already left the session: it must not come back.
    final queued = _queue.find(cardId);
    if (!_isDisposed) await _fillQueueIfDayChanged();
    if (!_isDisposed) {
      final isCurrent = _queue.current?.id == cardId;
      _forgetLastAnswerOf(cardId);
      _queue.remove(cardId);
      _isSaving = false;
      if (isCurrent) _state = _nextStateAfterRemoval();
      notifyListeners();
    }
    return (undo: () => _undoSuspend(cardId, queued), error: null);
  }

  /// Reactivates a card suspended during this session and puts it back at the
  /// end of the queue with its current review state.
  ///
  /// Safe to call while another save is in flight or after [dispose] (for
  /// instance when the user taps "Annuler" after closing the review screen).
  Future<String?> undoSuspend(model.Card card) => _undoSuspend(card.id, card);

  /// [queued]: the card to put back in the queue, or null if it had already
  /// left the session. It then comes back only if a new day has made it due.
  Future<String?> _undoSuspend(int cardId, model.Card? queued) async {
    try {
      await _cardRepository.setSuspended(cardId, false);
    } catch (error) {
      debugPrint('ReviewSessionViewModel.undoSuspend: $error');
      return 'Impossible de réactiver la fiche.';
    }

    if (_isDisposed) return null;

    if (queued != null) {
      _requeueCard(queued.copyWith(suspended: false));
      return null;
    }
    try {
      final card = await _cardRepository.getCard(cardId);
      if (!_isDisposed && card.reviewState.dueAt.isBefore(_queueDay.end)) {
        _requeueCard(card);
      }
    } catch (error) {
      // The card is active again: it will be in the next session.
      debugPrint('ReviewSessionViewModel.undoSuspend: $error');
    }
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
        _queue.current == null) {
      return (deleted: null, card: null, error: null);
    }

    final card = _queue.current!;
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
    await _fillQueueIfDayChanged();
    if (_isDisposed) return (deleted: deleted, card: card, error: null);

    _queue.remove(card.id);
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

  /// To call after [cardId] was suspended or deleted: its last answer can no
  /// longer be cancelled.
  void _forgetLastAnswerOf(int cardId) {
    if (_lastAnswer?.card.id == cardId) _lastAnswer = null;
  }

  ReviewSessionState _nextStateAfterRemoval() {
    _queue.showNext(clock());
    if (_queue.current != null) return ReviewSessionState.question;
    return _totalAnswers > 0
        ? ReviewSessionState.finished
        : ReviewSessionState.empty;
  }

  void _requeueCard(model.Card card) {
    _isQueueChanged = true;
    _queue.add(card);
    if (_queue.current == null) {
      _queue.showNext(clock());
      if (_queue.current != null) _state = ReviewSessionState.question;
    }
    notifyListeners();
  }

  Future<void> _load() async {
    try {
      await _fillQueue();
    } catch (error) {
      debugPrint('ReviewSessionViewModel._load: $error');
      _state = ReviewSessionState.error;
    }
    if (!_isDisposed) notifyListeners();
  }

  /// To call when the app comes back: the day may have changed meanwhile.
  ///
  /// The card on screen stays there, on the same side. Ignored during a save:
  /// a successful one checks the day itself.
  Future<void> refreshIfDayChanged() async {
    if (_state == ReviewSessionState.loading ||
        _isSaving ||
        ReviewDay.of(clock()) == _queueDay) {
      return;
    }
    _isSaving = true;
    notifyListeners();

    await _fillQueueIfDayChanged();
    if (_isDisposed) return;

    _isSaving = false;
    notifyListeners();
  }

  /// Like Anki, a new review day brings its due cards and its new ones.
  ///
  /// If they cannot be read, the session goes on with the cards it has, and the
  /// next call tries again.
  Future<void> _fillQueueIfDayChanged() async {
    if (ReviewDay.of(clock()) == _queueDay) return;
    try {
      await _fillQueue();
    } catch (error) {
      debugPrint('ReviewSessionViewModel._fillQueueIfDayChanged: $error');
    }
  }

  /// Fills the queue with the cards of today. Nothing changes before they are
  /// all read. The card on screen stays there if it is still to be reviewed.
  Future<void> _fillQueue() async {
    ReviewDay today;
    List<model.Card> dueCards;
    List<model.Card> newCards;
    model.Card? onScreen;
    bool isLimitReached;
    do {
      _isQueueChanged = false;
      today = ReviewDay.of(clock());

      onScreen = await _readCardOnScreen(today);
      dueCards = await _cardRepository.getDueCards(
        subjectId: subjectId,
        courseIds: courseIds,
        before: today.end,
      );
      final newCardsPerDay = await _settings.getNewCardsPerDay();
      final introducedToday = await _cardRepository
          .countNewCardsReviewedBetween(today.start, today.end);
      final remainingNew = math.max(0, newCardsPerDay - introducedToday);
      newCards = remainingNew > 0
          ? await _cardRepository.getNewCards(
              subjectId: subjectId,
              courseIds: courseIds,
              limit: remainingNew,
            )
          : const <model.Card>[];
      isLimitReached =
          dueCards.isEmpty &&
          remainingNew == 0 &&
          (await _cardRepository.getNewCards(
            subjectId: subjectId,
            courseIds: courseIds,
            limit: 1,
          )).isNotEmpty;

      if (onScreen?.reviewState.phase == CardPhase.newCard) {
        // It is one of the new cards of today.
        newCards = newCards
            .where((card) => card.id != onScreen!.id)
            .take(math.max(0, remainingNew - 1))
            .toList();
      }
      if (_isDisposed) return;
      // What was just read may already be out of date.
    } while (_isQueueChanged || ReviewDay.of(clock()) != today);

    _queue.fill(due: dueCards, fresh: newCards, now: clock());
    _queueDay = today;
    _isNewCardLimitReached = isLimitReached;
    if (onScreen != null) {
      _queue.showAgain(onScreen);
    } else {
      _state = _nextStateAfterRemoval();
    }
  }

  /// The card on screen as it is now in the database, or null if there is none
  /// or if it is no longer to be reviewed [today].
  Future<model.Card?> _readCardOnScreen(ReviewDay today) async {
    final id = _queue.current?.id;
    if (id == null) return null;
    final model.Card card;
    try {
      card = await _cardRepository.getCard(id);
    } on StateError {
      return null; // Deleted.
    }
    final isToReview =
        !card.suspended &&
        (card.reviewState.phase == CardPhase.newCard ||
            card.reviewState.dueAt.isBefore(today.end));
    return isToReview ? card : null;
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
