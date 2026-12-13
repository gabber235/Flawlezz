import 'package:flutter/widgets.dart';

/// The time of day on the stage. It follows the app theme: dark mode is a
/// night stage with glowing objects, light mode is daylight with real shadows.
enum StageLight { night, day }

/// The colours of the stage, by role. Scenes never pick raw colours for
/// standard things (sky, ground, text, the accent objects); they ask the
/// palette, so the same scene works at night and by day.
@immutable
class StagePalette {
  const StagePalette._({
    required this.light,
    required this.skyTop,
    required this.skyBottom,
    required this.groundTop,
    required this.groundBottom,
    required this.rim,
    required this.hillFar,
    required this.hillNear,
    required this.foliage,
    required this.grass,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.gold,
    required this.goldLight,
    required this.goldDeep,
    required this.goldInk,
    required this.onGold,
    required this.mint,
    required this.mintInk,
    required this.coral,
    required this.coralInk,
    required this.lilac,
    required this.lilacInk,
    required this.indigo,
    required this.indigoDeep,
    required this.body,
    required this.bodyShade,
    required this.screen,
    required this.shade,
    required this.glass,
    required this.halo,
    required this.glow,
    required this.dropShadow,
  });

  final StageLight light;

  /// Sky gradient, top to horizon.
  final Color skyTop, skyBottom;

  /// Ground gradient, horizon to bottom, and the bright rim along the horizon.
  final Color groundTop, groundBottom, rim;

  /// Landscape layers: far and near hills, tree crowns, grass tufts.
  final Color hillFar, hillNear, foliage, grass;

  /// Text: main (captions), soft (labels), faint (axis notes).
  final Color ink, inkSoft, inkFaint;

  /// The accent the eye follows: the thing that moves now.
  final Color gold, goldLight, goldDeep;

  /// Gold as text on the stage, and text drawn on a gold fill.
  final Color goldInk, onGold;

  /// Done, arrived, acknowledged.
  final Color mint, mintInk;

  /// Limits and thresholds.
  final Color coral, coralInk;

  /// A second, quieter actor (a ghost, a comparison), and as text.
  final Color lilac, lilacInk;

  /// Settled things: past values, structure.
  final Color indigo, indigoDeep;

  /// Device bodies (laptops, servers, launchers), their shaded side, screens.
  final Color body, bodyShade, screen;

  /// Contact shadows under objects.
  final Color shade;

  /// Glass surfaces (tubes, panes).
  final Color glass;

  /// The soft glow behind scene text.
  final Color halo;

  /// How strongly lit objects glow: 1 at night, low by day.
  final double glow;

  /// Whether objects throw a soft drop shadow (daylight).
  final bool dropShadow;

  bool get isNight => light == StageLight.night;

  static const night = StagePalette._(
    light: StageLight.night,
    skyTop: Color(0xFF2E2B86),
    skyBottom: Color(0xFF1B1950),
    groundTop: Color(0xFF17154A),
    groundBottom: Color(0xFF12103A),
    rim: Color(0xFF4B47D6),
    hillFar: Color(0xFF29267A),
    hillNear: Color(0xFF211E68),
    foliage: Color(0xFF1C1A5C),
    grass: Color(0xFF2D2A86),
    ink: Color(0xFFFFFFFF),
    inkSoft: Color(0xFFB9B4FF),
    inkFaint: Color(0xFF9C98E0),
    gold: Color(0xFFFFC53D),
    goldLight: Color(0xFFFFD76A),
    goldDeep: Color(0xFFF3A823),
    goldInk: Color(0xFFFFC53D),
    onGold: Color(0xFF211F63),
    mint: Color(0xFF1FBF94),
    mintInk: Color(0xFF7EF0CC),
    coral: Color(0xFFFF7A59),
    coralInk: Color(0xFFFFB29C),
    lilac: Color(0xFFB9B4FF),
    lilacInk: Color(0xFFC9C5FF),
    indigo: Color(0xFF7B78FF),
    indigoDeep: Color(0xFF4B47D6),
    body: Color(0xFFE9E7FF),
    bodyShade: Color(0xFFCFCCF5),
    screen: Color(0xFF3D3AC4),
    shade: Color(0x40000000),
    glass: Color(0xFFFFFFFF),
    halo: Color(0xB3171548),
    glow: 1,
    dropShadow: false,
  );

