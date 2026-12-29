import 'package:material_ui/material_ui.dart';

import 'audible_workbench.dart';
import 'network/desk.dart';
import 'transfer.dart';

/// The app and Widgetbook exercise exactly the same offline activities.
enum Experiment {
  network('Send a packet', Icons.hub_outlined),
  circuit('Wire a circuit', Icons.bolt_rounded),
  train('Drop a ball on a train', Icons.train_rounded, TransferActivity.train),
  sentence(
    'Revise a sentence',
    Icons.short_text_rounded,
    TransferActivity.sentence,
  ),
  sketch('Sketch a network', Icons.gesture_rounded, TransferActivity.network);

  const Experiment(this.title, this.icon, [this.activity]);

  final String title;
  final IconData icon;
  final TransferActivity? activity;

  Widget build() => switch (this) {
    network => const NetworkDesk(),
    circuit => const AudibleWorkbench(),
    _ => TransferWorkbench(activity: activity!),
  };
}
