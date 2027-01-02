import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'preset_previews.dart';
import 'theme.dart';
import 'tip_shapes.dart';
import 'toolbars.dart';
import 'gallery_page.dart';
import 'ui.dart';
import 'l10n.dart';
import 'my_brushes.dart';

/// The four brushes, each with a stroke preview and a settings button.
class BrushesSheet extends StatefulWidget {
  const BrushesSheet({
    super.key,
    required this.preset,
    required this.onPick,
    required this.onSettings,
    this.onClose,
    this.compact = false,
    this.mine = const [],
    this.onPickMine,
    this.onDeleteMine,
    this.onImport,
    this.onExport,
  });
  final BrushPreset preset;
  final ValueChanged<BrushPreset> onPick, onSettings;
  final VoidCallback? onClose;

  /// One short row per brush with its icon, for the laptop's side dock.
  final bool compact;

  /// The person's own brushes, shown first.
  final List<MyBrush> mine;
  final ValueChanged<MyBrush>? onPickMine, onDeleteMine;
  final VoidCallback? onImport, onExport;

  @override
  State<BrushesSheet> createState() => _BrushesSheetState();
}

class _BrushesSheetState extends State<BrushesSheet> {
  final _query = TextEditingController();

  BrushPreset get preset => widget.preset;
  ValueChanged<BrushPreset> get onPick => widget.onPick;
  ValueChanged<BrushPreset> get onSettings => widget.onSettings;
  bool get compact => widget.compact;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _matches(String name, String extra) {
    final q = _query.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${tr(name)} $name $extra'.toLowerCase().contains(q);
  }

