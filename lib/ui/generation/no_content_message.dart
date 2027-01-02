import '../../domain/models/document_kind.dart';
import '../../domain/models/generation.dart';

/// What to say when the AI found nothing to study in the pages.
String noContentMessage(Generation generation) {
  final what = switch (generation.kind) {
    DocumentKind.course => 'de cours',
    DocumentKind.exam => 'd’annale',
    DocumentKind.exercises => 'd’exercices',
  };
  final where = switch (generation.files) {
    [final file] when file.endsWith('.pdf') => 'dans ce PDF',
    [_] => 'sur la photo',
    _ => 'sur les photos',
  };
  return 'Il n’y a pas $what $where. Si l’IA se trompe, vous pouvez continuer '
      'quand même.';
}
