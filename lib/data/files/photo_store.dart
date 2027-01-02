import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/ids.dart';
import '../../core/snap_crop.dart';
import '../db/database.dart';

const _maxDirectDecodePixels = 30 * 1000 * 1000;
const _hardMaxImagePixels = 200 * 1000 * 1000;

class StoredPhoto {
  const StoredPhoto({
    required this.relPath,
    required this.thumbRelPath,
    required this.width,
    required this.height,
    required this.bytes,
    this.cropOffset = 0.0,
  });

  final String relPath;
  final String thumbRelPath;
  final int width;
  final int height;
  final int bytes;
  final double cropOffset;
}

class PhotoSweepResult {
  const PhotoSweepResult({
    required this.deletedFiles,
    required this.softDeletedRows,
  });

  final int deletedFiles;
  final int softDeletedRows;
}

class PhotoStore {
  PhotoStore({this.documentsDirectory});
  final Directory? documentsDirectory;
  Directory? _documentsDirectory;
  Future<void>? _lastExclusive;

  /// The folder a restore unpacks photos into before they join the library.
  /// Nothing in it is ever part of the library.
  static const restoreFolder = 'warang/restore';
  static const maxLongEdge = 2000;
  static const squareThumbnailEdge = 600;
  static const thumbnailLongEdge = squareThumbnailEdge;
  static const jpegQuality = 85;

  Future<Directory> get _root async => _documentsDirectory ??=
      documentsDirectory ?? await getApplicationDocumentsDirectory();

  Future<StoredPhoto> importPhotoAsset(
    File source, {
    double cropOffset = 0.0,
    DateTime? now,
  }) async {
    return _storeDecoded(
      await source.readAsBytes(),
      cropOffset: cropOffset,
      now: now,
    );
  }

  /// Stores a profile image outside the Photos tree so the photo orphan
  /// sweep does not mistake an active avatar for an unreferenced moment photo.
  Future<String> importAvatar(File source, {DateTime? now}) async {
    final rawBytes = await source.readAsBytes();
    final subsampled = await trySubsampledDecodeToRgba(rawBytes);
    final bytes = subsampled != null
        ? await Isolate.run(
            () => _encodeAvatarFromRgba(
              subsampled.rgba,
              subsampled.width,
              subsampled.height,
            ),
          )
        : await Isolate.run(() => _encodeAvatarBytes(rawBytes));
    final relative = _relativePath(
      p.posix.join('warang', 'profile', '${newId()}.jpg'),
    );
    final destination = await resolve(relative);
    await destination.parent.create(recursive: true);
    await destination.writeAsBytes(bytes, flush: true);
    return relative;
  }

  /// Synchronously reads the orientation-corrected pixel dimensions of [file]
  /// from its image header without decoding full pixels.
  ///
  /// Reads only the leading header slice (256 KB) first so large 50 MP camera
  /// files return in under a millisecond; falls back to full bytes only if the
  /// SOF marker sits past 256 KB. Returns `null` when missing or unreadable.
  static ({int width, int height})? readOrientedSizeSync(File file) {
    try {
      if (!file.existsSync()) return null;
      const headerSliceBytes = 256 * 1024;
      final length = file.lengthSync();
      Uint8List bytes;
      if (length <= headerSliceBytes) {
        bytes = file.readAsBytesSync();
      } else {
        final raf = file.openSync();
        try {
          bytes = raf.readSync(headerSliceBytes);
        } finally {
          raf.closeSync();
        }
      }
      var header = _inspectHeader(bytes);
      if (header == null && length > headerSliceBytes) {
        bytes = file.readAsBytesSync();
        header = _inspectHeader(bytes);
      }
      if (header == null) return null;
      final orientation = _readExifOrientation(bytes);
      if (orientation != null && orientation >= 5 && orientation <= 8) {
        return (width: header.height, height: header.width);
      }
      return header;
    } on Object {
      return null;
    }
  }

