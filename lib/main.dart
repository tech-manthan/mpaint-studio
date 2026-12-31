import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'src/l10n.dart';
import 'src/onboarding_page.dart';
import 'src/settings.dart';
import 'src/startup.dart';
import 'src/studio_page.dart';
import 'src/theme.dart';

void main() {
  appClock.start();
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in [
      ('Inter', 'Inter-OFL.txt'),
      ('Space Grotesk', 'SpaceGrotesk-OFL.txt'),
      ('Noto Sans Devanagari', 'NotoSansDevanagari-OFL.txt'),
      ('Noto Serif', 'NotoSerif-OFL.txt'),
      ('Caveat', 'Caveat-OFL.txt'),
      ('JetBrains Mono', 'JetBrainsMono-OFL.txt'),
      ('Baloo 2', 'Baloo2-OFL.txt'),
      ('Noto Sans and Noto Nastaliq Urdu (other scripts)', 'noto/Noto-OFL.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString('assets/fonts/$file'));
    }
  });
  runApp(const MPaintStudioApp());
}

class MPaintStudioApp extends StatefulWidget {
  const MPaintStudioApp({super.key, this.settings});

  /// Settings to use instead of the saved ones (tests).
  final AppSettings? settings;

  @override
  State<MPaintStudioApp> createState() => _MPaintStudioAppState();
}

class _MPaintStudioAppState extends State<MPaintStudioApp> {
  AppSettings? _settings;

  @override
  void initState() {
    super.initState();
    _settings = widget.settings;
    if (_settings == null) {
      AppSettings.load().then((s) => s, onError: (Object _) => AppSettings.memory()).then((s) {
        if (mounted) setState(() => _settings = s);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _settings;
    if (s == null) return const ColoredBox(color: StudioColors.paper);
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => MaterialApp(
        title: 'MPaint Studio',
        debugShowCheckedModeBanner: false,
        theme: studioTheme(Brightness.light),
        darkTheme: studioTheme(Brightness.dark),
        themeMode: s.theme,
        locale: L10n.locale,
        supportedLocales: const [Locale('en'), Locale('hi')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // An automated check (MPAINT_SMOKE_FILE) goes straight to drawing.
        home: s.onboarded || Platform.environment.containsKey('MPAINT_SMOKE_FILE')
            ? StudioPage(settings: s)
            : OnboardingPage(settings: s, onDone: () => setState(() {})),
      ),
    );
  }
}
