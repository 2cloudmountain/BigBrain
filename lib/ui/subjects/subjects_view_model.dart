import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/subject_repository.dart';
import '../../domain/models/subject.dart';
import '../../domain/models/subject_tree.dart';
import 'subject_actions.dart';

/// ViewModel of the first screen of the Courses tab: the folders at the root.
///
/// It holds what the screen shows (the list, loading, error); what the user can
/// do with a folder is in [SubjectActions]. It knows no widget: the screen
/// listens to it and redraws itself each time notifyListeners is called.
class SubjectsViewModel extends ChangeNotifier with SubjectActions {
  /// Starts listening to the folders right away. The first list arrives a
  /// moment later: until then, isLoading is true.
  SubjectsViewModel(this.subjectRepository) {
    _subscription = subjectRepository.watchTree().listen(
      _onTree,
      onError: _onError,
    );
  }

  @override
  final SubjectRepository subjectRepository;

  /// The link between this ViewModel and the Stream of folders.
  /// Kept so that dispose can cancel it.
  late final StreamSubscription<SubjectTree> _subscription;

  // The state. Private (_): only this class can change it, the screen can
  // only read it through the getters below.
  SubjectTree _tree = SubjectTree(const []);
  bool _isLoading = true;
  Object? _error;

  /// The folders to show, sorted by name.
  List<Subject> get subjects => _tree.childrenOf(null);

  /// The folders of every level: a course in preparation can be in any of them.
  List<Subject> get allSubjects => _tree.inOrder;

  /// True until the first list has arrived.
  bool get isLoading => _isLoading;

  /// True if reading the folders failed.
  bool get hasError => _error != null;

  /// Called by the Stream each time the subjects table changes, with the
  /// whole new tree. Updates the state, then tells the screen to redraw.
  void _onTree(SubjectTree tree) {
    _tree = tree;
    _isLoading = false;
    _error = null;
    notifyListeners();
  }

  /// Called by the Stream if reading the database fails.
  void _onError(Object error) {
    debugPrint('SubjectsViewModel: $error');
    _error = error;
    _isLoading = false;
    notifyListeners();
  }

  /// Called when the screen disappears for good. Cancels the subscription:
  /// otherwise the Stream would keep calling _onTree on a ViewModel that
  /// nobody uses any more (and notifyListeners would fail after dispose).
  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
