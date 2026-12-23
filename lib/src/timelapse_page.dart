import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'ui.dart';
import 'l10n.dart';

/// Plays a drawing's timelapse frames, with a scrubber.
class TimelapsePage extends StatefulWidget {
  const TimelapsePage({super.key, required this.title, required this.frames, this.onShareVideo});
  final String title;
  final List<File> frames;

  /// Shares the timelapse as a video, where this device can make one.
  final VoidCallback? onShareVideo;

  @override
  State<TimelapsePage> createState() => _TimelapsePageState();
}

class _TimelapsePageState extends State<TimelapsePage> {
  var _index = 0;
  Timer? _timer;

  /// About 20 seconds for the whole drawing, between 8 and 30 frames a second.
  Duration get _step {
    final fps = (widget.frames.length / 20).clamp(8, 30);
    return Duration(microseconds: (1e6 / fps).round());
  }

  bool get _playing => _timer != null;

  void _play() {
    if (widget.frames.length < 2) return;
    if (_index >= widget.frames.length - 1) _index = 0;
    _timer = Timer.periodic(_step, (_) {
      if (_index >= widget.frames.length - 1) {
        _stop();
      } else {
        setState(() => _index++);
      }
    });
    setState(() {});
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final frames = widget.frames;
    return Scaffold(
      backgroundColor: c.desk,
      appBar: AppBar(
        backgroundColor: c.bar,
        title: Text(tr(widget.title)),
        actions: [
          if (widget.onShareVideo != null)
            ToolButton(icon: 'share', label: tr('Share as a video'), onPressed: widget.onShareVideo),
          const SizedBox(width: 8),
        ],
      ),
      body: frames.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  tr('No timelapse yet. It records as you draw, while Record a timelapse is on in Settings.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.text2),
                ),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(boxShadow: c.shadows),
                        child: Image.file(
                          frames[_index.clamp(0, frames.length - 1)],
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.medium,
                          semanticLabel: tr('Timelapse, step ${_index + 1} of ${frames.length}'),
                        ),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 16, 12),
                    child: Row(
                      children: [
                        ToolButton(
                          icon: _playing ? 'pause' : 'play',
                          label: _playing ? 'Pause' : 'Play',
                          onPressed: _playing ? _stop : _play,
                        ),
                        Expanded(
                          child: Slider(
                            value: _index.toDouble(),
                            max: (frames.length - 1).toDouble().clamp(0, double.infinity),
                            onChanged: frames.length < 2
                                ? null
                                : (v) {
                                    _stop();
                                    setState(() => _index = v.round());
                                  },
                          ),
                        ),
                        Text(tr('${_index + 1} / ${frames.length}'), style: TextStyle(fontSize: 13, color: c.text2)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
