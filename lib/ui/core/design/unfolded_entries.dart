import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'fold_arrow.dart';
import 'word_fit.dart';

/// Whether a folder is open, and what changes it, when the screen keeps it
/// itself. Without it, the folder keeps its own state in [PageStorage].
typedef FoldState = ({bool isOpen, VoidCallback onToggle});

/// What an unfolded folder shows: a choice, a folder or a short text.
sealed class BandEntry {
  const BandEntry();
}

/// A single choice shown inside an unfolded folder (DESIGN.md section 7, "Bande
/// dépliée").
class BandChoice extends BandEntry {
  const BandChoice({
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
    this.action,
    this.isMain = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Under the label.
  final String? detail;

  /// Icon button at the end of the row, for a second action.
  final Widget? action;

  /// True for the first choice of a band, in bold.
  final bool isMain;
}

/// A folder inside another one, which unfolds in place too, or opens its own
/// screen if [onOpen] is given.
class BandFolder extends BandEntry {
  const BandFolder({
    required this.id,
    required this.name,
    this.entries = const [],
    this.action,
    this.fold,
    this.onOpen,
  });

  /// To remember if it is open.
  final int id;
  final String name;
  final List<BandEntry> entries;

  /// Icon button before the arrow, for an action on the whole folder.
  final Widget? action;
  final FoldState? fold;
  final VoidCallback? onOpen;
}

/// A short text, e.g. for an empty folder.
class BandNote extends BandEntry {
  const BandNote(this.text);

  final String text;
}

/// Colors of [UnfoldedEntries].
class EntryColors {
  const EntryColors({
    required this.ink,
    required this.soft,
    required this.line,
    required this.veil,
  });

  /// On the flat color of a band.
  EntryColors.onFlat()
    : ink = AppColors.onFlat,
      soft = AppColors.onFlat,
      line = AppColors.onFlat.withValues(alpha: 0.20),
      veil = AppColors.onFlat.withValues(alpha: 0.08);

  /// On [AppColors.paper].
  EntryColors.onPaper(AppColors colors)
    : ink = colors.ink,
      soft = colors.inkSoft,
      line = colors.line,
      veil = colors.pressedVeil;

  final Color ink;
  final Color soft;
  final Color line;
  final Color veil;
}

/// The open or closed state of a folder: the one given by the screen, or else
/// its own, kept in [PageStorage] with the key of the widget.
mixin Foldable<T extends StatefulWidget> on State<T> {
  bool _isOpen = false;

  FoldState? get givenFold;

  bool get isOpen => givenFold?.isOpen ?? _isOpen;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (givenFold != null) return;
    final stored = PageStorage.maybeOf(context)?.readState(context);
    if (stored is bool) _isOpen = stored;
  }

  void toggle() {
    final given = givenFold;
    if (given != null) return given.onToggle();
    setState(() => _isOpen = !_isOpen);
    PageStorage.maybeOf(context)?.writeState(context, _isOpen);
  }
}

/// The rows of an unfolded folder, separated by thin lines. The caller draws
/// the background, with a [Material].
class UnfoldedEntries extends StatelessWidget {
  UnfoldedEntries({
    super.key,
    required this.entries,
    this.depth = 0,
    EntryColors? colors,
    this.hasFirstLine = true,
  }) : colors = colors ?? EntryColors.onFlat();

  final List<BandEntry> entries;

  /// How many levels the rows are shifted to the right.
  final int depth;
  final EntryColors colors;

  /// False if what is above already ends with a line.
  final bool hasFirstLine;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, entry) in entries.indexed)
          DecoratedBox(
            decoration: BoxDecoration(
              border: i == 0 && !hasFirstLine
                  ? null
                  : Border(
                      top: BorderSide(
                        color: colors.line,
                        width: AppSizes.hairline,
                      ),
                    ),
            ),
            child: switch (entry) {
              BandChoice() => _ChoiceRow(
                choice: entry,
                depth: depth,
                colors: colors,
              ),
              BandFolder() => _FolderEntry(
                key: PageStorageKey<String>('folder-${entry.id}'),
                folder: entry,
                depth: depth,
                colors: colors,
              ),
              BandNote() => Padding(
                padding: _entryPadding(
                  math.min(depth, AppSizes.treeMaxIndents) *
                      AppSizes.treeIndent,
                ),
                child: Text(
                  entry.text,
                  style: _entryStyle(FontWeight.w400, colors.soft),
                ),
              ),
            },
          ),
      ],
    );
  }
}

