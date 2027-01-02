import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'fold_arrow.dart';
import 'subject_band.dart';
import 'unfolded_entries.dart';

export 'unfolded_entries.dart'
    show BandChoice, BandEntry, BandFolder, BandNote, FoldState;

/// Subject band that unfolds vertically on tap to reveal its choices on the
/// same flat color (DESIGN.md section 7, "Bande dépliée").
///
/// Without [fold], persists open/closed state in [PageStorage] using [key]
/// (typically a [PageStorageKey]) so scrolling or switching tabs preserves
/// expansion.
class ExpandableSubjectBand extends StatefulWidget {
  const ExpandableSubjectBand({
    super.key,
    required this.name,
    required this.flatColor,
    required this.artIndex,
    required this.entries,
    this.trailing,
    this.fold,
    this.compact = false,
  });

  final String name;
  final Color flatColor;
  final int artIndex;
  final List<BandEntry> entries;

  /// Options menu, before the arrow.
  final Widget? trailing;
  final FoldState? fold;
  final bool compact;

  @override
  State<ExpandableSubjectBand> createState() => _ExpandableSubjectBandState();
}

class _ExpandableSubjectBandState extends State<ExpandableSubjectBand>
    with Foldable {
  @override
  FoldState? get givenFold => widget.fold;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SubjectBand(
          name: widget.name,
          flatColor: widget.flatColor,
          artIndex: widget.artIndex,
          compact: widget.compact,
          onTap: toggle,
          trailing: widget.trailing,
          arrow: FoldArrow(isOpen: isOpen, color: AppColors.onFlat),
        ),
        Material(
          color: widget.flatColor,
          child: AnimatedUnfold(
            child: isOpen
                ? UnfoldedEntries(entries: widget.entries)
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}
