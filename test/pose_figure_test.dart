import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/pose_figure.dart';
import 'package:mpaint_studio/src/theme.dart';

void main() {
  test('dragging a joint keeps bone lengths and carries what hangs below', () {
    final p = PosePreset.stand.pose;
    final bent = p.drag(Joint.elbowL, p[Joint.elbowL] + const Offset(-0.1, -0.05));
    double len(Pose x, Joint a, Joint b) => (x[a] - x[b]).distance;
    expect(len(bent, Joint.shoulderL, Joint.elbowL), closeTo(len(p, Joint.shoulderL, Joint.elbowL), 1e-9));
    expect(len(bent, Joint.elbowL, Joint.handL), closeTo(len(p, Joint.elbowL, Joint.handL), 1e-9));
    expect(bent[Joint.handL], isNot(p[Joint.handL]));
    expect(bent[Joint.handR], p[Joint.handR]);
    // The pelvis moves everything.
    final moved = p.drag(Joint.pelvis, p[Joint.pelvis] + const Offset(0.1, 0));
    for (final j in Joint.values) {
      expect((moved[j] - p[j] - const Offset(0.1, 0)).distance, lessThan(1e-9));
    }
    final f = p.drag(Joint.handL, const Offset(0.1, 0.1)).flipped();
    expect(f[Joint.pelvis], p[Joint.pelvis]);
    expect(Pose.bones.length, Joint.values.length - 1);
    for (final pre in PosePreset.values) {
      expect(pre.pose.at.length, Joint.values.length, reason: pre.name);
    }
  });

  testWidgets('pose page: pick a pose, drag a hand, add it', (tester) async {
    tester.view.physicalSize = const Size(420, 860) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    Pose? added;
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: PoseFigurePage(onAdd: (p) => added = p),
      ),
    );
    await tester.tap(find.text('Running'));
    await tester.pump();
    final area = tester.getRect(find.byKey(const Key('pose area')));
    final s = area.height;
    final hand = PosePreset.run.pose[Joint.handR];
    final at = Offset(area.left + hand.dx * s + (area.width - s) / 2, area.top + hand.dy * s);
    await tester.dragFrom(at, const Offset(-40, 60));
    await tester.pump();
    await tester.tap(find.text('Add to the drawing'));
    await tester.pump();
    expect(added, isNotNull);
    expect(added![Joint.handR], isNot(hand));
    expect(added![Joint.footL], PosePreset.run.pose[Joint.footL]);
    expect(tester.takeException(), isNull);
  });
}
