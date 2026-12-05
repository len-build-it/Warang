import 'dart:math' as math;

import 'package:flutter/painting.dart' show Alignment;

/// Pixel rectangle of the 1:1 square window inside an orientation-baked photo.
class SquareCropRect {
  const SquareCropRect({
    required this.left,
    required this.top,
    required this.size,
  });

  final int left;
  final int top;
  final int size;

  @override
  bool operator ==(Object other) =>
      other is SquareCropRect &&
      other.left == left &&
      other.top == top &&
      other.size == size;

  @override
  int get hashCode => Object.hash(left, top, size);

  @override
  String toString() => 'SquareCropRect(left: $left, top: $top, size: $size)';
}

/// Clamps [offset] to `[-1.0, 1.0]`, falling back to `0.0` for non-finite
/// values.
double clampCropOffset(double offset) {
  if (!offset.isFinite) return 0.0;
  return offset.clamp(-1.0, 1.0);
}

/// Whether an image of pixel size ([width], [height]) has slack to reframe
/// inside a 1:1 square.
bool canReframe({required int width, required int height}) =>
    width > 0 && height > 0 && width != height;

/// Whether an image is taller than it is wide (vertical reframe axis).
bool isPortraitPhoto({required int width, required int height}) =>
    height > width;

/// Computes the exact pixel square inside an orientation-baked image of
/// ([width], [height]) for [cropOffset] in `[-1.0, 1.0]`.
///
/// For portrait images (`height > width`), `-1.0` aligns to the top edge,
/// `0.0` centres vertically, and `+1.0` aligns to the bottom edge.
/// For landscape images (`width > height`), `-1.0` aligns to the left edge,
/// `0.0` centres horizontally, and `+1.0` aligns to the right edge.
SquareCropRect computeSquareCropRect({
  required int width,
  required int height,
  double cropOffset = 0.0,
}) {
  if (width <= 0 || height <= 0) {
    throw ArgumentError(
      'Image dimensions must be positive (got ${width}x$height)',
    );
  }
  final clamped = clampCropOffset(cropOffset);
  final side = math.min(width, height);
  if (height > width) {
    final slack = height - side;
    final top = ((clamped + 1.0) * 0.5 * slack).round().clamp(0, slack);
    return SquareCropRect(left: 0, top: top, size: side);
  }
  if (width > height) {
    final slack = width - side;
    final left = ((clamped + 1.0) * 0.5 * slack).round().clamp(0, slack);
    return SquareCropRect(left: left, top: 0, size: side);
  }
  return SquareCropRect(left: 0, top: 0, size: side);
}

/// Returns the [Alignment] for [BoxFit.cover] inside a 1:1 square container so
/// Flutter displays the exact pixel slice returned by [computeSquareCropRect].
Alignment snapAlignment({
  required int width,
  required int height,
  double cropOffset = 0.0,
}) {
  if (!canReframe(width: width, height: height)) return Alignment.center;
  final clamped = clampCropOffset(cropOffset);
  if (height > width) return Alignment(0.0, clamped);
  return Alignment(clamped, 0.0);
}

/// Applies a finger drag of [deltaPx] logical pixels along the photo's long
/// axis inside a square viewport of side [viewportSide], returning the updated
/// clamped crop offset with 1:1 finger tracking.
double applyReframeDrag({
  required double currentOffset,
  required double deltaPx,
  required double viewportSide,
  required int width,
  required int height,
}) {
  final current = clampCropOffset(currentOffset);
  if (viewportSide <= 0 ||
      !deltaPx.isFinite ||
      !canReframe(width: width, height: height)) {
    return current;
  }
  final ratio = height > width ? height / width : width / height;
  final slack = viewportSide * (ratio - 1.0);
  if (slack <= 0) return current;
  return clampCropOffset(current - (2.0 * deltaPx) / slack);
}
