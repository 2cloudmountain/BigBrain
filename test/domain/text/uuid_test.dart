import 'dart:math';

import 'package:big_brain/domain/text/uuid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('written as the standard says, with its version and variant', () {
    final version4 = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    for (var i = 0; i < 1000; i++) {
      final id = newUuid();
      expect(id, matches(version4));
      expect(isUuid(id), isTrue);
    }
  });

  test('always different', () {
    expect({for (var i = 0; i < 10000; i++) newUuid()}, hasLength(10000));
  });

  test('the lowest and the highest bytes keep their zeros', () {
    expect(newUuid(_Same(0)), '00000000-0000-4000-8000-000000000000');
    expect(newUuid(_Same(255)), 'ffffffff-ffff-4fff-bfff-ffffffffffff');
  });

  test('isUuid refuses anything else', () {
    for (final text in [
      '',
      '12',
      '00000000-0000-4000-8000-00000000000',
      '00000000-0000-4000-8000-0000000000000',
      '00000000-0000-4000-8000-00000000000G',
      ' 00000000-0000-4000-8000-000000000000',
      '../00000-0000-4000-8000-000000000000',
    ]) {
      expect(isUuid(text), isFalse, reason: text);
    }
  });
}

class _Same implements Random {
  _Same(this._byte);

  final int _byte;

  @override
  int nextInt(int max) => _byte;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
