import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/generation.dart';
import 'generation_background.dart';

/// Talks to the Android side (MainActivity.kt and GenerationService.kt).
///
/// A MethodChannel sends the name of a method and its arguments to the Kotlin
/// code, and brings back its answer. The messages arrive in the order they
/// were sent.
///
/// No error leaves this class: a notification is never worth losing a course.
class AndroidGenerationBackground implements GenerationBackground {
  AndroidGenerationBackground({required this._stepLabel});

  static const channel = MethodChannel('com.cloudmountain.bigbrain/generation');

  /// The name of a step, as shown in the app.
  final String Function(GenerationStep step, {bool isCorrection}) _stepLabel;

  @override
  Future<void> showProgress(
    Map<int, GenerationStep> running, {
    Set<int> cardsOnly = const {},
    Set<int> corrections = const {},
  }) {
    if (running.isEmpty) return _call('hideProgress');
    final count = running.length;
    final isAlone = count == 1;
    final cardsCount = running.keys.where(cardsOnly.contains).length;
    final correctionsCount = running.keys.where(corrections.contains).length;
    final title = switch (cardsCount) {
      _ when correctionsCount == count =>
        isAlone ? 'Corrigé en préparation' : '$count corrigés en préparation',
      _ when correctionsCount > 0 => '$count préparations en cours',
      0 => isAlone ? 'Cours en préparation' : '$count cours en préparation',
      _ when isAlone => 'Fiches en préparation',
      _ when cardsCount == count => 'Fiches de $count cours en préparation',
      _ => '$count préparations en cours',
    };
    return _call('showProgress', {
      'title': title,
      'text': isAlone
          ? _stepLabel(
              running.values.single,
              isCorrection: correctionsCount == 1,
            )
          : null,
      'generationId': isAlone ? running.keys.single : null,
    });
  }

  @override
  Future<void> showReady(
    int generationId, {
    required String title,
    bool cardsOnly = false,
    bool isCorrection = false,
  }) => _call('showOutcome', {
    'generationId': generationId,
    'title': cardsOnly
        ? 'Fiches prêtes'
        : isCorrection
        ? 'Corrigé prêt'
        : 'Cours prêt',
    'text': title,
    'opensCourse': true,
  });

  @override
  Future<void> showFailure(
    int generationId, {
    bool cardsOnly = false,
    bool isCorrection = false,
  }) => _call('showOutcome', {
    'generationId': generationId,
    'title': cardsOnly
        ? 'Fiches à reprendre'
        : isCorrection
        ? 'Corrigé à reprendre'
        : 'Cours à reprendre',
    'text': 'La préparation a été arrêtée par une erreur.',
    'opensCourse': false,
  });

  @override
  Future<void> hideOutcome(int generationId) =>
      _call('hideOutcome', {'generationId': generationId});

  @override
  Future<bool> takePermissionQuestion() async =>
      await _call<bool>('takePermissionQuestion') ?? false;

  @override
  Future<void> requestPermission() => _call('requestPermission');

  @override
  late final Stream<GenerationTap> taps = _listenToTaps();

  Stream<GenerationTap> _listenToTaps() {
    final controller = StreamController<GenerationTap>();
    // Android keeps the last tap until it is taken. So a tap that opened the
    // app is not lost, even though Dart was not there yet to hear it.
    Future<void> take() async {
      final tap = _toTap(await _call<Map<Object?, Object?>>('takeTap'));
      if (tap != null) controller.add(tap);
    }

    controller.onListen = () {
      channel.setMethodCallHandler((call) async {
        if (call.method == 'tapped') await take();
      });
      unawaited(take());
    };
    return controller.stream;
  }

  /// null if there is no tap, or if it is not one of ours.
  static GenerationTap? _toTap(Map<Object?, Object?>? data) {
    final target = GenerationTapTarget.values.asNameMap()[data?['target']];
    final id = data?['generationId'];
    if (target == null || id is! int) return null;
    return (target: target, generationId: id);
  }

  Future<T?> _call<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await channel.invokeMethod<T>(method, arguments);
    } catch (error) {
      // MissingPluginException: not on Android.
      debugPrint('AndroidGenerationBackground.$method: $error');
      return null;
    }
  }
}
