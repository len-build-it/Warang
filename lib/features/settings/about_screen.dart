import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';
import '../maya/maya_companion.dart';

/// The map and place data's entry on the Licences page, which [main] adds.
Stream<LicenseEntry> mapDataLicences() async* {
  yield const LicenseEntryWithLineBreaks(
    ['OpenStreetMap (map and places)'],
    'Places and map © OpenStreetMap contributors.\n\n'
    'Place data is available under the Open Database License (ODbL) 1.0: '
    'openstreetmap.org/copyright and opendatacommons.org/licenses/odbl.\n\n'
    'The place book in this app is built from that data with '
    'tool/place_book, in the Warang source code.\n\n'
    'Directions come from FOSSGIS OSRM (routing.openstreetmap.de).',
  );
}

/// About Warang (S12), opened from the You sheet.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  static const version = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '1.0.0',
  );

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  final _mayaKey = GlobalKey<MayaCompanionState>();

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(8, 4, 20, 34),
            children: [
              const Align(alignment: Alignment.centerLeft, child: BackButton()),
              const SizedBox(height: 16),
              Center(
                child: MayaCompanion(
                  key: _mayaKey,
                  size: 120,
                  place: MayaPlace.about,
                  pose: MayaPose.sitting,
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _mayaKey.currentState?.say(
                    "Warang! Let's go!",
                    hop: true,
                  ),
                  child: Semantics(
                    header: true,
                    // One line always (V3): it shrinks to fit at large text.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Warang',
                        maxLines: 1,
                        style: WarangType.wordmark.copyWith(
                          color: neutrals.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Version ${AboutScreen.version}',
                  style: WarangType.meta.copyWith(color: neutrals.inkFaint),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: Text(
                  'Aklanon. To go out and explore.',
                  textAlign: TextAlign.center,
                  style: WarangType.hand.copyWith(color: neutrals.inkSoft),
                ),
              ),
              const SizedBox(height: 32),
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  'Places and map © OpenStreetMap contributors\n'
                  'openstreetmap.org/copyright\n\n'
                  'When you tap Directions, Warang sends only the start point, '
                  'the end point, and Walk or Drive to '
                  'routing.openstreetmap.de. It never sends your moments, '
                  'photos, or place names.',
                  textAlign: TextAlign.center,
                  style: WarangType.meta.copyWith(color: neutrals.inkFaint),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: WarangButton.quiet(
                  label: 'Licences',
                  expand: false,
                  onPressed: () => showLicensePage(
                    context: context,
                    applicationName: 'Warang',
                    applicationVersion: AboutScreen.version,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
