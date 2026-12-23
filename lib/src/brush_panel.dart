import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

/// Sliders for the current brush. Changes apply to the next stroke; the
/// reset button goes back to the brush as it ships.
class BrushPanel extends StatelessWidget {
  const BrushPanel({super.key, required this.preset, required this.brush, required this.onChanged});

  final BrushPreset preset;
  final BrushSettings brush;
  final ValueChanged<BrushSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final shipped = BrushSettings.preset(preset);
    final pressureSize = brush.sizeMin < 1;
    final pressureFlow = brush.flowMin < 1;
    Widget slider(
      String label,
      double value,
      double min,
      double max,
      BrushSettings Function(double) apply, {
      String Function(double)? text,
    }) {
      return Row(
        children: [
          SizedBox(width: 84, child: Text(label, style: const TextStyle(fontSize: 13))),
          Expanded(
            child: Slider(value: value.clamp(min, max), min: min, max: max, onChanged: (v) => onChanged(apply(v))),
          ),
          SizedBox(
            width: 40,
            child: Text(text?.call(value) ?? '${(value * 100).round()}%', style: const TextStyle(fontSize: 12)),
          ),
        ],
      );
    }

    return Material(
      color: Colors.black.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 300,
        child: ConstrainedBox(
          // Scrolls on a phone held sideways.
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(_title(preset), style: const TextStyle(fontWeight: FontWeight.w600)),
                    const Spacer(),
                    TextButton(
                      onPressed: () => onChanged(shipped.copyWith(radius: brush.radius)),
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                slider('Opacity', brush.opacity, 0.05, 1, (v) => brush.copyWith(opacity: v)),
                slider('Flow', brush.flow, 0.01, 1, (v) => brush.copyWith(flow: v)),
                slider('Hardness', brush.hardness, 0, 1, (v) => brush.copyWith(hardness: v)),
                slider('Smoothing', brush.smoothing, 0, 1, (v) => brush.copyWith(smoothing: v)),
                slider('Grain', brush.grain, 0, 1, (v) => brush.copyWith(grain: v)),
                if (brush.grain > 0)
                  slider(
                    'Grain size',
                    brush.grainScale,
                    0.5,
                    6,
                    (v) => brush.copyWith(grainScale: v),
                    text: (v) => '${v.toStringAsFixed(1)}x',
                  ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pressure changes size', style: TextStyle(fontSize: 13)),
                  value: pressureSize,
                  onChanged: (on) => onChanged(brush.copyWith(sizeMin: on ? _pressureMin(shipped.sizeMin) : 1)),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pressure changes flow', style: TextStyle(fontSize: 13)),
                  value: pressureFlow,
                  onChanged: (on) => onChanged(brush.copyWith(flowMin: on ? _pressureMin(shipped.flowMin) : 1)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The shipped amount, or a middle one for a brush that ships without it.
  static double _pressureMin(double shipped) => shipped < 1 ? shipped : 0.3;

  static String _title(BrushPreset p) => switch (p) {
    BrushPreset.pencil => 'Pencil',
    BrushPreset.ink => 'Ink',
    BrushPreset.airbrush => 'Airbrush',
    BrushPreset.charcoal => 'Charcoal',
  };
}
