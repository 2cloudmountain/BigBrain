import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/generation_repository.dart';
import '../../domain/models/generation.dart';

/// ViewModel of the list of courses being written.
class UnfinishedGenerationsViewModel extends ChangeNotifier {
  UnfinishedGenerationsViewModel(GenerationRepository repository) {
    _subscription = repository.watchUnfinished().listen(
      (generations) {
        _generations = generations;
        notifyListeners();
      },
      onError: (Object error) =>
          debugPrint('UnfinishedGenerationsViewModel: $error'),
    );
  }

  late final StreamSubscription<List<Generation>> _subscription;
  List<Generation> _generations = const [];

  /// In progress or stopped by an error, oldest first.
  List<Generation> get generations => _generations;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
