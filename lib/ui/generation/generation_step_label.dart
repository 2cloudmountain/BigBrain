import '../../domain/models/generation.dart';

/// What is being done during a step, as shown to the user.
String generationStepLabel(GenerationStep step) => switch (step) {
  GenerationStep.course => 'Rédaction du cours',
  GenerationStep.review => 'Relecture',
  GenerationStep.cards => 'Création des fiches',
  GenerationStep.save => 'Enregistrement',
  GenerationStep.done => 'Terminé',
};
