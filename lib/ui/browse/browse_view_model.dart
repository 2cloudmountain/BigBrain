import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/card.dart' as model;

/// ViewModel of the Browse screen: shows the cards of one subject or one
/// course, in order or shuffled.
///
/// Read-only by design: this ViewModel only ever calls read methods of the
/// repositories (watchCardsOfSubject, watchCardsOfCourse, getSubject,
/// getCourse). Browse mode never changes a card's review state.
class BrowseViewModel extends ChangeNotifier {
  /// Browses all cards of [subjectId], ordered by course title then card id.
  BrowseViewModel.subject(
    int subjectId,
    CardRepository cardRepository,
    SubjectRepository subjectRepository, {
    Random? random,
  }) : _random = random ?? Random() {
    _subscription = cardRepository
        .watchCardsOfSubject(subjectId)
        .listen(_onCards, onError: _onError);
    _loadTitle(
      () async => (await subjectRepository.getSubject(subjectId)).name,
    );
  }

  /// Browses all cards of [courseId], in the order they were added.
  BrowseViewModel.course(
    int courseId,
    CardRepository cardRepository,
    CourseRepository courseRepository, {
    Random? random,
  }) : _random = random ?? Random() {
    _subscription = cardRepository
        .watchCardsOfCourse(courseId)
        .listen(_onCards, onError: _onError);
    _loadTitle(() async => (await courseRepository.getCourse(courseId)).title);
  }

  /// Random generator used for shuffling. Can be given a fixed seed in tests.
  final Random _random;

  late final StreamSubscription<List<model.Card>> _subscription;

  List<model.Card> _orderedCards = const [];
  List<model.Card> _shuffledCards = const [];
  bool _isShuffled = false;
  bool _isLoading = true;
  Object? _error;
  String? _title;
  bool _isDisposed = false;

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

  /// Switches between the original order and a random permutation.
  void toggleShuffle() {
    _isShuffled = !_isShuffled;
    if (_isShuffled) {
      _shuffledCards = _shuffledCopy(_orderedCards);
    }
    notifyListeners();
  }

  void _onCards(List<model.Card> cards) {
    _orderedCards = cards;
    if (_isShuffled) {
      _shuffledCards = _shuffledCopy(cards);
    }
    _isLoading = false;
    _error = null;
    notifyListeners();
  }

  void _onError(Object error) {
    debugPrint('BrowseViewModel: $error');
    _error = error;
    _isLoading = false;
    notifyListeners();
  }

  /// Reads the subject name or course title once (a Future, not a Stream).
  Future<void> _loadTitle(Future<String> Function() fetchTitle) async {
    final String loaded;
    try {
      loaded = await fetchTitle();
    } catch (error) {
      // Subject or course not found (or database error): keep fallback title.
      debugPrint('BrowseViewModel: $error');
      return;
    }
    // A Future cannot be cancelled: ignore the answer if already disposed.
    if (_isDisposed) return;
    _title = loaded;
    notifyListeners();
  }

  List<model.Card> _shuffledCopy(List<model.Card> source) {
    final copy = List<model.Card>.of(source);
    copy.shuffle(_random);
    return copy;
  }

  @override
  void dispose() {
    _subscription.cancel();
    _isDisposed = true;
    super.dispose();
  }
}