  static const day = StagePalette._(
    light: StageLight.day,
    skyTop: Color(0xFF8CCBFF),
    skyBottom: Color(0xFFFFF1DC),
    groundTop: Color(0xFFF6D49C),
    groundBottom: Color(0xFFEDBB7A),
    rim: Color(0xFFFFF4DE),
    hillFar: Color(0xFFB4D9C4),
    hillNear: Color(0xFF86C49A),
    foliage: Color(0xFF4F9E6E),
    grass: Color(0xFF8FBF5C),
    ink: Color(0xFF1C1A55),
    inkSoft: Color(0xFF3E3A8F),
    inkFaint: Color(0xFF453A6A),
    gold: Color(0xFFFFC53D),
    goldLight: Color(0xFFFFDB78),
    goldDeep: Color(0xFFF0A21C),
    goldInk: Color(0xFF703500),
    onGold: Color(0xFF211F63),
    mint: Color(0xFF12A881),
    mintInk: Color(0xFF03472F),
    coral: Color(0xFFF0603F),
    coralInk: Color(0xFF8C2410),
    lilac: Color(0xFF8C86E8),
    lilacInk: Color(0xFF4A43B8),
    indigo: Color(0xFF6C68F5),
    indigoDeep: Color(0xFF3B37C4),
    body: Color(0xFFFFFFFF),
    bodyShade: Color(0xFFDAD8F2),
    screen: Color(0xFF3D3AC4),
    shade: Color(0x38603A10),
    glass: Color(0xFFFFFFFF),
    halo: Color(0xE6FFF5E6),
    glow: .35,
    dropShadow: true,
  );

  /// The palette for an app brightness.
  static StagePalette forBrightness(Brightness b) =>
      b == Brightness.dark ? night : day;

  /// The palette of the nearest [StageTheme], else the one for the
  /// platform's brightness.
  static StagePalette of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StageTheme>()?.palette ??
      forBrightness(MediaQuery.platformBrightnessOf(context));
}

/// Sets the stage palette below it. The app puts one at its root, from its
/// own theme's brightness, so stages follow the app theme rather than the
/// platform.
class StageTheme extends InheritedWidget {
  const StageTheme({super.key, required this.palette, required super.child});
  final StagePalette palette;

  @override
  bool updateShouldNotify(StageTheme old) => old.palette != palette;
}

/// The type scale of the stage, in scene units. Fredoka for anything the eye
/// should land on (captions, numbers), Lexend for quiet labels.
class StageType {
  StageType._();

  static const _fredoka = 'Fredoka';
  static const _lexend = 'Lexend';
  static const package = 'visual_kit';

  /// Bundled so symbols (Greek, maths, arrows) and Korean never fall back to
  /// whatever the device has, or to empty boxes.
  static const fallback = ['NotoSansFallback', 'NotoSansMath', 'NotoSansKR'];

  /// The one sentence that says what is happening now.
  static const caption = TextStyle(
    fontFamily: _fredoka,
    package: package,
    fontFamilyFallback: fallback,
    fontSize: 22,
    fontWeight: FontWeight.w500,
    height: 1.3,
  );

  /// A big number on an object (the count on a laptop screen).
  static const big = TextStyle(
    fontFamily: _fredoka,
    package: package,
    fontFamilyFallback: fallback,
    fontSize: 32,
    fontWeight: FontWeight.w600,
    height: 1,
  );

  /// A value attached to an object (a bar's height, an angle).
  static const value = TextStyle(
    fontFamily: _fredoka,
    package: package,
    fontFamilyFallback: fallback,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.1,
  );

  /// A quiet label naming a thing.
  static const label = TextStyle(
    fontFamily: _lexend,
    package: package,
    fontFamilyFallback: fallback,
    fontSize: 13.5,
    fontWeight: FontWeight.w400,
    height: 1.2,
  );

  /// The smallest note (axis ticks, units).
  static const note = TextStyle(
    fontFamily: _lexend,
    package: package,
    fontFamilyFallback: fallback,
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    height: 1.2,
  );

  /// Text in controls outside the scene (the step bar).
  static const control = TextStyle(
    fontFamily: _fredoka,
    package: package,
    fontFamilyFallback: fallback,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    height: 1.2,
  );
}
