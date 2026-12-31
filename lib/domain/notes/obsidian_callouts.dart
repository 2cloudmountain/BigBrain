/// The types of callout that the app does not know, with the closest one it
/// knows (see CalloutType) and the title shown when the note gives none.
const _knownAs = <String, (String type, String title)>{
  // The types of Obsidian.
  'summary': ('abstract', 'Résumé'),
  'tldr': ('abstract', 'Résumé'),
  'todo': ('info', 'À faire'),
  'hint': ('tip', 'Astuce'),
  'check': ('success', 'Validé'),
  'done': ('success', 'Fait'),
  'help': ('question', 'Aide'),
  'faq': ('question', 'Questions fréquentes'),
  'caution': ('warning', 'Prudence'),
  'attention': ('warning', 'Attention'),
  'failure': ('warning', 'Échec'),
  'fail': ('warning', 'Échec'),
  'missing': ('warning', 'Manquant'),
  'danger': ('warning', 'Danger'),
  'error': ('warning', 'Erreur'),
  'bug': ('warning', 'Bug'),
  'example': ('note', 'Exemple'),
  'quote': ('note', 'Citation'),
  'cite': ('note', 'Citation'),
  // Types that students often add themselves.
  'definition': ('info', 'Définition'),
  'définition': ('info', 'Définition'),
  'theorem': ('important', 'Théorème'),
  'theoreme': ('important', 'Théorème'),
  'théorème': ('important', 'Théorème'),
  'exemple': ('note', 'Exemple'),
  'exercise': ('question', 'Exercice'),
  'exercice': ('question', 'Exercice'),
};

const _known = {
  'abstract',
  'info',
  'important',
  'tip',
  'note',
  'warning',
  'question',
  'success',
};

/// The first line of a callout, without the ">": "[!faq|left]- Title".
/// Groups: the type, the folding sign, the title.
final _header = RegExp(r'^\s*\[!([^\]|]+)(?:\|[^\]]*)?\]([+-]?)(.*)$');

/// Rewrites the first line of a callout (without its ">") with a type known by
/// the app. null if [line] is not the first line of a callout.
String? convertCalloutHeader(String line) {
  final match = _header.firstMatch(line);
  if (match == null) return null;
  final name = match[1]!.trim();
  if (name.isEmpty) return null;
  final key = name.toLowerCase();
  final fold = match[2]!;
  final title = match[3]!.trim();
  if (_known.contains(key)) {
    return '[!$key]$fold${title.isEmpty ? '' : ' $title'}';
  }
  // Without a title, Obsidian shows the type: it must not be lost.
  final (type, defaultTitle) =
      _knownAs[key] ?? ('note', name[0].toUpperCase() + name.substring(1));
  return '[!$type]$fold ${title.isEmpty ? defaultTitle : title}';
}
