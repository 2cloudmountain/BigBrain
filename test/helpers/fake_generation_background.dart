import 'dart:async';

import 'package:big_brain/data/services/background/generation_background.dart';
import 'package:big_brain/domain/models/generation.dart';

/// Writes down what the phone would show.
class FakeGenerationBackground implements GenerationBackground {
  /// Each call, in order: "progress {1: course}", "ready 1 Title", "failure 1".
  final log = <String>[];

  /// Fails every call, like a phone whose Android side is broken.
  bool isBroken = false;

  /// Never answers.
  bool isStuck = false;

  bool mustAskPermission = false;
  int permissionRequests = 0;

  final tapped = StreamController<GenerationTap>();

  Future<void> _add(String line) {
    if (isBroken) throw StateError('Broken phone');
    log.add(line);
    return isStuck ? Completer<void>().future : Future.value();
  }

  @override
  Future<void> showProgress(Map<int, GenerationStep> running) => _add(
    'progress {${running.entries.map((e) => '${e.key}: ${e.value.name}').join(', ')}}',
  );

  @override
  Future<void> showReady(int generationId, {required String title}) =>
      _add('ready $generationId $title');

  @override
  Future<void> showFailure(int generationId) => _add('failure $generationId');

  @override
  Future<bool> takePermissionQuestion() async {
    final must = mustAskPermission;
    mustAskPermission = false;
    return must;
  }

  @override
  Future<void> requestPermission() async => permissionRequests++;

  @override
  Stream<GenerationTap> get taps => tapped.stream;
}
