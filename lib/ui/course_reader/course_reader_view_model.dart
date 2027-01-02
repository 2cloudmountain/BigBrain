import 'package:flutter/foundation.dart';

import '../../data/repositories/browsing_memory_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../domain/models/course.dart';
import '../core/markdown/markdown_blocks.dart';

/// ViewModel of the course reader: loads one course and holds the loading
/// and error states.
class CourseReaderViewModel extends ChangeNotifier {
  /// Starts loading the course right away. It arrives a moment later.
  CourseReaderViewModel(this.courseId, this._courseRepository, this._memory) {
    // No await: a constructor cannot be async.
    _loadCourse();
  }

  /// Id of the course shown.
  final int courseId;
  final CourseRepository _courseRepository;
  final BrowsingMemoryRepository _memory;

  Course? _course;
  List<String> _blocks = const [];
  bool _isLoading = true;
  Object? _error;
  bool _isDisposed = false;

  /// The course, or null while it has not arrived yet (or if loading failed).
  Course? get course => _course;

  /// The text of the course cut into blocks, so that the screen only draws
  /// the ones near the visible part. Empty while the course has not arrived.
  List<String> get blocks => _blocks;

  /// True until the course has arrived or loading has failed.
  bool get isLoading => _isLoading;

  /// True if reading the course failed (for example, it was deleted).
  bool get hasError => _error != null;

  /// Reads the course once (a Future, not a Stream: a course does not change
  /// while it is being read).
  Future<void> _loadCourse() async {
    try {
      final course = await _courseRepository.getCourse(courseId);
      if (_isDisposed) return;
      // Cut once here, not at each drawing of the screen.
      _blocks = splitMarkdownBlocks(course.content);
      _course = course;
      _memory.setLastCourse(course.id);
    } catch (error) {
      if (_isDisposed) return;
      debugPrint('CourseReaderViewModel: $error');
      _error = error;
    }
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    // A Future cannot be cancelled: _loadCourse checks this flag instead.
    _isDisposed = true;
    super.dispose();
  }
}
