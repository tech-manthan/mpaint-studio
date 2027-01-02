import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'ui.dart';
import 'l10n.dart';

/// Whether the app runs on a computer, where the laptop layout is used on a
/// big enough window.
bool get onComputer => switch (defaultTargetPlatform) {
  TargetPlatform.macOS || TargetPlatform.windows || TargetPlatform.linux => true,
  _ => false,
};

/// A key with Ctrl, or Command on a Mac, for the menu's key hints.
SingleActivator cmd(LogicalKeyboardKey key, {bool shift = false}) {
  final mac = defaultTargetPlatform == TargetPlatform.macOS;
  return SingleActivator(key, control: !mac, meta: mac, shift: shift);
}

/// What the laptop menu bar can do.
class LaptopMenuActions {
  const LaptopMenuActions({
    required this.onNew,
    required this.onDrawings,
    required this.onShare,
    required this.onSettings,
    required this.onUndo,
    required this.onRedo,
    required this.onEyedropper,
    required this.onAddLayer,
    required this.onDuplicateLayer,
    required this.onDeleteLayer,
    required this.onLasso,
    required this.onSelectAll,
    required this.onDeselect,
    required this.onInvert,
    required this.onClearSelected,
    required this.onFit,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onTurnLeft,
    required this.onTurnRight,
    required this.onHideBars,
    required this.onSymmetry,
    required this.onTimelapse,
    required this.onGuides,
    required this.onDark,
    required this.onTiming,
    this.onAdjust,
    this.onWand,
    this.onFeather,
    this.onText,
    this.onPicture,
    this.onAnimation,
    this.animating = false,
    this.onLiquify,
    this.onReference,
    this.referenceOpen = false,
    this.onModel,
    this.modelOpen = false,
    this.onWarp,
    this.onPerspective,
    this.onPaper,
    this.onShapes,
    this.onStoryboard,
    this.onPractice,
    this.onTogether,
    this.onPixelArt,
    this.pixelArt = false,
    this.onSearch,
    this.onNavigator,
    this.navigatorOpen = false,
    this.onClone,
    this.onLines,
    this.onWrap,
    this.wrapOn = false,
    this.onFlip,
    this.flipped = false,
    this.onPadHost,
    this.onCheck,
    this.onComic,
    this.onTemplates,
    this.onHistory,
    this.onPose,
    required this.onShortcuts,
    required this.onAbout,
    required this.dark,
    required this.timing,
  });
  final VoidCallback onNew, onDrawings, onShare, onSettings, onEyedropper, onAddLayer, onDuplicateLayer;
  final VoidCallback? onUndo, onRedo, onDeleteLayer, onClearSelected, onDeselect, onInvert;
  final VoidCallback onLasso, onSelectAll, onFit, onZoomIn, onZoomOut, onTurnLeft, onTurnRight, onHideBars;
  final VoidCallback onShortcuts, onAbout, onSymmetry, onTimelapse, onGuides;
  final ValueChanged<bool> onDark, onTiming;
  final bool dark, timing;
  final VoidCallback? onAdjust, onWand, onFeather, onText, onPicture;
  final ValueChanged<bool>? onAnimation;
  final bool animating;
  final VoidCallback? onLiquify, onReference, onModel, onWarp, onPixelArt, onPractice, onTogether;
  final VoidCallback? onPerspective, onPaper, onShapes, onStoryboard;
  final bool referenceOpen, modelOpen, pixelArt;

  /// Opens the search over every tool and setting.
  final VoidCallback? onSearch;
  final VoidCallback? onNavigator;
  final bool navigatorOpen;

  /// The clone tool, and wrap-around for seamless tiles.
  final VoidCallback? onClone;

  /// Edit lines on a stroke layer (or start one).
  final VoidCallback? onLines;
  final ValueChanged<bool>? onWrap;
  final bool wrapOn;
  final VoidCallback? onFlip;
  final bool flipped;
  final VoidCallback? onPadHost;

  /// Greyscale and colour-blind views.
  final VoidCallback? onCheck;

  /// Comic page panels.
  final VoidCallback? onComic;

  /// Writing lines, rangoli and mandala starts.
  final VoidCallback? onTemplates;

  /// The history slider.
  final VoidCallback? onHistory;

  /// The pose figure.
  final VoidCallback? onPose;
}

