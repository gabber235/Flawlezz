import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// How large the learner wants all text, on top of what the system asks for.
class TextSize extends ValueNotifier<double> {
  TextSize([super.value = 1]);

  static const steps = [.9, 1.0, 1.15, 1.3, 1.5, 1.75, 2.0];

  /// The largest text every page is laid out for. A system that asks for more
  /// still gets it.
  static const most = 2.0;

  bool get smallest => value <= steps.first;
  bool get largest => value >= steps.last;

  void larger() => value = steps.firstWhere(
    (step) => step > value,
    orElse: () => steps.last,
  );
  void smaller() => value = steps.lastWhere(
    (step) => step < value,
    orElse: () => steps.first,
  );
  void reset() => value = 1;

  TextScaler over(TextScaler system) {
    if (value == 1) return system;
    final asked = system.scale(16) / 16;
    return TextScaler.linear(math.min(asked * value, math.max(asked, most)));
  }

  static TextSize? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Shared>()?.notifier;
}

class _Shared extends InheritedNotifier<TextSize> {
  const _Shared({required super.notifier, required super.child});
}

/// Gives everything in [child] the chosen size. Cmd on a Mac, and Ctrl
/// elsewhere, with plus, minus or zero changes it, except where a page uses
/// those keys itself: on a lesson's canvas they zoom.
class TextSized extends StatelessWidget {
  const TextSized({super.key, required this.size, required this.child});
  final TextSize size;
  final Widget child;

  KeyEventResult _press(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    final apple = switch (defaultTargetPlatform) {
      TargetPlatform.macOS || TargetPlatform.iOS => true,
      _ => false,
    };
    final held = apple ? keys.isMetaPressed : keys.isControlPressed;
    // AltGr is Ctrl with Alt on Windows, and types ordinary characters.
    if (!held || keys.isAltPressed) return KeyEventResult.ignored;
    final change = switch (event.logicalKey) {
      LogicalKeyboardKey.equal ||
      LogicalKeyboardKey.add ||
      LogicalKeyboardKey.numpadAdd => size.larger,
      LogicalKeyboardKey.minus ||
      LogicalKeyboardKey.numpadSubtract => size.smaller,
      LogicalKeyboardKey.digit0 || LogicalKeyboardKey.numpad0 => size.reset,
      _ => null,
    };
    if (change == null) return KeyEventResult.ignored;
    change();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => _Shared(
    notifier: size,
    child: Builder(
      builder: (context) {
        final system = MediaQuery.of(context);
        final chosen = TextSize.maybeOf(context)!;
        return MediaQuery(
          data: system.copyWith(textScaler: chosen.over(system.textScaler)),
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            includeSemantics: false,
            onKeyEvent: _press,
            child: child,
          ),
        );
      },
    ),
  );
}
