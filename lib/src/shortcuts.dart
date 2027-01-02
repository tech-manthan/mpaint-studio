import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// Something a key, a finger tap or a pen button can do.
enum StudioAction {
  none('Nothing'),
  undo('Undo'),
  redo('Redo'),
  brush('Brush'),
  eraser('Eraser'),
  smudge('Smudge'),
  fill('Fill'),
  lasso('Lasso'),
  wand('Magic wand'),
  move('Move'),
  text('Add text'),
  lines('Edit lines'),
  clone('Clone'),
  picker('Pick a colour from the drawing'),
  eraserToggle('Switch between brush and eraser'),
  flipView('Mirror the view'),
  hideBars('Hide the bars'),
  fit('Fit to screen'),
  zoomIn('Zoom in'),
  zoomOut('Zoom out'),
  rotateLeft('Turn left'),
  rotateRight('Turn right'),
  smaller('Smaller brush'),
  bigger('Bigger brush'),
  newLayer('New layer'),
  search('Find a tool or setting…'),
  warp('Warp'),
  liquify('Liquify'),
  pixelArt('Pixel art mode'),
  practice('Practice'),
  shapes('Pen and shapes');

  const StudioAction(this.label);
  final String label;

  /// Turns, zooms and resizes go on while the key is held.
  bool get repeats => const {zoomIn, zoomOut, rotateLeft, rotateRight, smaller, bigger}.contains(this);
}

/// What sets off an action: a key, a quick tap with some fingers, or a
/// pen's or mouse's extra button. Saved by [id].
sealed class Trigger {
  const Trigger();
  String get id;
  String get label;

  static Trigger? parse(String id) {
    if (id.startsWith('key:')) {
      final k = int.tryParse(id.substring(4));
      final key = k == null ? null : LogicalKeyboardKey.findKeyByKeyId(k);
      return key == null ? null : KeyTrigger(key);
    }
    return OtherTrigger.values.where((t) => t.id == id).firstOrNull;
  }
}

/// A key pressed on its own (with Shift for the opposite turn or size).
class KeyTrigger extends Trigger {
  const KeyTrigger(this.key);
  final LogicalKeyboardKey key;
  @override
  String get id => 'key:${key.keyId}';
  @override
  String get label => switch (key) {
    LogicalKeyboardKey.tab => 'Tab',
    LogicalKeyboardKey.bracketLeft => '[',
    LogicalKeyboardKey.bracketRight => ']',
    _ => key.keyLabel.isEmpty ? key.debugName ?? '?' : key.keyLabel.toUpperCase(),
  };

  @override
  bool operator ==(Object other) => other is KeyTrigger && other.key == key;
  @override
  int get hashCode => key.hashCode;

  /// Keys the app keeps for itself: they confirm, cancel, delete, pan or
  /// show help.
  static bool reserved(LogicalKeyboardKey k) => _reserved.contains(k);

  static final _reserved = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.delete,
    LogicalKeyboardKey.backspace,
    LogicalKeyboardKey.slash,
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.capsLock,
  };
}

/// Finger taps and extra buttons.
class OtherTrigger extends Trigger {
  const OtherTrigger._(this.id, this.label, this.group);
  @override
  final String id;
  @override
  final String label;

  /// 0: finger taps, 1: pen and mouse buttons.
  final int group;

  static const tap2 = OtherTrigger._('tap2', 'Two-finger tap', 0);
  static const tap3 = OtherTrigger._('tap3', 'Three-finger tap', 0);
  static const tap4 = OtherTrigger._('tap4', 'Four-finger tap', 0);
  static const penButton = OtherTrigger._('penButton', 'Pen side button', 1);
  static const penSecondButton = OtherTrigger._('penSecondButton', 'Pen second button', 1);
  static const mouseBack = OtherTrigger._('mouseBack', 'Mouse back button', 1);
  static const mouseForward = OtherTrigger._('mouseForward', 'Mouse forward button', 1);
  static const values = [tap2, tap3, tap4, penButton, penSecondButton, mouseBack, mouseForward];
}

