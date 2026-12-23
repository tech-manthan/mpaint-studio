import 'package:material_ui/material_ui.dart';

import 'settings.dart';
import 'theme.dart';
import 'ui.dart';

/// Drawing, gestures, look, files, testing and about.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.settings, this.engineAdapter});
  final AppSettings settings;
  final String? engineAdapter;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) {
      final c = StudioColors.of(context);
      Widget group(String title, List<Widget> rows) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 22, 6, 8),
            child: Text(
              title,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.text2),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(color: c.sheet, borderRadius: BorderRadius.circular(18)),
            child: Column(
              children: [
                for (final (i, r) in rows.indexed) ...[if (i > 0) const Divider(), r],
              ],
            ),
          ),
        ],
      );
      Widget info(String label, String value) => SizedBox(
        height: 52,
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
            Text(value, style: TextStyle(fontSize: 14, color: c.text2)),
          ],
        ),
      );
      return Scaffold(
        backgroundColor: c.desk,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
            children: [
              Row(
                children: [
                  ToolButton(icon: 'back', label: 'Back', onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: 4),
                  const Text(
                    'Settings',
                    style: TextStyle(fontFamily: titleFont, fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              group('DRAWING', [
                SwitchRow(
                  label: 'Pen only',
                  sub: 'Fingers move and zoom the canvas, only the pen draws',
                  value: settings.penOnly,
                  onChanged: (v) => settings.penOnly = v,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            const Text('Hand you draw with', style: TextStyle(fontSize: 15)),
                            Text('Puts the sliders on the other side', style: TextStyle(fontSize: 12, color: c.text2)),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 150,
                        child: Segmented<bool>(
                          items: const [(true, 'Left'), (false, 'Right')],
                          value: settings.leftHanded,
                          onChanged: (v) => settings.leftHanded = v,
                        ),
                      ),
                    ],
                  ),
                ),
                SwitchRow(
                  label: 'Keep the line up with the pen',
                  sub: 'Draws a short guess of where the pen is going, replaced as it moves',
                  value: settings.drawAhead,
                  onChanged: (v) => settings.drawAhead = v,
                ),
                SwitchRow(
                  label: 'Hold at the end to make shapes',
                  sub: 'Rest the pen before lifting to turn a line, circle or box neat',
                  value: settings.quickShape,
                  onChanged: (v) => settings.quickShape = v,
                ),
                SwitchRow(
                  label: 'Record a timelapse',
                  sub: 'Keeps a small picture after each stroke, to watch or share as a video',
                  value: settings.timelapse,
                  onChanged: (v) => settings.timelapse = v,
                ),
                SwitchRow(
                  label: 'Touch and hold to pick colour',
                  value: settings.holdToPick,
                  onChanged: (v) => settings.holdToPick = v,
                ),
              ]),
              group('GESTURES', [
                info('Two-finger tap', 'Undo'),
                info('Three-finger tap', 'Redo'),
                info('Pinch', 'Zoom and turn'),
                info('Four-finger tap', 'Hide the bars'),
              ]),
              group('LOOK', [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Segmented<ThemeMode>(
                    items: const [(ThemeMode.system, 'System'), (ThemeMode.light, 'Light'), (ThemeMode.dark, 'Dark')],
                    value: settings.theme,
                    onChanged: (v) => settings.theme = v,
                  ),
                ),
              ]),
              group('FILES', [info('Autosave', 'Every 15 seconds'), info('Drawings folder', 'On this device')]),
              group('FOR TESTING', [
                SwitchRow(
                  label: 'Show timing',
                  sub: 'Shows pen-to-screen time in a small box under the top bar',
                  value: settings.showTiming,
                  onChanged: (v) => settings.showTiming = v,
                ),
                if (engineAdapter != null) info('GPU', engineAdapter!),
              ]),
              group('ABOUT', [
                info('MPaint engine', '0.1'),
                InkWell(
                  onTap: () => showLicensePage(context: context, applicationName: 'MPaint Studio'),
                  child: const SizedBox(
                    height: 52,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Open-source licences', style: TextStyle(fontSize: 15)),
                    ),
                  ),
                ),
              ]),
            ],
          ),
        ),
      );
    },
  );
}
