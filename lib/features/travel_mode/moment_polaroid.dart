import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';
import '../../core/models.dart';
import '../../core/snap_crop.dart';
import '../../data/files/photo_store.dart';

/// The moment's photo as a C8 polaroid with its caption and postmark.
class MomentPolaroid extends StatefulWidget {
  const MomentPolaroid({
    super.key,
    required this.moment,
    required this.photoStore,
    required this.onPlaceOnMap,
    this.town,
    this.tone,
  });

  final Moment moment;
  final PhotoStore photoStore;
  final VoidCallback? onPlaceOnMap;

  /// The town on the postmark, when it is known.
  final String? town;

  /// The trip's colour, for the corners of a missing photo.
  final KeepsakeTone? tone;

  @override
  State<MomentPolaroid> createState() => _MomentPolaroidState();
}

class _MomentPolaroidState extends State<MomentPolaroid> {
  late Future<File?> _file = _resolve();

  Future<File?> _resolve() async {
    final relPath = widget.moment.relPath;
    if (relPath == null) return null;
    try {
      return await widget.photoStore.resolve(relPath);
    } on Exception catch (e) {
      if (kDebugMode) {
        debugPrint('MomentPolaroid resolve failed: $e');
      }
      return null;
    }
  }

  @override
  void didUpdateWidget(covariant MomentPolaroid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moment.relPath != widget.moment.relPath ||
        oldWidget.photoStore != widget.photoStore) {
      _file = _resolve();
    }
  }

  @override
  Widget build(BuildContext context) {
    final moment = widget.moment;
    final hasCoordinates = moment.latitude != null && moment.longitude != null;
    const waiting = ColoredBox(color: AlbumSpot.page);
    final missing = AlbumSpot(tone: widget.tone);
    // A moment without a place has an action on its paper, not a postmark.
    final postmark = !hasCoordinates && widget.onPlaceOnMap != null
        ? _AddLocation(onPressed: widget.onPlaceOnMap!)
        : WarangPostmark(
            id: 'place-${moment.id}',
            date: moment.capturedAt,
            town: hasCoordinates ? widget.town : null,
          );
    final alignment = snapAlignment(
      width: moment.width,
      height: moment.height,
      cropOffset: moment.cropOffset,
    );
    return WarangPolaroid(
      caption: moment.caption,
      photoAspectRatio: 1,
      frame: const EdgeInsets.fromLTRB(12, 12, 10, 88),
      postmark: postmark,
      photo: FutureBuilder<File?>(
        future: _file,
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (file == null) {
            return snapshot.connectionState == ConnectionState.done
                ? missing
                : waiting;
          }
          final cacheWidth =
              (MediaQuery.sizeOf(context).width *
                      MediaQuery.devicePixelRatioOf(context))
                  .round();
          return Image.file(
            file,
            fit: BoxFit.cover,
            alignment: alignment,
            cacheWidth: cacheWidth > 0 ? cacheWidth : null,
            frameBuilder: (context, child, frame, sync) =>
                sync || frame != null ? child : waiting,
            errorBuilder: (_, _, _) => missing,
          );
        },
      ),
    );
  }
}

/// "Add location" on the paper strip: raised, because it can be pressed.
class _AddLocation extends StatelessWidget {
  const _AddLocation({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ClayPressable(
    onPressed: onPressed,
    semanticLabel: 'Add location',
    builder: (context, press) => ExcludeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: ClaySurface(
          depth: ClayDepth.clay1,
          press: press,
          tone: WarangKeepsake.amber,
          borderRadius: BorderRadius.circular(WarangRadius.control),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const WarangIcon(
                WarangGlyphs.pin,
                size: 18,
                color: WarangPaper.ink,
              ),
              const SizedBox(width: 6),
              Text(
                'Add location',
                style: WarangType.meta.copyWith(color: WarangPaper.ink),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
