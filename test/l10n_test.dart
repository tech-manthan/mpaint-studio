import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/main.dart';
import 'package:mpaint_studio/src/l10n.dart';
import 'package:mpaint_studio/src/l10n_hi.dart';
import 'package:mpaint_studio/src/l10n_world.dart';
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
      expect(RegExp('[\u0900-\u097F]').hasMatch(value) || value == key, isTrue, reason: '$key -> $value');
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

  test('every language has every main text, in its own script', () {
    final scripts = <String, String>{
      'bn': '\u0980-\u09FF',
      'as': '\u0980-\u09FF',
      'mr': '\u0900-\u097F',
      'ne': '\u0900-\u097F',
      'te': '\u0C00-\u0C7F',
      'ta': '\u0B80-\u0BFF',
      'gu': '\u0A80-\u0AFF',
      'kn': '\u0C80-\u0CFF',
      'ml': '\u0D00-\u0D7F',
      'or': '\u0B00-\u0B7F',
      'pa': '\u0A00-\u0A7F',
      'ur': '\u0600-\u06FF',
      'ar': '\u0600-\u06FF',
      'he': '\u0590-\u05FF',
      'ru': '\u0400-\u04FF',
      'zh': '\u4E00-\u9FFF',
      'ja': '\u3040-\u30FF\u4E00-\u9FFF',
      'ko': '\uAC00-\uD7AF',
    };
    final n = worldStrings('bn').length;
    expect(n, greaterThan(170));
    for (final l in AppLanguage.values.where((l) => l.code.isNotEmpty && l.code != 'en' && l.code != 'hi')) {
      final t = worldStrings(l.code);
      expect(t.length, n, reason: l.name);
      for (final MapEntry(:key, :value) in t.entries) {
        expect(value.trim(), isNotEmpty, reason: '${l.code} $key');
        final range = scripts[l.code];
        if (range != null && key != 'MPaint Studio' && !key.startsWith('3D')) {
          expect(RegExp('[$range]').hasMatch(value), isTrue, reason: '${l.code}: $key -> $value');
        }
      }
    }
    expect(worldLanguages.length, AppLanguage.values.length - 3);
  });

  test('the phone language picks the app language, and Arabic, Hebrew and Urdu run right to left', () {
    expect(AppLanguage.forCode('ta'), AppLanguage.tamil);
    expect(AppLanguage.forCode('xx'), AppLanguage.english);
    expect(
      [
        for (final l in AppLanguage.values)
          if (l.rightToLeft) l.code,
      ],
      ['ur', 'ar', 'he'],
    );
    L10n.use(AppLanguage.japanese);
    expect(tr('Layers'), 'レイヤー');
    expect(tr('Not translated yet'), 'Not translated yet');
    expect(L10n.locale, const Locale('ja'));
  });

  testWidgets('the app turns right to left in Arabic', (tester) async {
    final settings = AppSettings.memory()..language = AppLanguage.arabic;
    await tester.pumpWidget(MPaintStudioApp(settings: settings));
    await tester.pump();
    expect(find.text('كيف ترسم؟'), findsNothing);
    final dir = Directionality.of(tester.element(find.byType(Scaffold).first));
    expect(dir, TextDirection.rtl);
  });
}