  Widget _row(BuildContext context, BrushPreset p) {
    final c = StudioColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p == preset ? c.accentSoft : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p == preset ? c.accent : c.line, width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onPick(p),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                  child: Row(
                    spacing: 12,
                    children: [
                      Container(
                        width: 132,
                        height: 36,
                        decoration: BoxDecoration(color: StudioColors.paper, borderRadius: BorderRadius.circular(8)),
                        alignment: Alignment.center,
                        child: Image.asset(
                          presetPreview(p),
                          width: 128,
                          height: 33,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            Text(tr(presetName(p)), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                            Text(
                              tr(presetDescriptions[p.name] ?? ''),
                              style: TextStyle(fontSize: 12, color: c.text2, height: 1.3),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ToolButton(icon: 'sliders', label: tr('${presetName(p)} settings'), onPressed: () => onSettings(p)),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }

  /// A small chip per brush, for the laptop's side dock.
  Widget _chip(BuildContext context, BrushPreset p) {
    final c = StudioColors.of(context);
    final on = p == preset;
    return Tooltip(
      message: presetDescriptions[p.name] ?? presetName(p),
      child: Material(
        color: on ? c.accentSoft : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: on ? c.accent : c.line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => onPick(p),
          onLongPress: () => onSettings(p),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                StudioIcon(presetIcon(p), size: 16),
                Text(tr(presetName(p)), style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final mine = widget.mine.where((b) => _matches(b.name, presetName(b.preset))).toList();
    final shown = {
      for (final cat in BrushCategory.values)
        cat: BrushPreset.values
            .where((p) => p.category == cat && _matches(presetName(p), '${cat.label} ${presetDescriptions[p.name]}'))
            .toList(),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          tr('Brushes'),
          onClose: widget.onClose,
          trailing: [
            if (compact)
              ToolButton(
                icon: 'sliders',
                label: tr('${presetName(preset)} settings'),
                onPressed: () => onSettings(preset),
              ),
          ],
        ),
        SizedBox(
          height: 44,
          child: TextField(
            controller: _query,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: tr('Find a brush'),
              isDense: true,
              prefixIcon: Padding(
                padding: const EdgeInsets.all(12),
                child: StudioIcon('search', size: 18, color: c.text2),
              ),
              filled: true,
              fillColor: c.raise,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (mine.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 6, left: 2),
            child: Text(
              tr('MY BRUSHES'),
              style: TextStyle(fontSize: 11, letterSpacing: 0.8, fontWeight: FontWeight.w600, color: c.text2),
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final b in mine)
                InputChip(
                  avatar: b.tip != null ? TipThumb(b.tip, size: 18) : StudioIcon(presetIcon(b.preset), size: 16),
                  label: Text(b.name),
                  onPressed: () => widget.onPickMine?.call(b),
                  onDeleted: widget.onDeleteMine == null ? null : () => widget.onDeleteMine!(b),
                  deleteButtonTooltipMessage: tr('Remove ${b.name}'),
                ),
            ],
          ),
        ],
        for (final cat in BrushCategory.values)
          if (shown[cat]!.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.only(top: compact ? 4 : 6, bottom: 6, left: 2),
              child: Text(
                tr(cat.label.toUpperCase()),
                style: TextStyle(fontSize: 11, letterSpacing: 0.8, fontWeight: FontWeight.w600, color: c.text2),
              ),
            ),
            if (compact)
              Wrap(spacing: 6, runSpacing: 6, children: [for (final p in shown[cat]!) _chip(context, p)])
            else
              for (final p in shown[cat]!) _row(context, p),
          ],
        if (mine.isEmpty && shown.values.every((l) => l.isEmpty))
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(tr('No brush by that name'), style: TextStyle(color: c.text2)),
          ),
        if (widget.onImport != null || widget.onExport != null)
          Row(
            children: [
              if (widget.onImport != null)
                TextButton(
                  onPressed: widget.onImport,
                  child: Text(
                    tr('Import brushes'),
                    style: TextStyle(color: c.text, fontWeight: FontWeight.w600),
                  ),
                ),
              if (widget.onExport != null && widget.mine.isNotEmpty)
                TextButton(
                  onPressed: widget.onExport,
                  child: Text(
                    tr('Export my brushes'),
                    style: TextStyle(color: c.text, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            tr('Eraser and smudge use the brush tip you pick here.'),
            style: TextStyle(fontSize: 12, color: c.text2),
          ),
        ),
      ],
    );
  }
}

/// One brush's settings, in four tabs: stroke, tip, pen and randomness.
class BrushSettingsSheet extends StatefulWidget {
  const BrushSettingsSheet({
    super.key,
    required this.preset,
    required this.brush,
    required this.maxSize,
    required this.onChanged,
    this.onBack,
    this.onClose,
    this.advanced = false,
    this.onSave,
    this.wet,
    this.onWet,
    this.tip,
    this.onTip,
    this.onTipFromPicture,
  });
  final BrushPreset preset;
  final BrushSettings brush;

  /// The brush's picture tip, or null for round; [onTip] changes it.
  final MPaintBrushTip? tip;
  final ValueChanged<MPaintBrushTip?>? onTip;
  final VoidCallback? onTipFromPicture;

  /// How much water the brush carries when it paints wet, or null when dry.
  final double? wet;
  final ValueChanged<double?>? onWet;

  /// Saves these settings as one of My brushes.
  final VoidCallback? onSave;
  final double maxSize;

  /// Open with every setting showing, not just the main ones.
  final bool advanced;
  final ValueChanged<BrushSettings> onChanged;
  final VoidCallback? onBack, onClose;

  @override
  State<BrushSettingsSheet> createState() => _BrushSettingsSheetState();
}

class _BrushSettingsSheetState extends State<BrushSettingsSheet> {
  var _tab = 0;
  late bool _more = widget.advanced;

  static double _pressureMin(double shipped) => shipped < 1 ? shipped : 0.3;

  @override
  Widget build(BuildContext context) {
    final b = widget.brush;
    final shipped = BrushSettings.preset(widget.preset);
    void set(BrushSettings n) => widget.onChanged(n);
    String pct(double v) => '${(v * 100).round()}%';
    final tabs = [
      [
        LabeledSlider(
          label: tr('Size'),
          value: b.radius,
          min: 1,
          max: widget.maxSize,
          text: '${b.radius.round()} px',
          onChanged: (v) => set(b.copyWith(radius: v)),
        ),
        LabeledSlider(
          label: tr('Opacity'),
          value: b.opacity,
          min: 0.05,
          max: 1,
          text: pct(b.opacity),
          onChanged: (v) => set(b.copyWith(opacity: v)),
        ),
        LabeledSlider(
          label: tr('Flow'),
          value: b.flow,
          min: 0.01,
          max: 1,
          text: pct(b.flow),
          onChanged: (v) => set(b.copyWith(flow: v)),
        ),
        LabeledSlider(
          label: tr('Spacing'),
          value: b.spacing,
          min: 0.02,
          max: shipped.spacing > 0.4 ? (shipped.spacing * 2).clamp(0.5, 4.0) : 0.5,
          text: pct(b.spacing),
          onChanged: (v) => set(b.copyWith(spacing: v)),
        ),
        LabeledSlider(
          label: tr('Smoothing'),
          value: b.smoothing,
          text: pct(b.smoothing),
          onChanged: (v) => set(b.copyWith(smoothing: v)),
        ),
      ],
      [
        if (widget.onTip != null)
          TipPicker(tip: widget.tip, onTip: widget.onTip!, onFromPicture: widget.onTipFromPicture),
        LabeledSlider(
          label: tr('Hardness'),
          value: b.hardness,
          text: pct(b.hardness),
          onChanged: (v) => set(b.copyWith(hardness: v)),
        ),
        LabeledSlider(
          label: tr('Angle'),
          value: b.angle,
          max: 3.14159,
          text: '${(b.angle * 180 / 3.14159).round()}°',
          onChanged: (v) => set(b.copyWith(angle: v)),
        ),
        LabeledSlider(
          label: tr('Roundness'),
          value: b.roundness,
          min: 0.05,
          max: 1,
          text: pct(b.roundness),
          onChanged: (v) => set(b.copyWith(roundness: v)),
        ),
        LabeledSlider(
          label: tr('Tilt shape'),
          value: b.tiltShape,
          text: pct(b.tiltShape),
          onChanged: (v) => set(b.copyWith(tiltShape: v)),
        ),
        LabeledSlider(
          label: tr('Turn with the stroke'),
          value: b.followDirection,
          text: pct(b.followDirection),
          onChanged: (v) => set(b.copyWith(followDirection: v)),
        ),
        LabeledSlider(
          label: tr('Paper grain'),
          value: b.grain,
          text: pct(b.grain),
          onChanged: (v) => set(b.copyWith(grain: v)),
        ),
        if (b.grain > 0)
          LabeledSlider(
            label: tr('Grain size'),
            value: b.grainScale,
            min: 0.5,
            max: 6,
            text: '${b.grainScale.toStringAsFixed(1)}x',
            onChanged: (v) => set(b.copyWith(grainScale: v)),
          ),
      ],
      [
        SwitchRow(
          label: tr('Pressure changes size'),
          sub: tr('Light pressure draws thinner lines'),
          value: b.sizeMin < 1,
          onChanged: (on) => set(b.copyWith(sizeMin: on ? _pressureMin(shipped.sizeMin) : 1)),
        ),
        if (b.sizeMin < 1)
          LabeledSlider(
            label: tr('Thinnest'),
            value: b.sizeMin,
            max: 0.99,
            text: pct(b.sizeMin),
            onChanged: (v) => set(b.copyWith(sizeMin: v)),
          ),
        const Divider(),
        SwitchRow(
          label: tr('Pressure changes flow'),
          sub: tr('Light pressure lays down less paint'),
          value: b.flowMin < 1,
          onChanged: (on) => set(b.copyWith(flowMin: on ? _pressureMin(shipped.flowMin) : 1)),
        ),
        if (b.flowMin < 1)
          LabeledSlider(
            label: tr('Lightest'),
            value: b.flowMin,
            max: 0.99,
            text: pct(b.flowMin),
            onChanged: (v) => set(b.copyWith(flowMin: v)),
          ),
        const Divider(),
        LabeledSlider(
          label: tr('Speed thins the line'),
          value: b.speedSize,
          text: pct(b.speedSize),
          onChanged: (v) => set(b.copyWith(speedSize: v)),
        ),
        LabeledSlider(
          label: tr('Speed lightens the line'),
          value: b.speedFlow,
          text: pct(b.speedFlow),
          onChanged: (v) => set(b.copyWith(speedFlow: v)),
        ),
      ],
      [
        LabeledSlider(
          label: tr('Scatter'),
          value: b.scatter,
          max: 20,
          text: b.scatter == 0 ? 'Off' : '${b.scatter.toStringAsFixed(1)}x',
          onChanged: (v) => set(b.copyWith(scatter: v)),
        ),
        LabeledSlider(
          label: tr('Dabs per step'),
          value: b.count.toDouble(),
          min: 1,
          max: 16,
          text: '${b.count}',
          onChanged: (v) => set(b.copyWith(count: v.round())),
        ),
        LabeledSlider(
          label: tr('Size changes'),
          value: b.sizeJitter,
          text: pct(b.sizeJitter),
          onChanged: (v) => set(b.copyWith(sizeJitter: v)),
        ),
        LabeledSlider(
          label: tr('Flow changes'),
          value: b.flowJitter,
          text: pct(b.flowJitter),
          onChanged: (v) => set(b.copyWith(flowJitter: v)),
        ),
        LabeledSlider(
          label: tr('Angle changes'),
          value: b.angleJitter,
          text: pct(b.angleJitter),
          onChanged: (v) => set(b.copyWith(angleJitter: v)),
        ),
        LabeledSlider(
          label: tr('Colour changes'),
          value: b.lightnessJitter,
          text: pct(b.lightnessJitter),
          onChanged: (v) => set(b.copyWith(lightnessJitter: v)),
        ),
        LabeledSlider(
          label: tr('Hue changes'),
          value: b.hueJitter,
          text: pct(b.hueJitter),
          onChanged: (v) => set(b.copyWith(hueJitter: v)),
        ),
        LabeledSlider(
          label: tr('Strength changes'),
          value: b.saturationJitter,
          text: pct(b.saturationJitter),
          onChanged: (v) => set(b.copyWith(saturationJitter: v)),
        ),
      ],
    ];
    final c = StudioColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          tr(presetName(widget.preset)),
          onBack: widget.onBack,
          onClose: widget.onClose,
          trailing: [
            TextButton(
              onPressed: () => set(shipped.copyWith(radius: b.radius)),
              child: Text(
                tr('Reset'),
                style: TextStyle(color: c.accent, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        if (widget.onWet != null) ...[
          SwitchRow(
            label: 'Wet paint',
            sub: 'Flows, gathers at its edges and dries over a few seconds',
            value: widget.wet != null,
            onChanged: (v) => widget.onWet!(v ? 0.8 : null),
          ),
          if (widget.wet != null)
            LabeledSlider(
              label: tr('Water'),
              value: widget.wet!,
              min: 0.1,
              max: 1,
              text: pct(widget.wet!),
              onChanged: widget.onWet!,
            ),
        ],
        if (_more) ...[
          Segmented<int>(
            items: const [(0, 'Stroke'), (1, 'Tip'), (2, 'Pen'), (3, 'Random')],
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: 8),
          ...tabs[_tab],
          if (widget.onSave != null) ...[
            const SizedBox(height: 6),
            StudioButton('Save as my brush', kind: StudioButtonKind.soft, onPressed: widget.onSave),
          ],
        ] else ...[
          // The main settings; the rest are one tap away.
          tabs[0][0],
          tabs[0][1],
          tabs[0][4],
          tabs[2][0],
          const SizedBox(height: 4),
          StudioButton('More settings', kind: StudioButtonKind.soft, onPressed: () => setState(() => _more = true)),
        ],
      ],
    );
  }
}

/// The layers, top first, the paper under them, and what can be done to the
/// selected layer.
class LayersSheet extends StatelessWidget {
  const LayersSheet({
    super.key,
    required this.canvas,
    required this.layers,
    required this.selected,
    required this.onSelect,
    this.onClose,
    this.onGroupsChanged,
    this.onComps,
    this.onEditLines,
    this.onAddAdjustment,
    this.onEditAdjustment,
  });
  final MPaintCanvas canvas;

  /// Adds an adjustment layer above the selected one ([onEditAdjustment]
  /// changes an existing one).
  final VoidCallback? onAddAdjustment;
  final ValueChanged<int>? onEditAdjustment;
  final List<MPaintLayer> layers;

  /// Picks the tool that edits a stroke layer's lines.
  final VoidCallback? onEditLines;

  /// Opens the layer comps.
  final VoidCallback? onComps;
  final int? selected;
  final ValueChanged<int> onSelect;
  final VoidCallback? onClose;

  /// Groups changed (they live on the canvas, not in [layers]).
  final VoidCallback? onGroupsChanged;

  /// While one layer is shown alone, how every layer was shown before.
  static final _soloSaved = Expando<Map<int, bool>>();

  /// Shows only [only] (and its mask), or puts every layer back as it was.
  void _toggleSolo(MPaintLayer only) {
    final saved = _soloSaved[canvas];
    if (saved != null) {
      for (final l in layers) {
        final was = saved[l.id];
        if (was != null && was != l.visible) {
          canvas.setLayerProps(l.id, opacity: l.opacity, visible: was, blend: l.blend);
        }
      }
      _soloSaved[canvas] = null;
      return;
    }
    _soloSaved[canvas] = {for (final l in layers) l.id: l.visible};
    final i = layers.indexWhere((l) => l.id == only.id);
    final keep = {only.id, if (i + 1 < layers.length && layers[i + 1].mask) layers[i + 1].id};
    for (final l in layers) {
      final show = keep.contains(l.id);
      if (show != l.visible) canvas.setLayerProps(l.id, opacity: l.opacity, visible: show, blend: l.blend);
    }
  }

  static String blendName(MPaintBlendMode m) {
    final n = m.name.replaceAllMapped(RegExp('[A-Z]'), (x) => ' ${x[0]!.toLowerCase()}');
    return n[0].toUpperCase() + n.substring(1);
  }

  Future<String?> _askName(BuildContext context, String title, String now) async {
    final controller = TextEditingController(text: now);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr(title)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 64,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: Text(tr('Rename'))),
        ],
      ),
    );
    controller.dispose();
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _rename(BuildContext context, MPaintLayer layer) async {
    final name = await _askName(context, 'Rename layer', layer.name);
    if (name != null) canvas.renameLayer(layer.id, name);
  }

  /// The layer mask on the layer at [i] (bottom first), if it has one.
  MPaintLayer? _maskOf(int i) {
    final above = i + 1 < layers.length ? layers[i + 1] : null;
    return layers[i].mask || above == null || !above.mask ? null : above;
  }

  /// A layer and its mask move together.
  List<MPaintLayer> _unit(int i) => [layers[i], ?_maskOf(i)];

  void _move(MPaintLayer layer, {required bool up}) {
    final i = layers.indexOf(layer);
    final unit = _unit(i);
    if (up) {
      final next = i + unit.length;
      if (next >= layers.length) return;
      for (final (j, l) in _unit(next).indexed) {
        canvas.moveLayer(l.id, i + j);
      }
    } else {
      if (i == 0) return;
      var start = i - 1;
      if (layers[start].mask && start > 0) start--;
      for (final (j, l) in unit.indexed) {
        canvas.moveLayer(l.id, start + j);
      }
    }
  }

  void _setGroups(List<MPaintGroup> groups) {
    canvas.setGroups(groups);
    onGroupsChanged?.call();
  }

  void _putInGroup(MPaintLayer layer, int group) {
    final i = layers.indexOf(layer);
    for (final l in _unit(i)) {
      canvas.setLayerMaskAndGroup(l.id, mask: l.mask, group: group);
    }
  }

  void _newGroup(MPaintLayer layer) {
    final groups = canvas.groups;
    final id = groups.fold<int>(0, (a, g) => g.id > a ? g.id : a) + 1;
    _setGroups([...groups, MPaintGroup(id: id, name: '${tr('Group')} $id')]);
    _putInGroup(layer, id);
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final groups = {for (final g in canvas.groups) g.id: g};
    final currentAny = layers.where((l) => l.id == selected).firstOrNull ?? layers.lastOrNull;
    // The row picked: a mask picks the layer it is on.
    final currentIndex = currentAny == null ? -1 : layers.indexOf(currentAny);
    final current = currentAny != null && currentAny.mask && currentIndex > 0 ? layers[currentIndex - 1] : currentAny;
    final editingMask = currentAny != null && currentAny.mask;
    final rows = <Widget>[];
    var number = layers.where((l) => !l.mask).length;
    int? openGroup;
    for (var i = layers.length - 1; i >= 0; i--) {
      final l = layers[i];
      if (l.mask && i > 0) continue;
      final group = groups[l.group];
      if (group != null && openGroup != group.id) {
        rows.add(_groupRow(context, c, group));
      }
      openGroup = group?.id;
      final n = number--;
      if (group != null && group.collapsed) continue;
      rows.add(
        _layerRow(
          context,
          c,
          l,
          _maskOf(i),
          n,
          picked: l.id == current?.id,
          inGroup: group != null,
          editingMask: editingMask && l.id == current?.id,
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          tr('Layers'),
          onClose: onClose,
          trailing: [
            if (onComps != null) ToolButton(icon: 'comps', label: tr('Layer comps'), size: 40, onPressed: onComps),
            if (onAddAdjustment != null)
              ToolButton(
                icon: 'sliders',
                label: tr('Add an adjustment layer: colour changes you can undo any time'),
                size: 40,
                onPressed: onAddAdjustment,
              ),
            ToolButton(
              icon: 'vector',
              label: tr('Add a stroke layer: lines stay editable'),
              size: 40,
              onPressed: () {
                final id = _addAbove(current);
                canvas.setStrokeLayer(id, true);
                canvas.renameLayer(id, tr('Lines'));
                onSelect(id);
              },
            ),
            ToolButton(icon: 'plus', label: tr('Add a layer'), size: 40, onPressed: () => onSelect(_addAbove(current))),
          ],
        ),
        ...rows,
        _paperRow(c),
        if (current != null && editingMask)
          _maskSettings(context, c, current, currentAny)
        else if (current != null)
          _settings(context, c, current, groups[current.group]),
      ],
    );
  }

  /// Adds a layer above [current] (and its mask), in its group.
  int _addAbove(MPaintLayer? current) {
    final at = current == null ? layers.length : layers.indexOf(current) + _unit(layers.indexOf(current)).length;
    final id = canvas.addLayer(index: at);
    if (current != null && current.group != 0) {
      canvas.setLayerMaskAndGroup(id, mask: false, group: current.group);
    }
    return id;
  }

  Widget _groupRow(BuildContext context, StudioColors c, MPaintGroup g) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _setGroups([for (final x in canvas.groups) x.id == g.id ? x.copyWith(collapsed: !x.collapsed) : x]),
      onLongPress: () async {
        final name = await _askName(context, 'Rename group', g.name);
        if (name != null) _setGroups([for (final x in canvas.groups) x.id == g.id ? x.copyWith(name: name) : x]);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 2, 4, 2),
        child: Row(
          spacing: 10,
          children: [
            StudioIcon(g.collapsed ? 'chevronRight' : 'chevronDown', size: 18, color: c.text2),
            StudioIcon('folder', size: 20, color: c.text2),
            Expanded(
              child: Text(
                tr(g.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            if (g.opacity < 1) Text('${(g.opacity * 100).round()}%', style: TextStyle(fontSize: 12, color: c.text2)),
            ToolButton(
              icon: g.visible ? 'eye' : 'eyeoff',
              label: g.visible ? '${tr('Hide the group')} ${g.name}' : '${tr('Show the group')} ${g.name}',
              color: c.text2,
              onPressed: () =>
                  _setGroups([for (final x in canvas.groups) x.id == g.id ? x.copyWith(visible: !x.visible) : x]),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _layerRow(
    BuildContext context,
    StudioColors c,
    MPaintLayer l,
    MPaintLayer? mask,
    int n, {
    required bool picked,
    required bool inGroup,
    required bool editingMask,
  }) => Material(
    color: picked ? c.accentSoft : Colors.transparent,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => onSelect(l.id),
      onLongPress: () => _rename(context, l),
      child: Padding(
        // A clipping mask sits indented over the layer it clips to; layers in
        // a group sit under its name.
        padding: EdgeInsets.fromLTRB(8.0 + (l.clipped ? 20 : 0) + (inGroup ? 18 : 0), 4, 4, 4),
        child: Row(
          spacing: 12,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: StudioColors.paper,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: picked && !editingMask ? c.accent : c.line,
                  width: picked && !editingMask ? 2 : 1,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                tr('$n'),
                style: const TextStyle(color: Color(0xFF55555C), fontWeight: FontWeight.w600),
              ),
            ),
            if (mask != null)
              Semantics(
                button: true,
                selected: editingMask,
                label: tr('Edit the mask'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onSelect(mask.id),
                  child: Container(
                    width: 30,
                    height: 44,
                    decoration: BoxDecoration(
                      color: mask.visible ? const Color(0xFF2A2A2D) : c.raise,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: editingMask ? c.accent : c.line, width: editingMask ? 2 : 1),
                    ),
                    alignment: Alignment.center,
                    child: StudioIcon('mask', size: 16, color: mask.visible ? Colors.white : c.text2),
                  ),
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    tr(l.name.isEmpty ? 'Layer $n' : l.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    [
                      '${(l.opacity * 100).round()}%',
                      tr(blendName(l.blend)),
                      if (l.strokes) tr('Editable lines'),
                      if (l.adjust) tr('Adjustment'),
                      if (l.clipped) tr('Clipped'),
                      if (l.alphaLocked) tr('Locked'),
                      if (mask != null) tr(mask.visible ? 'Mask' : 'Mask off'),
                    ].join(' · '),
                    style: TextStyle(fontSize: 12, color: c.text2),
                  ),
                ],
              ),
            ),
            ToolButton(
              icon: l.visible ? 'eye' : 'eyeoff',
              label: l.visible ? 'Hide ${l.name}' : 'Show ${l.name}',
              color: c.text2,
              onPressed: () => canvas.setLayerProps(l.id, opacity: l.opacity, visible: !l.visible, blend: l.blend),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _paperRow(StudioColors c) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
    child: Row(
      spacing: 12,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: canvas.background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c.line),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(tr('Paper'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              Text(tr('${canvas.width} × ${canvas.height} px'), style: TextStyle(fontSize: 12, color: c.text2)),
            ],
          ),
        ),
        PopupMenuButton<Color>(
          tooltip: tr('Paper colour'),
          icon: StudioIcon('more', size: 18, color: c.text2),
          onSelected: (color) => canvas.background = color,
          itemBuilder: (_) => [
            for (final (name, color) in NewDrawingSheet.papers)
              PopupMenuItem(
                value: color,
                child: Row(
                  spacing: 10,
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.line),
                      ),
                    ),
                    Text(tr('$name paper')),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _maskSettings(BuildContext context, StudioColors c, MPaintLayer owner, MPaintLayer mask) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: c.raise, borderRadius: BorderRadius.circular(16)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('Layer mask'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 6),
          child: Text(
            tr('Paint to hide parts of the layer, erase to bring them back. It shows red while you paint.'),
            style: TextStyle(fontSize: 12, color: c.text2),
          ),
        ),
        _LayerSwitch(
          label: tr('Mask on'),
          value: mask.visible,
          onChanged: (v) => canvas.setLayerProps(mask.id, opacity: mask.opacity, visible: v, blend: mask.blend),
        ),
        const SizedBox(height: 6),
        Row(
          spacing: 8,
          children: [
            Expanded(child: StudioButton('Back to the layer', onPressed: () => onSelect(owner.id))),
            ToolButton(
              icon: 'trash',
              label: tr('Delete the mask'),
              color: c.accent,
              onPressed: () {
                canvas.removeLayer(mask.id);
                onSelect(owner.id);
              },
            ),
          ],
        ),
      ],
    ),
  );

  Widget _settings(BuildContext context, StudioColors c, MPaintLayer current, MPaintGroup? group) {
    final i = layers.indexOf(current);
    final mask = _maskOf(i);
    final below = i > 0 ? layers[i - 1] : null;
    final aboveIndex = i + _unit(i).length;
    final above = aboveIndex < layers.length ? layers[aboveIndex] : null;
    final joinable = current.group == 0
        ? [below, above].whereType<MPaintLayer>().where((l) => l.group != 0).firstOrNull?.group
        : null;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.raise, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          LabeledSlider(
            label: tr('Opacity'),
            value: current.opacity,
            onChanged: (v) => canvas.setLayerProps(
              current.id,
              opacity: v,
              visible: current.visible,
              blend: current.blend,
              record: false,
            ),
            onChangeEnd: (_) => canvas.recordLayerProps(current.id, current),
          ),
          Row(
            children: [
              SizedBox(width: 96, child: Text(tr('Blend'), style: const TextStyle(fontSize: 14))),
              Expanded(
                child: DropdownButton<MPaintBlendMode>(
                  value: current.blend,
                  isExpanded: true,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final m in MPaintBlendMode.values) DropdownMenuItem(value: m, child: Text(tr(blendName(m)))),
                  ],
                  onChanged: (m) {
                    if (m != null) {
                      canvas.setLayerProps(current.id, opacity: current.opacity, visible: current.visible, blend: m);
                    }
                  },
                ),
              ),
            ],
          ),
          _LayerSwitch(
            label: tr('Clip to the layer below'),
            value: current.clipped,
            onChanged: layers.first.id == current.id
                ? null
                : (v) => canvas.setLayerFlags(current.id, clipped: v, alphaLocked: current.alphaLocked),
          ),
          _LayerSwitch(
            label: tr('Paint only on what is there'),
            value: current.alphaLocked,
            onChanged: (v) => canvas.setLayerFlags(current.id, clipped: current.clipped, alphaLocked: v),
          ),
          if (group != null) ...[
            const Divider(height: 16),
            LabeledSlider(
              label: tr('Group'),
              value: group.opacity,
              onChanged: (v) =>
                  _setGroups([for (final x in canvas.groups) x.id == group.id ? x.copyWith(opacity: v) : x]),
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 2,
            children: [
              if (current.adjust && onEditAdjustment != null)
                ToolButton(
                  size: 40,
                  icon: 'sliders',
                  label: tr('Change the adjustment'),
                  onPressed: () => onEditAdjustment!(current.id),
                ),
              if (current.strokes && onEditLines != null)
                ToolButton(size: 40, icon: 'vector', label: tr('Edit the lines'), onPressed: onEditLines),
              if (current.strokes)
                ToolButton(
                  size: 40,
                  icon: 'flatten',
                  label: tr('Make it a plain layer'),
                  onPressed: () {
                    canvas.setStrokeLayer(current.id, false);
                    onSelect(current.id);
                  },
                ),
              ToolButton(
                size: 40,
                icon: 'rename',
                label: tr('Rename layer'),
                onPressed: () => _rename(context, current),
              ),
              ToolButton(
                size: 40,
                icon: 'duplicate',
                label: tr('Duplicate layer'),
                onPressed: () => onSelect(canvas.duplicateLayer(current.id)),
              ),
              ToolButton(
                size: 40,
                icon: 'solo',
                label: tr(_soloSaved[canvas] != null ? 'Show all layers again' : 'Show only this layer'),
                selected: _soloSaved[canvas] != null,
                onPressed: () => _toggleSolo(current),
              ),
              ToolButton(
                size: 40,
                icon: 'mask',
                label: tr(mask == null ? 'Add a mask' : 'Edit the mask'),
                onPressed: () {
                  if (mask != null) {
                    onSelect(mask.id);
                    return;
                  }
                  final id = canvas.addLayer(index: i + 1);
                  canvas.setLayerMaskAndGroup(id, mask: true, group: current.group);
                  canvas.renameLayer(id, tr('Mask'));
                  onSelect(id);
                },
              ),
              if (current.group == 0)
                ToolButton(
                  size: 40,
                  icon: 'folder',
                  label: tr(joinable != null ? 'Join the group next to it' : 'Put in a new group'),
                  onPressed: () => joinable != null ? _putInGroup(current, joinable) : _newGroup(current),
                )
              else
                ToolButton(
                  size: 40,
                  icon: 'ungroup',
                  label: tr('Take out of the group'),
                  onPressed: () => _putInGroup(current, 0),
                ),
              ToolButton(
                size: 40,
                icon: 'up',
                label: tr('Move layer up'),
                onPressed: aboveIndex >= layers.length ? null : () => _move(current, up: true),
              ),
              ToolButton(
                size: 40,
                icon: 'down',
                label: tr('Move layer down'),
                onPressed: i == 0 ? null : () => _move(current, up: false),
              ),
              ToolButton(
                size: 40,
                icon: 'trash',
                label: tr('Delete layer'),
                color: c.accent,
                onPressed: layers.where((l) => !l.mask).length > 1
                    ? () {
                        for (final l in _unit(i).reversed) {
                          canvas.removeLayer(l.id);
                        }
                      }
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A labelled switch in the layer settings.
class _LayerSwitch extends StatelessWidget {
  const _LayerSwitch({required this.label, required this.value, required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Row(
        children: [
          Expanded(child: Text(tr(label), style: const TextStyle(fontSize: 14))),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    ),
  );
}

/// The file types a drawing can be shared as.
enum ShareFormat {
  png,
  pngClear,
  jpeg,
  ora,
  psd,
  layersPng,
  tiff,
  cmykTiff,
  pdf,
  svg,
  vectorPdf,
  video,
  gif,
  apng,
  animationVideo,
  pngFrames,
  spriteSheet,
  flipbookPdf,
}

/// Pick a file type, then share.
class ShareSheet extends StatefulWidget {
  const ShareSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onShare,
    this.onClose,
    this.canVideo = false,
    this.animation = false,
    this.canAnimationVideo = false,
    this.advanced = false,
  });
  final String title, subtitle;

  /// Show every format straight away, not just the main ones.
  final bool advanced;

  /// Offer the animation as a GIF, and as a video when [canAnimationVideo].
  final bool animation, canAnimationVideo;

  /// Offer the timelapse as a video.
  final bool canVideo;
  final ValueChanged<ShareFormat> onShare;
  final VoidCallback? onClose;

  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  var _format = ShareFormat.png;
  late bool _more = widget.advanced;

  /// The formats shown before More formats.
  static const _main = {ShareFormat.png, ShareFormat.pngClear, ShareFormat.jpeg, ShareFormat.psd, ShareFormat.gif};

  static const _cards = [
    (ShareFormat.png, 'PNG', 'Sharp, full quality picture'),
    (ShareFormat.pngClear, 'PNG without paper', 'See-through where nothing is drawn'),
    (ShareFormat.jpeg, 'JPEG', 'Smaller file, good for messages'),
    (ShareFormat.ora, 'OpenRaster (.ora)', 'Keeps every layer. Opens in Krita and MyPaint'),
    (ShareFormat.psd, 'Photoshop (.psd)', 'Keeps every layer. Opens in Photoshop, Procreate and Affinity'),
    (
      ShareFormat.layersPng,
      'Each layer as a PNG (.zip)',
      'One see-through picture per layer, for games, motion and web',
    ),
    (ShareFormat.tiff, 'TIFF for print', 'Full quality at 300 dots per inch, for printers and print shops'),
    (
      ShareFormat.cmykTiff,
      'CMYK TIFF for print shops',
      'Ink colours with the printer profile inside, for shops that ask for CMYK',
    ),
    (ShareFormat.pdf, 'PDF for print', 'One page at 300 dots per inch, to print or send'),
    (
      ShareFormat.svg,
      'SVG with sharp lines',
      'Stroke layers stay sharp at any size. Opens in Inkscape, Illustrator and browsers',
    ),
    (ShareFormat.vectorPdf, 'PDF with sharp lines', 'Stroke layers stay sharp at any size, for print and design tools'),
    (ShareFormat.video, 'Timelapse video (.mp4)', 'The drawing being made, in about 20 seconds'),
    (ShareFormat.gif, 'Animation (.gif)', 'Every frame, looping, for messages and the web'),
    (ShareFormat.apng, 'Animation (.png)', 'Like a GIF, with full colour and soft edges'),
    (ShareFormat.animationVideo, 'Animation video (.mp4)', 'Every frame as a video, played a few times'),
    (ShareFormat.pngFrames, 'Frames as PNGs (.zip)', 'Every frame as its own picture, for video and game tools'),
    (
      ShareFormat.spriteSheet,
      'Sprite sheet (.png and .json)',
      'Every frame on one picture, pixel for pixel, for game engines',
    ),
    (ShareFormat.flipbookPdf, 'Flipbook (.pdf)', 'One frame per page, to print and flip'),
  ];

  bool _offered(ShareFormat f) =>
      (_more || _main.contains(f)) &&
      switch (f) {
        ShareFormat.video => widget.canVideo,
        ShareFormat.gif ||
        ShareFormat.apng ||
        ShareFormat.pngFrames ||
        ShareFormat.spriteSheet ||
        ShareFormat.flipbookPdf => widget.animation,
        ShareFormat.animationVideo => widget.animation && widget.canAnimationVideo,
        _ => true,
      };

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(tr('Share drawing'), onClose: widget.onClose),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Text(tr(widget.title), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              Text(tr(widget.subtitle), style: TextStyle(fontSize: 13, color: c.text2)),
            ],
          ),
        ),
        RadioGroup<ShareFormat>(
          groupValue: _format,
          onChanged: (v) => setState(() => _format = v ?? _format),
          child: Column(
            spacing: 8,
            children: [
              for (final (f, name, desc) in _cards.where((c) => _offered(c.$1)))
                Material(
                  color: f == _format ? c.accentSoft : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: f == _format ? c.accent : c.line, width: 1.5),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _format = f),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: Row(
                        children: [
                          Radio<ShareFormat>(value: f),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 2,
                              children: [
                                Text(tr(name), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                Text(tr(desc), style: TextStyle(fontSize: 12, color: c.text2)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (!_more)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: StudioButton(
              'More formats',
              kind: StudioButtonKind.soft,
              onPressed: () => setState(() => _more = true),
            ),
          ),
        const SizedBox(height: 16),
        StudioButton('Share', icon: 'share', height: 52, onPressed: () => widget.onShare(_format)),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            tr('Your drawing is also saved on this device as you draw.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: c.text2),
          ),
        ),
      ],
    );
  }
}

/// The More menu.
class MoreMenu extends StatelessWidget {
  const MoreMenu({
    super.key,
    required this.penOnly,
    required this.dark,
    required this.timing,
    required this.onShare,
    required this.onNew,
    required this.onDrawings,
    required this.onPenOnly,
    required this.onDark,
    required this.onTiming,
    required this.onFit,
    required this.onSettings,
    this.onSymmetry,
    this.symmetryOn = false,
    this.onTimelapse,
    this.onGuides,
    this.guidesOn = false,
    this.onAdjust,
    this.onText,
    this.onPicture,
    this.onAnimation,
    this.animating = false,
    this.onLiquify,
    this.onReference,
    this.onModel,
    this.onWarp,
    this.onPractice,
    this.onTogether,
    this.onPixelArt,
    this.pixelArt = false,
    this.onPaper,
    this.onShapes,
    this.onStoryboard,
    this.palmRejection = true,
    this.onPalmRejection,
    this.onSearch,
    this.onNavigator,
    this.onClone,
    this.onWrap,
    this.wrapOn = false,
    this.onCheck,
    this.checkOn = false,
    this.onComic,
    this.onTemplates,
    this.onHistory,
    this.onPose,
    this.onLines,
    this.onPadHost,
    this.onPad,
  });
  final bool penOnly, dark, timing, symmetryOn, guidesOn, wrapOn, checkOn, palmRejection;

  /// Paper texture, the vector pen and shapes, and storyboard panels.
  final VoidCallback? onPaper, onShapes, onStoryboard;
  final ValueChanged<bool>? onPalmRejection;
  final VoidCallback? onSearch, onNavigator, onClone, onWrap, onCheck, onComic, onTemplates, onHistory, onPose;

  /// Edit lines on a stroke layer (or start one).
  final VoidCallback? onLines;

  /// Draw on this from a phone ([onPadHost]), or use this as a pad for a
  /// computer ([onPad]).
  final VoidCallback? onPadHost, onPad;
  final VoidCallback onShare, onNew, onDrawings, onFit, onSettings;
  final VoidCallback? onSymmetry,
      onTimelapse,
      onGuides,
      onAdjust,
      onText,
      onPicture,
      onAnimation,
      onLiquify,
      onReference,
      onModel,
      onWarp,
      onPractice,
      onTogether,
      onPixelArt;
  final bool pixelArt;
  final bool animating;
  final ValueChanged<bool> onPenOnly, onDark, onTiming;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    Widget row(String icon, String label, VoidCallback onTap) => InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            const SizedBox(width: 12),
            StudioIcon(icon, size: 20, color: c.text2),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                tr(label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
    Widget toggle(String label, bool value, ValueChanged<bool> onChanged) => MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onChanged(!value),
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr(label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15),
                ),
              ),
              Transform.scale(
                scale: 0.85,
                child: Switch(value: value, onChanged: onChanged),
              ),
            ],
          ),
        ),
      ),
    );
    final divider = Divider(height: 9, indent: 8, endIndent: 8, color: c.line);
    return Container(
      width: 264,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: c.sheet,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
        boxShadow: c.shadows,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (onSearch != null) row('search', 'Find a tool or setting', onSearch!),
              row('share', 'Share or export', onShare),
              row('plus', 'New drawing', onNew),
              row('grid', 'My drawings', onDrawings),
              row('search', 'Fit to screen', onFit),
              if (onHistory != null) row('history', 'Step through history', onHistory!),
              if (onAnimation != null) row('frames', animating ? 'Animation (on)' : 'Animation', onAnimation!),
              if (onLiquify != null) row('liquify', 'Liquify', onLiquify!),
              if (onLines != null) row('vector', 'Edit lines', onLines!),
              if (onPadHost != null) row('pad', 'Draw on this from a phone', onPadHost!),
              if (onPad != null) row('pad', 'Use as a drawing pad', onPad!),
              if (onClone != null) row('clone', 'Clone from another spot', onClone!),
              if (onWrap != null) row('tile', wrapOn ? 'Wrap-around tiles (on)' : 'Wrap-around tiles', onWrap!),
              if (onCheck != null) row('eye', checkOn ? 'Check the colours (on)' : 'Check the colours', onCheck!),
              if (onReference != null) row('reference', 'Reference', onReference!),
              if (onModel != null) row('cube', '3D reference', onModel!),
              if (onShapes != null) row('vector', 'Pen and shapes', onShapes!),
              if (onWarp != null) row('bend', 'Warp', onWarp!),
              if (onPaper != null) row('brush', 'Paper', onPaper!),
              if (onStoryboard != null) row('frames', 'Storyboard', onStoryboard!),
              if (onPractice != null) row('pose', 'Practice', onPractice!),
              if (onTogether != null) row('pad', 'Draw together', onTogether!),
              if (onPixelArt != null) row('grid', pixelArt ? 'Turn off pixel art mode' : 'Pixel art mode', onPixelArt!),
              if (onNavigator != null) row('navigator', 'Navigator', onNavigator!),
              if (onText != null) row('text', 'Add text or a balloon', onText!),
              if (onComic != null) row('comic', 'Comic page', onComic!),
              if (onPose != null) row('pose', 'Pose figure', onPose!),
              if (onTemplates != null) row('lines', 'Writing lines and rangoli', onTemplates!),
              if (onPicture != null) row('image', 'Import a picture', onPicture!),
              if (onAdjust != null) row('adjust', 'Adjust colours and filters', onAdjust!),
              if (onSymmetry != null) row('flip', symmetryOn ? 'Symmetry (on)' : 'Symmetry', onSymmetry!),
              if (onGuides != null) row('grid', guidesOn ? 'Drawing guides (on)' : 'Drawing guides', onGuides!),
              if (onTimelapse != null) row('film', 'Watch timelapse', onTimelapse!),
              divider,
              toggle('Pen only', penOnly, onPenOnly),
              if (onPalmRejection case final palm?) toggle('Ignore my palm', palmRejection, palm),
              toggle('Dark look', dark, onDark),
              toggle('Show timing', timing, onTiming),
              divider,
              row('gear', 'Settings', onSettings),
            ],
          ),
        ),
      ),
    );
  }
}

/// Picks a drawing guide and whether strokes snap to it.
class GuidesSheet extends StatelessWidget {
  const GuidesSheet({super.key, required this.guides, required this.canvasSize, required this.onChanged, this.onClose});
  final MPaintGuides guides;
  final Size canvasSize;
  final ValueChanged<MPaintGuides> onChanged;
  final VoidCallback? onClose;

