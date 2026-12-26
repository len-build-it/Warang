import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warang/core/snap_crop.dart';

void main() {
  group('clampCropOffset', () {
    test('clamps finite values to [-1.0, 1.0] and resets non-finite to 0', () {
      expect(clampCropOffset(0.0), 0.0);
      expect(clampCropOffset(-0.45), -0.45);
      expect(clampCropOffset(0.75), 0.75);
      expect(clampCropOffset(-2.5), -1.0);
      expect(clampCropOffset(3.2), 1.0);
      expect(clampCropOffset(double.nan), 0.0);
      expect(clampCropOffset(double.infinity), 0.0);
      expect(clampCropOffset(double.negativeInfinity), 0.0);
    });
  });

  group('computeSquareCropRect', () {
    test('portrait 3:4 maps -1 to top, 0 to centre, +1 to bottom', () {
      expect(
        computeSquareCropRect(width: 1500, height: 2000, cropOffset: -1.0),
        const SquareCropRect(left: 0, top: 0, size: 1500),
      );
      expect(
        computeSquareCropRect(width: 1500, height: 2000, cropOffset: 0.0),
        const SquareCropRect(left: 0, top: 250, size: 1500),
      );
      expect(
        computeSquareCropRect(width: 1500, height: 2000, cropOffset: 1.0),
        const SquareCropRect(left: 0, top: 500, size: 1500),
      );
      expect(
        computeSquareCropRect(width: 1500, height: 2000, cropOffset: 0.5),
        const SquareCropRect(left: 0, top: 375, size: 1500),
      );
    });

    test('landscape 4:3 maps -1 to left, 0 to centre, +1 to right', () {
      expect(
        computeSquareCropRect(width: 2000, height: 1500, cropOffset: -1.0),
        const SquareCropRect(left: 0, top: 0, size: 1500),
      );
      expect(
        computeSquareCropRect(width: 2000, height: 1500, cropOffset: 0.0),
        const SquareCropRect(left: 250, top: 0, size: 1500),
      );
      expect(
        computeSquareCropRect(width: 2000, height: 1500, cropOffset: 1.0),
        const SquareCropRect(left: 500, top: 0, size: 1500),
      );
    });

    test('square image ignores offset and returns full square', () {
      expect(
        computeSquareCropRect(width: 1080, height: 1080, cropOffset: -0.8),
        const SquareCropRect(left: 0, top: 0, size: 1080),
      );
      expect(
        computeSquareCropRect(width: 1080, height: 1080, cropOffset: 0.9),
        const SquareCropRect(left: 0, top: 0, size: 1080),
      );
    });

    test('rejects non-positive dimensions', () {
      expect(
        () => computeSquareCropRect(width: 0, height: 100),
        throwsArgumentError,
      );
      expect(
        () => computeSquareCropRect(width: 100, height: -5),
        throwsArgumentError,
      );
    });
  });

  group('snapAlignment', () {
    test(
      'aligns along vertical axis for portrait and horizontal for landscape',
      () {
        expect(
          snapAlignment(width: 1500, height: 2000, cropOffset: -0.6),
          const Alignment(0.0, -0.6),
        );
        expect(
          snapAlignment(width: 2000, height: 1500, cropOffset: 0.4),
          const Alignment(0.4, 0.0),
        );
        expect(
          snapAlignment(width: 1000, height: 1000, cropOffset: 0.7),
          Alignment.center,
        );
        expect(
          snapAlignment(width: 0, height: 0, cropOffset: 0.7),
          Alignment.center,
        );
      },
    );
  });

  group('applyReframeDrag', () {
    test('tracks finger 1:1 along portrait vertical slack and clamps', () {
      // 3:4 portrait in a 300 dp square has 100 dp total vertical slack
      // (50 dp above and 50 dp below centre).
      // Dragging finger down (+50 dp) brings the top edge into view (-1.0).
      expect(
        applyReframeDrag(
          currentOffset: 0.0,
          deltaPx: 50.0,
          viewportSide: 300.0,
          width: 1500,
          height: 2000,
        ),
        closeTo(-1.0, 1e-6),
      );
      // Dragging finger up (-25 dp) shifts halfway toward the bottom (+0.5).
      expect(
        applyReframeDrag(
          currentOffset: 0.0,
          deltaPx: -25.0,
          viewportSide: 300.0,
          width: 1500,
          height: 2000,
        ),
        closeTo(0.5, 1e-6),
      );
      // Overshoot clamps cleanly to [-1.0, 1.0].
      expect(
        applyReframeDrag(
          currentOffset: 0.5,
          deltaPx: -500.0,
          viewportSide: 300.0,
          width: 1500,
          height: 2000,
        ),
        1.0,
      );
    });

    test('tracks finger 1:1 along landscape horizontal slack', () {
      expect(
        applyReframeDrag(
          currentOffset: 0.0,
          deltaPx: 50.0,
          viewportSide: 300.0,
          width: 2000,
          height: 1500,
        ),
        closeTo(-1.0, 1e-6),
      );
    });

    test('is a no-op for square images or invalid viewport', () {
      expect(
        applyReframeDrag(
          currentOffset: 0.2,
          deltaPx: 40.0,
          viewportSide: 300.0,
          width: 1000,
          height: 1000,
        ),
        0.2,
      );
      expect(
        applyReframeDrag(
          currentOffset: 0.2,
          deltaPx: 40.0,
          viewportSide: 0.0,
          width: 1500,
          height: 2000,
        ),
        0.2,
      );
      expect(canReframe(width: 1000, height: 1000), isFalse);
      expect(canReframe(width: 1500, height: 2000), isTrue);
      expect(isPortraitPhoto(width: 1500, height: 2000), isTrue);
      expect(isPortraitPhoto(width: 2000, height: 1500), isFalse);
    });
  });
}
