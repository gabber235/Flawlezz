/// One scene contract carried across three unlike subjects.
library;

import 'package:material_ui/material_ui.dart';

import '../study.dart';
import 'transfer/network.dart';
import 'transfer/sentence.dart';
import 'transfer/train.dart';

enum TransferActivity { train, sentence, network }

/// A working lesson surface with a scripted tutor and no account, microphone
/// or network access. Place it below a [MaterialApp], which supplies the
/// overlay for menus and text selection.
class TransferWorkbench extends StatelessWidget {
  const TransferWorkbench({super.key, required this.activity});
  final TransferActivity activity;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return Theme(
      data: study.theme,
      child: Material(
        color: study.paper,
        child: SafeArea(
          child: switch (activity) {
            TransferActivity.train => const TrainStudy(),
            TransferActivity.sentence => const SentenceStudy(),
            TransferActivity.network => const NetworkStudy(),
          },
        ),
      ),
    );
  }
}
