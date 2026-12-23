import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/brush_panel.dart';

void main() {
  testWidgets('brush panel edits the brush and resets it', (tester) async {
    var brush = BrushSettings.preset(BrushPreset.charcoal).copyWith(radius: 30);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) =>
                BrushPanel(preset: BrushPreset.charcoal, brush: brush, onChanged: (b) => setState(() => brush = b)),
          ),
        ),
      ),
    );
    expect(find.text('Charcoal'), findsOneWidget);
    expect(find.text('Grain size'), findsOneWidget, reason: 'charcoal has grain');

    // Turning pressure off for size sets its minimum to 1.
    await tester.tap(find.text('Pressure changes size'));
    await tester.pump();
    expect(brush.sizeMin, 1);
    await tester.tap(find.text('Pressure changes size'));
    await tester.pump();
    expect(brush.sizeMin, BrushSettings.preset(BrushPreset.charcoal).sizeMin);

    // Dragging the opacity slider to the left end lowers it.
    await tester.drag(find.byType(Slider).first, const Offset(-400, 0));
    await tester.pump();
    expect(brush.opacity, lessThan(0.1));

    // Reset keeps the size and brings back the rest.
    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(brush.opacity, 1);
    expect(brush.radius, 30);
  });
}
