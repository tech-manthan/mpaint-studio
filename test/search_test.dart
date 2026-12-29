import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/search_sheet.dart';
import 'package:mpaint_studio/src/settings.dart';
import 'package:mpaint_studio/src/theme.dart';

void main() {
  final ran = <String>[];
  final cmds = [
    StudioCommand('Blur', 'Adjust', () => ran.add('blur'), words: const ['soften']),
    StudioCommand('Motion blur', 'Adjust', () => ran.add('motion')),
    StudioCommand('Drawing guides', 'View', () => ran.add('guides'), words: const ['grid', 'ruler']),
    StudioCommand('Eraser', 'Tools', () => ran.add('eraser'), keys: 'E'),
  ];

  test('names that start with the words come first; other words count too', () {
    expect(matchScore(cmds[0], 'blu'), greaterThan(matchScore(cmds[1], 'blu')));
    expect(matchScore(cmds[1], 'blur'), greaterThan(0));
    expect(matchScore(cmds[2], 'grid'), greaterThan(0), reason: 'an extra word');
    expect(matchScore(cmds[3], 'grid'), 0);
    expect(matchScore(cmds[1], 'motion blur'), greaterThan(matchScore(cmds[0], 'motion blur')));
    expect(matchScore(cmds[0], ''), 1);
  });

  testWidgets('typing narrows the list and Enter picks the best', (tester) async {
    StudioCommand? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showDialog<StudioCommand>(
                    context: context,
                    builder: (_) => Dialog(child: ToolSearch(commands: cmds)),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Eraser'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ruler');
    await tester.pump();
    expect(find.text('Drawing guides'), findsOneWidget);
    expect(find.text('Eraser'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.textContaining('Nothing by that name'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'blur');
    await tester.pump();
    expect(find.text('Motion blur'), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(picked?.label, 'Blur');
  });

  test('tips are shown once and can be shown again', () {
    final s = AppSettings.memory(tips: true);
    expect(s.showTips, isTrue);
    expect(s.tipSeen('eraser'), isFalse);
    s.markTip('eraser');
    expect(s.tipSeen('eraser'), isTrue);
    expect(s.toJson()['tipsSeen'], ['eraser']);
    s.resetTips();
    expect(s.tipSeen('eraser'), isFalse);
    expect(AppSettings.memory().showTips, isFalse, reason: 'tests see bare screens');
  });
}
