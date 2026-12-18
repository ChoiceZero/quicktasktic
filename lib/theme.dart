import 'package:material_ui/material_ui.dart';

import 'models.dart';

const brand = Color(0xFFE11D48);
const youtubeRed = Color(0xFFFF3B3B);
const linkBlue = Color(0xFF5CC3F7);

/// Surface colours not covered by ColorScheme (sidebar, cards, buttons).
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({required this.sidebar, required this.card, required this.button, required this.muted, required this.noteAccent, required this.link});

  final Color sidebar;
  final Color card;
  final Color button;
  final Color muted;
  final Color noteAccent;
  final Color link;

  static const dark = Palette(
    sidebar: Color(0xFF000000),
    card: Color(0xFF363636),
    button: Color(0xFF4A4A4A),
    muted: Color(0xFFA3A3A3),
    noteAccent: Color(0xFFEDEDED),
    link: linkBlue,
  );
  static const light = Palette(
    sidebar: Color(0xFFEDEDED),
    card: Color(0xFFFFFFFF),
    button: Color(0xFFE4E4E4),
    muted: Color(0xFF6B6B6B),
    noteAccent: Color(0xFF3A3A3A),
    link: Color(0xFF0A7BC2), // darker blue: readable on white
  );

  Color accentFor(LinkKind k) => switch (k) {
        LinkKind.youtube => youtubeRed,
        LinkKind.web => link,
        LinkKind.none => noteAccent,
      };

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) => t < .5 ? this : (other ?? this);
}

extension PaletteX on BuildContext {
  Palette get palette => Theme.of(this).extension<Palette>()!;
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final p = dark ? Palette.dark : Palette.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: brand,
    brightness: b,
    primary: brand,
    surface: dark ? const Color(0xFF1F1F1F) : const Color(0xFFF7F7F7),
    onSurface: dark ? const Color(0xFFF2F2F2) : const Color(0xFF1A1A1A),
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    fontFamily: 'OpenSans',
    extensions: [p],
    appBarTheme: AppBarTheme(backgroundColor: scheme.surface, scrolledUnderElevation: 0, centerTitle: false),
    dividerTheme: DividerThemeData(color: p.button, space: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFFEDEDED) : const Color(0xFF262626),
      actionTextColor: brand,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
    ),
  );
}
