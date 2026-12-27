import 'package:flutter/foundation.dart';

import '../../data/repositories/card_repository.dart';
import '../../domain/models/card.dart' as model;
import '../../domain/models/card_draft.dart';
import '../../domain/models/card_flag.dart';
import '../../domain/models/card_type.dart';

/// ViewModel of the card editor: loads one card, holds what the user types and
/// saves it. The review state and the history of the card never change here.
class CardEditorViewModel extends ChangeNotifier {
  /// Starts loading the card right away. It arrives a moment later.
  CardEditorViewModel(this.cardId, this._cardRepository) {
    _load();
  }

  final int cardId;
  final CardRepository _cardRepository;

  /// The card as it is in the database, or null until it is loaded.
  model.Card? _card;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isDisposed = false;

  String _front = '';
  String _back = '';
  String _context = '';
  CardType _type = CardType.memorize;
  CardFlag _flag = CardFlag.none;
  String? _frontError;
  String? _backError;

  bool get isLoading => _isLoading;

  /// True if the card could not be read (for example, it was deleted).
  bool get hasError => !_isLoading && _card == null;

  bool get isSaving => _isSaving;

  String get front => _front;
  String get back => _back;
  String get context => _context;
  CardType get type => _type;
  CardFlag get flag => _flag;

  /// Message to show under the question, or null.
  String? get frontError => _frontError;

  /// Message to show under the answer, or null.
  String? get backError => _backError;

  /// True if leaving now would lose something.
  bool get hasChanges {
    final card = _card;
    return card != null &&
        (_front != card.front ||
            _back != card.back ||
            _context != card.context ||
            _type != card.type ||
            _flag != card.flag);
  }

  set front(String value) => _edit(() {
    _front = value;
    _frontError = null;
  });

  set back(String value) => _edit(() {
    _back = value;
    _backError = null;
  });

  set context(String value) => _edit(() => _context = value);

  set type(CardType value) => _edit(() => _type = value);

  set flag(CardFlag value) => _edit(() => _flag = value);

  /// Checks and saves the card.
  ///
  /// - Success: returns the edited card.
  /// - Empty question or answer: returns nothing, see [frontError] and
  ///   [backError].
  /// - Database problem: returns the message to show. What was typed is kept.
  Future<({model.Card? card, String? error})> save() async {
    final card = _card;
    if (card == null || _isSaving) return (card: null, error: null);

    if (_front.trim().isEmpty) {
      _frontError = 'La question ne peut pas être vide.';
    }
    if (_back.trim().isEmpty) {
      _backError = 'La réponse ne peut pas être vide.';
    }
    if (_frontError != null || _backError != null) {
      notifyListeners();
      return (card: null, error: null);
    }

    // trimRight only: in Markdown, spaces at the start can have a meaning.
    final content = CardDraft(
      type: _type,
      context: _context.trim(),
      front: _front.trimRight(),
      back: _back.trimRight(),
      flag: _flag,
    );
    _isSaving = true;
    notifyListeners();
    try {
      await _cardRepository.updateCardContent(cardId, content);
    } catch (error) {
      debugPrint('CardEditorViewModel.save: $error');
      if (!_isDisposed) {
        _isSaving = false;
        notifyListeners();
      }
      return (card: null, error: 'Impossible d’enregistrer la fiche.');
    }
    // isSaving stays true: the screen is about to close.
    return (card: card.withContent(content), error: null);
  }

  /// Ignored while saving: the change would be lost without a word.
  void _edit(VoidCallback change) {
    if (_isSaving) return;
    change();
    notifyListeners();
  }

  Future<void> _load() async {
    try {
      final card = await _cardRepository.getCard(cardId);
      if (_isDisposed) return;
      _card = card;
      _front = card.front;
      _back = card.back;
      _context = card.context;
      _type = card.type;
      _flag = card.flag;
    } catch (error) {
      debugPrint('CardEditorViewModel: $error');
      if (_isDisposed) return;
    }
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
