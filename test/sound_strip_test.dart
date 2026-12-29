import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/sound_strip.dart';
import 'package:mpaint_studio/src/theme.dart';

void main() {
  test('frames line up with the sound', () {
    const s = AnimationSound(path: 'a.wav', name: 'beat.wav', info: null, offset: Duration(milliseconds: 500));
    expect(s.at(0, 12), const Duration(milliseconds: 500));
    expect(s.at(12, 12), const Duration(milliseconds: 1500));
    expect(s.withOffset(const Duration(seconds: -1)).offset, Duration.zero);
    expect(SoundStrip.frameAt(0, 200, 10), 0);
    expect(SoundStrip.frameAt(199, 200, 10), 9);
    expect(SoundStrip.frameAt(55, 200, 10), 2);
    expect(SoundStrip.frameAt(500, 200, 10), 9);
    expect(SoundStrip.frameAt(5, 0, 10), 0);
  });

  testWidgets('the strip picks frames and nudges the sound', (tester) async {
    int? picked;
    Duration? offset;
    var removed = false;
    final sound = AnimationSound(
      path: 'a.wav',
      name: 'beat.wav',
      info: MPaintSoundInfo(duration: const Duration(seconds: 2), peaks: [for (var i = 0; i < 100; i++) i / 100]),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: SoundStrip(
              sound: sound,
              frames: 8,
              fps: 8,
              current: 3,
              maxWidth: 500,
              onFrame: (i) => picked = i,
              onOffset: (d) => offset = d,
              onRemove: () => removed = true,
            ),
          ),
        ),
      ),
    );
    final strip = tester.getRect(find.byKey(const Key('sound strip')));
    await tester.tapAt(Offset(strip.right - 3, strip.center.dy));
    expect(picked, 7);
    await tester.tap(find.byTooltip('Start the sound a frame earlier'));
    expect(offset, const Duration(milliseconds: 125));
    await tester.tap(find.byTooltip('Take the sound away'));
    expect(removed, isTrue);
    expect(tester.takeException(), isNull);
  });
}
