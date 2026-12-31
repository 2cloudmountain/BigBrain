import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/ai_request.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/message_top_bar.dart';

/// Reads one of ChatMessage.photos. Throws if it is missing.
typedef ReadPhoto = Future<AiFile> Function(String path);

/// A photo of a question, kept by Flutter's image cache: scrolling back to it
/// does not read the file again.
@immutable
class ChatPhotoImage extends ImageProvider<ChatPhotoImage> {
  const ChatPhotoImage(this.path, this.read);

  final String path;
  final ReadPhoto read;

  @override
  Future<ChatPhotoImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    ChatPhotoImage key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1);

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    try {
      final file = await read(path);
      return await decode(await ui.ImmutableBuffer.fromUint8List(file.bytes));
    } catch (_) {
      // A failure must not stay in the cache.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ChatPhotoImage && path == other.path && read == other.read;

  @override
  int get hashCode => Object.hash(path, read);
}

/// The photos at the top of a question: they fill its width. One alone, or two
/// side by side; from three, the first one is big and the others are in a row
/// below.
///
/// The height never depends on the photos: nothing moves when they appear.
/// Touching one opens it in full.
class QuestionPhotos extends StatelessWidget {
  const QuestionPhotos(this.paths, {super.key, required this.read});

  final List<String> paths;
  final ReadPhoto read;

  @override
  Widget build(BuildContext context) {
    final onTop = paths.length == 2 ? 2 : 1;
    return Column(
      children: [
        _buildRow(0, onTop, AppSizes.questionPhotoHeight),
        if (paths.length > onTop) ...[
          const SizedBox(height: AppSizes.spaceXs),
          _buildRow(onTop, paths.length, AppSizes.thumbnailHeight),
        ],
      ],
    );
  }

  /// Without the small space, two white pages would look like one.
  Widget _buildRow(int start, int end, double height) => SizedBox(
    height: height,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = start; i < end; i++) ...[
          if (i > start) const SizedBox(width: AppSizes.spaceXs),
          Expanded(
            child: _Photo(
              ChatPhotoImage(paths[i], read),
              label: paths.length == 1
                  ? 'Photo'
                  : 'Photo ${i + 1} sur ${paths.length}',
            ),
          ),
        ],
      ],
    ),
  );
}

class _Photo extends StatelessWidget {
  const _Photo(this.image, {required this.label});

  final ChatPhotoImage image;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      label: '$label. Ouvrir en entier',
      excludeSemantics: true,
      onTap: () => PhotoScreen.open(context, image, label),
      child: Material(
        color: colors.actionDisabledBackground,
        child: InkWell(
          onTap: () => PhotoScreen.open(context, image, label),
          child: LayoutBuilder(
            builder: (context, constraints) => Image(
              // Decoded just big enough: whole, a photo takes 14 MB.
              image: ResizeImage(
                image,
                width:
                    (constraints.maxWidth *
                            MediaQuery.devicePixelRatioOf(context))
                        .ceil(),
              ),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              // The photo of an exercise starts at its top.
              alignment: Alignment.topCenter,
              errorBuilder: (context, _, _) => Center(
                child: Icon(Icons.broken_image_outlined, color: colors.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A photo in full. Two fingers enlarge it.
class PhotoScreen extends StatelessWidget {
  const PhotoScreen({super.key, required this.image, required this.title});

  final ImageProvider image;
  final String title;

  static const double _maxScale = 8;

  static void open(BuildContext context, ImageProvider image, String title) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => PhotoScreen(image: image, title: title),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.paper,
      body: SafeArea(
        child: Column(
          children: [
            MessageTopBar(title: title),
            Expanded(
              child: InteractiveViewer(
                maxScale: _maxScale,
                child: SizedBox.expand(
                  child: Image(
                    image: image,
                    fit: BoxFit.contain,
                    semanticLabel: title,
                    errorBuilder: (context, _, _) => Padding(
                      padding: const EdgeInsets.all(AppSizes.pageMargin),
                      child: Text(
                        'Cette photo n’est plus sur ce téléphone.',
                        style: AppText.heading.copyWith(color: colors.ink),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
