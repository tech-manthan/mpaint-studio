import 'package:material_ui/material_ui.dart';

import 'l10n_hi.dart';

/// The languages MPaint Studio can show.
enum AppLanguage {
  system('System'),
  english('English'),
  hindi('हिन्दी');

  const AppLanguage(this.label);
  final String label;
}

/// The language shown now.
abstract final class L10n {
  static bool hindi = false;

  /// Shows [language], or the phone's language for [AppLanguage.system].
  static void use(AppLanguage language) {
    hindi = switch (language) {
      AppLanguage.hindi => true,
      AppLanguage.english => false,
      AppLanguage.system => WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'hi',
    };
  }

  static Locale get locale => hindi ? const Locale('hi') : const Locale('en');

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
String tr(String english) => L10n.hindi ? (hindiStrings[english] ?? english) : english;