  /// Inspects [bytes] header dimensions and, if the image is above the 30 MP
  /// pure-Dart decode threshold (up to [_hardMaxImagePixels]), decodes it via
  /// Flutter's native subsampled codec capped to [maxLongEdge].
  ///
  /// Throws [FormatException] immediately when header dimensions exceed the
  /// hard memory guard ([_hardMaxImagePixels]) or are invalid.
  /// Returns `null` when [bytes] is <= 30 MP and can be decoded directly in
  /// an isolate.
  static Future<({Uint8List rgba, int width, int height})?>
  trySubsampledDecodeToRgba(Uint8List bytes) async {
    final header = _inspectHeader(bytes);
    if (header == null) return null;
    final pixels = header.width * header.height;
    if (pixels > _hardMaxImagePixels) {
      throw const FormatException('Image dimensions are too large');
    }
    if (pixels <= _maxDirectDecodePixels) {
      return null;
    }

    // Account for EXIF 90/270-degree rotation so the long edge target aligns
    // with the oriented output produced by the native codec.
    var orientedWidth = header.width;
    var orientedHeight = header.height;
    final orientation = _readExifOrientation(bytes);
    if (orientation != null && orientation >= 5 && orientation <= 8) {
      orientedWidth = header.height;
      orientedHeight = header.width;
    }
    final targetWidth = orientedWidth >= orientedHeight ? maxLongEdge : null;
    final targetHeight = orientedHeight > orientedWidth ? maxLongEdge : null;

    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: targetWidth,
        targetHeight: targetHeight,
      );
      final frame = await codec.getNextFrame();
      image = frame.image;
      final byteData = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (byteData == null) {
        throw const FormatException('Unsupported image file');
      }
      return (
        rgba: byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        ),
        width: image.width,
        height: image.height,
      );
    } on FormatException {
      rethrow;
    } on Object {
      throw const FormatException('Unsupported image file');
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }

  Future<File> resolve(String relativePath) async {
    final normalizedRelative = validateRelativePath(relativePath);
    final root = await _root;
    final file = File(p.join(root.path, normalizedRelative));
    final normalizedRoot = p.normalize(root.path) + p.separator;
    if (!p.normalize(file.path).startsWith(normalizedRoot)) {
      throw ArgumentError('Path escapes the documents directory');
    }
    return file;
  }

  /// Validates and normalizes a path persisted in the database.
  ///
  /// Persisted paths are always POSIX-style relative paths, even on Windows.
  static String validateRelativePath(String relativePath) {
    if (relativePath.isEmpty ||
        p.isAbsolute(relativePath) ||
        relativePath.startsWith('/') ||
        relativePath.startsWith('\\') ||
        relativePath.contains(':')) {
      throw ArgumentError(
        'Photo paths must be relative to the documents directory',
      );
    }
    final normalized = p.posix.normalize(relativePath.replaceAll('\\', '/'));
    if (normalized == '.' ||
        normalized.startsWith('../') ||
        normalized == '..' ||
        normalized.contains('/../')) {
      throw ArgumentError('Photo path escapes the documents directory');
    }
    return normalized;
  }

  Future<int> storageBytes() async {
    final root = await _root;
    final directory = Directory(p.join(root.path, 'warang', 'photos'));
    if (!await directory.exists()) return 0;
    var total = 0;
    await for (final entity in directory.list(recursive: true)) {
      if (entity is File) total += await entity.length();
    }
    return total;
  }

  Future<StoredPhoto> storeBytesAsset(
    Uint8List bytes, {
    double cropOffset = 0.0,
    DateTime? now,
  }) async {
    return _storeDecoded(bytes, cropOffset: cropOffset, now: now);
  }

  /// Runs [action] after every earlier exclusive action has ended.
  ///
  /// The orphan sweep deletes files that no row names yet, which is what a
  /// photo is until its row is saved or its restore commits, so they take
  /// turns. [action] must not call this again, or it would wait for itself.
  Future<T> exclusive<T>(Future<T> Function() action) {
    // No finished future to start from: one made here would belong to whichever
    // zone built the store, which in a widget test never runs it.
    final previous = _lastExclusive;
    final result = previous == null ? action() : previous.then((_) => action());
    _lastExclusive = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<PhotoSweepResult> sweepOrphans(WarangDatabase database) =>
      exclusive(() => _sweepOrphans(database));

  Future<PhotoSweepResult> _sweepOrphans(WarangDatabase database) async {
    final activeRows = await database.photosDao.getActive();
    final liveRows = await database.photosDao.getLive();
    final liveIds = liveRows.map((row) => row.id).toSet();
    final validRows = <String>{};
    final invalidRows = <String>[];

    for (final row in activeRows) {
      final full = await _tryResolve(row.relPath);
      final thumb = await _tryResolve(row.thumbRelPath);
      final exists =
          full != null &&
          thumb != null &&
          await full.exists() &&
          await thumb.exists();
      if (liveIds.contains(row.id) && exists) {
        validRows.add(row.id);
      } else {
        invalidRows.add(row.id);
      }
    }

    if (invalidRows.isNotEmpty) {
      final now = DateTime.now();
      await database.transaction(() async {
        for (final id in invalidRows) {
          await database.photosDao.softDelete(id, now);
        }
      });
    }

    final referenced = <String>{};
    for (final row in liveRows) {
      if (!validRows.contains(row.id)) continue;
      referenced.add(validateRelativePath(row.relPath));
      referenced.add(validateRelativePath(row.thumbRelPath));
    }
    final activeProfile = await database.profilesDao.getActive();
    final avatarPath = activeProfile?.avatarRelPath;
    if (avatarPath != null && avatarPath.isNotEmpty) {
      try {
        referenced.add(validateRelativePath(avatarPath));
      } on ArgumentError {
        // Ignore malformed avatar path during orphan sweep.
      }
    }

    var deletedFiles = 0;
    final root = await _root;
    final sweepRoots = [
      Directory(p.join(root.path, 'warang', 'photos')),
      Directory(p.join(root.path, 'warang', 'profile')),
      // Left behind when the app was closed in the middle of a restore.
      Directory(p.joinAll([root.path, ...p.posix.split(restoreFolder)])),
    ];
    for (final sweepRoot in sweepRoots) {
      if (!await sweepRoot.exists()) continue;
      await for (final entity in sweepRoot.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        final relative = _relativePath(
          p.relative(entity.path, from: root.path),
        );
        if (referenced.contains(relative)) continue;
        try {
          await entity.delete();
          deletedFiles++;
        } on FileSystemException {
          // A concurrent cleanup or removable file should not abort startup.
        }
      }
    }
    return PhotoSweepResult(
      deletedFiles: deletedFiles,
      softDeletedRows: invalidRows.length,
    );
  }

  Future<StoredPhoto> _storeDecoded(
    Uint8List bytes, {
    double cropOffset = 0.0,
    DateTime? now,
  }) async {
    final clampedOffset = clampCropOffset(cropOffset);
    final subsampled = await trySubsampledDecodeToRgba(bytes);
    final encoded = subsampled != null
        ? await Isolate.run(
            () => _encodePhotoAndThumbFromRgba(
              subsampled.rgba,
              subsampled.width,
              subsampled.height,
              clampedOffset,
            ),
          )
        : await Isolate.run(() => _encodePhotoAndThumb(bytes, clampedOffset));
    final date = now ?? DateTime.now();
    final id = newId();
    final directory = p.posix.join(
      'warang',
      'photos',
      '${date.year}',
      date.month.toString().padLeft(2, '0'),
    );
    final relative = _relativePath(p.posix.join(directory, '$id.jpg'));
    final thumbRelative = _relativePath(
      p.posix.join(directory, 'thumbs', '$id.jpg'),
    );
    final destination = await resolve(relative);
    final thumbDestination = await resolve(thumbRelative);
    await destination.parent.create(recursive: true);
    await thumbDestination.parent.create(recursive: true);
    try {
      await destination.writeAsBytes(encoded.fullBytes, flush: true);
      await thumbDestination.writeAsBytes(encoded.thumbBytes, flush: true);
    } on Exception {
      await _deleteIfExists(destination);
      await _deleteIfExists(thumbDestination);
      rethrow;
    }
    return StoredPhoto(
      relPath: relative,
      thumbRelPath: thumbRelative,
      width: encoded.width,
      height: encoded.height,
      bytes: encoded.fullBytes.length,
      cropOffset: clampedOffset,
    );
  }

  Future<File?> _tryResolve(String path) async {
    try {
      return await resolve(path);
    } on ArgumentError {
      return null;
    }
  }

  /// Removes both files of a photo that never became part of a moment.
  Future<void> discard(StoredPhoto photo) async {
    await _deleteIfExists(await resolve(photo.relPath));
    await _deleteIfExists(await resolve(photo.thumbRelPath));
  }

  Future<void> _deleteIfExists(File file) async {
    if (await file.exists()) await file.delete();
  }

  String _relativePath(String path) => validateRelativePath(path);
}