/// The bar across the top of the laptop layout: the menus, the drawing's
/// name and Share.
class LaptopMenuBar extends StatelessWidget {
  const LaptopMenuBar({super.key, required this.actions, required this.title, required this.saved});
  final LaptopMenuActions actions;
  final String title;
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final a = actions;
    Widget item(String label, VoidCallback? onPressed, {MenuSerializableShortcut? shortcut}) =>
        MenuItemButton(onPressed: onPressed, shortcut: shortcut, child: Text(tr(label)));
    Widget check(String label, bool value, ValueChanged<bool> onChanged) =>
        CheckboxMenuButton(value: value, onChanged: (v) => onChanged(v ?? false), child: Text(tr(label)));
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: c.bar,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Text(
            tr('MPaint Studio'),
            style: TextStyle(fontFamily: titleFont, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 12),
          MenuBar(
            style: MenuStyle(
              backgroundColor: WidgetStatePropertyAll(c.bar),
              elevation: const WidgetStatePropertyAll(0),
              padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            ),
            children: [
              SubmenuButton(
                menuChildren: [
                  item('New drawing…', a.onNew, shortcut: cmd(LogicalKeyboardKey.keyN)),
                  item('My drawings', a.onDrawings),
                  item('Share or export…', a.onShare, shortcut: cmd(LogicalKeyboardKey.keyE)),
                  item('Import a picture…', a.onPicture),
                  const Divider(),
                  item('Settings', a.onSettings, shortcut: cmd(LogicalKeyboardKey.comma)),
                ],
                child: Text(tr('File')),
              ),
              SubmenuButton(
                menuChildren: [
                  item('Undo', a.onUndo, shortcut: cmd(LogicalKeyboardKey.keyZ)),
                  item('Redo', a.onRedo, shortcut: cmd(LogicalKeyboardKey.keyZ, shift: true)),
                  const Divider(),
                  item('Step through history…', a.onHistory, shortcut: cmd(LogicalKeyboardKey.keyH, shift: true)),
                  item(
                    'Pick a colour from the drawing',
                    a.onEyedropper,
                    shortcut: const SingleActivator(LogicalKeyboardKey.keyI),
                  ),
                ],
                child: Text(tr('Edit')),
              ),
              SubmenuButton(
                menuChildren: [
                  item('New layer', a.onAddLayer, shortcut: cmd(LogicalKeyboardKey.keyN, shift: true)),
                  item('Duplicate layer', a.onDuplicateLayer, shortcut: cmd(LogicalKeyboardKey.keyJ)),
                  item('Delete layer', a.onDeleteLayer),
                  item('Add text…', a.onText, shortcut: const SingleActivator(LogicalKeyboardKey.keyT)),
                  item('Comic page…', a.onComic),
                  item('Pose figure…', a.onPose),
                  item('Writing lines and rangoli…', a.onTemplates),
                  const Divider(),
                  item('Adjust colours and filters…', a.onAdjust, shortcut: cmd(LogicalKeyboardKey.keyU)),
                  item('Liquify', a.onLiquify, shortcut: cmd(LogicalKeyboardKey.keyX, shift: true)),
                  if (a.onWarp != null) item('Warp…', a.onWarp),
                  if (a.onPerspective != null) item('Perspective distort…', a.onPerspective),
                  if (a.onShapes != null)
                    item('Pen and shapes…', a.onShapes, shortcut: const SingleActivator(LogicalKeyboardKey.keyU)),
                  if (a.onPaper != null) item('Paper…', a.onPaper),
                  item('Clone from another spot', a.onClone, shortcut: const SingleActivator(LogicalKeyboardKey.keyC)),
                  item('Edit lines', a.onLines, shortcut: const SingleActivator(LogicalKeyboardKey.keyA)),
                ],
                child: Text(tr('Layer')),
              ),
              SubmenuButton(
                menuChildren: [
                  item('Lasso', a.onLasso, shortcut: const SingleActivator(LogicalKeyboardKey.keyL)),
                  item('Magic wand', a.onWand, shortcut: const SingleActivator(LogicalKeyboardKey.keyW)),
                  item('Select all', a.onSelectAll, shortcut: cmd(LogicalKeyboardKey.keyA)),
                  item('Deselect', a.onDeselect, shortcut: cmd(LogicalKeyboardKey.keyD)),
                  item('Invert selection', a.onInvert, shortcut: cmd(LogicalKeyboardKey.keyI, shift: true)),
                  item('Soften the edge…', a.onFeather),
                  item(
                    'Clear what is selected',
                    a.onClearSelected,
                    shortcut: const SingleActivator(LogicalKeyboardKey.delete),
                  ),
                ],
                child: Text(tr('Select')),
              ),
              SubmenuButton(
                menuChildren: [
                  item('Fit to window', a.onFit, shortcut: cmd(LogicalKeyboardKey.digit0)),
                  item('Zoom in', a.onZoomIn, shortcut: cmd(LogicalKeyboardKey.equal)),
                  item('Zoom out', a.onZoomOut, shortcut: cmd(LogicalKeyboardKey.minus)),
                  item(
                    'Turn left',
                    a.onTurnLeft,
                    shortcut: const SingleActivator(LogicalKeyboardKey.keyR, shift: true),
                  ),
                  item('Turn right', a.onTurnRight, shortcut: const SingleActivator(LogicalKeyboardKey.keyR)),
                  if (a.onFlip != null) check('Mirror the view', a.flipped, (_) => a.onFlip!()),
                  if (a.onPadHost != null) item('Phone as a drawing pad…', a.onPadHost),
                  if (a.onTogether != null) item('Draw together…', a.onTogether),
                  item('Hide the bars', a.onHideBars, shortcut: const SingleActivator(LogicalKeyboardKey.tab)),
                  item('Symmetry…', a.onSymmetry),
                  item('Drawing guides…', a.onGuides),
                  item('Watch timelapse', a.onTimelapse),
                  if (a.onAnimation != null) check('Animation', a.animating, a.onAnimation!),
                  if (a.onStoryboard != null) item('Storyboard…', a.onStoryboard),
                  if (a.onReference != null) check('Reference window', a.referenceOpen, (_) => a.onReference!()),
                  if (a.onModel != null) check('3D reference', a.modelOpen, (_) => a.onModel!()),
                  if (a.onPixelArt != null) check('Pixel art mode', a.pixelArt, (_) => a.onPixelArt!()),
                  if (a.onPractice != null) item('Practice…', a.onPractice),
                  if (a.onNavigator != null) check('Navigator', a.navigatorOpen, (_) => a.onNavigator!()),
                  if (a.onWrap != null) check('Wrap-around tiles', a.wrapOn, a.onWrap!),
                  item('Check the colours…', a.onCheck),
                  const Divider(),
                  check('Dark look', a.dark, a.onDark),
                  check('Show timing', a.timing, a.onTiming),
                ],
                child: Text(tr('View')),
              ),
              SubmenuButton(
                menuChildren: [
                  item('Find a tool or setting…', a.onSearch, shortcut: cmd(LogicalKeyboardKey.keyK)),
                  item(
                    'Keyboard shortcuts',
                    a.onShortcuts,
                    shortcut: const SingleActivator(LogicalKeyboardKey.slash, shift: true),
                  ),
                  item('About MPaint Studio', a.onAbout),
                ],
                child: Text(tr('Help')),
              ),
            ],
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                Flexible(
                  child: Text(
                    tr(title),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: saved ? const Color(0xFF2A9D5C) : c.text2, shape: BoxShape.circle),
                ),
                Text(tr(saved ? 'Saved' : 'Saving…'), style: TextStyle(fontSize: 12, color: c.text2)),
              ],
            ),
          ),
          StudioButton('Share', icon: 'share', height: 34, padding: 14, onPressed: a.onShare),
        ],
      ),
    );
  }
}