/// What each key, tap and button does out of the box.
final Map<String, StudioAction> defaultShortcuts = {
  for (final (k, a) in [
    (LogicalKeyboardKey.keyB, StudioAction.brush),
    (LogicalKeyboardKey.keyS, StudioAction.smudge),
    (LogicalKeyboardKey.keyE, StudioAction.eraser),
    (LogicalKeyboardKey.keyG, StudioAction.fill),
    (LogicalKeyboardKey.keyL, StudioAction.lasso),
    (LogicalKeyboardKey.keyW, StudioAction.wand),
    (LogicalKeyboardKey.keyV, StudioAction.move),
    (LogicalKeyboardKey.keyT, StudioAction.text),
    (LogicalKeyboardKey.keyA, StudioAction.lines),
    (LogicalKeyboardKey.keyC, StudioAction.clone),
    (LogicalKeyboardKey.keyI, StudioAction.picker),
    (LogicalKeyboardKey.keyM, StudioAction.flipView),
    (LogicalKeyboardKey.keyR, StudioAction.rotateRight),
    (LogicalKeyboardKey.keyP, StudioAction.practice),
    (LogicalKeyboardKey.keyU, StudioAction.shapes),
    (LogicalKeyboardKey.tab, StudioAction.hideBars),
    (LogicalKeyboardKey.bracketLeft, StudioAction.smaller),
    (LogicalKeyboardKey.bracketRight, StudioAction.bigger),
  ])
    KeyTrigger(k).id: a,
  OtherTrigger.tap2.id: StudioAction.undo,
  OtherTrigger.tap3.id: StudioAction.redo,
  OtherTrigger.tap4.id: StudioAction.hideBars,
  OtherTrigger.mouseBack.id: StudioAction.undo,
  OtherTrigger.mouseForward.id: StudioAction.redo,
};

/// The person's own shortcuts on top of [defaultShortcuts].
class ShortcutMap {
  ShortcutMap([Map<String, StudioAction>? changes]) : _changes = {...?changes};
  final Map<String, StudioAction> _changes;

  StudioAction operator [](Trigger t) => _changes[t.id] ?? defaultShortcuts[t.id] ?? StudioAction.none;

  /// Every key with an action, in key order.
  List<(KeyTrigger, StudioAction)> get keys {
    final ids = {...defaultShortcuts.keys, ..._changes.keys}.where((id) => id.startsWith('key:'));
    final out = [
      for (final id in ids)
        if (Trigger.parse(id) case final KeyTrigger k when this[k] != StudioAction.none) (k, this[k]),
    ];
    out.sort((a, b) => a.$1.label.compareTo(b.$1.label));
    return out;
  }

  /// Whether a pen or mouse button does something, so it should not draw.
  bool get buttonsUsed => OtherTrigger.values.any((t) => t.group == 1 && this[t] != StudioAction.none);

  ShortcutMap set(Trigger t, StudioAction a) {
    final next = Map.of(_changes);
    if (defaultShortcuts[t.id] == a || (a == StudioAction.none && !defaultShortcuts.containsKey(t.id))) {
      next.remove(t.id);
    } else {
      next[t.id] = a;
    }
    return ShortcutMap(next);
  }

  bool get changed => _changes.isNotEmpty;

  Map<String, String> toJson() => {for (final e in _changes.entries) e.key: e.value.name};

  static ShortcutMap fromJson(Object? j) {
    if (j is! Map) return ShortcutMap();
    return ShortcutMap({
      for (final e in j.entries)
        if (e.key is String && Trigger.parse(e.key as String) != null)
          e.key as String: ?StudioAction.values.where((a) => a.name == e.value).firstOrNull,
    });
  }
}

/// Sets what keys, finger taps and pen buttons do.
class ShortcutsPage extends StatefulWidget {
  const ShortcutsPage({super.key, required this.shortcuts, required this.onChanged});
  final ShortcutMap shortcuts;
  final ValueChanged<ShortcutMap> onChanged;

