import '../../domain/models/generation.dart';

/// What is being done during a step, as shown to the user. [isCorrection]: the
/// text being written is a correction (see Generation.isCorrection).
String generationStepLabel(GenerationStep step, {bool isCorrection = false}) =>
    switch (step) {
      GenerationStep.course when isCorrection => 'Rédaction du corrigé',
      GenerationStep.course => 'Rédaction du cours',
      GenerationStep.review => 'Relecture',
      GenerationStep.cards => 'Création des fiches',
      GenerationStep.save => 'Enregistrement',
      GenerationStep.done => 'Terminé',
    };