({int width, int height})? _inspectHeader(Uint8List bytes) {
  img.DecodeInfo? info;
  try {
    info = img.findDecoderForData(bytes)?.startDecode(bytes);
  } on Exception {
    throw const FormatException('Unsupported image file');
  } on RangeError {
    throw const FormatException('Unsupported image file');
  }
  if (info == null) return null;
  if (info.width <= 0 || info.height <= 0) {
    throw const FormatException('Unsupported image file');
  }
  return (width: info.width, height: info.height);
}

int? _readExifOrientation(Uint8List bytes) {
  try {
    final exif = img.decodeJpgExif(bytes);
    if (exif != null && exif.imageIfd.hasOrientation) {
      return exif.imageIfd.orientation;
    }
  } on Object {
    // Non-JPEG or missing EXIF falls back to unrotated header dimensions.
  }
  return null;
}

Uint8List _encodeAvatarBytes(Uint8List bytes) {
  final decoded = _decodeChecked(bytes);
  final normalized = _resizeForLongEdge(decoded, PhotoStore.maxLongEdge);
  return Uint8List.fromList(
    img.encodeJpg(normalized, quality: PhotoStore.jpegQuality),
  );
}

Uint8List _encodeAvatarFromRgba(Uint8List rgba, int width, int height) {
  final decoded = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  final normalized = _resizeForLongEdge(decoded, PhotoStore.maxLongEdge);
  return Uint8List.fromList(
    img.encodeJpg(normalized, quality: PhotoStore.jpegQuality),
  );
}

