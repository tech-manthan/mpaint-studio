import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/color_panel.dart';
import 'package:mpaint_studio/src/theme.dart';

void main() {
  testWidgets('colour panel picks from the square, the hue strip, swatches and hex', (tester) async {
    var color = const Color(0xFFFF0000);
    var eyedropper = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setState) => ColorSheet(
                color: color,
                recent: const [Color(0xFF123456)],
                palette: const [Color(0xFF00FF00)],
                onChanged: (c) => setState(() => color = c),
                onEyedropper: () => eyedropper++,
                onClose: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('#FF0000'), findsOneWidget);

    // The square's bottom left is black.
    final square = tester.getRect(
      find.byWidgetPredicate((w) => w is CustomPaint && '${w.painter.runtimeType}' == '_SvPainter'),
    );
    await tester.tapAt(square.bottomLeft + const Offset(1, -1));
    await tester.pump();
    expect(HSVColor.fromColor(color).value, lessThan(0.02));

    // A pure red again, then a third of the way along the hue strip is green.
    color = const Color(0xFFFF0000);
    await tester.pump();
    final strip = tester.getRect(
      find.byWidgetPredicate((w) => w is CustomPaint && '${w.painter.runtimeType}' == '_HuePainter'),
    );
    await tester.tapAt(Offset(strip.left + strip.width / 3, strip.center.dy));
    await tester.pump();
    expect(HSVColor.fromColor(color).hue, closeTo(120, 3));

    await tester.tap(find.bySemanticsLabel('#123456'));
    await tester.pump();
    expect(color, const Color(0xFF123456));

    // A typed hex code.
    await tester.enterText(find.byType(TextField), '#1E6FD9');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(color, const Color(0xFF1E6FD9));

    await tester.tap(find.byTooltip('Pick a colour from the drawing'));
    expect(eyedropper, 1);
  });
}