  static const kinds = [
    (MPaintGuideKind.off, 'Off', 'No guide lines'),
    (MPaintGuideKind.grid, 'Grid', 'Squares, for layouts and pixel-neat lines'),
    (MPaintGuideKind.isometric, 'Isometric', 'Lines at 30 degrees, for boxes and rooms'),
    (MPaintGuideKind.onePoint, 'One-point perspective', 'Everything heads to one point on the horizon'),
    (MPaintGuideKind.twoPoint, 'Two-point perspective', 'Two points on the horizon, for corners of buildings'),
    (MPaintGuideKind.threePoint, 'Three-point perspective', 'Looking up at or down on tall things'),
    (MPaintGuideKind.ruler, 'Ruler', 'A straight edge to draw along'),
    (MPaintGuideKind.ellipse, 'Ellipse ruler', 'Round shapes, wheels and eyes, at any size and turn'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final g = guides;
    final ruler = g.kind == MPaintGuideKind.ruler || g.kind == MPaintGuideKind.ellipse;
    final perspective = g.isPerspective || ruler;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(tr('Drawing guides'), onClose: onClose),
        RadioGroup<MPaintGuideKind>(
          groupValue: g.kind,
          onChanged: (k) {
            if (k == null) return;
            onChanged(MPaintGuides.forCanvas(k, canvasSize, assist: g.isOff || g.assist));
          },
          child: Column(
            children: [
              for (final (kind, name, sub) in kinds)
                RadioListTile<MPaintGuideKind>(
                  value: kind,
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(tr(name), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  subtitle: Text(tr(sub), style: TextStyle(fontSize: 12, color: c.text2)),
                ),
            ],
          ),
        ),
        if (!g.isOff) ...[
          if (!perspective)
            LabeledSlider(
              label: tr('Spacing'),
              value: g.size,
              min: 8,
              max: (canvasSize.shortestSide / 2).clamp(16, 1024),
              text: '${g.size.round()} px',
              onChanged: (v) => onChanged(g.copyWith(size: v.roundToDouble())),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                tr(
                  g.kind == MPaintGuideKind.ellipse
                      ? 'Drag the dots to shape the ellipse, and the ring in the middle to move it.'
                      : g.kind == MPaintGuideKind.ruler
                      ? 'Drag the blue dots on the drawing to place the ruler.'
                      : 'Drag the blue dots on the drawing to move the points.',
                ),
                style: TextStyle(fontSize: 13, color: c.text2),
              ),
            ),
            if (!ruler)
              LabeledSlider(
                label: tr('Horizon'),
                value: g.left.dy,
                max: canvasSize.height,
                text: '${(g.left.dy / canvasSize.height * 100).round()}%',
                onChanged: (v) => onChanged(g.copyWith(left: Offset(g.left.dx, v), right: Offset(g.right.dx, v))),
              ),
            if (g.kind == MPaintGuideKind.twoPoint)
              LabeledSlider(
                label: tr('Points apart'),
                value: (g.right.dx - g.left.dx).clamp(canvasSize.width * 0.2, canvasSize.width * 3),
                min: canvasSize.width * 0.2,
                max: canvasSize.width * 3,
                text: '${((g.right.dx - g.left.dx) / canvasSize.width * 100).round()}%',
                onChanged: (v) {
                  final mid = canvasSize.width / 2;
                  onChanged(g.copyWith(left: Offset(mid - v / 2, g.left.dy), right: Offset(mid + v / 2, g.right.dy)));
                },
              ),
          ],
          SwitchRow(
            label: tr('Snap strokes to the guides'),
            sub: tr('Each stroke runs straight along the guide line it starts closest to'),
            value: g.assist,
            onChanged: (v) => onChanged(g.copyWith(assist: v)),
          ),
        ],
      ],
    );
  }
}

