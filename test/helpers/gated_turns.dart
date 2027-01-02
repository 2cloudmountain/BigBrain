import 'dart:async';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/page_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_files.dart';

/// Turns of photos that the test ends itself: in a widget test the time is
/// simulated, and a real thread would never answer.
class GatedTurns {
  final _waiting = <Completer<void>>[];
  int count = 0;

  /// True: the next turns fail.
  bool fails = false;

  /// The turned bytes are the original ones, then the quarter turns.
  PageRepository pagesFor(FakePagePicker picker) => PageRepository(
    picker,
    shrink: (bytes) async => bytes,
    turn: (bytes, quarterTurns) async {
      count++;
      final gate = Completer<void>();
      _waiting.add(gate);
      await gate.future;
      if (fails) throw const FormatException();
      return Uint8List.fromList([...bytes, quarterTurns]);
    },
  );

  /// Ends the turns in progress, and those they were holding back.
  Future<void> finish(WidgetTester tester) async {
    while (_waiting.isNotEmpty) {
      _waiting.removeAt(0).complete();
      await tester.pumpAndSettle();
    }
  }
}
