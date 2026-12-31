import 'package:big_brain/ui/core/design/app_colors.dart';
import 'package:big_brain/ui/core/design/app_text.dart';
import 'package:big_brain/ui/core/design/collapsed_bar.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/design/expandable_subject_band.dart';
import 'package:big_brain/ui/core/design/subject_band.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Height of "É" and depth of "g" in Outfit, for a text of size 1.
const accentHeight = 0.98;
const descenderDepth = 0.21;

const name = 'Équations algébriques et géométrie des grands groupes ggg jjj';

void main() {
  setUpAll(() async {
    final loader = FontLoader(AppText.fontFamily)
      ..addFont(rootBundle.load('assets/fonts/Outfit-500.ttf'));
    await loader.load();
  });

  // A text that ends with "…" is clipped to its own box, and the lines of the
  // big styles are lower than their letters.
  for (final (label, lines, widget) in <(String, int, Widget)>[
    (
      'colored header',
      2,
      const ColoredHeader(title: name, flatColor: AppColors.coral, artIndex: 0),
    ),
    (
      'subject band',
      2,
      SubjectBand(
        name: name,
        flatColor: AppColors.coral,
        artIndex: 0,
        onTap: () {},
        trailing: const SizedBox(),
      ),
    ),
    (
      'expandable subject band',
      2,
      ExpandableSubjectBand(
        name: name,
        flatColor: AppColors.coral,
        artIndex: 0,
        entries: const [],
      ),
    ),
    (
      'subject poster',
      2,
      SubjectPoster(
        name: name,
        flatColor: AppColors.coral,
        artIndex: 0,
        minHeight: 300,
        onTap: () {},
        trailing: const SizedBox(),
      ),
    ),
    ('collapsed bar', 1, const CollapsedBar(title: name)),
  ]) {
    testWidgets('$label: a shortened name keeps its accents and its '
        'descenders', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: Align(alignment: Alignment.topLeft, child: widget),
          ),
        ),
      );

      final paragraph = tester.renderObject<RenderParagraph>(find.text(name));
      expect(paragraph.didExceedMaxLines, isTrue);
      final style = paragraph.text.style!;
      final size = style.fontSize!;
      final firstBaseline = paragraph.getDryBaseline(
        paragraph.constraints,
        TextBaseline.alphabetic,
      )!;
      final lastBaseline = firstBaseline + (lines - 1) * size * style.height!;
      expect(firstBaseline, greaterThanOrEqualTo(accentHeight * size));
      expect(
        paragraph.size.height - lastBaseline,
        greaterThanOrEqualTo(descenderDepth * size),
      );
    });
  }
}
