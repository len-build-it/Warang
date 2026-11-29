// Generates lib/features/maya/rig/maya_paths.g.dart from assets/maya/body.png.
//
// Run from the repository root:
//   dart run tool/maya/trace.dart
//
// Pure Dart using the already-installed `image` package: zero new app
// dependencies, zero Node/potrace required, and deterministic output.
import 'dart:io';

import 'package:image/image.dart' as img;

class _Pt {
  const _Pt(this.x, this.y);
  final double x;
  final double y;
}

sealed class _Cmd {
  const _Cmd();
  String toDart();
}

class _M extends _Cmd {
  const _M(this.x, this.y);
  final double x, y;
  @override
  String toDart() => 'MayaPathCmd.moveTo(${_f(x)}, ${_f(y)})';
}

class _L extends _Cmd {
  const _L(this.x, this.y);
  final double x, y;
  @override
  String toDart() => 'MayaPathCmd.lineTo(${_f(x)}, ${_f(y)})';
}

class _C extends _Cmd {
  const _C(this.x1, this.y1, this.x2, this.y2, this.x3, this.y3);
  final double x1, y1, x2, y2, x3, y3;
  @override
  String toDart() =>
      'MayaPathCmd.cubicTo(${_f(x1)}, ${_f(y1)}, ${_f(x2)}, ${_f(y2)}, ${_f(x3)}, ${_f(y3)})';
}

class _Q extends _Cmd {
  const _Q(this.x1, this.y1, this.x2, this.y2);
  final double x1, y1, x2, y2;
  @override
  String toDart() =>
      'MayaPathCmd.quadTo(${_f(x1)}, ${_f(y1)}, ${_f(x2)}, ${_f(y2)})';
}

class _Oval extends _Cmd {
  const _Oval(this.cx, this.cy, this.rx, this.ry);
  final double cx, cy, rx, ry;
  @override
  String toDart() =>
      'MayaPathCmd.oval(${_f(cx)}, ${_f(cy)}, ${_f(rx)}, ${_f(ry)})';
}

class _RRect extends _Cmd {
  const _RRect(this.left, this.top, this.width, this.height, this.radius);
  final double left, top, width, height, radius;
  @override
  String toDart() =>
      'MayaPathCmd.rrect(${_f(left)}, ${_f(top)}, ${_f(width)}, ${_f(height)}, ${_f(radius)})';
}

class _Z extends _Cmd {
  const _Z();
  @override
  String toDart() => 'MayaPathCmd.close()';
}

class _Shape {
  const _Shape({
    required this.commands,
    this.fillHex,
    this.strokeHex,
    this.strokeWidth = 6.0,
  });

  final List<_Cmd> commands;
  final int? fillHex;
  final int? strokeHex;
  final double strokeWidth;
}

class _Part {
  const _Part({required this.id, required this.pivot, required this.shapes});

  final String id;
  final _Pt pivot;
  final List<_Shape> shapes;
}

String _f(double value) {
  final s = value.toStringAsFixed(2);
  if (s.endsWith('.00')) return s.substring(0, s.length - 3);
  if (s.endsWith('0')) return s.substring(0, s.length - 1);
  return s;
}

String _hex(int value) =>
    '0x${value.toRadixString(16).toUpperCase().padLeft(8, '0')}';

int _sampleRgb(img.Image source, int x, int y) {
  final p = source.getPixel(x, y);
  final r = p.r.toInt().clamp(0, 255);
  final g = p.g.toInt().clamp(0, 255);
  final b = p.b.toInt().clamp(0, 255);
  return (0xFF << 24) | (r << 16) | (g << 8) | b;
}

