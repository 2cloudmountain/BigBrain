import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/ai_repository.dart';
import '../../data/repositories/generation_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/generation/ai_cost.dart';
import '../../domain/models/ai_exception.dart';
import '../../domain/models/ai_expense.dart';
import '../../domain/models/ai_provider.dart';
import '../../domain/scheduling/review_day.dart';
import '../core/ai_error_message.dart';

/// ViewModel of the settings screen: the Claude key, the AI used, the money
/// spent and the number of new cards per day.
///
/// It never holds the key itself, only its last characters.
class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel(
    this._repository,
    this._settings,
    GenerationRepository generations, {
    this._now = DateTime.now,
  }) {
    _expensesSubscription = generations.watchExpenses().listen(
      (expenses) {
        _expenses = expenses;
        _hasExpensesError = false;
        _notify();
      },
      onError: (Object error) {
        _log('watchExpenses', error);
        _hasExpensesError = true;
        _notify();
      },
    );
    _load();
  }

  final AiRepository _repository;
  final SettingsRepository _settings;
  final DateTime Function() _now;

  late final StreamSubscription<List<AiExpense>> _expensesSubscription;
  List<AiExpense>? _expenses;
  bool _hasExpensesError = false;
  int _newCardsPerDay = defaultNewCardsPerDay;

  bool _isLoading = true;
  bool _isTesting = false;
  bool _isDisposed = false;
  String? _keyEnding;
  String? _error;
  ({bool isValid, String message})? _testResult;
  AiProvider _provider = AiProvider.claude;

  /// True until the saved settings have been read.
  bool get isLoading => _isLoading;

  /// True while the test call is running.
  bool get isTesting => _isTesting;

  bool get hasKey => _keyEnding != null;

  /// Last 4 characters of the saved key, to recognize it.
  String? get keyEnding => _keyEnding;

  /// Message to show if the settings could not be read.
  String? get error => _error;

  /// Result of the last test, null if the current key was not tested.
  ({bool isValid, String message})? get testResult => _testResult;

  /// True if the screen shows the choice of the AI (debug mode).
  bool get canChooseProvider => _repository.canChooseProvider;

  /// See AiChoice.trial.
  bool get isTrial => _repository.isTrial;

  bool get usesRealAi => _provider != AiProvider.fake;

  /// Maximum number of new cards per day.
  int get newCardsPerDay => _newCardsPerDay;

  /// Money spent this month and in total, null until it has been read.
  /// Computed at each call: the month can change while the app is open.
  ({Spending month, Spending total})? get spending {
    final expenses = _expenses;
    return expenses == null ? null : spendingOf(expenses, _now());
  }

  /// True if the money spent could not be read.
  bool get hasExpensesError => _hasExpensesError;

  Future<void> _load() async {
    try {
      _newCardsPerDay = await _settings.getNewCardsPerDay();
      _keyEnding = await _repository.getClaudeKeyEnding();
      _provider = await _repository.getProvider();
    } catch (error) {
      _log('load', error);
      _error = 'Impossible de lire les réglages.';
    }
    _isLoading = false;
    _notify();
  }

  /// Saves the key. Returns null if it worked, otherwise the message to show.
  Future<String?> saveKey(String key) async {
    try {
      await _repository.saveClaudeKey(key);
      _keyEnding = await _repository.getClaudeKeyEnding();
    } on MalformedKeyException {
      return 'Ce n’est pas une clé Claude : elle commence par « sk-ant- » et '
          'ne contient pas d’espace. Copiez-la en entier.';
    } catch (error) {
      _log('saveKey', error);
      return 'Impossible d’enregistrer la clé.';
    }
    _testResult = null;
    _error = null;
    _notify();
    return null;
  }

  /// Deletes the key. Returns null if it worked, otherwise the message.
  Future<String?> deleteKey() async {
    try {
      await _repository.deleteClaudeKey();
    } catch (error) {
      _log('deleteKey', error);
      return 'Impossible de supprimer la clé.';
    }
    _keyEnding = null;
    _testResult = null;
    _notify();
    return null;
  }

  /// Checks the key with a tiny real call. The result is in [testResult].
  Future<void> testKey() async {
    if (_isTesting) return;
    _isTesting = true;
    _testResult = null;
    _notify();
    try {
      await _repository.testClaudeKey();
      _testResult = (isValid: true, message: 'Clé valide');
    } on AiException catch (error) {
      // Its detail never contains the key.
      debugPrint('SettingsViewModel.testKey: $error');
      _testResult = (isValid: false, message: aiErrorMessage(error));
    } catch (error) {
      _log('testKey', error);
      _testResult = (isValid: false, message: 'Impossible de tester la clé.');
    }
    _isTesting = false;
    _notify();
  }

  /// Chooses between the real AI and the examples. Returns null if it worked,
  /// otherwise the message to show.
  Future<String?> setUsesRealAi(bool value) async {
    final provider = value ? AiProvider.claude : AiProvider.fake;
    try {
      await _repository.setProvider(provider);
    } catch (error) {
      _log('setUsesRealAi', error);
      return 'Impossible d’enregistrer ce choix.';
    }
    _provider = provider;
    _notify();
    return null;
  }

  /// Returns null if it worked, otherwise the message to show.
  Future<String?> setNewCardsPerDay(int value) async {
    try {
      await _settings.setNewCardsPerDay(value);
    } catch (error) {
      _log('setNewCardsPerDay', error);
      return 'Impossible d’enregistrer ce nombre.';
    }
    _newCardsPerDay = value;
    _notify();
    return null;
  }

  /// Writes only the type of the error: its text could quote the key.
  void _log(String method, Object error) =>
      debugPrint('SettingsViewModel.$method: ${error.runtimeType}');

  /// A call can end after the screen was closed: nobody to tell any more.
  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _expensesSubscription.cancel();
    super.dispose();
  }
}