  @override
  State<ShortcutsPage> createState() => _ShortcutsPageState();
}

class _ShortcutsPageState extends State<ShortcutsPage> {
  late ShortcutMap _map = widget.shortcuts;

  void _set(Trigger t, StudioAction a) {
    setState(() => _map = _map.set(t, a));
    widget.onChanged(_map);
  }

  Future<void> _addKey() async {
    final key = await showDialog<LogicalKeyboardKey>(context: context, builder: (_) => const _KeyCatcher());
    if (key == null || !mounted) return;
    final t = KeyTrigger(key);
    if (_map[t] == StudioAction.none) _set(t, StudioAction.brush);
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    Widget row(Trigger t, {bool removable = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        spacing: 12,
        children: [
          SizedBox(
            width: t is KeyTrigger ? 64 : 170,
            child: t is KeyTrigger
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(color: c.raise, borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      t.label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  )
                : Text(tr(t.label), style: const TextStyle(fontSize: 15)),
          ),
          Expanded(
            child: DropdownButton<StudioAction>(
              key: ValueKey('shortcut-${t.id}'),
              isExpanded: true,
              value: _map[t],
              items: [for (final a in StudioAction.values) DropdownMenuItem(value: a, child: Text(tr(a.label)))],
              onChanged: (a) {
                if (a != null) _set(t, a);
              },
            ),
          ),
        ],
      ),
    );
    Widget head(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(6, 22, 6, 8),
      child: Text(
        tr(s),
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.text2),
      ),
    );
    Widget box(List<Widget> rows) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(color: c.sheet, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
    return Scaffold(
      backgroundColor: c.desk,
      appBar: AppBar(title: Text(tr('Shortcuts')), backgroundColor: c.desk),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
            child: Text(
              tr('Pick what each key, tap and button does. Ctrl and Cmd keys stay as they are.'),
              style: TextStyle(fontSize: 13, color: c.text2),
            ),
          ),
          head('FINGER TAPS'),
          box([for (final t in OtherTrigger.values.where((t) => t.group == 0)) row(t)]),
          head('PEN AND MOUSE BUTTONS'),
          box([
            for (final t in OtherTrigger.values.where((t) => t.group == 1)) row(t),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                tr('A pen touch with a button held does the action and draws nothing. Set it to Nothing to draw.'),
                style: TextStyle(fontSize: 12, color: c.text2),
              ),
            ),
          ]),
          head('KEYS'),
          box([
            for (final (k, _) in _map.keys) row(k),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(onPressed: _addKey, icon: const Icon(Icons.add), label: Text(tr('Add a key'))),
            ),
          ]),
          const SizedBox(height: 16),
          if (_map.changed)
            StudioButton(
              'Put the usual shortcuts back',
              onPressed: () {
                setState(() => _map = ShortcutMap());
                widget.onChanged(_map);
              },
            ),
        ],
      ),
    );
  }
}

/// Waits for one key.
class _KeyCatcher extends StatefulWidget {
  const _KeyCatcher();

  @override
  State<_KeyCatcher> createState() => _KeyCatcherState();
}

class _KeyCatcherState extends State<_KeyCatcher> {
  final _focus = FocusNode();
  String? _note;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _focus,
    autofocus: true,
    onKeyEvent: (_, e) {
      if (e is! KeyDownEvent) return KeyEventResult.handled;
      if (e.logicalKey == LogicalKeyboardKey.escape) {
        Navigator.pop(context);
      } else if (KeyTrigger.reserved(e.logicalKey)) {
        setState(() => _note = tr('That key is kept for the app. Try another.'));
      } else {
        Navigator.pop(context, e.logicalKey);
      }
      return KeyEventResult.handled;
    },
    child: AlertDialog(
      title: Text(tr('Press a key')),
      content: Text(_note ?? tr('Press the key you want to use, or Esc to stop.')),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel')))],
    ),
  );
}
