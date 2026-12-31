import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'art_panel.dart';
import 'word_fit.dart';

/// What an unfolded [ExpandableSubjectBand] shows: a choice or a folder.
sealed class BandEntry {
  const BandEntry();
}

/// A single choice shown inside an unfolded [ExpandableSubjectBand]
/// (DESIGN.md section 7, "Bande dépliée").
class BandChoice extends BandEntry {
  const BandChoice({
    required this.icon,
    required this.label,
    required this.onTap,
    this.action,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Icon button at the end of the row, for a second action.
  final Widget? action;
}

/// A folder inside the one of the band, which unfolds in place too.
class BandFolder extends BandEntry {
  const BandFolder({
    required this.id,
    required this.name,
    required this.entries,
    this.action,
  });

  /// To remember if it is open.
  final int id;
  final String name;
  final List<BandEntry> entries;

  /// Icon button before the arrow, for an action on the whole folder.
  final Widget? action;
}

/// Subject band that unfolds vertically on tap to reveal its choices on the
/// same flat color (DESIGN.md section 7, "Bande dépliée").
///
/// Persists open/closed state in [PageStorage] using [key] (typically a
/// [PageStorageKey]) so scrolling or switching tabs preserves expansion.
class ExpandableSubjectBand extends StatefulWidget {
  const ExpandableSubjectBand({
    super.key,
    required this.name,
    required this.flatColor,
    required this.artIndex,
    required this.entries,
    this.compact = false,
  });

  final String name;
  final Color flatColor;
  final int artIndex;
  final List<BandEntry> entries;
  final bool compact;

  @override
  State<ExpandableSubjectBand> createState() => _ExpandableSubjectBandState();
}

class _ExpandableSubjectBandState extends State<ExpandableSubjectBand> {
  bool _expanded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stored = PageStorage.maybeOf(context)?.readState(context);
    if (stored is bool) _expanded = stored;
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    PageStorage.maybeOf(context)?.writeState(context, _expanded);
  }

  @override
  Widget build(BuildContext context) {
    final minHeight = widget.compact
        ? AppSizes.bandCompactHeight
        : AppSizes.bandHeight;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppSizes.motionDuration;
    final choices = _expanded
        ? _UnfoldedEntries(entries: widget.entries, depth: 0)
        : const SizedBox.shrink();

    return Material(
      color: widget.flatColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: _expanded,
            button: true,
            child: InkWell(
              onTap: _toggle,
              borderRadius: BorderRadius.zero,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return AppColors.onFlat.withValues(alpha: 0.08);
                }
                return Colors.transparent;
              }),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final availableTextWidth =
                      constraints.maxWidth -
                      AppSizes.pageMargin -
                      AppSizes.spaceS -
                      AppSizes.minTouchTarget -
                      minHeight;
                  return ConstrainedBox(
                    constraints: BoxConstraints(minHeight: minHeight),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSizes.pageMargin,
                                  AppSizes.spaceM,
                                  AppSizes.spaceS,
                                  AppSizes.spaceM,
                                ),
                                child: Text(
                                  widget.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textHeightBehavior: AppText.wholeLetters,
                                  style: fitSubjectName(
                                    context,
                                    widget.name,
                                    availableTextWidth,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: AppSizes.minTouchTarget,
                            child: Center(
                              child: AnimatedRotation(
                                turns: _expanded ? 0.5 : 0,
                                duration: duration,
                                curve: AppSizes.motionCurve,
                                child: const Icon(
                                  Icons.expand_more,
                                  size: AppSizes.iconSize,
                                  color: AppColors.onFlat,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: minHeight,
                            child: ArtPanel(index: widget.artIndex),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          _AnimatedUnfold(duration: duration, child: choices),
        ],
      ),
    );
  }
}

/// Changes of height with a movement, unless the user turned them off.
class _AnimatedUnfold extends StatelessWidget {
  const _AnimatedUnfold({required this.duration, required this.child});

  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // AnimatedSize crashes when its duration is zero.
    if (duration == Duration.zero) return child;
    return AnimatedSize(
      duration: duration,
      curve: AppSizes.motionCurve,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}

class _UnfoldedEntries extends StatelessWidget {
  const _UnfoldedEntries({required this.entries, required this.depth});

  final List<BandEntry> entries;

  /// How many folders of the band contain these entries.
  final int depth;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, entry) in entries.indexed)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: AppColors.onFlat.withValues(alpha: 0.20),
                  width: AppSizes.hairline,
                ),
              ),
            ),
            child: switch (entry) {
              BandChoice() => _UnfoldedChoiceRow(
                choice: entry,
                isFirst: i == 0 && depth == 0,
                depth: depth,
              ),
              BandFolder() => _UnfoldedFolder(
                key: PageStorageKey<String>('folder-${entry.id}'),
                folder: entry,
                depth: depth,
              ),
            },
          ),
      ],
    );
  }
}

