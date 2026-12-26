import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'models.dart';

/// Brand rose, from the app icon. The only accent in the chrome.
const brand = Color(0xFFE11D48);

/// Shared easing and durations (hover/press, enter).
const ease = Cubic(0.22, 1, 0.36, 1);
const quick = Duration(milliseconds: 160);

const tabular = [FontFeature.tabularFigures()];

/// Figures, counts, URLs and meta.
const mono = 'GeistMono';

/// Group dot colours, stored by key in the group's JSON. Labels (es, en) for a11y.
const groupColors = <String, (Color, String, String)>{
  'blue': (Color(0xFF6E8BFF), 'Azul', 'Blue'),
  'green': (Color(0xFF4CC38A), 'Verde', 'Green'),
  'amber': (Color(0xFFF2C14E), 'Ámbar', 'Amber'),
  'pink': (Color(0xFFEC6A9A), 'Rosa', 'Pink'),
  'violet': (Color(0xFFA48BFA), 'Violeta', 'Violet'),
  'teal': (Color(0xFF3FC1C9), 'Turquesa', 'Teal'),
  'orange': (Color(0xFFF28C4E), 'Naranja', 'Orange'),
  'grey': (Color(0xFF8E8E93), 'Gris', 'Grey'),
};

/// Icon and name of each card kind.
IconData kindIcon(LinkKind k) => switch (k) {
  LinkKind.youtube => Icons.play_arrow_rounded,
  LinkKind.music => Icons.music_note_rounded,
  LinkKind.github => Icons.code_rounded,
  LinkKind.maps => Icons.place_outlined,
  LinkKind.doc => Icons.description_outlined,
  LinkKind.mail => Icons.mail_outline_rounded,
  LinkKind.phone => Icons.call_outlined,
  LinkKind.web => Icons.link,
  LinkKind.none => Icons.notes,
};

String kindLabel(LinkKind k) => switch (k) {
  LinkKind.youtube => 'YouTube',
  LinkKind.music => tr('Música', 'Music'),
  LinkKind.github => tr('Código', 'Code'),
  LinkKind.maps => tr('Lugar', 'Place'),
  LinkKind.doc => tr('Documento', 'Document'),
  LinkKind.mail => 'Email',
  LinkKind.phone => tr('Teléfono', 'Phone'),
  LinkKind.web => tr('Enlace', 'Link'),
  LinkKind.none => tr('Nota', 'Note'),
};

/// [text] as spans, with links, emails and phones in [link] style.
TextSpan highlightLinks(String text, TextStyle style, TextStyle link) {
  final spans = <TextSpan>[];
  var at = 0;
  for (final m in linkMatches(text)) {
    if (m.start > at) spans.add(TextSpan(text: text.substring(at, m.start)));
    spans.add(TextSpan(text: m.group(0), style: link));
    at = m.end;
  }
  if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
  return TextSpan(style: style, children: spans);
}

/// A text field controller that colours links, emails and phones as you type.
class HighlightingController extends TextEditingController {
  HighlightingController({super.text, required this.linkColor});
  final Color linkColor;

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) =>
      highlightLinks(text, style ?? const TextStyle(), TextStyle(color: linkColor, decoration: TextDecoration.underline, decorationColor: linkColor));
}

Color groupColor(String key) => (groupColors[key] ?? groupColors['blue']!).$1;

