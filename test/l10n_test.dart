import 'package:flutter_test/flutter_test.dart';
import 'package:mpaint_studio/main.dart';
import 'package:mpaint_studio/src/l10n.dart';
import 'package:mpaint_studio/src/l10n_hi.dart';
import 'package:mpaint_studio/src/settings.dart';

void main() {
  tearDown(() => L10n.use(AppLanguage.english));

  test('tr falls back to English', () {
    L10n.use(AppLanguage.hindi);
    expect(tr('Brushes'), 'ब्रश');
    expect(tr('Not translated yet'), 'Not translated yet');
    L10n.use(AppLanguage.english);
    expect(tr('Brushes'), 'Brushes');
  });

  test('every Hindi string is in Devanagari or keeps a name', () {
    for (final MapEntry(:key, :value) in hindiStrings.entries) {
      expect(value.trim(), isNotEmpty, reason: key);
      expect(
        RegExp('[\u0900-\u097F]').hasMatch(value) || value == key,
        isTrue,
        reason: '$key -> $value',
      );
    }
  });

  testWidgets('the welcome screens show in Hindi', (tester) async {
    final settings = AppSettings.memory()..language = AppLanguage.hindi;
    expect(L10n.hindi, isTrue);
    await tester.pumpWidget(MPaintStudioApp(settings: settings));
    await tester.tap(find.text('आगे'));
    await tester.pumpAndSettle();
    expect(find.text('आप कैसे बनाते हैं?'), findsOneWidget);
    expect(find.text('पेन से'), findsOneWidget);
  });
}