const double _entryMinHeight = 50;
const double _entryIconSize = 22;

/// Shift of a row [depth] levels deep: less if a word of [text] needs the
/// width. [width] is the one of the text without any shift.
double _indentFor(
  BuildContext context, {
  required int depth,
  required String text,
  required TextStyle style,
  required double width,
}) {
  final wanted = math.min(depth, AppSizes.treeMaxIndents) * AppSizes.treeIndent;
  if (wanted == 0) return 0;
  final longest = longestWordWidth(
    text,
    style,
    MediaQuery.textScalerOf(context),
  );
  return wanted.clamp(0.0, math.max(0.0, width - longest - 1));
}

EdgeInsets _entryPadding(double indent) => EdgeInsets.fromLTRB(
  AppSizes.pageMargin + indent,
  AppSizes.spaceM,
  AppSizes.spaceS,
  AppSizes.spaceM,
);

TextStyle _entryStyle(FontWeight weight, Color color) =>
    AppText.body.copyWith(height: 1.3, fontWeight: weight, color: color);

WidgetStateProperty<Color> _entryOverlay(EntryColors colors) =>
    WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.pressed)
          ? colors.veil
          : Colors.transparent,
    );

class _FolderEntry extends StatefulWidget {
  const _FolderEntry({
    super.key,
    required this.folder,
    required this.depth,
    required this.colors,
  });

  final BandFolder folder;
  final int depth;
  final EntryColors colors;

  @override
  State<_FolderEntry> createState() => _FolderEntryState();
}

class _FolderEntryState extends State<_FolderEntry> with Foldable {
  @override
  FoldState? get givenFold => widget.folder.fold;

  @override
  Widget build(BuildContext context) {
    final folder = widget.folder;
    final colors = widget.colors;
    final style = _entryStyle(FontWeight.w600, colors.ink);
    final opensScreen = folder.onOpen != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: folder.onOpen ?? toggle,
          overlayColor: _entryOverlay(colors),
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    expanded: opensScreen ? null : isOpen,
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: _entryMinHeight,
                      ),
                      alignment: Alignment.centerLeft,
                      padding: _entryPadding(
                        _indentFor(
                          context,
                          depth: widget.depth,
                          text: folder.name,
                          style: style,
                          width:
                              constraints.maxWidth -
                              AppSizes.pageMargin -
                              AppSizes.spaceS * 2 -
                              AppSizes.minTouchTarget *
                                  (folder.action == null ? 1 : 2),
                        ),
                      ),
                      child: Text(folder.name, style: style),
                    ),
                  ),
                ),
                ?folder.action,
                FoldArrow(
                  isOpen: opensScreen ? null : isOpen,
                  color: colors.ink,
                ),
                const SizedBox(width: AppSizes.spaceS),
              ],
            ),
          ),
        ),
        if (!opensScreen)
          AnimatedUnfold(
            child: isOpen
                ? UnfoldedEntries(
                    entries: folder.entries,
                    depth: widget.depth + 1,
                    colors: colors,
                  )
                : const SizedBox.shrink(),
          ),
      ],
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.choice,
    required this.depth,
    required this.colors,
  });

  final BandChoice choice;
  final int depth;
  final EntryColors colors;

  @override
  Widget build(BuildContext context) {
    final style = _entryStyle(
      choice.isMain ? FontWeight.w600 : FontWeight.w500,
      colors.ink,
    );
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: choice.onTap,
              overlayColor: _entryOverlay(colors),
              child: LayoutBuilder(
                builder: (context, constraints) => Container(
                  constraints: const BoxConstraints(minHeight: _entryMinHeight),
                  padding: _entryPadding(
                    _indentFor(
                      context,
                      depth: depth,
                      text: choice.label,
                      style: style,
                      width:
                          constraints.maxWidth -
                          AppSizes.pageMargin -
                          AppSizes.spaceS -
                          _entryIconSize -
                          AppSizes.spaceM,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        choice.icon,
                        size: _entryIconSize,
                        color: colors.ink,
                      ),
                      const SizedBox(width: AppSizes.spaceM),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(choice.label, style: style),
                            if (choice.detail != null)
                              Text(
                                choice.detail!,
                                style: _entryStyle(
                                  FontWeight.w400,
                                  colors.soft,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (choice.action != null) ...[
          const SizedBox(width: AppSizes.spaceS),
          choice.action!,
          const SizedBox(width: AppSizes.spaceS),
        ],
      ],
    );
  }
}