const double _entryMinHeight = 50;
const double _entryIconSize = 22;

EdgeInsets _entryPadding(int depth) => EdgeInsets.fromLTRB(
  AppSizes.pageMargin +
      math.min(depth, AppSizes.treeMaxIndents) * AppSizes.treeIndent,
  AppSizes.spaceM,
  AppSizes.spaceS,
  AppSizes.spaceM,
);

TextStyle _entryStyle({required bool isStrong}) => AppText.body.copyWith(
  height: 1.3,
  fontWeight: isStrong ? FontWeight.w600 : FontWeight.w500,
  color: AppColors.onFlat,
);

final _entryOverlay = WidgetStateProperty.resolveWith(
  (states) => states.contains(WidgetState.pressed)
      ? AppColors.onFlat.withValues(alpha: 0.08)
      : Colors.transparent,
);

class _UnfoldedFolder extends StatefulWidget {
  const _UnfoldedFolder({super.key, required this.folder, required this.depth});

  final BandFolder folder;
  final int depth;

  @override
  State<_UnfoldedFolder> createState() => _UnfoldedFolderState();
}

class _UnfoldedFolderState extends State<_UnfoldedFolder> {
  bool _expanded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stored = PageStorage.maybeOf(context)?.readState(context);
    if (stored is bool) _expanded = stored;
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    PageStorage.maybeOf(context)?.writeState(context, _expanded);
  }

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppSizes.motionDuration;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: _toggle,
          overlayColor: _entryOverlay,
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  expanded: _expanded,
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: _entryMinHeight,
                    ),
                    alignment: Alignment.centerLeft,
                    padding: _entryPadding(widget.depth),
                    child: Text(
                      widget.folder.name,
                      style: _entryStyle(isStrong: true),
                    ),
                  ),
                ),
              ),
              ?widget.folder.action,
              SizedBox(
                width: AppSizes.minTouchTarget,
                child: AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: duration,
                  curve: AppSizes.motionCurve,
                  child: const Icon(
                    Icons.expand_more,
                    size: AppSizes.iconSize,
                    color: AppColors.onFlat,
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.spaceS),
            ],
          ),
        ),
        _AnimatedUnfold(
          duration: duration,
          child: _expanded
              ? _UnfoldedEntries(
                  entries: widget.folder.entries,
                  depth: widget.depth + 1,
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _UnfoldedChoiceRow extends StatelessWidget {
  const _UnfoldedChoiceRow({
    required this.choice,
    required this.isFirst,
    required this.depth,
  });

  final BandChoice choice;
  final bool isFirst;
  final int depth;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: choice.onTap,
            overlayColor: _entryOverlay,
            child: Container(
              constraints: const BoxConstraints(minHeight: _entryMinHeight),
              padding: _entryPadding(depth),
              child: Row(
                children: [
                  Icon(
                    choice.icon,
                    size: _entryIconSize,
                    color: AppColors.onFlat,
                  ),
                  const SizedBox(width: AppSizes.spaceM),
                  Expanded(
                    child: Text(
                      choice.label,
                      style: _entryStyle(isStrong: isFirst),
                    ),
                  ),
                ],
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
