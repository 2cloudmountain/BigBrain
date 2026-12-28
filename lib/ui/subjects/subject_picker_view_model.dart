import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/subject_repository.dart';
import '../../domain/models/subject.dart';
import '../../domain/models/subject_tree.dart';
import 'subject_actions.dart';

/// ViewModel of the screen where the user chooses a folder in the tree.
class SubjectPickerViewModel extends ChangeNotifier with SubjectActions {
  SubjectPickerViewModel(
    this.subjectRepository, {
    this.initialId,
    this.movedId,
    this.allowsRoot = false,
    this.mustChange = false,
  }) : _selectedId = initialId {
    _subscription = subjectRepository.watchTree().listen(
      (tree) {
        _tree = tree;
        _hasError = false;
        notifyListeners();
      },
      onError: (Object error) {
        debugPrint('SubjectPickerViewModel: $error');
        _hasError = true;
        notifyListeners();
      },
    );
  }

  @override
  final SubjectRepository subjectRepository;

  /// The folder selected at first. With [allowsRoot], null is the root.
  final int? initialId;

  /// The folder being moved, if any: it is not proposed, and neither are the
  /// folders it contains.
  final int? movedId;

  /// True if the root of the tree can be chosen, like a folder.
  final bool allowsRoot;

  /// True to move something: choosing the place where it already is would do
  /// nothing.
  final bool mustChange;

  late final StreamSubscription<SubjectTree> _subscription;
  SubjectTree? _tree;
  bool _hasError = false;
  int? _selectedId;
  bool _isDisposed = false;

  bool get isLoading => !_hasError && _tree == null;
  bool get hasError => _hasError;

  /// The folders to propose, in the order of the tree, with how many folders
  /// contain each of them.
  List<({Subject subject, int depth})> get choices {
    final tree = _tree;
    if (tree == null) return const [];
    final movedId = this.movedId;
    return [
      for (final subject in tree.inOrder)
        if (movedId == null || !tree.isInside(subject.id, movedId))
          (subject: subject, depth: tree.pathTo(subject.id).length - 1),
    ];
  }

  /// The selected folder. Null for the root, or if nothing is selected.
  int? get selectedId => _selectedId;

  bool get canConfirm {
    final id = _selectedId;
    if (mustChange && id == initialId) return false;
    if (id == null) return allowsRoot && _tree != null;
    return choices.any((choice) => choice.subject.id == id);
  }

  void select(int? id) {
    _selectedId = id;
    notifyListeners();
  }

  /// Creates a folder inside the selected one, and selects it.
  Future<String?> addInSelection(String name) async {
    final (:id, :error) = await createSubject(name, parentId: _selectedId);
    if (id != null && !_isDisposed) select(id);
    return error;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription.cancel();
    super.dispose();
  }
}
