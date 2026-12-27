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

/// How a callout folds, from the sign right after [!type] (as in Obsidian).
enum CalloutFold {
  /// No sign: always open, cannot be folded.
  none(''),

  /// "+": can be folded, open at first.
  open('+'),

  /// "-": can be folded, closed at first.
  closed('-');

  const CalloutFold(this.sign);

  /// The sign written in the course.
  final String sign;

  /// The fold written with [sign] ("+", "-" or nothing).
  static CalloutFold fromSign(String sign) {
    return CalloutFold.values.firstWhere(
      (fold) => fold.sign == sign,
      orElse: () => CalloutFold.none,
    );
  }
}
