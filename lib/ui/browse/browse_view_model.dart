import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/card.dart' as model;

/// ViewModel of the Browse screen: shows the cards of one subject or one
/// course, in order or shuffled, and lets the user suspend, reactivate,
/// delete or restore cards.
///
/// Browsing itself never changes a card's review state.
class BrowseViewModel extends ChangeNotifier {
  /// Browses all cards of [subjectId], ordered by course title then card id.
  BrowseViewModel.subject(
    int subjectId,
    this._cardRepository,
    SubjectRepository subjectRepository, {
    Random? random,
  }) : _random = random ?? Random() {
    _subscription = _cardRepository
        .watchCardsOfSubject(subjectId)
        .listen(_onCards, onError: _onError);
    // A Stream: the subject can be renamed in the Cours tab while this screen
    // stays open in the Fiches tab.
    _listenToTitle(
      subjectRepository.watchSubject(subjectId).map((subject) => subject?.name),
    );
  }

  /// Browses all cards of [courseId], in the order they were added.
  BrowseViewModel.course(
    int courseId,
    this._cardRepository,
    CourseRepository courseRepository, {
    Random? random,
  }) : _random = random ?? Random() {
    _subscription = _cardRepository
        .watchCardsOfCourse(courseId)
        .listen(_onCards, onError: _onError);
    // A Stream, as for a subject: the course can be renamed meanwhile.
    _listenToTitle(courseRepository.watchCourseTitle(courseId));
  }

  final CardRepository _cardRepository;

  /// Random generator used for shuffling. Can be given a fixed seed in tests.
  final Random _random;

  late final StreamSubscription<List<model.Card>> _subscription;
  late final StreamSubscription<String?> _titleSubscription;

  List<model.Card> _orderedCards = const [];
  List<model.Card> _shuffledCards = const [];
  bool _isShuffled = false;
  bool _isLoading = true;
  Object? _error;
  String? _title;
  bool _isMissing = false;

  /// The cards currently shown (in database order or shuffled).
  List<model.Card> get cards => _isShuffled ? _shuffledCards : _orderedCards;

  /// True when the cards are shown in a random order.
  bool get isShuffled => _isShuffled;

  /// True until the first list of cards has arrived.
  bool get isLoading => _isLoading;

  /// True if reading the cards failed.
  bool get hasError => _error != null;

  /// The subject name or course title, or null while it has not arrived yet.
  String? get title => _title;

  /// True if the subject or the course does not exist (any more).
  bool get isMissing => _isMissing;

  /// Switches between the original order and a random permutation.
  void toggleShuffle() {
    _isShuffled = !_isShuffled;
    if (_isShuffled) {
      _shuffledCards = _shuffledCopy(_orderedCards);
    }
    notifyListeners();
  }

  /// Suspends or reactivates [card] without changing its review state.
  /// Returns null on success, or a French error message to show in a SnackBar.
  Future<String?> setSuspended(model.Card card, bool suspended) async {
    try {
      await _cardRepository.setSuspended(card.id, suspended);
      return null;
    } catch (error) {
      debugPrint('BrowseViewModel.setSuspended: $error');
      return suspended
          ? 'Impossible de suspendre la fiche.'
          : 'Impossible de réactiver la fiche.';
    }
  }

  /// Deletes [card] and returns a snapshot so the deletion can be undone.
  /// On failure, returns a null snapshot and a French error message.
  Future<({DeletedCard? deleted, String? error})> deleteCard(
    model.Card card,
  ) async {
    try {
      final deleted = await _cardRepository.deleteCard(card.id);
      return (deleted: deleted, error: null);
    } catch (error) {
      debugPrint('BrowseViewModel.deleteCard: $error');
      return (deleted: null, error: 'Impossible de supprimer la fiche.');
    }
  }

  /// Restores a card previously deleted with [deleteCard] (including its
  /// review history). Safe to call even after [dispose], because an Undo
  /// SnackBar can outlive the screen.
  Future<String?> restoreCard(DeletedCard deleted) async {
    try {
      await _cardRepository.restoreCard(deleted);
      return null;
    } catch (error) {
      debugPrint('BrowseViewModel.restoreCard: $error');
      return 'Impossible de restaurer la fiche.';
    }
  }

  void _onCards(List<model.Card> cards) {
    _orderedCards = cards;
    if (_isShuffled) {
      // Keep the existing shuffled order so suspending or editing a card
      // never makes the user's current page jump; only toggleShuffle reshuffles.
      _shuffledCards = _mergeShuffledOrder(_shuffledCards, cards);
    }
    _isLoading = false;
    _error = null;
    notifyListeners();
  }

  /// Reconciles [existing] shuffled cards with [latest] from the database:
  /// updated cards stay in place, deleted ones are dropped, and cards not seen
  /// before (for example newly added or restored) are appended at the end.
  static List<model.Card> _mergeShuffledOrder(
    List<model.Card> existing,
    List<model.Card> latest,
  ) {
    final latestById = {for (final card in latest) card.id: card};
    final keptIds = <int>{};
    final merged = <model.Card>[];

    for (final card in existing) {
      final updated = latestById[card.id];
      if (updated != null) {
        merged.add(updated);
        keptIds.add(card.id);
      }
    }
    for (final card in latest) {
      if (!keptIds.contains(card.id)) {
        merged.add(card);
      }
    }
    return merged;
  }

  void _onError(Object error) {
    debugPrint('BrowseViewModel: $error');
    _error = error;
    _isLoading = false;
    notifyListeners();
  }

  /// Follows the subject name or course title, null if it does not exist (any
  /// more). If it cannot be read, the screen shows its default title.
  void _listenToTitle(Stream<String?> titles) {
    _titleSubscription = titles.listen((title) {
      _title = title;
      _isMissing = title == null;
      notifyListeners();
    }, onError: (Object error) => debugPrint('BrowseViewModel: $error'));
  }

  List<model.Card> _shuffledCopy(List<model.Card> source) {
    final copy = List<model.Card>.of(source);
    copy.shuffle(_random);
    return copy;
  }

  @override
  void dispose() {
    _subscription.cancel();
    _titleSubscription.cancel();
    super.dispose();
  }
}
