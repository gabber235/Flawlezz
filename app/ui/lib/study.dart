import 'package:material_ui/material_ui.dart';

/// Whether a lesson can be set in larger type and still show a question whole.
bool readsLarge(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= 620 && size.height >= 700;
}

/// The paper around a lesson. Illustrations keep their own stage palette.
@immutable
class Study {
  const Study(this.dark) : board = false;

  /// The chalkboard of a lesson, the same by day and by night.
  const Study.board() : dark = true, board = true;
  final bool dark, board;

  static Study of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<_Board>() == null
        ? Study(theme.brightness == Brightness.dark)
        : const Study.board();
  }

  /// The shade of one color for each surface.
  Color pick(int light, int night, int chalk) => Color(
    board
        ? chalk
        : dark
        ? night
        : light,
  );

  Color get paper => pick(0xfffff6e9, 0xff211928, 0xff17464b);
  Color get sheet => pick(0xfffffdfa, 0xff32273d, 0xff12393f);
  Color get ink => dark ? const Color(0xfffff5e9) : const Color(0xff302139);
  Color get muted => pick(0xff695d68, 0xffcbbdd0, 0xffb9d2ce);
  Color get line => pick(0xffe6d6c6, 0xff594761, 0xff3b6a6d);
  Color get accent => dark ? const Color(0xff91e4cd) : const Color(0xff11665c);
  Color get onAccent =>
      dark ? const Color(0xff133930) : const Color(0xffffffff);
  Color get gold => const Color(0xffffb544);
  Color get blush => pick(0xffffdfce, 0xff513042, 0xff5e4433);

  static const reading = 'packages/learner_ui/AtkinsonHyperlegibleNext';
  static const hand = 'packages/learner_ui/ShantellSans';
  TextStyle title(double size) => TextStyle(
    fontFamily: 'packages/learner_ui/BricolageGrotesque',
    fontWeight: FontWeight.w700,
    fontVariations: const [FontVariation.weight(685)],
    fontSize: size,
    height: 1.12,
    letterSpacing: -size * .024,
    color: ink,
  );

  ThemeData get theme {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: accent,
          onPrimary: onAccent,
          surface: sheet,
          onSurface: ink,
          onSurfaceVariant: muted,
          outlineVariant: line,
        );
    return ThemeData(
      extensions: [if (board) const _Board()],
      colorScheme: scheme,
      splashFactory: InkRipple.splashFactory,
      scaffoldBackgroundColor: paper,
      fontFamily: reading,
      fontFamilyFallback: const [
        'packages/visual_kit/NotoSansFallback',
        'packages/visual_kit/NotoSansMath',
        'packages/visual_kit/NotoSansKR',
      ],
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: sheet,
        contentTextStyle: TextStyle(
          fontFamily: reading,
          color: ink,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: line),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: sheet,
        surfaceTintColor: Colors.transparent,
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 500),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: line),
        ),
        titleTextStyle: title(24),
        contentTextStyle: TextStyle(
          fontFamily: reading,
          color: ink,
          fontSize: 16,
          height: 1.45,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(
            fontFamily: reading,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(side: _FocusRing(accent)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          textStyle: const TextStyle(
            fontFamily: reading,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ).copyWith(side: _FocusRing(accent)),
      ),
    );
  }
}

/// Shows where the keyboard is, on controls without an edge of their own. Rings
/// of one color are equal, so a rebuilt theme is not taken for a new one.
@immutable
class _FocusRing implements WidgetStateProperty<BorderSide?> {
  const _FocusRing(this.color);
  final Color color;

  @override
  BorderSide? resolve(Set<WidgetState> states) =>
      states.contains(WidgetState.focused)
      ? BorderSide(color: color, width: 2)
      : null;

  @override
  bool operator ==(Object other) => other is _FocusRing && other.color == color;

  @override
  int get hashCode => color.hashCode;
}

/// Marks everything drawn on the board, so it takes the colors of chalk.
class _Board extends ThemeExtension<_Board> {
  const _Board();
  @override
  _Board copyWith() => this;
  @override
  _Board lerp(_Board? other, double t) => this;
}
