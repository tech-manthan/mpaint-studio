import 'package:material_ui/material_ui.dart';

import 'package:mpaint/mpaint.dart';

import 'pressure_tuner.dart';
import 'settings.dart';
import 'shortcuts.dart';
import 'theme.dart';
import 'ui.dart';
import 'l10n.dart';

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
              tr(title),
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
            Expanded(child: Text(tr(label), style: const TextStyle(fontSize: 15))),
            Text(tr(value), style: TextStyle(fontSize: 14, color: c.text2)),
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
                  ToolButton(icon: 'back', label: tr('Back'), onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: 4),
                  Text(
                    tr('Settings'),
                    style: TextStyle(fontFamily: titleFont, fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              group('DRAWING', [
                SwitchRow(
                  label: tr('Pen only'),
                  sub: tr('Fingers move and zoom the canvas, only the pen draws'),
                  value: settings.penOnly,
                  onChanged: (v) => settings.penOnly = v,
                ),
                SwitchRow(
                  label: tr('Ignore my palm'),
                  sub: tr('A hand resting on the screen, or touching it while the pen draws, leaves no marks'),
                  value: settings.palmRejection,
                  onChanged: (v) => settings.palmRejection = v,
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
                            Text(tr('Hand you draw with'), style: TextStyle(fontSize: 15)),
                            Text(
                              tr('Puts the sliders on the other side'),
                              style: TextStyle(fontSize: 12, color: c.text2),
                            ),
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
                  label: tr('Keep the line up with the pen'),
                  sub: tr('Draws a short guess of where the pen is going, replaced as it moves'),
                  value: settings.drawAhead,
                  onChanged: (v) => settings.drawAhead = v,
                ),
                SwitchRow(
                  label: tr('Hold at the end to make shapes'),
                  sub: tr('Rest the pen before lifting to turn a line, circle or box neat'),
                  value: settings.quickShape,
                  onChanged: (v) => settings.quickShape = v,
                ),
                SwitchRow(
                  label: tr('Record a timelapse'),
                  sub: tr('Keeps a small picture after each stroke, to watch or share as a video'),
                  value: settings.timelapse,
                  onChanged: (v) => settings.timelapse = v,
                ),
                SwitchRow(
                  label: tr('Touch and hold to pick colour'),
                  value: settings.holdToPick,
                  onChanged: (v) => settings.holdToPick = v,
                ),
                InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => PressureTunerPage(settings: settings)),
                  ),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 58),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              Text(tr('Pen pressure'), style: const TextStyle(fontSize: 15)),
                              Text(
                                tr(switch (settings.penResponse) {
                                  PenResponse.soft => 'Soft',
                                  PenResponse.firm => 'Firm',
                                  PenResponse.linear => 'Normal',
                                  _ => 'Your own curve',
                                }),
                                style: TextStyle(fontSize: 12, color: c.text2),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: c.text2),
                      ],
                    ),
                  ),
                ),
                SwitchRow(
                  label: tr('Buttons to zoom and turn'),
                  sub: tr('Move around the drawing with one finger, without pinching'),
                  value: settings.viewButtons,
                  onChanged: (v) => settings.viewButtons = v,
                ),
                SwitchRow(
                  label: tr('Show every setting'),
                  sub: tr('Open brush and tool settings in full, not just the main ones'),
                  value: settings.showAdvanced,
                  onChanged: (v) => settings.showAdvanced = v,
                ),
                SwitchRow(
                  label: tr('Tips for new tools'),
                  sub: tr('A short tip the first time you use each tool'),
                  value: settings.showTips,
                  onChanged: (v) => settings.showTips = v,
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: settings.resetTips,
                    child: Text(tr('Show all tips again'), style: TextStyle(color: c.accent)),
                  ),
                ),
              ]),
              group('GESTURES', [
                for (final t in [OtherTrigger.tap2, OtherTrigger.tap3, OtherTrigger.tap4])
                  info(t.label, settings.shortcuts[t].label),
                info('Pinch', 'Zoom and turn'),
                InkWell(
                  key: const ValueKey('shortcuts'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ShortcutsPage(shortcuts: settings.shortcuts, onChanged: (m) => settings.shortcuts = m),
                    ),
                  ),
                  child: SizedBox(
                    height: 58,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              Text(tr('Shortcuts'), style: const TextStyle(fontSize: 15)),
                              Text(
                                tr('Keys, finger taps and pen buttons'),
                                style: TextStyle(fontSize: 12, color: c.text2),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: c.text2),
                      ],
                    ),
                  ),
                ),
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
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    spacing: 12,
                    children: [
                      Text(tr('Language'), style: const TextStyle(fontSize: 15)),
                      Expanded(
                        child: DropdownButton<AppLanguage>(
                          key: const ValueKey('language'),
                          isExpanded: true,
                          value: settings.language,
                          items: [
                            for (final l in AppLanguage.values)
                              DropdownMenuItem(
                                value: l,
                                child: Text(
                                  l == AppLanguage.system ? tr('Follow the phone') : l.label,
                                  style: const TextStyle(fontFamilyFallback: scriptFallback),
                                ),
                              ),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            settings.language = v;
                            L10n.rebuildAll(context);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ]),
              group('FILES', [info('Autosave', 'Every 15 seconds'), info('Drawings folder', 'On this device')]),
              group('FOR TESTING', [
                SwitchRow(
                  label: tr('Show timing'),
                  sub: tr('Shows pen-to-screen time in a small box under the top bar'),
                  value: settings.showTiming,
                  onChanged: (v) => settings.showTiming = v,
                ),
                if (engineAdapter != null) info('GPU', engineAdapter!),
              ]),
              group('ABOUT', [
                info('MPaint engine', '0.1'),
                InkWell(
                  onTap: () => showLicensePage(context: context, applicationName: 'MPaint Studio'),
                  child: SizedBox(
                    height: 52,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(tr('Open-source licences'), style: TextStyle(fontSize: 15)),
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