/// Graphite neutral ramp + the card-kind colours. Surfaces stay grey so the
/// link stripes (red YouTube, blue web) and group dots carry the colour.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.sidebar,
    required this.page,
    required this.card,
    required this.cardTop,
    required this.raised,
    required this.raisedTop,
    required this.hairline,
    required this.text,
    required this.secondary,
    required this.muted,
    required this.link,
    required this.youtube,
    required this.noteStripe,
    required this.negative,
    required this.kinds,
  });

  final Color sidebar;
  final Color page;
  final Color card;

  /// Top of the card's tone shift (a lighter step of [card]).
  final Color cardTop;
  final Color raised;
  final Color raisedTop;
  final Color hairline;
  final Color text;
  final Color secondary;
  final Color muted;
  final Color link;
  final Color youtube;
  final Color noteStripe;
  final Color negative;

  /// Accent of the other card kinds (music, code, place, doc, mail, phone).
  final Map<LinkKind, Color> kinds;

  static const dark = Palette(
    sidebar: Color(0xFF0F0F10),
    page: Color(0xFF131314),
    card: Color(0xFF18181A),
    cardTop: Color(0xFF1D1D1F),
    raised: Color(0xFF222224),
    raisedTop: Color(0xFF2B2B2D),
    hairline: Color(0x17EDEDED), // primary text at 9%
    text: Color(0xFFEDEDED),
    secondary: Color(0xFFA1A1A6),
    muted: Color(0xFF8E8E94),
    link: Color(0xFF5CC3F7),
    youtube: Color(0xFFFF4D4D),
    noteStripe: Color(0xFF38383B),
    negative: Color(0xFFE5484D),
    kinds: {
      LinkKind.music: Color(0xFF3DD68C),
      LinkKind.github: Color(0xFFB79CFA),
      LinkKind.maps: Color(0xFFF28C4E),
      LinkKind.doc: Color(0xFFF2C14E),
      LinkKind.mail: Color(0xFF2EC5B6),
      LinkKind.phone: Color(0xFFEC6A9A),
    },
  );
  static const light = Palette(
    sidebar: Color(0xFFF4F4F5),
    page: Color(0xFFFAFAFA),
    card: Color(0xFFFFFFFF),
    cardTop: Color(0xFFFFFFFF),
    raised: Color(0xFFEBEBEC),
    raisedTop: Color(0xFFF2F2F3),
    hairline: Color(0x17171717),
    text: Color(0xFF171717),
    secondary: Color(0xFF525252),
    muted: Color(0xFF6A6A6F),
    link: Color(0xFF0A7BC2),
    youtube: Color(0xFFDC2626),
    noteStripe: Color(0xFFDADADD),
    negative: Color(0xFFDC2626),
    kinds: {
      LinkKind.music: Color(0xFF15803D),
      LinkKind.github: Color(0xFF7C3AED),
      LinkKind.maps: Color(0xFFC2410C),
      LinkKind.doc: Color(0xFFB45309),
      LinkKind.mail: Color(0xFF0F766E),
      LinkKind.phone: Color(0xFFBE185D),
    },
  );

  Color accentFor(LinkKind k) => switch (k) {
    LinkKind.youtube => youtube,
    LinkKind.web => link,
    LinkKind.none => noteStripe,
    _ => kinds[k]!,
  };

  /// Card surface: hairline + a small top-down tone shift inside one neutral.
  BoxDecoration cardDecoration({double radius = 12}) => BoxDecoration(
    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cardTop, card]),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: hairline),
  );

  /// Active nav row: surface step with a lighter top edge.
  BoxDecoration activeDecoration() => BoxDecoration(
    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [raisedTop, raised]),
    borderRadius: BorderRadius.circular(8),
    border: Border.all(color: hairline),
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) => t < .5 ? this : (other ?? this);
}

extension PaletteX on BuildContext {
  Palette get palette => Theme.of(this).extension<Palette>()!;
}

/// Small keycap, like ⌘ K in a search field.
class Keycap extends StatelessWidget {
  const Keycap(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 20,
      constraints: const BoxConstraints(minWidth: 20),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.raised,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: p.hairline),
      ),
      child: Text(
        label,
        style: TextStyle(fontFamily: mono, fontSize: 11, color: p.secondary),
      ),
    );
  }
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final p = dark ? Palette.dark : Palette.light;
  final scheme = ColorScheme.fromSeed(seedColor: brand, brightness: b, dynamicSchemeVariant: DynamicSchemeVariant.monochrome).copyWith(
    primary: brand,
    onPrimary: Colors.white,
    error: p.negative,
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
  const font = 'Geist';
  final radius8 = BorderRadius.circular(8);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: p.page,
    fontFamily: font,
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
      shape: Border(bottom: BorderSide(color: p.hairline)),
      titleTextStyle: TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w500, color: p.text),
    ),
    dividerTheme: DividerThemeData(color: p.hairline, space: 1, thickness: 1),
    listTileTheme: ListTileThemeData(
      iconColor: p.secondary,
      minLeadingWidth: 20,
      titleTextStyle: TextStyle(fontFamily: font, fontSize: 14, fontWeight: FontWeight.w500, color: p.text),
      subtitleTextStyle: TextStyle(fontFamily: font, fontSize: 13, color: p.secondary),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.secondary,
        shape: RoundedRectangleBorder(borderRadius: radius8),
      ),
    ),
    // Primary on dark: off-white with dark text; accent stays for selection.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.text,
        foregroundColor: p.page,
        minimumSize: const Size(0, 36),
        textStyle: const TextStyle(fontFamily: font, fontSize: 14, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: radius8),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        side: BorderSide(color: p.hairline),
        shape: RoundedRectangleBorder(borderRadius: radius8),
        minimumSize: const Size(0, 40),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.secondary,
        minimumSize: const Size(0, 36),
        shape: RoundedRectangleBorder(borderRadius: radius8),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.hairline),
      ),
      titleTextStyle: TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w500, color: p.text),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.card,
      surfaceTintColor: Colors.transparent,
      textStyle: TextStyle(fontFamily: font, fontSize: 14, color: p.text),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.hairline),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.raised,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: p.hairline),
      ),
      textStyle: TextStyle(fontFamily: font, fontSize: 12, color: p.text),
      waitDuration: const Duration(milliseconds: 500),
    ),
    drawerTheme: DrawerThemeData(backgroundColor: p.sidebar, shape: const RoundedRectangleBorder()),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.raised,
      contentTextStyle: TextStyle(fontFamily: font, fontSize: 14, color: p.text),
      actionTextColor: p.text,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: p.hairline),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.raised,
      hintStyle: TextStyle(color: p.muted),
      labelStyle: TextStyle(color: p.secondary),
      border: OutlineInputBorder(
        borderRadius: radius8,
        borderSide: BorderSide(color: p.hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius8,
        borderSide: BorderSide(color: p.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius8,
        borderSide: BorderSide(color: p.muted),
      ),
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
        textStyle: const TextStyle(fontFamily: font, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: radius8),
      ),
    ),
  );
}