/// The thin bar along the bottom of the laptop layout.
class LaptopStatusBar extends StatelessWidget {
  const LaptopStatusBar({
    super.key,
    required this.canvasSize,
    required this.zoom,
    required this.turn,
    required this.tool,
    this.onFit,
  });
  final Size canvasSize;
  final double zoom, turn;
  final String tool;
  final VoidCallback? onFit;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final style = TextStyle(fontSize: 12, color: c.text2, fontFeatures: const [FontFeature.tabularFigures()]);
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: c.bar,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Row(
        spacing: 18,
        children: [
          Text(tr('${canvasSize.width.round()} × ${canvasSize.height.round()} px'), style: style),
          InkWell(
            onTap: onFit,
            child: Text(tr('Zoom ${(zoom * 100).round()}%'), style: style),
          ),
          Text(tr('Turn ${turn.round()}°'), style: style),
          Expanded(
            child: Text(
              tr('Space to pan · Ctrl scroll to zoom · R to turn'),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: style,
            ),
          ),
          Text(tr(tool), style: style),
        ],
      ),
    );
  }
}

/// The keys, for Help > Keyboard shortcuts.
const keyboardShortcuts = [
  ('B, S, E, G, L, V', 'Brush, smudge, eraser, fill, lasso, move'),
  ('W', 'Magic wand'),
  ('T', 'Add text'),
  ('I', 'Pick a colour from the drawing'),
  ('[ and ]', 'Smaller and bigger brush'),
  ('Ctrl Z, Ctrl Shift Z', 'Undo, redo'),
  ('Space and drag', 'Move the canvas'),
  ('Ctrl and scroll', 'Zoom'),
  ('R, Shift R', 'Turn right, turn left'),
  ('Ctrl 0', 'Fit to window'),
  ('Tab', 'Hide or show the bars'),
  ('Enter, Esc', 'Apply or cancel a move'),
  ('Ctrl N, Ctrl E', 'New drawing, share'),
  ('Ctrl U', 'Adjust colours and filters'),
  ('Ctrl Shift X', 'Liquify'),
  ('Ctrl Shift H', 'Step through history'),
  ('Enter, Esc', 'Keep or cancel a liquify'),
  ('Ctrl K', 'Find a tool or setting'),
  ('C', 'Clone'),
  ('A', 'Edit lines on a stroke layer'),
  ('M', 'Mirror the view'),
];

/// A small window listing the keys.
class ShortcutsDialog extends StatelessWidget {
  const ShortcutsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Dialog(
      backgroundColor: c.sheet,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHead(tr('Keyboard shortcuts'), onClose: () => Navigator.pop(context)),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (keys, what) in keyboardShortcuts)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 170,
                                child: Text(
                                  tr(keys),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Expanded(
                                child: Text(tr(what), style: TextStyle(fontSize: 13, color: c.text2)),
                              ),
                            ],
                          ),
                        ),
                    ],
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
