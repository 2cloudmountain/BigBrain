import 'dart:math' as math;

import '../models/memory_state.dart';
import '../models/review_grade.dart';

/// The formulas of FSRS-6 (Free Spaced Repetition Scheduler).
///
/// Adapted from py-fsrs 6.3.4, the reference implementation in Python:
/// https://github.com/open-spaced-repetition/py-fsrs/blob/v6.3.4/fsrs/scheduler.py
/// The tests compare the results with the ones of py-fsrs.
///
/// py-fsrs is published under the MIT License:
///
/// Copyright (c) 2022 Open Spaced Repetition
///
/// Permission is hereby granted, free of charge, to any person obtaining a copy
/// of this software and associated documentation files (the "Software"), to deal
/// in the Software without restriction, including without limitation the rights
/// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
/// copies of the Software, and to permit persons to whom the Software is
/// furnished to do so, subject to the following conditions:
///
/// The above copyright notice and this permission notice shall be included in all
/// copies or substantial portions of the Software.
///
/// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
/// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
/// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
/// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
/// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
/// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
/// SOFTWARE.
class Fsrs {
  const Fsrs({this.desiredRetention = 0.9});

  /// Chance of remembering a card on the day it comes back.
  final double desiredRetention;

  /// Default parameters of FSRS-6 in py-fsrs 6.3.4, called w0 to w20.
  static const List<double> parameters = [
    0.212, 1.2931, 2.3065, 8.2956, // w0-w3: first stability, per grade
    6.4133, 0.8334, 3.0194, 0.001, // w4-w7: difficulty
    1.8722, 0.1666, 0.796, // w8-w10: stability after a success
    1.4835, 0.0614, 0.2629, 1.6483, // w11-w14: stability after a failure
    0.6014, 1.8729, // w15-w16: hard and easy
    0.5425, 0.0912, 0.0658, // w17-w19: several answers in one day
    0.1542, // w20: speed of forgetting
  ];

  static const double minStability = 0.001;

  /// 100 years, like the longest interval. py-fsrs has no such limit; the Rust
  /// implementation (fsrs-rs) has this one.
  static const double maxStability = 36500;

  static const double minDifficulty = 1;
  static const double maxDifficulty = 10;

  static final double _decay = -parameters[20];

  /// Makes the forgetting curve go through 90 % when the number of days
  /// equals the stability.
  static final double _factor = math.pow(0.9, 1 / _decay) - 1;

  /// Memory after an answer.
  ///
  /// [before] is null for the first answer. [elapsedDays] is the number of
  /// days since the previous one: 0 on the same day, where other formulas are
  /// used.
  MemoryState next(
    MemoryState? before,
    ReviewGrade grade, {
    required int elapsedDays,
  }) {
    if (before == null) {
      return MemoryState(
        stability: _clampStability(parameters[grade.fsrsRating - 1]),
        difficulty: _clampDifficulty(_initialDifficulty(grade)),
      );
    }
    final double stability;
    if (elapsedDays < 1) {
      stability = _sameDayStability(before.stability, grade);
    } else {
      final recall = retrievability(before, elapsedDays: elapsedDays);
      stability = grade == ReviewGrade.again
          ? _stabilityAfterFailure(before, recall)
          : _stabilityAfterSuccess(before, recall, grade);
    }
    return MemoryState(
      stability: _clampStability(stability),
      difficulty: _nextDifficulty(before.difficulty, grade),
    );
  }

  /// Chance, from 0 to 1, of remembering a card after [elapsedDays].
  double retrievability(MemoryState memory, {required int elapsedDays}) =>
      math.pow(1 + _factor * elapsedDays / memory.stability, _decay).toDouble();

  /// Days after which the chance of remembering falls to [desiredRetention].
  /// Neither rounded nor limited.
  double interval(MemoryState memory) =>
      memory.stability / _factor * (math.pow(desiredRetention, 1 / _decay) - 1);

  static double _initialDifficulty(ReviewGrade grade) =>
      parameters[4] - math.exp(parameters[5] * (grade.fsrsRating - 1)) + 1;

  static double _nextDifficulty(double difficulty, ReviewGrade grade) {
    final change = -parameters[6] * (grade.fsrsRating - 3);
    // The closer to 10, the smaller the change.
    final damped = difficulty + (10 - difficulty) * change / 9;
    // Goes back a little towards the difficulty of an easy card.
    final target = _initialDifficulty(ReviewGrade.easy);
    return _clampDifficulty(
      parameters[7] * target + (1 - parameters[7]) * damped,
    );
  }

  static double _sameDayStability(double stability, ReviewGrade grade) {
    final growth =
        math.exp(parameters[17] * (grade.fsrsRating - 3 + parameters[18])) *
        math.pow(stability, -parameters[19]);
    // A success never lowers the stability.
    return stability *
        (grade == ReviewGrade.again ? growth : math.max(growth, 1.0));
  }

  static double _stabilityAfterFailure(MemoryState before, double recall) {
    final longTerm =
        parameters[11] *
        math.pow(before.difficulty, -parameters[12]) *
        (math.pow(before.stability + 1, parameters[13]) - 1) *
        math.exp((1 - recall) * parameters[14]);
    final shortTerm =
        before.stability / math.exp(parameters[17] * parameters[18]);
    return math.min(longTerm, shortTerm);
  }

  static double _stabilityAfterSuccess(
    MemoryState before,
    double recall,
    ReviewGrade grade,
  ) {
    final hardPenalty = grade == ReviewGrade.hard ? parameters[15] : 1.0;
    final easyBonus = grade == ReviewGrade.easy ? parameters[16] : 1.0;
    final growth =
        math.exp(parameters[8]) *
        (11 - before.difficulty) *
        math.pow(before.stability, -parameters[9]) *
        (math.exp((1 - recall) * parameters[10]) - 1) *
        hardPenalty *
        easyBonus;
    return before.stability * (1 + growth);
  }

  static double _clampStability(double stability) =>
      stability.clamp(minStability, maxStability).toDouble();

  static double _clampDifficulty(double difficulty) =>
      difficulty.clamp(minDifficulty, maxDifficulty).toDouble();
}