({Uint8List fullBytes, Uint8List thumbBytes, int width, int height})
_encodePhotoAndThumb(Uint8List bytes, double cropOffset) {
  final decoded = _decodeChecked(bytes);
  return _encodeNormalizedPhotoAndThumb(decoded, cropOffset);
}

({Uint8List fullBytes, Uint8List thumbBytes, int width, int height})
_encodePhotoAndThumbFromRgba(
  Uint8List rgba,
  int width,
  int height,
  double cropOffset,
) {
  final decoded = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return _encodeNormalizedPhotoAndThumb(decoded, cropOffset);
}

({Uint8List fullBytes, Uint8List thumbBytes, int width, int height})
_encodeNormalizedPhotoAndThumb(img.Image decoded, double cropOffset) {
  final normalized = _resizeForLongEdge(decoded, PhotoStore.maxLongEdge);
  final fullBytes = Uint8List.fromList(
    img.encodeJpg(normalized, quality: PhotoStore.jpegQuality),
  );
  final cropRect = computeSquareCropRect(
    width: normalized.width,
    height: normalized.height,
    cropOffset: cropOffset,
  );
  final cropped = img.copyCrop(
    normalized,
    x: cropRect.left,
    y: cropRect.top,
    width: cropRect.size,
    height: cropRect.size,
  );
  final thumbnail = cropped.width > PhotoStore.squareThumbnailEdge
      ? img.copyResize(
          cropped,
          width: PhotoStore.squareThumbnailEdge,
          height: PhotoStore.squareThumbnailEdge,
        )
      : cropped;
  final thumbBytes = Uint8List.fromList(
    img.encodeJpg(thumbnail, quality: PhotoStore.jpegQuality),
  );
  return (
    fullBytes: fullBytes,
    thumbBytes: thumbBytes,
    width: normalized.width,
    height: normalized.height,
  );
}

img.Image _decodeChecked(Uint8List bytes) {
  final header = _inspectHeader(bytes);
  if (header != null && header.width * header.height > _maxDirectDecodePixels) {
    throw const FormatException('Image dimensions are too large');
  }
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } on Exception {
    throw const FormatException('Unsupported image file');
  } on RangeError {
    throw const FormatException('Unsupported image file');
  }
  if (decoded == null) throw const FormatException('Unsupported image file');
  if (decoded.width * decoded.height > _maxDirectDecodePixels) {
    throw const FormatException('Image dimensions are too large');
  }
  return img.bakeOrientation(decoded);
}

img.Image _resizeForLongEdge(img.Image source, int longEdge) {
  final currentLongEdge = source.width > source.height
      ? source.width
      : source.height;
  if (currentLongEdge <= longEdge) return source.clone();
  if (source.width >= source.height) {
    return img.copyResize(source, width: longEdge);
  }
  return img.copyResize(source, height: longEdge);
}
