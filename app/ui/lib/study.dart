import 'package:material_ui/material_ui.dart';

/// The paper around a lesson. Illustrations keep their own stage palette.
@immutable
class Study {
  const Study(this.dark);
  final bool dark;

  static Study of(BuildContext context) =>
      Study(Theme.of(context).brightness == Brightness.dark);

  Color get paper => dark ? const Color(0xff211928) : const Color(0xfffff6e9);
  Color get sheet => dark ? const Color(0xff32273d) : const Color(0xfffffdfa);
  Color get ink => dark ? const Color(0xfffff5e9) : const Color(0xff302139);
  Color get muted => dark ? const Color(0xffcbbdd0) : const Color(0xff695d68);
  Color get line => dark ? const Color(0xff594761) : const Color(0xffe6d6c6);
  Color get accent => dark ? const Color(0xff91e4cd) : const Color(0xff11665c);
  Color get onAccent =>
      dark ? const Color(0xff133930) : const Color(0xffffffff);
  Color get gold => const Color(0xffffb544);
  Color get blush => dark ? const Color(0xff513042) : const Color(0xffffdfce);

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
      colorScheme: scheme,
      splashFactory: InkRipple.splashFactory,
      scaffoldBackgroundColor: paper,
      fontFamily: reading,
      fontFamilyFallback: const [
        'packages/visual_kit/NotoSansFallback',
        'packages/visual_kit/NotoSansMath',
        'packages/visual_kit/NotoSansKR',
      ],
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
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          textStyle: const TextStyle(
            fontFamily: reading,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
