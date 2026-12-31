import 'package:material_ui/material_ui.dart';

import 'l10n_hi.dart';
import 'l10n_world.dart';

/// The languages MPaint Studio can show, each by its own name. Hindi is
/// translated in full; the others cover the main screens, menus and
/// settings, and the rest stays in English (see the README).
enum AppLanguage {
  system('System', ''),
  english('English', 'en'),
  hindi('हिन्दी', 'hi'),
  bengali('বাংলা', 'bn'),
  marathi('मराठी', 'mr'),
  telugu('తెలుగు', 'te'),
  tamil('தமிழ்', 'ta'),
  gujarati('ગુજરાતી', 'gu'),
  kannada('ಕನ್ನಡ', 'kn'),
  malayalam('മലയാളം', 'ml'),
  odia('ଓଡ଼ିଆ', 'or'),
  punjabi('ਪੰਜਾਬੀ', 'pa'),
  urdu('اردو', 'ur'),
  assamese('অসমীয়া', 'as'),
  nepali('नेपाली', 'ne'),
  spanish('Español', 'es'),
  french('Français', 'fr'),
  german('Deutsch', 'de'),
  portuguese('Português', 'pt'),
  russian('Русский', 'ru'),
  arabic('العربية', 'ar'),
  hebrew('עברית', 'he'),
  chinese('简体中文', 'zh'),
  japanese('日本語', 'ja'),
  korean('한국어', 'ko'),
  indonesian('Bahasa Indonesia', 'id'),
  turkish('Türkçe', 'tr');

  const AppLanguage(this.label, this.code);

  /// The language's name in that language.
  final String label;

  /// Its language code, empty for [system].
  final String code;

  /// Reads right to left.
  bool get rightToLeft => const {'ur', 'ar', 'he'}.contains(code);

  static AppLanguage forCode(String code) =>
      AppLanguage.values.where((l) => l.code == code && l != system).firstOrNull ?? english;
}

/// The language shown now.
abstract final class L10n {
  static AppLanguage shown = AppLanguage.english;

  static bool get hindi => shown == AppLanguage.hindi;

  static Map<String, String>? _table;

  /// Shows [language], or the phone's language for [AppLanguage.system]
  /// (English when the app doesn't have the phone's language).
  static void use(AppLanguage language) {
    shown = language == AppLanguage.system
        ? AppLanguage.forCode(WidgetsBinding.instance.platformDispatcher.locale.languageCode)
        : language;
    _table = shown == AppLanguage.hindi ? hindiStrings : worldStrings(shown.code);
  }

  static Locale get locale => Locale(shown.code);

  /// Every language the app's screens come in.
  static List<Locale> get locales => [
    for (final l in AppLanguage.values)
      if (l != AppLanguage.system) Locale(l.code),
  ];

  /// Builds every widget again, after the language changes.
  static void rebuildAll(BuildContext context) {
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }
}

/// [english] in the language shown now. Text without a translation stays
/// in English.
String tr(String english) => L10n._table?[english] ?? english;
