import '../../domain/models/ai_exception.dart';

/// The text to show to the user when a call to the AI failed.
String aiErrorMessage(AiException error) => switch (error.kind) {
  AiErrorKind.missingKey =>
    'Aucune clé API. Ajoutez-en une dans l’onglet Réglages.',
  AiErrorKind.invalidKey => 'Clé refusée : elle est fausse ou a été supprimée.',
  AiErrorKind.forbidden => 'Cette clé n’a pas accès au modèle utilisé.',
  AiErrorKind.noCredit =>
    'Crédit épuisé ou limite de dépense atteinte. '
        'Vérifiez votre compte sur platform.claude.com.',
  AiErrorKind.rateLimited =>
    'Trop de demandes en peu de temps. Réessayez dans quelques minutes.',
  AiErrorKind.overloaded =>
    'L’IA est surchargée. Réessayez dans quelques minutes.',
  AiErrorKind.serverError =>
    'L’IA est en panne pour le moment. Réessayez plus tard.',
  AiErrorKind.network =>
    'Pas de réponse. Vérifiez la connexion Internet, puis réessayez.',
  AiErrorKind.tooLarge => 'Envoi trop lourd. Réessayez avec moins de pages.',
  AiErrorKind.refused => 'L’IA a refusé de traiter ce contenu.',
  AiErrorKind.truncated =>
    'Réponse trop longue, donc coupée. Réessayez avec moins de pages.',
  AiErrorKind.badAnswer =>
    'L’IA a répondu dans un format illisible. Réessayez.',
  AiErrorKind.missingFiles =>
    'Les pages envoyées sont introuvables. Recommencez avec un nouvel envoi.',
  // The detail helps to understand a case that was not planned.
  AiErrorKind.unexpected =>
    'Réponse inattendue de l’IA'
        '${error.detail == null ? '' : ' (${error.detail})'}.',
};
