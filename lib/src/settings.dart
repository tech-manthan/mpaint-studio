import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'l10n.dart';

/// The person's choices, kept in a small file in the app's own folder.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._file);

  /// Settings that are not saved, for tests and when the folder can't be used.
  AppSettings.memory() : _file = null;

  final File? _file;

  ThemeMode _theme = ThemeMode.system;
  bool _leftHanded = false;
  bool _penOnly = false;
  bool _showTiming = false;
  bool _holdToPick = true;
  bool _drawAhead = true;
  bool _quickShape = true;
  bool _timelapse = true;
  AppLanguage _language = AppLanguage.system;
  bool _onboarded = false;

  ThemeMode get theme => _theme;
  bool get leftHanded => _leftHanded;
  bool get penOnly => _penOnly;
  bool get showTiming => _showTiming;
  bool get holdToPick => _holdToPick;

  /// Draw a short guess ahead of the pen so the line keeps up with it.
  bool get drawAhead => _drawAhead;

  /// Holding the pen still at the end of a stroke makes it a neat line,
  /// ellipse or box.
  bool get quickShape => _quickShape;

  /// Keep a timelapse of each drawing, to watch or share as a video.
  bool get timelapse => _timelapse;

  /// The language of the app's screens.
  AppLanguage get language => _language;
  bool get onboarded => _onboarded;

  set theme(ThemeMode v) => _set(() => _theme = v);
  set leftHanded(bool v) => _set(() => _leftHanded = v);
  set penOnly(bool v) => _set(() => _penOnly = v);
  set showTiming(bool v) => _set(() => _showTiming = v);
  set holdToPick(bool v) => _set(() => _holdToPick = v);
  set drawAhead(bool v) => _set(() => _drawAhead = v);
  set quickShape(bool v) => _set(() => _quickShape = v);
  set timelapse(bool v) => _set(() => _timelapse = v);
  set language(AppLanguage v) => _set(() {
    _language = v;
    L10n.use(v);
  });
  set onboarded(bool v) => _set(() => _onboarded = v);

  static Future<AppSettings> load() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    final s = AppSettings._(File('${dir.path}/settings.json'));
    try {
      final j = jsonDecode(await s._file!.readAsString());
      if (j is Map<String, dynamic>) s._read(j);
    } on Object {
      // First run, or a damaged file: start with the defaults.
    }
    return s;
  }

  void _read(Map<String, dynamic> j) {
    _theme = switch (j['theme']) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    _leftHanded = j['leftHanded'] == true;
    _penOnly = j['penOnly'] == true;
    _showTiming = j['showTiming'] == true;
    _holdToPick = j['holdToPick'] != false;
    _drawAhead = j['drawAhead'] != false;
    _quickShape = j['quickShape'] != false;
    _timelapse = j['timelapse'] != false;
    _language = AppLanguage.values.where((l) => l.name == j['language']).firstOrNull ?? AppLanguage.system;
    L10n.use(_language);
    _onboarded = j['onboarded'] == true;
  }

  Map<String, Object> toJson() => {
    'theme': switch (_theme) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    },
    'leftHanded': _leftHanded,
    'penOnly': _penOnly,
    'showTiming': _showTiming,
    'holdToPick': _holdToPick,
    'drawAhead': _drawAhead,
    'quickShape': _quickShape,
    'timelapse': _timelapse,
    'language': _language.name,
    'onboarded': _onboarded,
  };

  void _set(void Function() change) {
    change();
    notifyListeners();
    final f = _file;
    if (f != null) {
      f.writeAsString(jsonEncode(toJson())).ignore();
    }
  }
}
