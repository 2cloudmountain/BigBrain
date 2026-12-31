/// Shown when only new cards are left and the daily limit is reached.
const String newCardLimitReachedText =
    "Limite de nouvelles fiches atteinte pour aujourd'hui.";

/// What the user can do about it.
const String newCardLimitHintText = 'Vous pouvez la changer dans les Réglages.';

/// Told once a card has been forgotten [lapses] times. "Précédente": the next
/// card is already on screen.
String leechNoticeText(int lapses) =>
    'Fiche précédente souvent oubliée ($lapses fois)';
