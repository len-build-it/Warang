// FEAT-003 shared clay components: C4 buttons, C5 fields, C7 chips,
// C8 polaroids, C9 sheets, C12 toasts, and C13 speech bubbles.
// Every one honours reduced motion (V6 rule 2).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/place_categories.dart';
import 'clay.dart';
import 'components.dart' show WarangIcon;
import 'keepsakes.dart';
import 'motion.dart';
import 'palette.dart';
import 'tokens.dart';
import 'warang_icons.dart';

// ------------------------------------------------------------------ C4

enum WarangButtonVariant { primary, secondary, quiet, danger }

/// C4 buttons. There is at most one primary button per screen or sheet,
/// and no button ever uses white text.
class WarangButton extends StatelessWidget {
  const WarangButton.primary({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expand = true,
  }) : variant = WarangButtonVariant.primary,
       besidePrimary = false;

  const WarangButton.secondary({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expand = true,
    this.besidePrimary = false,
  }) : variant = WarangButtonVariant.secondary;

  const WarangButton.quiet({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expand = true,
  }) : variant = WarangButtonVariant.quiet,
       besidePrimary = false;

  const WarangButton.danger({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expand = true,
  }) : variant = WarangButtonVariant.danger,
       besidePrimary = false;

  final String label;
  final VoidCallback? onPressed;
  final WarangButtonVariant variant;
  final WarangGlyph? icon;

  /// Fills the available width when true.
  final bool expand;

  /// A secondary button sharing a row with a primary takes its height, so
  /// the two edges and labels line up.
  final bool besidePrimary;

