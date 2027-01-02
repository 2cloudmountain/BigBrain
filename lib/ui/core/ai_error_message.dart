import '../../domain/models/ai_exception.dart';

/// The text to show to the user when a call to the AI failed. [cardsOnly]: it
/// was making the cards of an existing course, so no page was sent.
/// [isCorrection]: it was writing a correction. [isChat]: it was answering a
/// question.
String aiErrorMessage(
  AiException error, {
  bool cardsOnly = false,
  bool isCorrection = false,
  bool isChat = false,
}) => switch (error.kind) {
  AiErrorKind.tooLarge when isChat =>
    'Conversation trop longue pour l’IA. Posez votre question dans une '
        'nouvelle conversation.',
  AiErrorKind.truncated when isChat =>
    'Réponse trop longue, donc coupée. Demandez une réponse plus courte, ou '
        'une partie à la fois.',
  AiErrorKind.missingFiles when isChat =>
    'Une photo de cette conversation est introuvable sur le téléphone. '
        'Réessayez : l’IA répondra sans elle.',
  AiErrorKind.notSaved when isChat =>
    'La réponse n’a pas pu être enregistrée sur le téléphone. '
        'Vérifiez l’espace libre, puis réessayez.',
  AiErrorKind.tooLarge when cardsOnly =>
    'Cours trop long pour l’IA. Importez-le en plusieurs parties.',
  AiErrorKind.truncated when cardsOnly =>
    'Réponse trop longue, donc coupée. Importez ce cours en plusieurs '
        'parties.',
  AiErrorKind.notSaved when cardsOnly =>
    'Les fiches n’ont pas pu être enregistrées sur le téléphone. '
        'Vérifiez l’espace libre, puis réessayez.',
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
  // For these two, a new attempt would send the same file again.
  AiErrorKind.tooManyPages =>
    'Ce PDF a trop de pages pour l’IA (600 au maximum). Abandonnez cet envoi, '
        'puis recommencez avec une partie du PDF.',
  AiErrorKind.unusablePdf =>
    'L’IA ne peut pas lire ce PDF : il a un mot de passe ou il est abîmé. '
        'Abandonnez cet envoi, puis recommencez avec un PDF sans mot de passe '
        'ou des photos.',
  AiErrorKind.refused => 'L’IA a refusé de traiter ce contenu.',
  AiErrorKind.truncated =>
    'Réponse trop longue, donc coupée. Réessayez avec moins de pages.',
  AiErrorKind.badAnswer =>
    'L’IA a répondu dans un format illisible. Réessayez.',
  AiErrorKind.noContent => 'Il n’y a rien à étudier sur ces pages.',
  AiErrorKind.missingFiles =>
    'Les pages envoyées sont introuvables. Recommencez avec un nouvel envoi.',
  AiErrorKind.notSaved =>
    'Le ${isCorrection ? 'corrigé' : 'cours'} n’a pas pu être enregistré sur '
        'le téléphone. '
        'Vérifiez l’espace libre, puis réessayez.',
  // The detail is technical and in English: it stays in the database.
  AiErrorKind.unexpected =>
    'Une erreur inattendue s’est produite. Réessayez plus tard.',
};
