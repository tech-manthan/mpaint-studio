import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mpaint_studio/main.dart';
import 'package:mpaint_studio/src/settings.dart';

void main() {
  testWidgets(
    'welcome steps, then says so when the engine is missing',
    skip: Platform.environment['MPAINT_FFI_LIB'] != null,
    (tester) async {
      final settings = AppSettings.memory();
      await tester.pumpWidget(MPaintStudioApp(settings: settings));
      expect(find.text('MPaint Studio'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('How do you draw?'), findsOneWidget);
      await tester.tap(find.text('With a pen'));
      await tester.pumpAndSettle();
      expect(settings.penOnly, isTrue);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start drawing'));
      await tester.pumpAndSettle();
      expect(settings.onboarded, isTrue);
      expect(find.textContaining('MPaint could not start'), findsOneWidget);
    },
  );
}
