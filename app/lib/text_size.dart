import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:learner_ui/text_size.dart';

/// Keeps the chosen text size on this device, whoever is signed in. When it
/// can't be kept, it lasts until the app closes.
class KeptTextSize extends StatefulWidget {
  const KeptTextSize({super.key, required this.storage, required this.child});
  final FlutterSecureStorage? storage;
  final Widget child;

  @override
  State<KeptTextSize> createState() => _KeptTextSizeState();
}

class _KeptTextSizeState extends State<KeptTextSize> {
  static const _key = 'flawlezz.textSize';
  final size = TextSize();

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final kept = double.tryParse(await widget.storage?.read(key: _key) ?? '');
      // A size chosen in the meantime counts.
      if (mounted && size.value == 1 && TextSize.steps.contains(kept)) {
        size.value = kept!;
      }
    } on Exception {
      // The usual size, then.
    }
    if (mounted) size.addListener(_keep);
  }

  Future<void> _keep() async {
    try {
      await widget.storage?.write(key: _key, value: '${size.value}');
    } on Exception {
      // As above.
    }
  }

  @override
  void dispose() {
    size.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TextSized(size: size, child: widget.child);
}
