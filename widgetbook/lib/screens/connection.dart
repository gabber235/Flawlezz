import 'package:learner_ui/connection.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

enum ConnectionFrame {
  key,
  invite,
  saving,
  rejected,
  ended,
  saved,
  trial,
  weekly,
  spentWeekly,
  offline,
}

Widget connectionFrame(
  BuildContext context,
  ConnectionFrame frame, {
  ValueChanged<String>? choose,
}) {
  final weekly =
      frame == ConnectionFrame.weekly || frame == ConnectionFrame.spentWeekly;
  final trial =
      frame == ConnectionFrame.trial || frame == ConnectionFrame.weekly;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: learnerTheme(StagePalette.of(context)),
    home: ConnectionScreen(
      key: ValueKey(frame),
      account: 'sam@example.test',
      connections: frame == ConnectionFrame.offline
          ? null
          : Connections(
              logging: frame != ConnectionFrame.saved,
              keys: frame == ConnectionFrame.saved
                  ? const {Provider.google: '1234'}
                  : const {},
              trial: trial || weekly || frame == ConnectionFrame.ended
                  ? Trial(
                      active: trial,
                      weekly: weekly,
                      budget: 10,
                      spent: weekly && !trial ? 10 : 3.5,
                      endsAt: DateTime(2027, 1, 16, 14, 30),
                    )
                  : null,
            ),
      startWithInvite:
          frame == ConnectionFrame.invite || frame == ConnectionFrame.rejected,
      busy: frame == ConnectionFrame.saving,
      error: switch (frame) {
        ConnectionFrame.rejected =>
          'Check the invite code or ask for a new one.',
        ConnectionFrame.offline =>
          'Couldn’t load your connections. Check your network and try again.',
        _ => null,
      },
      save: (_, _) {},
      redeem: (_) {},
      keep: (_) {},
      retry: () {},
      signOut: () {},
      chooseProvider: choose ?? (_) {},
    ),
  );
}
