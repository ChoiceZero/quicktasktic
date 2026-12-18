import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// Brand rose, from the app icon. The only accent in the chrome.
const brand = Color(0xFFE11D48);

/// Shared easing and durations (hover/press, enter).
const ease = Cubic(0.22, 1, 0.36, 1);
const quick = Duration(milliseconds: 160);

const tabular = [FontFeature.tabularFigures()];

/// Line icons a group can use. Stored by key in the group's JSON.
const groupIcons = <String, (IconData, String)>{
  'folder': (Icons.folder_outlined, 'Carpeta'),
  'flag': (Icons.flag_outlined, 'Bandera'),
  'cake': (Icons.cake_outlined, 'Tarta'),
  'star': (Icons.star_outline, 'Estrella'),
  'work': (Icons.work_outline, 'Trabajo'),
  'home': (Icons.home_outlined, 'Casa'),
  'cart': (Icons.shopping_cart_outlined, 'Compras'),
  'gift': (Icons.card_giftcard_outlined, 'Regalo'),
  'play': (Icons.play_circle_outline, 'Vídeo'),
  'book': (Icons.menu_book_outlined, 'Libro'),
  'game': (Icons.sports_esports_outlined, 'Juegos'),
  'travel': (Icons.flight_outlined, 'Viaje'),
  'fitness': (Icons.fitness_center_outlined, 'Deporte'),
  'idea': (Icons.lightbulb_outline, 'Idea'),
  'music': (Icons.music_note_outlined, 'Música'),
  'heart': (Icons.favorite_outline, 'Favorito'),
};

IconData groupIcon(String key) => (groupIcons[key] ?? groupIcons['folder']!).$1;

/// Graphite neutral ramp + the card-kind colours. Surfaces stay grey so the
/// link stripes (red YouTube, blue web) are the colour on screen.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.sidebar,
    required this.page,
    required this.card,
    required this.raised,
    required this.hairline,
    required this.text,
    required this.secondary,
    required this.muted,
    required this.link,
    required this.youtube,
    required this.noteStripe,
    required this.negative,
  });

  final Color sidebar;
  final Color page;
  final Color card;
  final Color raised;
  final Color hairline;
  final Color text;
  final Color secondary;
  final Color muted;
  final Color link;
  final Color youtube;
  final Color noteStripe;
  final Color negative;

  static const dark = Palette(
    sidebar: Color(0xFF0F0F10),
    page: Color(0xFF141415),
    card: Color(0xFF1C1C1E),
    raised: Color(0xFF262628),
    hairline: Color(0x17EDEDED), // primary text at 9%
    text: Color(0xFFEDEDED),
    secondary: Color(0xFFA1A1A6),
    muted: Color(0xFF85858B),
    link: Color(0xFF5CC3F7),
    youtube: Color(0xFFFF4D4D),
    noteStripe: Color(0xFF3A3A3D),
    negative: Color(0xFFE5484D),
  );
  static const light = Palette(
    sidebar: Color(0xFFF4F4F5),
    page: Color(0xFFFAFAFA),
    card: Color(0xFFFFFFFF),
    raised: Color(0xFFEBEBEC),
    hairline: Color(0x17171717),
    text: Color(0xFF171717),
    secondary: Color(0xFF525252),
    muted: Color(0xFF737373),
    link: Color(0xFF0A7BC2),
    youtube: Color(0xFFDC2626),
    noteStripe: Color(0xFFDADADD),
    negative: Color(0xFFDC2626),
  );

  Color accentFor(LinkKind k) => switch (k) {
        LinkKind.youtube => youtube,
        LinkKind.web => link,
        LinkKind.none => noteStripe,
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
    dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
  ).copyWith(
    primary: brand,
    onPrimary: Colors.white,
    surface: p.page,
    onSurface: p.text,
    onSurfaceVariant: p.secondary,
    surfaceContainerLowest: p.card,
    surfaceContainerLow: p.card,
    surfaceContainer: p.card,
    surfaceContainerHigh: p.card,
    surfaceContainerHighest: p.raised,
    outline: p.muted,
    outlineVariant: p.hairline,
    secondaryContainer: p.raised,
    onSecondaryContainer: p.text,
  );
  final radius8 = BorderRadius.circular(8);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: p.page,
    fontFamily: 'OpenSans',
    extensions: [p],
    splashFactory: NoSplash.splashFactory,
    iconTheme: IconThemeData(size: 18, color: p.secondary),
    appBarTheme: AppBarTheme(
      backgroundColor: p.page,
      foregroundColor: p.text,
      iconTheme: IconThemeData(size: 20, color: p.secondary),
      actionsIconTheme: IconThemeData(size: 20, color: p.secondary),
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'OpenSans', fontSize: 18, fontWeight: FontWeight.w600, color: p.text),
    ),
    dividerTheme: DividerThemeData(color: p.hairline, space: 1, thickness: 1),
    listTileTheme: ListTileThemeData(
      iconColor: p.secondary,
      minLeadingWidth: 20,
      titleTextStyle: TextStyle(fontFamily: 'OpenSans', fontSize: 15, color: p.text),
      subtitleTextStyle: TextStyle(fontFamily: 'OpenSans', fontSize: 13, color: p.secondary),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.secondary,
        shape: RoundedRectangleBorder(borderRadius: radius8),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: radius8))),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        side: BorderSide(color: p.hairline),
        shape: RoundedRectangleBorder(borderRadius: radius8),
        minimumSize: const Size(0, 44),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: p.text, shape: RoundedRectangleBorder(borderRadius: radius8))),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: p.hairline)),
      titleTextStyle: TextStyle(fontFamily: 'OpenSans', fontSize: 18, fontWeight: FontWeight.w600, color: p.text),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: p.hairline)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: p.text, borderRadius: BorderRadius.circular(6)),
      textStyle: TextStyle(fontFamily: 'OpenSans', fontSize: 12, color: p.page),
      waitDuration: const Duration(milliseconds: 500),
    ),
    drawerTheme: DrawerThemeData(backgroundColor: p.sidebar, shape: const RoundedRectangleBorder()),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.text,
      contentTextStyle: TextStyle(fontFamily: 'OpenSans', fontSize: 14, color: p.page),
      actionTextColor: dark ? const Color(0xFFBE123C) : const Color(0xFFFB7185),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.raised,
      hintStyle: TextStyle(color: p.muted),
      labelStyle: TextStyle(color: p.secondary),
      border: OutlineInputBorder(borderRadius: radius8, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: radius8, borderSide: BorderSide(color: p.muted)),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : p.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? brand : p.raised),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        side: BorderSide(color: p.hairline),
        selectedBackgroundColor: p.raised,
        selectedForegroundColor: p.text,
        foregroundColor: p.secondary,
        shape: RoundedRectangleBorder(borderRadius: radius8),
      ),
    ),
  );
}
