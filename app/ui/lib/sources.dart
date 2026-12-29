import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'home_palette.dart';
import 'study.dart';

/// Treat model output as untrusted. Only explicit taps can leave the app.
final _citation = RegExp(
  r'\[([^\[\]\n]{1,250})\]\((https://[^\s()<>]+(?:\([^()\s]*\)[^\s()<>]*)*)\)',
);

/// A public host name: no IP address, no bare name such as localhost.
final _publicHost = RegExp(r'^(?:[a-z0-9-]+\.)+[a-z][a-z0-9-]*$');

class SourcedText {
  SourcedText(String input, {bool streaming = false}) {
    var prose = input.replaceAllMapped(_citation, (match) {
      final uri = Uri.tryParse(match[2]!);
      if (uri == null ||
          uri.userInfo.isNotEmpty ||
          uri.hasPort ||
          match[2]!.contains('\\') ||
          !_publicHost.hasMatch(uri.host)) {
        return match[0]!;
      }
      final name = match[1]!.trim();
      if (name.isEmpty) return match[0]!;
      if (!streaming) links.putIfAbsent(uri, () => name);
      return name;
    });
    if (streaming) {
      // Keep a half-written URL out of the paragraph as tokens arrive.
      prose = prose.replaceFirstMapped(
        RegExp(
          r'\[([^\[\]\n]{1,250})\]\((?:h|ht|htt|http|https|https:|https:/|https://[^\s]*)?$',
        ),
        (m) => m[1]!,
      );
    }
    text = prose;
  }

  late final String text;
  final links = <Uri, String>{};

  Widget withSources(Widget body) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      body,
      if (links.isNotEmpty) const SizedBox(height: 8),
      for (final entry in links.entries) _SourceLink(entry.key, entry.value),
    ],
  );
}

class _SourceLink extends StatelessWidget {
  const _SourceLink(this.uri, this.title);
  final Uri uri;
  final String title;

  Future<void> _open(BuildContext context) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } on Exception {
      // A learner without a browser can still copy the address.
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Couldn’t open this source'),
        content: SelectableText(uri.toString()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Tooltip(
    excludeFromSemantics: true,
    message: uri.toString(),
    child: TextButton.icon(
      onPressed: () => _open(context),
      style: TextButton.styleFrom(
        alignment: AlignmentDirectional.centerStart,
        foregroundColor: Study.of(context).lavender,
      ),
      icon: const Icon(Icons.open_in_new_rounded, size: 16),
      label: Text(
        '$title · ${uri.host}',
        semanticsLabel: '$title, ${uri.host}, opens in browser',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}