  double get height => switch (variant) {
    WarangButtonVariant.primary => 56,
    WarangButtonVariant.secondary => besidePrimary ? 56 : 48,
    WarangButtonVariant.quiet => 48,
    WarangButtonVariant.danger => 48,
  };

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final neutrals = WarangNeutrals.of(context);
    final (depth, fill, tone, labelColor, outline) = switch (variant) {
      WarangButtonVariant.primary => (
        ClayDepth.clay2,
        WarangKeepsake.amber.fill,
        WarangKeepsake.amber,
        // Labels on a keepsake fill are light-theme ink in both themes.
        WarangColors.lightInk,
        null,
      ),
      WarangButtonVariant.secondary => (
        ClayDepth.clay1,
        neutrals.surface,
        null,
        neutrals.ink,
        null,
      ),
      WarangButtonVariant.quiet => (
        ClayDepth.flat,
        Colors.transparent,
        null,
        neutrals.inkSoft,
        BorderSide(color: neutrals.boundary),
      ),
      WarangButtonVariant.danger => (
        ClayDepth.clay1,
        WarangKeepsake.gumamela.tint(brightness),
        null,
        WarangKeepsake.gumamela.text(brightness),
        null,
      ),
    };
    return ClayPressable(
      onPressed: onPressed,
      builder: (context, press) => ClaySurface(
        depth: depth,
        pressedDepth: variant == WarangButtonVariant.quiet
            ? ClayDepth.flat
            : ClayDepth.pressed,
        press: press,
        color: fill,
        tone: tone,
        outline: outline,
        borderRadius: BorderRadius.circular(WarangRadius.control),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(height, 48),
            minWidth: expand ? double.infinity : 0,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  WarangIcon(icon!, size: 20, color: labelColor),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    // A second line only at large text sizes.
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: WarangType.button.copyWith(color: labelColor),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ C5

/// C5 fields: an inset clay well with the label above it, never inside it.
///
/// Focus draws a 2 px amber outline and lifts the well flat; an error draws
/// a 2 px gumamela outline and an error line, so colour is not the only cue.
class WarangField extends StatefulWidget {
  const WarangField({
    super.key,
    this.label,
    this.controller,
    this.focusNode,
    this.hintText,
    this.hintStyle,
    this.style,
    this.errorText,
    this.multiline = false,
    this.minLines,
    this.maxLines,
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.pill = false,
    this.leading,
    this.trailing,
    this.revealKey,
  });

  final String? label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hintText;
  final TextStyle? hintStyle;
  final TextStyle? style;
  final String? errorText;

  /// 104 tall instead of 56.
  final bool multiline;
  final int? minLines;
  final int? maxLines;
  final bool autofocus;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// A pill-shaped well, as on the Search tab.
  final bool pill;
  final Widget? leading;
  final Widget? trailing;

  /// What to keep on screen above the keyboard while the field has focus,
  /// such as the field together with the button that submits it. The well
  /// itself when null.
  final GlobalKey? revealKey;

  @override
  State<WarangField> createState() => _WarangFieldState();
}

class _WarangFieldState extends State<WarangField> with WidgetsBindingObserver {
  FocusNode? _ownFocus;
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());
  bool _focused = false;
  final _wellKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant WarangField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocus)?.removeListener(_onFocus);
      _focus.addListener(_onFocus);
    }
  }

  void _onFocus() {
    if (mounted && _focused != _focus.hasFocus) {
      setState(() => _focused = _focus.hasFocus);
      if (_focused) _revealAfterLayout();
    }
  }

  // The text field only scrolls its caret into view, which leaves the rest
  // of a tall well under the keyboard. Each time the keyboard moves, the
  // whole well (or [WarangField.revealKey]) is brought back above it.
  @override
  void didChangeMetrics() {
    if (_focused) _revealAfterLayout();
  }

  void _revealAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = (widget.revealKey ?? _wellKey).currentContext;
      if (!mounted || !_focus.hasFocus || target == null) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ),
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focus.removeListener(_onFocus);
    _ownFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final neutrals = WarangNeutrals.of(context);
    final reduced = WarangMotion.reduced(context);
    final error = widget.errorText;
    final outline = error != null
        ? BorderSide(color: WarangKeepsake.gumamela.fill, width: 2)
        : _focused
        ? BorderSide(color: WarangColors.focusOutline(brightness), width: 2)
        : BorderSide(color: neutrals.boundary);
    final semanticLabel = [?widget.label, ?error].join(', ');
    final radius = BorderRadius.circular(
      widget.pill ? WarangRadius.pill : WarangRadius.control,
    );
    final field = TextField(
      controller: widget.controller,
      focusNode: _focus,
      autofocus: widget.autofocus,
      minLines: widget.multiline ? (widget.minLines ?? 3) : 1,
      maxLines: widget.multiline ? (widget.maxLines ?? 5) : 1,
      textCapitalization: widget.textCapitalization,
      textInputAction: widget.textInputAction,
      keyboardType: widget.keyboardType,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      style: widget.style ?? WarangType.bodyL.copyWith(color: neutrals.ink),
      decoration: InputDecoration(
        isCollapsed: true,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        hintText: widget.hintText,
        // A long hint wraps at large text sizes instead of being cut.
        hintMaxLines: widget.multiline ? null : 3,
        // Once text is typed the hidden hint takes no room, so a hint that
        // wrapped cannot push the typed line off the middle of the well.
        maintainHintSize: false,
        hintStyle:
            widget.hintStyle ??
            WarangType.bodyL.copyWith(color: neutrals.inkFaint),
      ),
    );
    final semanticField = Semantics(
      label: semanticLabel.isEmpty ? null : semanticLabel,
      child: field,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) ...[
          ExcludeSemantics(
            child: Text(
              widget.label!,
              style: WarangType.meta.copyWith(color: neutrals.inkSoft),
            ),
          ),
          const SizedBox(height: 8),
        ],
        TweenAnimationBuilder<double>(
          tween: Tween(end: _focused ? 1 : 0),
          duration: reduced ? WarangMotion.fade : WarangMotion.release.duration,
          curve: reduced ? Curves.linear : WarangMotion.release.curve,
          builder: (context, lift, child) => ClaySurface(
            key: _wellKey,
            depth: ClayDepth.inset,
            pressedDepth: ClayDepth.flat,
            press: lift,
            outline: outline,
            borderRadius: radius,
            child: child,
          ),
          // Taps anywhere in the well focus the field; the text field itself
          // carries the semantics, so this detector adds none.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _focus.requestFocus,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: widget.multiline ? 104 : 56,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.pill ? 20 : 16,
                  vertical: widget.multiline ? 16 : 0,
                ),
                child: Row(
                  crossAxisAlignment: widget.multiline
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: [
                    if (widget.leading != null) ...[
                      widget.leading!,
                      const SizedBox(width: 10),
                    ],
                    Expanded(child: semanticField),
                    if (widget.trailing != null) ...[
                      const SizedBox(width: 10),
                      widget.trailing!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: WarangType.meta.copyWith(
                color: WarangKeepsake.gumamela.text(brightness),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ C7

/// C7 chip: a flat paper tab in a keepsake tint. Selected keeps the tint and
/// adds a 2 px `ink` outline, an `ink` label, and a check mark. A null [tone]
/// is the neutral chip, used for Everyday.
class WarangChip extends StatelessWidget {
  const WarangChip({
    super.key,
    required this.label,
    this.tone,
    this.selected = false,
    this.onSelected,
    this.icon,
  });

  final String label;
  final KeepsakeTone? tone;
  final bool selected;
  final VoidCallback? onSelected;
  final WarangGlyph? icon;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final neutrals = WarangNeutrals.of(context);
    final tone = this.tone;
    final fill = tone?.tint(brightness) ?? neutrals.surfaceRaised;
    final ink = selected
        ? neutrals.ink
        : tone?.text(brightness) ?? neutrals.inkSoft;
    final edge = tone?.text(brightness).withValues(alpha: .28);
    Widget surface(double press) => ClaySurface(
      depth: selected ? ClayDepth.clay1 : ClayDepth.flat,
      press: press,
      color: fill,
      outline: selected
          ? BorderSide(color: neutrals.ink, width: 2)
          : BorderSide(color: edge ?? neutrals.boundary),
      borderRadius: BorderRadius.circular(WarangRadius.chip),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                WarangIcon(WarangGlyphs.check, size: 18, color: ink),
                const SizedBox(width: 6),
              ] else if (icon != null) ...[
                WarangIcon(icon!, size: 18, color: ink),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: WarangType.meta.copyWith(
                    color: ink,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // A chip without an action only labels; it is not announced as a button.
    if (onSelected == null) {
      return Semantics(
        label: label,
        selected: selected,
        excludeSemantics: true,
        child: surface(0),
      );
    }
    return ClayPressable(
      onPressed: onSelected,
      haptic: WarangHaptic.selection,
      selected: selected,
      builder: (context, press) => surface(press),
    );
  }
}

// ------------------------------------------------------------------ C8

/// C8 polaroid: a paper frame with the photo flat inside it and the caption
/// written on the bottom strip. The paper stays light in dark theme, as a
/// real print does, so words on it use [WarangPaper.ink]. Nothing is drawn
/// over the photo.
class WarangPolaroid extends StatelessWidget {
  const WarangPolaroid({
    super.key,
    required this.photo,
    this.caption,
    this.postmark,
    this.frame = const EdgeInsets.fromLTRB(12, 12, 12, 60),
    this.photoAspectRatio = 1,
    this.captionStyle,
    this.rotationDegrees = 0,
  });

  final Widget photo;
  final String? caption;

  /// Sits at the end of the bottom strip, on the paper.
  final Widget? postmark;
  final EdgeInsets frame;
  final double photoAspectRatio;
  final TextStyle? captionStyle;

  /// Cards may tilt between -2 and +2 degrees, and prints in a fan between
  /// -8 and +8 (V4).
  final double rotationDegrees;

  @override
  Widget build(BuildContext context) {
    final caption = this.caption?.trim();
    final written = caption == null || caption.isEmpty
        ? null
        : Text(
            caption,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style:
                captionStyle ??
                WarangType.handL.copyWith(color: WarangPaper.ink),
          );
    Widget result = ClaySurface(
      depth: ClayDepth.paper,
      color: WarangPaper.of(context),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: EdgeInsets.fromLTRB(frame.left, frame.top, frame.right, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: photoAspectRatio,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: photo,
              ),
            ),
            // The strip grows with large text, so a caption is never cut.
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: frame.bottom),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: written ?? const SizedBox.shrink(),
                    ),
                  ),
                  if (postmark != null) ...[
                    const SizedBox(width: 8),
                    postmark!,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (rotationDegrees != 0) {
      result = Transform.rotate(
        angle: rotationDegrees * math.pi / 180,
        child: result,
      );
    }
    return result;
  }
}

// ------------------------------------------------------------------ C9

/// The C9 dimmer: `ink` 40% in light, black 55% in dark.
Color warangDimmer(Brightness brightness) => brightness == Brightness.dark
    ? Colors.black.withValues(alpha: .55)
    : WarangColors.lightInk.withValues(alpha: .40);

/// Opens a C9 sheet that rises with the `sheet` spring and closes with a
/// downward swipe, a tap on the dimmer, or the system back gesture.
Future<T?> showWarangSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  final reduced = WarangMotion.reduced(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: warangDimmer(Theme.of(context).brightness),
    sheetAnimationStyle: AnimationStyle(
      curve: reduced ? Curves.linear : WarangMotion.sheet.settleCurve,
      duration: reduced ? WarangMotion.fade : WarangMotion.sheet.duration,
      reverseDuration: WarangMotion.fade * 1.5,
    ),
    builder: (context) => WarangSheetFrame(child: builder(context)),
  );
}

/// The C9 sheet body: `surface` clay with `rSheet` top corners, an upward
/// `clay3` shadow, and the 40 by 5 handle 14 below the top edge.
class WarangSheetFrame extends StatelessWidget {
  const WarangSheetFrame({super.key, required this.child, this.handle});

  final Widget child;

  /// Laid over the handle strip, for a drag-to-close gesture of its own.
  final Widget? handle;

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => ClaySurface(
        depth: ClayDepth.clay3,
        bottomSheet: true,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(WarangRadius.sheet),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 24,
              child: Stack(
                children: [
                  Positioned(
                    top: 14,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 5,
                        decoration: BoxDecoration(
                          color: neutrals.boundary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                  if (handle != null) Positioned.fill(child: handle!),
                ],
              ),
            ),
            // A tall body scrolls inside a bounded sheet; in an unbounded
            // parent it takes its natural height.
            if (constraints.hasBoundedHeight) Flexible(child: child) else child,
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ C12

/// The C12 toast body: a `surface` pill at `clay2`, 56 tall, with the
/// message in `body` and the action in the amber text colour.
class WarangToast extends StatelessWidget {
  const WarangToast({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.leading,
  });

  /// Drawn before the message, as the cheering maya on a milestone.
  final Widget? leading;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final neutrals = WarangNeutrals.of(context);
    return ClaySurface(
      depth: ClayDepth.clay2,
      borderRadius: BorderRadius.circular(WarangRadius.pill),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: EdgeInsets.only(
            left: 22,
            right: actionLabel == null ? 22 : 6,
            top: 6,
            bottom: 6,
          ),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Text(
                  message,
                  style: WarangType.body.copyWith(color: neutrals.ink),
                ),
              ),
              if (actionLabel != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(64, 48),
                    foregroundColor: WarangKeepsake.amber.text(brightness),
                    textStyle: WarangType.button,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(actionLabel!),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ C13

/// C13 speech bubble: a `surfaceRaised` pill with `hand` text and a small
/// tail. It pops in, stays about two seconds, then fades, unless
/// [persistent]. Screen readers skip it.
class WarangSpeechBubble extends StatefulWidget {
  const WarangSpeechBubble({
    super.key,
    required this.text,
    this.persistent = false,
    this.visibleFor = const Duration(seconds: 2),
    this.onHidden,
  });

  final String text;
  final bool persistent;
  final Duration visibleFor;
  final VoidCallback? onHidden;

  @override
  State<WarangSpeechBubble> createState() => _WarangSpeechBubbleState();
}

class _WarangSpeechBubbleState extends State<WarangSpeechBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController.unbounded(
    vsync: this,
  );
  Timer? _timer;
  bool _hidden = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (WarangMotion.reduced(context)) {
      _pop.value = 1;
    } else {
      unawaited(_pop.animateWith(WarangMotion.pop.simulate(0, 1)));
    }
    if (!widget.persistent) {
      _timer = Timer(widget.visibleFor, () {
        if (mounted) setState(() => _hidden = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    final reduced = WarangMotion.reduced(context);
    final tail = Align(
      child: CustomPaint(
        size: const Size(16, 9),
        painter: _TailPainter(neutrals.surfaceRaised),
      ),
    );
    final bubble = ClaySurface(
      color: neutrals.surfaceRaised,
      borderRadius: BorderRadius.circular(WarangRadius.pill),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          widget.text,
          textAlign: TextAlign.center,
          style: WarangType.hand.copyWith(color: neutrals.ink),
        ),
      ),
    );
    return ExcludeSemantics(
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: _hidden ? 0 : 1,
          duration: reduced
              ? WarangMotion.fade
              : const Duration(milliseconds: 300),
          onEnd: () {
            if (_hidden) widget.onHidden?.call();
          },
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _pop,
              builder: (context, child) => reduced
                  ? Opacity(opacity: _pop.value.clamp(0.0, 1.0), child: child)
                  : Transform.scale(
                      scale: (.6 + .4 * _pop.value).clamp(0.0, 1.2),
                      alignment: Alignment.bottomCenter,
                      child: child,
                    ),
              child: IntrinsicWidth(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [bubble, tail],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TailPainter extends CustomPainter {
  _TailPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..quadraticBezierTo(
        size.width / 2 + 1,
        size.height * .6,
        size.width / 2,
        size.height,
      )
      ..quadraticBezierTo(size.width / 2 - 1, size.height * .6, 0, 0);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TailPainter old) => old.color != color;
}

/// A small clay disc showing a place category's glyph in its keepsake tone
/// (FEAT-004). Standard sizes are 32 (compact rows/cards) and 40 (picker rows).
class CategoryDisc extends StatelessWidget {
  const CategoryDisc({super.key, required this.category, this.size = 32})
    : assert(size == 32 || size == 40, 'CategoryDisc size must be 32 or 40');

  final PlaceCategory category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final bg = category.discBackground(brightness);
    final fg = category.discForeground(brightness);
    return Semantics(
      label: category.name,
      child: SizedBox.square(
        dimension: size,
        child: ClaySurface(
          depth: ClayDepth.flat,
          circle: true,
          color: bg,
          child: Center(
            child: WarangIcon(
              category.glyph,
              size: size * 0.56,
              color: fg,
              fillColor: fg.withValues(alpha: 0.22),
            ),
          ),
        ),
      ),
    );
  }
}

/// A chosen place on the map: a round pin in its category's colour, whose
/// tip is the point.
class WarangPlacePin extends StatelessWidget {
  const WarangPlacePin({super.key, required this.category});

  final PlaceCategory category;

  static const width = 48.0;
  static const height = 59.0;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tone = category.tone;
    final fill = tone?.fill ?? WarangNeutrals.of(context).ink;
    final ink = tone != null || dark
        ? WarangColors.lightInk
        : WarangColors.lightSurface;
    return CustomPaint(
      painter: _PlacePinPainter(
        fill: fill,
        rim: dark ? WarangColors.darkSurface : WarangColors.lightSurface,
      ),
      child: SizedBox(
        width: width,
        height: height,
        child: Padding(
          padding: const EdgeInsets.only(bottom: height - width),
          child: Center(
            child: WarangIcon(
              category.glyph,
              size: 26,
              color: ink,
              fillColor: ink.withValues(alpha: .22),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlacePinPainter extends CustomPainter {
  const _PlacePinPainter({required this.fill, required this.rim});

  final Color fill;
  final Color rim;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = Path.combine(
      PathOperation.union,
      Path()..addOval(const Rect.fromLTWH(3, 3, 42, 42)),
      Path()
        ..moveTo(13, 40)
        ..lineTo(24, 56)
        ..lineTo(35, 40)
        ..close(),
    );
    canvas
      ..drawShadow(shape, Colors.black, 4, false)
      ..drawPath(
        shape,
        Paint()
          ..color = rim
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(shape, Paint()..color = fill);
  }

  @override
  bool shouldRepaint(covariant _PlacePinPainter old) =>
      old.fill != fill || old.rim != rim;
}
