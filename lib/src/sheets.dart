import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'preset_previews.dart';
import 'theme.dart';
import 'toolbars.dart';
import 'gallery_page.dart';
import 'ui.dart';
import 'l10n.dart';

/// The four brushes, each with a stroke preview and a settings button.
class BrushesSheet extends StatelessWidget {
  const BrushesSheet({
    super.key,
    required this.preset,
    required this.onPick,
    required this.onSettings,
    this.onClose,
    this.compact = false,
  });
  final BrushPreset preset;
  final ValueChanged<BrushPreset> onPick, onSettings;
  final VoidCallback? onClose;

  /// One short row per brush with its icon, for the laptop's side dock.
  final bool compact;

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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          tr('Brushes'),
          onClose: onClose,
          trailing: [
            if (compact)
              ToolButton(
                icon: 'sliders',
                label: tr('${presetName(preset)} settings'),
                onPressed: () => onSettings(preset),
              ),
          ],
        ),
        for (final cat in BrushCategory.values) ...[
          Padding(
            padding: EdgeInsets.only(top: compact ? 4 : 6, bottom: 6, left: 2),
            child: Text(
              tr(cat.label.toUpperCase()),
              style: TextStyle(fontSize: 11, letterSpacing: 0.8, fontWeight: FontWeight.w600, color: c.text2),
            ),
          ),
          if (compact)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final p in BrushPreset.values.where((p) => p.category == cat)) _chip(context, p)],
            )
          else
            for (final p in BrushPreset.values.where((p) => p.category == cat)) _row(context, p),
        ],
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
  });
  final BrushPreset preset;
  final BrushSettings brush;
  final double maxSize;
  final ValueChanged<BrushSettings> onChanged;
  final VoidCallback? onBack, onClose;

  @override
  State<BrushSettingsSheet> createState() => _BrushSettingsSheetState();
}

