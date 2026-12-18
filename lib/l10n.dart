import 'dart:ui' show PlatformDispatcher;

/// Languages the UI ships in, by code, with their own name.
const languages = {'es': 'Español', 'en': 'English'};

/// Current UI language code. Set from the `language` setting on every app build.
var lang = 'es';

/// 'system' follows the device: Spanish if it is in Spanish, English otherwise.
String resolveLang(String setting) {
  if (languages.containsKey(setting)) return setting;
  return PlatformDispatcher.instance.locale.languageCode == 'es' ? 'es' : 'en';
}

/// Inline translation: every UI string is written in both languages where it is used.
String tr(String es, String en) => lang == 'en' ? en : es;
