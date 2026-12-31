import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ai_request.dart';
import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'status_line.dart';

/// The photos that will leave with the question, above the message bar
/// (DESIGN.md section 7, "Photos à envoyer"). Each one can be removed. Several
/// photos scroll sideways.
class PendingPhotos extends StatelessWidget {
  const PendingPhotos({
    super.key,
    required this.photos,
    required this.toPrepare,
    required this.onRemove,
  });

  final List<AiFile> photos;

  /// How many are still being shrunk.
  final int toPrepare;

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
    final remove = onRemove;
    return Row(
      key: ObjectKey(photo),
      mainAxisSize: MainAxisSize.min,
      children: [
        _Thumbnail(photo, height: height),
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

class _Thumbnail extends StatefulWidget {
  const _Thumbnail(this.photo, {required this.height});

  final AiFile photo;
  final double height;

  @override
  State<_Thumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<_Thumbnail> {
  ImageProvider? _image;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width =
        AppSizes.thumbnailWidth * MediaQuery.devicePixelRatioOf(context);
    _image = ResizeImage(MemoryImage(widget.photo.bytes), width: width.round());
  }

  @override
  void dispose() {
    // Flutter's cache would keep the whole photo with it.
    _image?.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Image(
    image: _image!,
    width: AppSizes.thumbnailWidth,
    height: widget.height,
    fit: BoxFit.cover,
    excludeFromSemantics: true,
  );
}
