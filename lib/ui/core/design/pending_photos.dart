import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ai_request.dart';
import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'photo_thumbnail.dart';
import 'status_line.dart';

/// The photos that will leave with the question, above the message bar
/// (DESIGN.md section 7, "Photos à envoyer"). Each one can be turned or removed.
/// Several photos scroll sideways.
class PendingPhotos extends StatelessWidget {
  const PendingPhotos({
    super.key,
    required this.photos,
    required this.toPrepare,
    required this.shownTurns,
    required this.onTurn,
    required this.onRemove,
  });

  final List<AiFile> photos;

  /// How many are still being shrunk.
  final int toPrepare;

  /// By how many quarter turns to draw the original of a photo.
  final int Function(AiFile photo) shownTurns;

  /// Turns a photo a quarter turn clockwise. null while the question is being
  /// saved.
  final ValueChanged<AiFile>? onTurn;

  /// null while the question is being saved.
  final ValueChanged<AiFile>? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // With the keyboard in landscape, almost no height is left.
    final isLow =
        MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom <
        AppSizes.lowWindowHeight;
    final height = isLow ? AppSizes.minTouchTarget : AppSizes.thumbnailHeight;
    final isAlone = photos.length + toPrepare == 1;

    final items = [
      for (final (index, photo) in photos.indexed)
        _buildPhoto(colors, photo, index, height, isAlone: isAlone),
      if (toPrepare > 0)
        SizedBox(
          width: AppSizes.thumbnailWidth,
          height: height,
          child: Semantics(
            label: 'Préparation des photos',
            child: const Center(
              child: StatusRing(size: AppSizes.actionIconSize),
            ),
          ),
        ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.paper,
        border: Border(
          bottom: BorderSide(color: colors.line, width: AppSizes.hairline),
        ),
      ),
      child: isAlone
          ? items.single
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: items),
            ),
    );
  }

  Widget _buildPhoto(
    AppColors colors,
    AiFile photo,
    int index,
    double height, {
    required bool isAlone,
  }) {
    final turn = onTurn;
    final remove = onRemove;
    return Row(
      key: ObjectKey(photo.original),
      mainAxisSize: MainAxisSize.min,
      children: [
        PhotoThumbnail(photo, quarterTurns: shownTurns(photo), height: height),
        if (isAlone)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.spaceM),
              child: Text(
                '1 photo',
                maxLines: 1,
                style: AppText.small.copyWith(color: colors.ink),
              ),
            ),
          ),
        IconButton(
          onPressed: turn == null ? null : () => turn(photo),
          icon: const Icon(Icons.rotate_90_degrees_cw_outlined),
          tooltip: isAlone
              ? 'Pivoter la photo'
              : 'Pivoter la photo ${index + 1}',
        ),
        const SizedBox(width: AppSizes.spaceS),
        IconButton(
          onPressed: remove == null ? null : () => remove(photo),
          icon: const Icon(Icons.delete_outline),
          tooltip: isAlone
              ? 'Supprimer la photo'
              : 'Supprimer la photo ${index + 1}',
        ),
        const SizedBox(width: AppSizes.spaceS),
      ],
    );
  }
}
