import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ai_request.dart';
import 'app_sizes.dart';

/// A photo not sent yet, small, in a list (DESIGN.md section 7, "Image ou
/// photo").
class PhotoThumbnail extends StatefulWidget {
  const PhotoThumbnail(
    this.photo, {
    super.key,
    required this.quarterTurns,
    this.height = AppSizes.thumbnailHeight,
  });

  final AiFile photo;

  /// Clockwise, from the original of [photo]. The original is drawn turned,
  /// instead of the turned bytes: a tap shows at once, without reading the
  /// photo again.
  final int quarterTurns;
  final double height;

  @override
  State<PhotoThumbnail> createState() => _PhotoThumbnailState();
}

class _PhotoThumbnailState extends State<PhotoThumbnail> {
  ImageProvider? _image;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(PhotoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.original != widget.photo.original) _load();
  }

  void _load() {
    // Wide enough for a photo lying on its side.
    final width =
        AppSizes.thumbnailHeight * MediaQuery.devicePixelRatioOf(context);
    _image?.evict();
    // Decoded small: a full page would take 14 MB of memory.
    _image = ResizeImage(
      MemoryImage(widget.photo.original.bytes),
      width: width.round(),
    );
  }

  @override
  void dispose() {
    // Flutter keeps the images already shown, and with them the whole photo.
    // The photo is removed or the screen closed: no longer needed.
    _image?.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: AppSizes.thumbnailWidth,
    height: widget.height,
    child: RotatedBox(
      quarterTurns: widget.quarterTurns,
      child: Image(
        image: _image!,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        // The text and the buttons next to it are enough for a screen reader.
        excludeFromSemantics: true,
      ),
    ),
  );
}
