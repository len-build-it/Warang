import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme/components.dart';
import '../../core/models.dart';
import '../../core/snap_crop.dart';
import '../../data/files/photo_store.dart';

/// A moment's photo, flat, filling its box; a plain album page while it
/// loads, and an empty album spot when there is none. Nothing is drawn over
/// the photo.
class MomentPhoto extends StatefulWidget {
  const MomentPhoto({
    super.key,
    required this.moment,
    required this.photoStore,
    this.thumbnail = true,
    this.tone,
  });

  final Moment? moment;
  final PhotoStore photoStore;

  /// Uses the small copy, which is enough below about 320 px.
  final bool thumbnail;

  /// The trip's colour, for the corners of an empty spot.
  final KeepsakeTone? tone;

  @override
  State<MomentPhoto> createState() => _MomentPhotoState();
}

class _MomentPhotoState extends State<MomentPhoto> {
  late Future<File?> _file = _resolve();

  String? get _path => widget.thumbnail
      ? widget.moment?.thumbRelPath ?? widget.moment?.relPath
      : widget.moment?.relPath ?? widget.moment?.thumbRelPath;

  Future<File?> _resolve() async {
    final path = _path;
    if (path == null) return null;
    try {
      final file = await widget.photoStore.resolve(path);
      return file.existsSync() ? file : null;
    } on Exception catch (e) {
      if (kDebugMode) {
        debugPrint('MomentPhoto resolve failed: $e');
      }
      return null;
    }
  }

  @override
  void didUpdateWidget(covariant MomentPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldPath = oldWidget.thumbnail
        ? oldWidget.moment?.thumbRelPath ?? oldWidget.moment?.relPath
        : oldWidget.moment?.relPath ?? oldWidget.moment?.thumbRelPath;
    if (oldPath != _path || oldWidget.photoStore != widget.photoStore) {
      _file = _resolve();
    }
  }

  @override
  Widget build(BuildContext context) {
    const waiting = ColoredBox(color: AlbumSpot.page);
    final missing = AlbumSpot(tone: widget.tone);
    final moment = widget.moment;
    final alignment = moment == null
        ? Alignment.center
        : snapAlignment(
            width: moment.width,
            height: moment.height,
            cropOffset: moment.cropOffset,
          );
    return FutureBuilder<File?>(
      future: _file,
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file == null) {
          return snapshot.connectionState == ConnectionState.done
              ? missing
              : waiting;
        }
        return Image.file(
          file,
          fit: BoxFit.cover,
          alignment: alignment,
          width: double.infinity,
          height: double.infinity,
          frameBuilder: (context, child, frame, sync) =>
              sync || frame != null ? child : waiting,
          errorBuilder: (_, _, _) => missing,
        );
      },
    );
  }
}

/// A trip's cover: its chosen cover moment, else its newest with a photo.
Moment? coverMoment(Trip trip, List<Moment> tripMoments) {
  bool hasPhoto(Moment moment) =>
      moment.relPath != null || moment.thumbRelPath != null;
  for (final moment in tripMoments) {
    if (moment.id == trip.coverMomentId && hasPhoto(moment)) return moment;
  }
  for (final moment in tripMoments) {
    if (hasPhoto(moment)) return moment;
  }
  return null;
}