/// Turns symmetry on or off and picks how strokes repeat.
class SymmetrySheet extends StatelessWidget {
  const SymmetrySheet({
    super.key,
    required this.symmetry,
    required this.canvasSize,
    required this.onChanged,
    this.onClose,
  });
  final MPaintSymmetry symmetry;
  final Size canvasSize;
  final ValueChanged<MPaintSymmetry> onChanged;
  final VoidCallback? onClose;

  static const kinds = [
    (MPaintSymmetryKind.off, 'Off', 'Strokes are drawn once'),
    (MPaintSymmetryKind.vertical, 'Left and right', 'Mirrored across an up-down line'),
    (MPaintSymmetryKind.horizontal, 'Top and bottom', 'Mirrored across a left-right line'),
    (MPaintSymmetryKind.quadrant, 'Four ways', 'Both mirrors at once'),
    (MPaintSymmetryKind.radial, 'Radial', 'Turned round the middle, like petals'),
    (MPaintSymmetryKind.kaleidoscope, 'Kaleidoscope', 'Turned and mirrored'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final middle = Offset(canvasSize.width / 2, canvasSize.height / 2);
    final turns = symmetry.kind == MPaintSymmetryKind.radial || symmetry.kind == MPaintSymmetryKind.kaleidoscope;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(tr('Symmetry'), onClose: onClose),
        RadioGroup<MPaintSymmetryKind>(
          groupValue: symmetry.kind,
          onChanged: (k) {
            if (k == null) return;
            onChanged(
              symmetry.isOff ? MPaintSymmetry(k, center: middle, count: symmetry.count) : symmetry.copyWith(kind: k),
            );
          },
          child: Column(
            children: [
              for (final (kind, name, sub) in kinds)
                RadioListTile<MPaintSymmetryKind>(
                  value: kind,
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(tr(name), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  subtitle: Text(tr(sub), style: TextStyle(fontSize: 12, color: c.text2)),
                ),
            ],
          ),
        ),
        if (turns)
          LabeledSlider(
            label: tr('Copies'),
            value: symmetry.count.toDouble(),
            min: 2,
            max: 16,
            text: '${symmetry.count}',
            onChanged: (v) => onChanged(symmetry.copyWith(count: v.round())),
          ),
        if (!symmetry.isOff)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              tr('Symmetry works round the middle of the drawing. Smudge strokes are not repeated.'),
              style: TextStyle(fontSize: 12, color: c.text2),
            ),
          ),
      ],
    );
  }
}
