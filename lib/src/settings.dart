import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:path_provider/path_provider.dart';

import 'l10n.dart';
import 'my_brushes.dart';
import 'shortcuts.dart';

/// The person's choices, kept in a small file in the app's own folder.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._file) : _showTips = true;

  /// Settings that are not saved, for tests and when the folder can't be used.
  /// Tips are off here unless [tips] is set, so tests see the bare screens.
  AppSettings.memory({bool tips = false}) : _file = null, _showTips = tips;

  final File? _file;

  ThemeMode _theme = ThemeMode.system;
  bool _leftHanded = false;
  bool _penOnly = false;
  bool _palmRejection = true;
  bool _showTiming = false;
  bool _holdToPick = true;
  bool _viewButtons = false;
  PenResponse _penResponse = PenResponse.linear;
  Map<String, double> _wet = Map.of(defaultWet);
  bool _closeGaps = false;

  /// Brushes that paint wet out of the box, and how much water they carry.
  static const defaultWet = {'watercolour': 0.8, 'wash': 0.9};
  bool _drawAhead = true;
  bool _quickShape = true;
  bool _timelapse = true;
  AppLanguage _language = AppLanguage.system;
  bool _onboarded = false;
  bool _showAdvanced = false;
  bool _showTips;
  final Set<String> _tipsSeen = {};
  List<Color> _myPalette = const [];
  List<MyBrush> _myBrushes = const [];
  String _myPaletteName = '';
  ShortcutMap _shortcuts = ShortcutMap();

  ThemeMode get theme => _theme;

  /// What keys, finger taps and pen buttons do.
  ShortcutMap get shortcuts => _shortcuts;
  set shortcuts(ShortcutMap v) => _set(() => _shortcuts = v);
  bool get leftHanded => _leftHanded;
  bool get penOnly => _penOnly;

  /// Ignores a resting palm: wide touches, and touches while the pen is
  /// down or has just lifted.
  bool get palmRejection => _palmRejection;
  bool get showTiming => _showTiming;
  bool get holdToPick => _holdToPick;

  /// Buttons on the drawing screen to zoom, turn and move the drawing, for
  /// people who can't pinch or use two fingers.
  bool get viewButtons => _viewButtons;

  /// How pen pressure feels.
  PenResponse get penResponse => _penResponse;

  /// How much water a brush carries when it paints wet (0 to 1), or null
  /// for a dry brush.
  double? wetFor(String brush) => _wet[brush];

  /// Fills treat small gaps in lines as closed.
  bool get closeGaps => _closeGaps;
  set closeGaps(bool v) => _set(() => _closeGaps = v);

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

  /// Show every setting straight away, not only the main ones.
  bool get showAdvanced => _showAdvanced;

  /// A short tip the first time each tool is used.
  bool get showTips => _showTips;

  /// The person's own palette, imported or saved colour by colour.
  List<Color> get myPalette => _myPalette;
  String get myPaletteName => _myPaletteName;
  void setMyPalette(String name, List<Color> colors) => _set(() {
    _myPaletteName = name;
    _myPalette = List.unmodifiable(colors.take(256));
  });

  /// Brushes the person saved or imported.
  List<MyBrush> get myBrushes => _myBrushes;
  set myBrushes(List<MyBrush> v) => _set(() => _myBrushes = List.unmodifiable(v.take(200)));

  /// Whether the tip called [id] has been shown.
  bool tipSeen(String id) => _tipsSeen.contains(id);

  set theme(ThemeMode v) => _set(() => _theme = v);
  set leftHanded(bool v) => _set(() => _leftHanded = v);
  set penOnly(bool v) => _set(() => _penOnly = v);
  set palmRejection(bool v) => _set(() => _palmRejection = v);
  set showTiming(bool v) => _set(() => _showTiming = v);
  set holdToPick(bool v) => _set(() => _holdToPick = v);
  set viewButtons(bool v) => _set(() => _viewButtons = v);
  set penResponse(PenResponse v) => _set(() => _penResponse = v);

  /// Makes [brush] paint wet with this much water, or dry (null).
  void setWet(String brush, double? water) => _set(() {
    if (water == null) {
      _wet.remove(brush);
    } else {
      _wet[brush] = water.clamp(0.05, 1.0);
    }
  });
  set drawAhead(bool v) => _set(() => _drawAhead = v);
  set quickShape(bool v) => _set(() => _quickShape = v);
  set timelapse(bool v) => _set(() => _timelapse = v);
  set language(AppLanguage v) => _set(() {
    _language = v;
    L10n.use(v);
  });
  set onboarded(bool v) => _set(() => _onboarded = v);
  set showAdvanced(bool v) => _set(() => _showAdvanced = v);
  set showTips(bool v) => _set(() => _showTips = v);
  void markTip(String id) {
    if (_tipsSeen.add(id)) _set(() {});
  }

  /// Shows every tip again, once each.
  void resetTips() => _set(() {
    _tipsSeen.clear();
    _showTips = true;
  });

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
    _palmRejection = j['palmRejection'] != false;
    _showTiming = j['showTiming'] == true;
    _holdToPick = j['holdToPick'] != false;
    _viewButtons = j['viewButtons'] == true;
    _penResponse = PenResponse.fromList(j['penResponse']) ?? PenResponse.linear;
    _closeGaps = j['closeGaps'] == true;
    final wet = j['wet'];
    if (wet is Map) {
      _wet = {
        for (final e in wet.entries)
          if (e.key is String && e.value is num) e.key as String: (e.value as num).toDouble().clamp(0.05, 1.0),
      };
    }
    _drawAhead = j['drawAhead'] != false;
    _quickShape = j['quickShape'] != false;
    _timelapse = j['timelapse'] != false;
    _language = AppLanguage.values.where((l) => l.name == j['language']).firstOrNull ?? AppLanguage.system;
    L10n.use(_language);
    _onboarded = j['onboarded'] == true;
    _showAdvanced = j['showAdvanced'] == true;
    _showTips = j['showTips'] != false;
    final seen = j['tipsSeen'];
    if (seen is List) _tipsSeen.addAll(seen.whereType<String>());
    final pal = j['myPalette'];
    if (pal is List) _myPalette = List.unmodifiable([for (final v in pal.whereType<int>().take(256)) Color(v)]);
    final mb = j['myBrushes'];
    if (mb is List) _myBrushes = List.unmodifiable([for (final b in mb.take(200)) ?MyBrush.fromJson(b)]);
    final pn = j['myPaletteName'];
    if (pn is String) _myPaletteName = pn;
    _shortcuts = ShortcutMap.fromJson(j['shortcuts']);
  }

  Map<String, Object> toJson() => {
    'theme': switch (_theme) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    },
    'leftHanded': _leftHanded,
    'penOnly': _penOnly,
    'palmRejection': _palmRejection,
    'showTiming': _showTiming,
    'holdToPick': _holdToPick,
    'viewButtons': _viewButtons,
    'penResponse': _penResponse.toList(),
    'wet': _wet,
    'closeGaps': _closeGaps,
    'drawAhead': _drawAhead,
    'quickShape': _quickShape,
    'timelapse': _timelapse,
    'language': _language.name,
    'onboarded': _onboarded,
    'showAdvanced': _showAdvanced,
    'showTips': _showTips,
    'tipsSeen': _tipsSeen.toList()..sort(),
    'myPalette': [for (final c in _myPalette) c.toARGB32()],
    'myPaletteName': _myPaletteName,
    'myBrushes': [for (final b in _myBrushes) b.toJson()],
    if (_shortcuts.changed) 'shortcuts': _shortcuts.toJson(),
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
