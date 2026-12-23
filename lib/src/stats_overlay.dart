import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

/// The engine's own timing, for the device test.
class StatsOverlay extends StatelessWidget {
  const StatsOverlay({super.key, required this.stats, required this.adapter});
  final MPaintStats stats;
  final String adapter;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Text(
          '$adapter\n'
          'input to frame ${stats.inputToFrameMs.toStringAsFixed(1)} ms '
          '(max ${stats.inputToFrameMaxMs.toStringAsFixed(1)})\n'
          'waiting for the screen ${stats.waitMs.toStringAsFixed(1)} ms\n'
          'frame ${stats.frameMs.toStringAsFixed(1)} ms · ${stats.frames} frames\n'
          '${stats.dabs} dabs · ${stats.layerTiles} tiles · ${(stats.gpuBytes / (1 << 20)).round()} MB',
          style: const TextStyle(fontSize: 11, color: Colors.white70),
        ),
      ),
    ),
  );
}
