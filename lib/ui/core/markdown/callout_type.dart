/// The kinds of Obsidian callouts (> [!type] Title) that the app knows.
enum CalloutType {
  abstract,
  info,
  important,
  tip,
  note,
  warning,
  question,
  success;

  /// The type written between [! and ] in the course, in any case
  /// ("INFO", "Info" and "info" give [info]). An unknown type gives [note],
  /// as in Obsidian.
  static CalloutType fromName(String name) {
    return CalloutType.values.firstWhere(
      (type) => type.name == name.toLowerCase(),
      orElse: () => CalloutType.note,
    );
  }

  /// The title shown when the callout has none (> [!tip] alone), in French.
  String get defaultTitle {
    return switch (this) {
      CalloutType.abstract => 'Résumé',
      CalloutType.info => 'Info',
      CalloutType.important => 'Important',
      CalloutType.tip => 'Astuce',
      CalloutType.note => 'Note',
      CalloutType.warning => 'Attention',
      CalloutType.question => 'Question',
      CalloutType.success => 'Succès',
    };
  }
}
