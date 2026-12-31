import '../../domain/models/document_kind.dart';

/// The name of a kind of document, as shown to the user.
String documentKindName(DocumentKind kind) => switch (kind) {
  DocumentKind.course => 'Cours',
  DocumentKind.exam => 'Annale',
  DocumentKind.exercises => 'TD',
};
