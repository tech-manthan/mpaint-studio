import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// The sound under an animation: its file, its name as picked, how loud it
/// is along its length, and how far into it the first frame starts.
class AnimationSound {
  const AnimationSound({required this.path, required this.name, required this.info, this.offset = Duration.zero});

  final String path, name;
  final MPaintSoundInfo? info;

  /// The point in the sound where frame 1 starts.
  final Duration offset;

  AnimationSound withOffset(Duration d) =>
      AnimationSound(path: path, name: name, info: info, offset: d < Duration.zero ? Duration.zero : d);

  /// Where in the sound [frame] plays at [fps].
  Duration at(int frame, int fps) => offset + Duration(microseconds: frame * 1000000 ~/ math.max(fps, 1));
}

/// The sound's loudness along the animation's frames, with the frame being
/// shown marked: tap or drag along it to pick a frame, nudge the sound
/// earlier or later by a frame, or take it away.
class SoundStrip extends StatelessWidget {
  const SoundStrip({
    super.key,
    required this.sound,
    required this.frames,
    required this.fps,
    required this.current,
    required this.onFrame,
    required this.onOffset,
    required this.onRemove,
    this.canPlay = true,
    this.maxWidth = 640,
  });

  final AnimationSound sound;
  final int frames, fps, current;
  final ValueChanged<int> onFrame;
  final ValueChanged<Duration> onOffset;
  final VoidCallback onRemove;

  /// Whether this device plays sound; if not, the strip says so.
  final bool canPlay;
  final double maxWidth;

  /// The frame under [x] in a strip [width] wide.
  static int frameAt(double x, double width, int frames) =>
      frames <= 0 || width <= 0 ? 0 : (x / width * frames).floor().clamp(0, frames - 1);

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final step = Duration(microseconds: 1000000 ~/ math.max(fps, 1));
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Pill(
        children: [
          ToolButton(
            icon: 'minus',
            label: tr('Start the sound a frame earlier'),
            size: 40,
            onPressed: () => onOffset(sound.offset + step),
          ),
          Expanded(
            child: Semantics(
              label: '${tr('Sound')} ${sound.name}',
              child: LayoutBuilder(
                builder: (context, box) {
                  void pick(Offset p) => onFrame(frameAt(p.dx, box.maxWidth, frames));
                  return GestureDetector(
                    key: const Key('sound strip'),
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => pick(d.localPosition),
                    onHorizontalDragUpdate: (d) => pick(d.localPosition),
                    child: SizedBox(
                      height: 48,
                      child: CustomPaint(
                        painter: _WavePainter(
                          sound: sound,
                          frames: frames,
                          fps: fps,
                          current: current,
                          wave: c.text2,
                          mark: c.accent,
                          tick: c.line,
                        ),
                        child: sound.info == null || !canPlay
                            ? Center(
                                child: Text(
                                  tr(
                                    sound.info == null
                                        ? 'Can\'t show this sound here'
                                        : 'Sound plays on phones, tablets and Macs',
                                  ),
                                  style: TextStyle(fontSize: 11, color: c.text2),
                                ),
                              )
                            : null,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          ToolButton(
            icon: 'plus',
            label: tr('Start the sound a frame later'),
            size: 40,
            onPressed: sound.offset >= step ? () => onOffset(sound.offset - step) : null,
          ),
          ToolButton(icon: 'trash', label: tr('Take the sound away'), size: 40, onPressed: onRemove),
        ],
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.sound,
    required this.frames,
    required this.fps,
    required this.current,
    required this.wave,
    required this.mark,
    required this.tick,
  });

  final AnimationSound sound;
  final int frames, fps, current;
  final Color wave, mark, tick;

  @override
  void paint(Canvas canvas, Size size) {
    if (frames <= 0) return;
    final mid = size.height / 2;
    final ticks = Paint()
      ..color = tick
      ..strokeWidth = 1;
    final fw = size.width / frames;
    for (var i = 1; i < frames; i++) {
      canvas.drawLine(Offset(i * fw, 4), Offset(i * fw, size.height - 4), ticks);
    }
    final info = sound.info;
    if (info != null && info.peaks.isNotEmpty && info.duration > Duration.zero) {
      final total = info.duration.inMicroseconds;
      final span = Duration(microseconds: frames * 1000000 ~/ math.max(fps, 1)).inMicroseconds;
      final bar = Paint()
        ..color = wave
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      for (var x = 1.0; x < size.width; x += 3) {
        final t = sound.offset.inMicroseconds + x / size.width * span;
        if (t >= total) break;
        final p = info.peaks[(t / total * info.peaks.length).floor().clamp(0, info.peaks.length - 1)];
        final h = math.max(1.0, p * (size.height / 2 - 4));
        canvas.drawLine(Offset(x, mid - h), Offset(x, mid + h), bar);
      }
    }
    final at = (current.clamp(0, frames - 1) + 0.5) * fw;
    canvas.drawLine(
      Offset(at, 0),
      Offset(at, size.height),
      Paint()
        ..color = mark
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.sound != sound || old.frames != frames || old.fps != fps || old.current != current || old.wave != wave;
}