class _BrushSettingsSheetState extends State<BrushSettingsSheet> {
  var _tab = 0;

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
        Segmented<int>(
          items: const [(0, 'Stroke'), (1, 'Tip'), (2, 'Pen'), (3, 'Random')],
          value: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        const SizedBox(height: 8),
        ...tabs[_tab],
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
  });
  final MPaintCanvas canvas;
  final List<MPaintLayer> layers;
  final int? selected;
  final ValueChanged<int> onSelect;
  final VoidCallback? onClose;

  static String blendName(MPaintBlendMode m) {
    final n = m.name.replaceAllMapped(RegExp('[A-Z]'), (x) => ' ${x[0]!.toLowerCase()}');
    return n[0].toUpperCase() + n.substring(1);
  }

  Future<void> _rename(BuildContext context, MPaintLayer layer) async {
    final controller = TextEditingController(text: layer.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Rename layer')),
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
    if (trimmed.isNotEmpty) canvas.renameLayer(layer.id, trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final top = layers.reversed.toList();
    final current = layers.where((l) => l.id == selected).firstOrNull ?? layers.lastOrNull;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          tr('Layers'),
          onClose: onClose,
          trailing: [
            ToolButton(
              icon: 'plus',
              label: tr('Add a layer'),
              size: 40,
              onPressed: () {
                final index = current == null ? layers.length : layers.indexOf(current) + 1;
                onSelect(canvas.addLayer(index: index));
              },
            ),
          ],
        ),
        for (final (i, l) in top.indexed)
          Material(
            color: l.id == current?.id ? c.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelect(l.id),
              onLongPress: () => _rename(context, l),
              child: Padding(
                // A clipping mask sits indented over the layer it clips to.
                padding: EdgeInsets.fromLTRB(l.clipped ? 28 : 8, 4, 4, 4),
                child: Row(
                  spacing: 12,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: StudioColors.paper,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.line),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        tr('${layers.length - i}'),
                        style: const TextStyle(color: Color(0xFF55555C), fontWeight: FontWeight.w600),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            tr(l.name.isEmpty ? 'Layer ${layers.length - i}' : l.name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            tr(
                              [
                                '${(l.opacity * 100).round()}%',
                                blendName(l.blend),
                                if (l.clipped) 'Clipped',
                                if (l.alphaLocked) 'Locked',
                              ].join(' · '),
                            ),
                            style: TextStyle(fontSize: 12, color: c.text2),
                          ),
                        ],
                      ),
                    ),
                    ToolButton(
                      icon: l.visible ? 'eye' : 'eyeoff',
                      label: l.visible ? 'Hide ${l.name}' : 'Show ${l.name}',
                      color: c.text2,
                      onPressed: () =>
                          canvas.setLayerProps(l.id, opacity: l.opacity, visible: !l.visible, blend: l.blend),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Padding(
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
                    Text(tr('Paper'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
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
        ),
        if (current != null)
          Container(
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
                    SizedBox(width: 96, child: Text(tr('Blend'), style: TextStyle(fontSize: 14))),
                    Expanded(
                      child: DropdownButton<MPaintBlendMode>(
                        value: current.blend,
                        isExpanded: true,
                        underline: const SizedBox.shrink(),
                        items: [
                          for (final m in MPaintBlendMode.values)
                            DropdownMenuItem(value: m, child: Text(tr(blendName(m)))),
                        ],
                        onChanged: (m) {
                          if (m != null) {
                            canvas.setLayerProps(
                              current.id,
                              opacity: current.opacity,
                              visible: current.visible,
                              blend: m,
                            );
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
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ToolButton(icon: 'rename', label: tr('Rename layer'), onPressed: () => _rename(context, current)),
                    ToolButton(
                      icon: 'duplicate',
                      label: tr('Duplicate layer'),
                      onPressed: () => onSelect(canvas.duplicateLayer(current.id)),
                    ),
                    ToolButton(
                      icon: 'up',
                      label: tr('Move layer up'),
                      onPressed: layers.last.id == current.id
                          ? null
                          : () => canvas.moveLayer(current.id, layers.indexOf(current) + 1),
                    ),
                    ToolButton(
                      icon: 'down',
                      label: tr('Move layer down'),
                      onPressed: layers.first.id == current.id
                          ? null
                          : () => canvas.moveLayer(current.id, layers.indexOf(current) - 1),
                    ),
                    ToolButton(
                      icon: 'trash',
                      label: tr('Delete layer'),
                      color: c.accent,
                      onPressed: layers.length > 1 ? () => canvas.removeLayer(current.id) : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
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
enum ShareFormat { png, pngClear, jpeg, ora, psd, video, gif, animationVideo }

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
  });
  final String title, subtitle;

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

  static const _cards = [
    (ShareFormat.png, 'PNG', 'Sharp, full quality picture'),
    (ShareFormat.pngClear, 'PNG without paper', 'See-through where nothing is drawn'),
    (ShareFormat.jpeg, 'JPEG', 'Smaller file, good for messages'),
    (ShareFormat.ora, 'OpenRaster (.ora)', 'Keeps every layer. Opens in Krita and MyPaint'),
    (ShareFormat.psd, 'Photoshop (.psd)', 'Keeps every layer. Opens in Photoshop, Procreate and Affinity'),
    (ShareFormat.video, 'Timelapse video (.mp4)', 'The drawing being made, in about 20 seconds'),
    (ShareFormat.gif, 'Animation (.gif)', 'Every frame, looping, for messages and the web'),
    (ShareFormat.animationVideo, 'Animation video (.mp4)', 'Every frame as a video, played a few times'),
  ];

  bool _offered(ShareFormat f) => switch (f) {
    ShareFormat.video => widget.canVideo,
    ShareFormat.gif => widget.animation,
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
  });
  final bool penOnly, dark, timing, symmetryOn, guidesOn;
  final VoidCallback onShare, onNew, onDrawings, onFit, onSettings;
  final VoidCallback? onSymmetry,
      onTimelapse,
      onGuides,
      onAdjust,
      onText,
      onPicture,
      onAnimation,
      onLiquify,
      onReference;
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
              row('share', 'Share or export', onShare),
              row('plus', 'New drawing', onNew),
              row('grid', 'My drawings', onDrawings),
              row('search', 'Fit to screen', onFit),
              if (onAnimation != null) row('frames', animating ? 'Animation (on)' : 'Animation', onAnimation!),
              if (onLiquify != null) row('liquify', 'Liquify', onLiquify!),
              if (onReference != null) row('reference', 'Reference', onReference!),
              if (onText != null) row('text', 'Add text', onText!),
              if (onPicture != null) row('image', 'Import a picture', onPicture!),
              if (onAdjust != null) row('adjust', 'Adjust colours and filters', onAdjust!),
              if (onSymmetry != null) row('flip', symmetryOn ? 'Symmetry (on)' : 'Symmetry', onSymmetry!),
              if (onGuides != null) row('grid', guidesOn ? 'Drawing guides (on)' : 'Drawing guides', onGuides!),
              if (onTimelapse != null) row('film', 'Watch timelapse', onTimelapse!),
              divider,
              toggle('Pen only', penOnly, onPenOnly),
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
  ];

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final g = guides;
    final perspective = g.isPerspective || g.kind == MPaintGuideKind.ruler;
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
                  g.kind == MPaintGuideKind.ruler
                      ? 'Drag the blue dots on the drawing to place the ruler.'
                      : 'Drag the blue dots on the drawing to move the points.',
                ),
                style: TextStyle(fontSize: 13, color: c.text2),
              ),
            ),
            if (g.kind != MPaintGuideKind.ruler)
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
