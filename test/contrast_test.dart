// FEAT-003 REQ-002 and REQ-003: WCAG 2.2 AA contrast for the V1 neutrals.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/core/place_categories.dart';
import 'package:warang/features/map/warang_map.dart';

/// WCAG 2.x relative luminance, computed from sRGB channels.
double _luminance(Color color) {
  double channel(double value) => value <= 0.04045
      ? value / 12.92
      : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  test('luminance matches the WCAG reference values', () {
    expect(contrast(Colors.black, Colors.white), closeTo(21, 0.01));
    expect(
      contrast(const Color(0xFF767676), Colors.white),
      closeTo(4.54, 0.01),
    );
  });

  for (final brightness in Brightness.values) {
    test('days inside a picked range stay readable (${brightness.name})', () {
      final scheme = buildWarangTheme(brightness).colorScheme;
      expect(
        contrast(scheme.onSecondaryContainer, scheme.secondaryContainer),
        greaterThanOrEqualTo(4.5),
      );
    });
  }

  test('the night map is dark, with light labels and a clear route', () {
    // OpenStreetMap's own land, sea, and label colours.
    Color shown(Color tile) {
      final m = mapColorMatrix(true);
      double row(int i) =>
          (m[i] * tile.r * 255 +
                  m[i + 1] * tile.g * 255 +
                  m[i + 2] * tile.b * 255 +
                  m[i + 4])
              .clamp(0, 255) /
          255;
      return Color.from(alpha: 1, red: row(0), green: row(5), blue: row(10));
    }

    final land = shown(const Color(0xFFF2EFE9));
    final sea = shown(const Color(0xFFAAD3DF));
    final label = shown(const Color(0xFF333333));
    expect(land.computeLuminance(), lessThan(.05));
    expect(sea.computeLuminance(), lessThan(land.computeLuminance()));
    expect(contrast(label, land), greaterThanOrEqualTo(4.5));
    expect(contrast(WarangKeepsake.amber.fill, land), greaterThanOrEqualTo(3));
  });

  for (final brightness in Brightness.values) {
    group('V1 neutrals ${brightness.name}', () {
      final theme = buildWarangTheme(brightness);
      final neutrals = theme.extension<WarangNeutrals>()!;
      final backgrounds = {
        'ground': neutrals.ground,
        'surface': neutrals.surface,
        'surfaceRaised': neutrals.surfaceRaised,
      };
      final texts = {
        'ink': neutrals.ink,
        'inkSoft': neutrals.inkSoft,
        'inkFaint': neutrals.inkFaint,
        'accentText': WarangColors.accentText(brightness),
      };

      for (final text in texts.entries) {
        for (final background in backgrounds.entries) {
          test('${text.key} on ${background.key} is at least 4.5:1', () {
            expect(
              contrast(text.value, background.value),
              greaterThanOrEqualTo(4.5),
            );
          });
        }
      }

      for (final background in ['ground', 'surface']) {
        test('boundary on $background is at least 3:1', () {
          expect(
            contrast(neutrals.boundary, backgrounds[background]!),
            greaterThanOrEqualTo(3),
          );
        });

        test('focusOutline on $background is at least 3:1', () {
          expect(
            contrast(
              WarangColors.focusOutline(brightness),
              backgrounds[background]!,
            ),
            greaterThanOrEqualTo(3),
          );
        });
      }

      test('the theme wires the neutrals into Material roles', () {
        expect(theme.scaffoldBackgroundColor, neutrals.ground);
        expect(theme.colorScheme.surface, neutrals.surface);
        expect(theme.colorScheme.onSurface, neutrals.ink);
        expect(theme.colorScheme.outline, neutrals.boundary);
        expect(theme.colorScheme.outlineVariant, neutrals.hairline);
        expect(theme.inputDecorationTheme.hintStyle?.color, neutrals.inkFaint);
        final enabled = theme.inputDecorationTheme.enabledBorder!;
        expect(enabled.borderSide.color, neutrals.boundary);
        final focused = theme.inputDecorationTheme.focusedBorder!;
        expect(focused.borderSide.color, WarangColors.focusOutline(brightness));
      });

      for (final category in PlaceCategories.all) {
        test(
          'category ${category.key} glyph on disc and label on sheets meet AA',
          () {
            final fg = category.discForeground(brightness);
            final disc = category.discBackground(brightness);
            expect(contrast(fg, disc), greaterThanOrEqualTo(4.5));
            expect(contrast(fg, neutrals.surface), greaterThanOrEqualTo(4.5));
            expect(
              contrast(fg, neutrals.surfaceRaised),
              greaterThanOrEqualTo(4.5),
            );
          },
        );
      }
    });
  }
}