void main() {
  final sourceFile = File('assets/maya/body.png');
  if (!sourceFile.existsSync()) {
    stderr.writeln('Missing assets/maya/body.png');
    exit(2);
  }
  final decoded = img.decodePng(sourceFile.readAsBytesSync());
  if (decoded == null) {
    stderr.writeln('Failed to decode assets/maya/body.png');
    exit(2);
  }

  // Sample exact reference colours directly from assets/maya/body.png.
  final outline = _sampleRgb(decoded, 180, 18); // #070503
  final headCap = _sampleRgb(decoded, 195, 55); // #77462B
  final bodyCaramel = _sampleRgb(decoded, 95, 195); // #AC6E3A
  final wingCaramel = _sampleRgb(decoded, 280, 140); // #AE713B
  final bellyCream = _sampleRgb(decoded, 165, 220); // #EEDBBE
  final cheekBrown = _sampleRgb(decoded, 118, 102); // #503520
  final tailBrown = _sampleRgb(decoded, 285, 235); // #774629
  final beakGrey = _sampleRgb(decoded, 173, 86); // #51504A
  final mouthDark = _sampleRgb(decoded, 167, 102); // #58110B
  final tongueCoral = _sampleRgb(decoded, 172, 116); // #DE6461
  final cameraSilver = _sampleRgb(decoded, 65, 18); // #DEDCDD
  final cameraBody = _sampleRgb(decoded, 36, 52); // #41413D
  const white = 0xFFFFFFFF;
  const amberProp = 0xFFD99430;
  const dagatProp = 0xFF2D7A8A;
  const gumamelaProp = 0xFFC94A5A;

  // All coordinates are in the 360 x 293 canvas of assets/maya/body.png.
  // Hidden regions under the wings and head are filled cleanly so animation
  // rotations never expose seams.
  final parts = <_Part>[
    _Part(
      id: 'tail',
      pivot: const _Pt(262, 224),
      shapes: [
        _Shape(
          fillHex: tailBrown,
          strokeHex: outline,
          strokeWidth: 6.5,
          commands: const [
            _M(254, 212),
            _C(284, 200, 314, 194, 323, 206),
            _C(329, 216, 318, 232, 304, 238),
            _C(313, 245, 312, 260, 296, 266),
            _C(276, 272, 250, 264, 244, 246),
            _Z(),
          ],
        ),
      ],
    ),
    _Part(
      id: 'leftWing',
      pivot: const _Pt(96, 150),
      shapes: [
        _Shape(
          fillHex: wingCaramel,
          strokeHex: outline,
          strokeWidth: 6.5,
          commands: const [
            _M(108, 134),
            _C(86, 120, 68, 92, 50, 74),
            _C(36, 58, 22, 50, 12, 58),
            _C(2, 68, 4, 86, 18, 102),
            _C(26, 112, 30, 128, 46, 146),
            _C(62, 162, 82, 174, 102, 176),
            _Z(),
          ],
        ),
      ],
    ),
    _Part(
      id: 'camera',
      pivot: const _Pt(58, 52),
      shapes: [
        // Top shutter button + viewfinder bump
        _Shape(
          fillHex: cameraBody,
          strokeHex: outline,
          strokeWidth: 5.5,
          commands: const [_RRect(14, 7, 24, 14, 5)],
        ),
        _Shape(
          fillHex: cameraSilver,
          strokeHex: outline,
          strokeWidth: 5.5,
          commands: const [
            _M(10, 19),
            _L(52, 12),
            _L(60, 4),
            _L(88, 3),
            _L(96, 11),
            _L(105, 13),
            _C(112, 14, 115, 20, 115, 28),
            _L(114, 74),
            _C(114, 81, 108, 86, 101, 87),
            _L(24, 96),
            _C(16, 97, 11, 91, 10, 83),
            _L(7, 29),
            _C(6, 23, 8, 20, 10, 19),
            _Z(),
          ],
        ),
        // Dark middle grip band
        _Shape(
          fillHex: cameraBody,
          strokeHex: outline,
          strokeWidth: 4.5,
          commands: const [
            _M(9, 36),
            _L(113, 24),
            _L(114, 72),
            _L(12, 84),
            _Z(),
          ],
        ),
        // Flash dot
        _Shape(
          fillHex: white,
          strokeHex: outline,
          strokeWidth: 4.0,
          commands: const [_Oval(32, 34, 7, 7)],
        ),
        // Outer lens ring
        _Shape(
          fillHex: cameraSilver,
          strokeHex: outline,
          strokeWidth: 5.0,
          commands: const [_Oval(72, 52, 26, 26)],
        ),
        // Inner dark lens
        _Shape(
          fillHex: outline,
          strokeHex: outline,
          strokeWidth: 3.0,
          commands: const [_Oval(73, 52, 16, 16)],
        ),
        // Lens reflection
        const _Shape(fillHex: white, commands: [_Oval(78, 46, 5, 5)]),
      ],
    ),
    _Part(
      id: 'body',
      pivot: const _Pt(176, 192),
      shapes: [
        _Shape(
          fillHex: bodyCaramel,
          strokeHex: outline,
          strokeWidth: 7.0,
          commands: const [
            _M(176, 106),
            _C(238, 106, 278, 142, 276, 198),
            _C(274, 248, 232, 278, 172, 278),
            _C(112, 278, 80, 244, 82, 194),
            _C(84, 142, 118, 106, 176, 106),
            _Z(),
          ],
        ),
      ],
    ),
    _Part(
      id: 'belly',
      pivot: const _Pt(156, 206),
      shapes: [
        _Shape(
          fillHex: bellyCream,
          commands: const [
            _M(154, 142),
            _C(194, 144, 214, 176, 210, 214),
            _C(206, 250, 178, 266, 148, 260),
            _C(116, 254, 96, 224, 98, 188),
            _C(100, 154, 122, 140, 154, 142),
            _Z(),
          ],
        ),
      ],
    ),
    const _Part(
      id: 'bellyW',
      pivot: _Pt(148, 184),
      shapes: [
        _Shape(
          strokeHex: white,
          strokeWidth: 11.0,
          commands: [
            _M(128, 164),
            _L(132, 202),
            _L(148, 184),
            _L(156, 204),
            _L(172, 174),
          ],
        ),
      ],
    ),
    _Part(
      id: 'rightWing',
      pivot: const _Pt(246, 156),
      shapes: [
        _Shape(
          fillHex: wingCaramel,
          strokeHex: outline,
          strokeWidth: 6.5,
          commands: const [
            _M(232, 144),
            _C(262, 124, 294, 88, 316, 48),
            _C(324, 34, 338, 34, 342, 48),
            _C(344, 58, 336, 72, 326, 84),
            _C(342, 74, 356, 80, 355, 94),
            _C(354, 108, 340, 120, 326, 130),
            _C(342, 124, 352, 134, 346, 148),
            _C(336, 168, 304, 186, 268, 194),
            _C(246, 198, 232, 186, 228, 168),
            _Z(),
          ],
        ),
      ],
    ),
    _Part(
      id: 'leftFoot',
      pivot: const _Pt(82, 236),
      shapes: [
        _Shape(
          fillHex: white,
          strokeHex: outline,
          strokeWidth: 6.0,
          commands: const [
            _M(88, 226),
            _L(74, 206),
            _C(66, 196, 52, 202, 56, 214),
            _L(64, 226),
            _L(46, 220),
            _C(36, 218, 32, 230, 42, 236),
            _L(62, 244),
            _L(68, 260),
            _C(72, 270, 86, 266, 84, 254),
            _L(82, 240),
            _L(94, 234),
            _Z(),
          ],
        ),
      ],
    ),
    _Part(
      id: 'rightFoot',
      pivot: const _Pt(194, 252),
      shapes: [
        _Shape(
          fillHex: white,
          strokeHex: outline,
          strokeWidth: 6.0,
          commands: const [
            _M(196, 238),
            _L(184, 238),
            _C(174, 238, 170, 248, 178, 256),
            _L(188, 266),
            _L(188, 282),
            _C(188, 292, 202, 292, 204, 282),
            _L(208, 266),
            _L(218, 256),
            _C(224, 248, 216, 238, 206, 242),
            _L(200, 246),
            _Z(),
          ],
        ),
      ],
    ),
    _Part(
      id: 'head',
      pivot: const _Pt(186, 128),
      shapes: [
        // Full head silhouette filled with cream face
        _Shape(
          fillHex: bellyCream,
          strokeHex: outline,
          strokeWidth: 7.0,
          commands: const [
            _M(192, 16),
            _C(246, 16, 274, 58, 270, 104),
            _C(266, 146, 232, 162, 184, 160),
            _C(134, 158, 104, 134, 108, 92),
            _C(112, 46, 144, 16, 192, 16),
            _Z(),
          ],
        ),
        // Dark brown crown cap over top of head
        _Shape(
          fillHex: headCap,
          strokeHex: outline,
          strokeWidth: 7.0,
          commands: const [
            _M(192, 16),
            _C(244, 16, 272, 54, 270, 96),
            _C(254, 78, 234, 62, 214, 62),
            _C(196, 62, 186, 74, 176, 74),
            _C(164, 74, 156, 56, 140, 54),
            _C(126, 52, 116, 64, 110, 78),
            _C(118, 38, 148, 16, 192, 16),
            _Z(),
          ],
        ),
      ],
    ),
    _Part(
      id: 'cheeks',
      pivot: const _Pt(176, 112),
      shapes: [
        _Shape(fillHex: cheekBrown, commands: const [_Oval(122, 100, 14, 16)]),
        _Shape(fillHex: cheekBrown, commands: const [_Oval(226, 118, 19, 18)]),
      ],
    ),
    _Part(
      id: 'eyesHappy',
      pivot: const _Pt(180, 82),
      shapes: [
        _Shape(
          strokeHex: outline,
          strokeWidth: 6.5,
          commands: const [_M(130, 78), _Q(142, 64, 152, 76)],
        ),
        _Shape(
          strokeHex: outline,
          strokeWidth: 6.5,
          commands: const [_M(200, 86), _Q(214, 74, 224, 88)],
        ),
      ],
    ),
    _Part(
      id: 'eyesOpen',
      pivot: const _Pt(180, 82),
      shapes: [
        _Shape(fillHex: outline, commands: const [_Oval(142, 78, 8.5, 9.5)]),
        const _Shape(fillHex: white, commands: [_Oval(145, 75, 3.0, 3.0)]),
        _Shape(fillHex: outline, commands: const [_Oval(212, 86, 8.5, 9.5)]),
        const _Shape(fillHex: white, commands: [_Oval(215, 83, 3.0, 3.0)]),
      ],
    ),
    _Part(
      id: 'eyesClosed',
      pivot: const _Pt(180, 82),
      shapes: [
        _Shape(
          strokeHex: outline,
          strokeWidth: 5.5,
          commands: const [_M(130, 78), _Q(142, 86, 152, 78)],
        ),
        _Shape(
          strokeHex: outline,
          strokeWidth: 5.5,
          commands: const [_M(200, 86), _Q(212, 94, 224, 86)],
        ),
      ],
    ),
    _Part(
      id: 'eyesSwirl',
      pivot: const _Pt(180, 82),
      shapes: [
        _Shape(
          strokeHex: outline,
          strokeWidth: 4.5,
          commands: const [
            _M(142, 78),
            _C(146, 74, 150, 78, 146, 82),
            _C(140, 86, 134, 80, 136, 74),
            _C(138, 68, 148, 68, 152, 76),
          ],
        ),
        _Shape(
          strokeHex: outline,
          strokeWidth: 4.5,
          commands: const [
            _M(212, 86),
            _C(216, 82, 220, 86, 216, 90),
            _C(210, 94, 204, 88, 206, 82),
            _C(208, 76, 218, 76, 222, 84),
          ],
        ),
      ],
    ),
    _Part(
      id: 'beakOpen',
      pivot: const _Pt(174, 92),
      shapes: [
        // Open mouth cavity
        _Shape(
          fillHex: mouthDark,
          strokeHex: outline,
          strokeWidth: 5.5,
          commands: const [
            _M(156, 96),
            _L(194, 100),
            _C(190, 122, 174, 136, 164, 132),
            _C(156, 128, 154, 112, 156, 96),
            _Z(),
          ],
        ),
        // Coral tongue inside mouth
        _Shape(
          fillHex: tongueCoral,
          strokeHex: outline,
          strokeWidth: 3.5,
          commands: const [
            _M(162, 126),
            _C(164, 112, 176, 108, 184, 114),
            _C(180, 126, 170, 132, 162, 126),
            _Z(),
          ],
        ),
        // Upper grey beak
        _Shape(
          fillHex: beakGrey,
          strokeHex: outline,
          strokeWidth: 5.5,
          commands: const [
            _M(148, 92),
            _Q(174, 68, 198, 96),
            _Q(174, 102, 148, 92),
            _Z(),
          ],
        ),
      ],
    ),
    _Part(
      id: 'beakClosed',
      pivot: const _Pt(174, 92),
      shapes: [
        _Shape(
          fillHex: beakGrey,
          strokeHex: outline,
          strokeWidth: 5.5,
          commands: const [
            _M(150, 92),
            _Q(174, 72, 196, 96),
            _Q(174, 106, 150, 92),
            _Z(),
          ],
        ),
      ],
    ),
    // Context & celebration props
    _Part(
      id: 'propBag',
      pivot: const _Pt(64, 96),
      shapes: [
        _Shape(
          fillHex: amberProp,
          strokeHex: outline,
          strokeWidth: 5.0,
          commands: const [_RRect(34, 66, 58, 46, 10)],
        ),
        _Shape(
          strokeHex: outline,
          strokeWidth: 5.0,
          commands: const [_M(50, 66), _Q(63, 48, 76, 66)],
        ),
        _Shape(
          fillHex: dagatProp,
          strokeHex: outline,
          strokeWidth: 3.5,
          commands: const [_RRect(46, 80, 34, 16, 4)],
        ),
      ],
    ),
    _Part(
      id: 'propPostcard',
      pivot: const _Pt(64, 88),
      shapes: [
        _Shape(
          fillHex: white,
          strokeHex: outline,
          strokeWidth: 5.0,
          commands: const [_RRect(28, 58, 70, 50, 6)],
        ),
        _Shape(
          fillHex: gumamelaProp,
          strokeHex: outline,
          strokeWidth: 3.0,
          commands: const [_RRect(74, 66, 16, 18, 2)],
        ),
        _Shape(
          strokeHex: outline,
          strokeWidth: 3.5,
          commands: const [
            _M(38, 76),
            _L(66, 76),
            _M(38, 88),
            _L(66, 88),
            _M(38, 98),
            _L(56, 98),
          ],
        ),
      ],
    ),
    _Part(
      id: 'propBinoculars',
      pivot: const _Pt(176, 84),
      shapes: [
        _Shape(
          fillHex: cameraBody,
          strokeHex: outline,
          strokeWidth: 5.0,
          commands: const [_RRect(156, 74, 40, 14, 4)],
        ),
        _Shape(
          fillHex: dagatProp,
          strokeHex: outline,
          strokeWidth: 5.0,
          commands: const [_Oval(146, 82, 18, 18)],
        ),
        _Shape(
          fillHex: dagatProp,
          strokeHex: outline,
          strokeWidth: 5.0,
          commands: const [_Oval(208, 86, 18, 18)],
        ),
        const _Shape(
          fillHex: white,
          commands: [_Oval(142, 76, 5, 5), _Oval(204, 80, 5, 5)],
        ),
      ],
    ),
    _Part(
      id: 'propNightcap',
      pivot: const _Pt(194, 24),
      shapes: [
        _Shape(
          fillHex: dagatProp,
          strokeHex: outline,
          strokeWidth: 5.5,
          commands: const [
            _M(136, 40),
            _C(156, 4, 224, 0, 256, 36),
            _C(272, 52, 286, 66, 282, 80),
            _C(268, 66, 248, 56, 232, 48),
            _C(204, 34, 166, 32, 136, 40),
            _Z(),
          ],
        ),
        _Shape(
          fillHex: white,
          strokeHex: outline,
          strokeWidth: 4.5,
          commands: const [_Oval(282, 82, 11, 11)],
        ),
      ],
    ),
    _Part(
      id: 'propPartyHat',
      pivot: const _Pt(192, 22),
      shapes: [
        _Shape(
          fillHex: gumamelaProp,
          strokeHex: outline,
          strokeWidth: 5.5,
          commands: const [
            _M(154, 36),
            _L(194, -22),
            _L(232, 40),
            _Q(192, 28, 154, 36),
            _Z(),
          ],
        ),
        _Shape(
          fillHex: amberProp,
          strokeHex: outline,
          strokeWidth: 4.5,
          commands: const [_Oval(194, -24, 10, 10)],
        ),
      ],
    ),
  ];

  final out = StringBuffer()
    ..writeln('// GENERATED CODE - DO NOT MODIFY BY HAND')
    ..writeln('// Generated by: dart run tool/maya/trace.dart')
    ..writeln(
      '// Source: assets/maya/body.png (${decoded.width}x${decoded.height})',
    )
    ..writeln()
    ..writeln("import 'dart:ui';")
    ..writeln()
    ..writeln('/// Reference canvas dimensions of the traced Gala vector rig.')
    ..writeln('abstract final class MayaArtCanvas {')
    ..writeln('  static const double width = ${decoded.width}.0;')
    ..writeln('  static const double height = ${decoded.height}.0;')
    ..writeln('}')
    ..writeln()
    ..writeln('/// Every articulated body part, expression, and prop of Gala.')
    ..writeln('enum MayaPartId {');

  for (final part in parts) {
    out.writeln('  ${part.id},');
  }
  out
    ..writeln('}')
    ..writeln()
    ..writeln(
      '/// One path drawing instruction in [MayaArtCanvas] coordinates.',
    )
    ..writeln('class MayaPathCmd {')
    ..writeln(
      '  const MayaPathCmd._(this.op, [this.a = 0, this.b = 0, this.c = 0, this.d = 0, this.e = 0, this.f = 0]);',
    )
    ..writeln(
      '  const MayaPathCmd.moveTo(double x, double y) : this._(0, x, y);',
    )
    ..writeln(
      '  const MayaPathCmd.lineTo(double x, double y) : this._(1, x, y);',
    )
    ..writeln(
      '  const MayaPathCmd.cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) : this._(2, x1, y1, x2, y2, x3, y3);',
    )
    ..writeln(
      '  const MayaPathCmd.quadTo(double x1, double y1, double x2, double y2) : this._(3, x1, y1, x2, y2);',
    )
    ..writeln(
      '  const MayaPathCmd.oval(double cx, double cy, double rx, double ry) : this._(4, cx, cy, rx, ry);',
    )
    ..writeln(
      '  const MayaPathCmd.rrect(double left, double top, double width, double height, double radius) : this._(5, left, top, width, height, radius);',
    )
    ..writeln('  const MayaPathCmd.close() : this._(6);')
    ..writeln()
    ..writeln('  final int op;')
    ..writeln('  final double a, b, c, d, e, f;')
    ..writeln('}')
    ..writeln()
    ..writeln('/// One styled vector shape inside a [MayaPartSpec].')
    ..writeln('class MayaShapeSpec {')
    ..writeln('  const MayaShapeSpec({')
    ..writeln('    required this.commands,')
    ..writeln('    this.fillHex,')
    ..writeln('    this.strokeHex,')
    ..writeln('    this.strokeWidth = 6.0,')
    ..writeln('  });')
    ..writeln()
    ..writeln('  final List<MayaPathCmd> commands;')
    ..writeln('  final int? fillHex;')
    ..writeln('  final int? strokeHex;')
    ..writeln('  final double strokeWidth;')
    ..writeln('}')
    ..writeln()
    ..writeln(
      '/// Traced part geometry and pivot point in [MayaArtCanvas] space.',
    )
    ..writeln('class MayaPartSpec {')
    ..writeln('  const MayaPartSpec({')
    ..writeln('    required this.id,')
    ..writeln('    required this.pivot,')
    ..writeln('    required this.shapes,')
    ..writeln('  });')
    ..writeln()
    ..writeln('  final MayaPartId id;')
    ..writeln('  final Offset pivot;')
    ..writeln('  final List<MayaShapeSpec> shapes;')
    ..writeln('}')
    ..writeln()
    ..writeln('/// Builds a Flutter [Path] from [commands].')
    ..writeln('Path buildMayaPath(List<MayaPathCmd> commands) {')
    ..writeln('  final path = Path();')
    ..writeln('  for (final cmd in commands) {')
    ..writeln('    switch (cmd.op) {')
    ..writeln('      case 0:')
    ..writeln('        path.moveTo(cmd.a, cmd.b);')
    ..writeln('      case 1:')
    ..writeln('        path.lineTo(cmd.a, cmd.b);')
    ..writeln('      case 2:')
    ..writeln('        path.cubicTo(cmd.a, cmd.b, cmd.c, cmd.d, cmd.e, cmd.f);')
    ..writeln('      case 3:')
    ..writeln('        path.quadraticBezierTo(cmd.a, cmd.b, cmd.c, cmd.d);')
    ..writeln('      case 4:')
    ..writeln(
      '        path.addOval(Rect.fromCenter(center: Offset(cmd.a, cmd.b), width: cmd.c * 2, height: cmd.d * 2));',
    )
    ..writeln('      case 5:')
    ..writeln(
      '        path.addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cmd.a, cmd.b, cmd.c, cmd.d), Radius.circular(cmd.e)));',
    )
    ..writeln('      case 6:')
    ..writeln('        path.close();')
    ..writeln('    }')
    ..writeln('  }')
    ..writeln('  return path;')
    ..writeln('}')
    ..writeln()
    ..writeln('/// All traced Gala parts keyed by [MayaPartId].')
    ..writeln('const Map<MayaPartId, MayaPartSpec> mayaPartSpecs = {');

  for (final part in parts) {
    out.writeln('  MayaPartId.${part.id}: MayaPartSpec(');
    out.writeln('    id: MayaPartId.${part.id},');
    out.writeln('    pivot: Offset(${_f(part.pivot.x)}, ${_f(part.pivot.y)}),');
    out.writeln('    shapes: [');
    for (final shape in part.shapes) {
      out.writeln('      MayaShapeSpec(');
      if (shape.fillHex != null) {
        out.writeln('        fillHex: ${_hex(shape.fillHex!)},');
      }
      if (shape.strokeHex != null) {
        out.writeln('        strokeHex: ${_hex(shape.strokeHex!)},');
      }
      if (shape.strokeWidth != 6.0) {
        out.writeln('        strokeWidth: ${_f(shape.strokeWidth)},');
      }
      out.writeln('        commands: [');
      for (final cmd in shape.commands) {
        out.writeln('          ${cmd.toDart()},');
      }
      out.writeln('        ],');
      out.writeln('      ),');
    }
    out.writeln('    ],');
    out.writeln('  ),');
  }
  out.writeln('};');

  final target = File('lib/features/maya/rig/maya_paths.g.dart');
  target.parent.createSync(recursive: true);
  target.writeAsStringSync(out.toString());
  stdout.writeln(
    'Generated ${target.path} (${target.lengthSync()} bytes, ${parts.length} parts).',
  );
}
