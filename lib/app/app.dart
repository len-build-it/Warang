import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repository.dart';
import '../features/capture/camera_spike_screen.dart';
import 'shell/app_shell.dart';
import '../features/onboarding/onboarding_screen.dart';
import 'theme/tokens.dart';

final repositoryProvider = Provider<WarangRepository>(
  (ref) => throw UnimplementedError(),
);

const bool _launchCameraSpike = bool.fromEnvironment('WARANG_CAMERA_SPIKE');

class WarangApp extends StatelessWidget {
  const WarangApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Warang',
    debugShowCheckedModeBanner: false,
    theme: buildWarangTheme(Brightness.light),
    darkTheme: buildWarangTheme(Brightness.dark),
    themeMode: ThemeMode.system,
    routes: kDebugMode
        ? {CameraSpikeScreen.routeName: (_) => const CameraSpikeScreen()}
        : const {},
    home: kDebugMode && _launchCameraSpike
        ? const CameraSpikeScreen()
        : const WarangHome(),
  );
}

/// Shows first run until a name exists, then the tab shell.
class WarangHome extends ConsumerWidget {
  const WarangHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(repositoryProvider);
    return AnimatedBuilder(
      animation: repository,
      builder: (context, _) => repository.profile.name.isEmpty
          ? const OnboardingScreen()
          : const AppShell(),
    );
  }
}
