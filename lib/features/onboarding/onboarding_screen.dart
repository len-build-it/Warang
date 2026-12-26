import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app.dart';
import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';
import '../backup/backup_flow.dart';
import '../maya/maya_companion.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _nameController = TextEditingController();
  final _nameFocus = FocusNode();
  final _fieldKey = GlobalKey();
  final _formKey = GlobalKey();
  final _mayaKey = GlobalKey<MayaCompanionState>();
  final _caretGaze = ValueNotifier<Offset?>(null);
  Timer? _startTimer;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(_updateCaretGaze);
    _nameController.addListener(_updateCaretGaze);
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _nameFocus.removeListener(_updateCaretGaze);
    _nameController.removeListener(_updateCaretGaze);
    _nameController.dispose();
    _nameFocus.dispose();
    _caretGaze.dispose();
    super.dispose();
  }

  void _updateCaretGaze() {
    if (!mounted || !_nameFocus.hasFocus) {
      _caretGaze.value = null;
      return;
    }
    final box = _fieldKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final text = _nameController.text;
    final selection = _nameController.selection;
    final caretIndex = selection.isValid
        ? selection.extentOffset.clamp(0, text.length)
        : text.length;
    final painter = TextPainter(
      text: TextSpan(
        text: text.substring(0, caretIndex),
        style: WarangType.body,
      ),
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();
    const horizontalInset = 18.0;
    final localX = (horizontalInset + painter.width).clamp(
      horizontalInset,
      (box.size.width - horizontalInset).clamp(horizontalInset, box.size.width),
    );
    painter.dispose();
    _caretGaze.value = box.localToGlobal(Offset(localX, box.size.height * 0.5));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;

    Future<void> start() async {
      if (_starting) return;
      _starting = true;
      final name = _nameController.text.trim().isEmpty
          ? 'Explorer'
          : _nameController.text.trim();
      _caretGaze.value = null;
      _mayaKey.currentState?.say('Nice to meet you, $name!', hop: true);
      if (WarangMotion.reduced(context)) {
        await ref.read(repositoryProvider).setName(name);
        return;
      }
      final completer = Completer<void>();
      _startTimer = Timer(const Duration(milliseconds: 650), () {
        if (!completer.isCompleted) completer.complete();
      });
      await completer.future;
      if (!mounted) return;
      await ref.read(repositoryProvider).setName(name);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(32, 44, 32, 34),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // S1: the maya on a 180 amber clay disc, floating 2 px.
                Center(
                  child: SizedBox.square(
                    dimension: 180,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        const ClayDisc(
                          diameter: 180,
                          tone: WarangKeepsake.amber,
                          depth: ClayDepth.clay2,
                        ),
                        MayaCompanion(
                          key: _mayaKey,
                          size: 160,
                          place: MayaPlace.firstRun,
                          float: true,
                          gazeTarget: _caretGaze,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                // Bagel Fat One is never more than one line (V3), so the
                // wordmark shrinks to fit rather than wrap.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Warang',
                    maxLines: 1,
                    style: theme.textTheme.displayLarge,
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: Text(
                    'A map you fill with your own photographs.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: WarangNeutrals.of(context).inkSoft,
                    ),
                  ),
                ),
                const SizedBox(height: 38),
                // The name and its Start button stay above the keyboard.
                Column(
                  key: _formKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WarangField(
                      key: _fieldKey,
                      controller: _nameController,
                      focusNode: _nameFocus,
                      revealKey: _formKey,
                      hintText: 'What should we call you?',
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => start(),
                    ),
                    const SizedBox(height: 12),
                    WarangButton.primary(label: 'Start', onPressed: start),
                  ],
                ),
                const SizedBox(height: 12),
                WarangButton.quiet(
                  label: 'Restore a backup',
                  onPressed: () => restoreLibrary(context, ref, firstRun: true),
                ),
                const SizedBox(height: 26),
                Text(
                  'Warang asks for your camera to take photos and your location to place them on the map. Your name, photos and pins stay on this phone. Map tiles are downloaded from OpenStreetMap.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: WarangNeutrals.of(context).inkFaint,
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
