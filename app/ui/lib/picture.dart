import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'added_text.dart';
import 'attachments.dart';
import 'conversation.dart';
import 'home_palette.dart';
import 'study.dart';
import 'study_menu.dart';

export 'attachments.dart';

/// Offers the ways to add something, or goes straight to the only one.
class AttachButton extends StatelessWidget {
  const AttachButton({
    super.key,
    required this.draft,
    required this.color,
    this.enabled = true,
    this.marked = false,
    this.others = const [],
  });
  final Attachments draft;
  final Color color;
  final bool enabled;

  /// A dot says that there is something new to add.
  final bool marked;

  /// Other things to add, below the sources.
  final List<MenuChoice> others;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) {
      final on = enabled && !draft.reading;
      Widget button(VoidCallback go) => IconButton(
        tooltip: 'Add files',
        constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
        color: color,
        onPressed: on ? go : null,
        icon: Badge(
          isLabelVisible: marked && on,
          smallSize: 8,
          backgroundColor: color,
          child: const Icon(Icons.attach_file_rounded, size: 23),
        ),
      );
      if (draft.sources case [final only] when others.isEmpty) {
        return button(() => draft.take(only));
      }
      return AttachMenu(
        draft: draft,
        others: others,
        builder: (context, open) => button(open),
      );
    },
  );
}

/// Lets a picture be pasted into the text field inside. Text goes first, so
/// pasting words works as it always does.
class PastePicture extends StatelessWidget {
  const PastePicture({
    super.key,
    required this.draft,
    required this.child,
    this.enabled = true,
  });
  final Attachments? draft;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      if (draft case final draft? when enabled && draft.pasted != null)
        PasteTextIntent: _Paste(draft),
    },
    child: child,
  );
}

class _Paste extends Action<PasteTextIntent> {
  _Paste(this.draft);
  final Attachments draft;

  @override
  void invoke(PasteTextIntent intent) {
    final words = callingAction;
    Clipboard.hasStrings().then(
      (text) => text ? words?.invoke(intent) : draft.paste(),
      onError: (Object _) => words?.invoke(intent),
    );
  }
}

/// The ways to add something, with [others] below them.
class AttachMenu extends StatelessWidget {
  const AttachMenu({
    super.key,
    required this.draft,
    required this.builder,
    this.others = const [],
  });
  final Attachments draft;
  final Widget Function(BuildContext context, VoidCallback open) builder;
  final List<MenuChoice> others;

  @override
  Widget build(BuildContext context) => StudyMenu(
    choices: [
      for (final source in draft.sources)
        (label: source.label, icon: source.icon, go: () => draft.take(source)),
      ...others,
    ],
    builder: builder,
  );
}

/// What is on its way into the message, and why something is not.
class AttachmentTray extends StatelessWidget {
  const AttachmentTray({
    super.key,
    required this.draft,
    this.enabled = true,
    this.padding = const EdgeInsets.only(bottom: 8),
    this.size = 72,
  });
  final Attachments draft;

  /// Whether things can still be taken away.
  final bool enabled;
  final EdgeInsets padding;
  final double size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) {
      final study = Study.of(context);
      final error = draft.error;
      final shown = draft.held || draft.reading || error != null;
      final content = !shown
          ? const SizedBox(width: double.infinity)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (draft.held || draft.reading)
                  Flexible(
                    // Ten files must not push the message off the screen.
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: size * 2 + 28),
                      child: SingleChildScrollView(
                        primary: false,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          children: [
                            for (final item in draft.items)
                              switch (item) {
                                AttachedPicture() => _tile(study, item),
                                AttachedText() => AddedText(
                                  item.title,
                                  key: ObjectKey(item),
                                  waiting: true,
                                  busy: draft.sending == item,
                                  remove: enabled
                                      ? () => draft.remove(item)
                                      : null,
                                ),
                              },
                            if (draft.reading) _reading(study),
                          ],
                        ),
                      ),
                    ),
                  ),
                // One can fail while the others are still there to send.
                if (error != null)
                  Padding(
                    padding: EdgeInsets.only(
                      top: draft.held || draft.reading ? 8 : 0,
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        style: TextStyle(
                          color: study.ink,
                          fontSize: 15,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ),
              ],
            );
      final still = MediaQuery.disableAnimationsOf(context);
      final body = Padding(
        padding: shown ? padding : EdgeInsets.zero,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: content,
        ),
      );
      return still
          ? body
          : AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.bottomCenter,
              child: body,
            );
    },
  );

  Widget _reading(Study study) => _Frame(
    size: draft.held ? 46 : size,
    child: Center(
      child: Semantics(
        liveRegion: true,
        label: 'Reading your files…',
        child: SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: study.lavender,
          ),
        ),
      ),
    ),
  );

  Widget _tile(Study study, AttachedPicture picture) => SizedBox(
    key: ObjectKey(picture),
    // The key to remove it hangs over the corner and must stay tappable.
    width: size + 14,
    height: size + 10,
    child: Stack(
      children: [
        PositionedDirectional(
          start: 0,
          bottom: 0,
          child: PictureTile(
            image: MemoryImage(picture.bytes),
            label: 'Your picture',
            width: size,
            height: size,
          ),
        ),
        if (enabled)
          PositionedDirectional(
            end: 0,
            top: 0,
            child: IconButton(
              tooltip: 'Remove picture',
              onPressed: () => draft.remove(picture),
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              padding: EdgeInsets.zero,
              alignment: AlignmentDirectional.topEnd,
              icon: DecoratedBox(
                decoration: BoxDecoration(
                  color: study.ink,
                  shape: BoxShape.circle,
                  border: Border.all(color: study.panel, width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: study.panel,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A picture the learner showed the tutor. A tap opens it large.
class LearnerPicture extends StatelessWidget {
  const LearnerPicture(
    this.url, {
    super.key,
    this.width = 176,
    this.height = 132,
    this.opens = true,
  });
  final String url;
  final double width, height;
  final bool opens;

  @override
  Widget build(BuildContext context) => PictureTile(
    image: NetworkImage(url),
    label: 'Picture sent to your tutor',
    width: width,
    height: height,
    opens: opens,
  );
}

/// What the learner sent along with a message, above its words.
class AddedFiles extends StatelessWidget {
  const AddedFiles(
    this.added, {
    super.key,
    this.width = 176,
    this.height = 132,
  });
  final Added added;

  /// How large one picture is. Several are smaller, to stay together.
  final double width, height;

  @override
  Widget build(BuildContext context) {
    final part = added.pictures.length > 1 ? .62 : 1.0;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final url in added.pictures)
          LearnerPicture(url, width: width * part, height: height * part),
        for (final title in added.texts) AddedText(title),
      ],
    );
  }
}

class PictureTile extends StatefulWidget {
  const PictureTile({
    super.key,
    required this.image,
    required this.label,
    required this.width,
    required this.height,
    this.opens = true,
  });
  final ImageProvider image;
  final String label;
  final double width, height;
  final bool opens;

  @override
  State<PictureTile> createState() => _PictureTileState();
}

class _PictureTileState extends State<PictureTile> {
  // Names this tile, so the same picture elsewhere does not take its flight.
  final _flight = Object();
  int _tries = 0;
  bool _failed = false;

  Future<void> _retry() async {
    await widget.image.evict();
    if (mounted) {
      setState(() {
        _tries++;
        _failed = false;
      });
    }
  }

  /// The picture on top of everything, while it is open.
  Route<void>? _large;

  @override
  void dispose() {
    // It must not outlive its lesson, over the sign-in screen for example.
    if (_large case final large?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (large.isActive) large.navigator?.removeRoute(large);
      });
    }
    super.dispose();
  }

  void _open() {
    final still = MediaQuery.disableAnimationsOf(context);
    FocusScope.of(context).unfocus();
    Navigator.of(context, rootNavigator: true).push(
      _large = PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: true,
        barrierColor: const Color(0xe60d0a18),
        barrierLabel: 'Close picture',
        transitionDuration: Duration(milliseconds: still ? 0 : 280),
        reverseTransitionDuration: Duration(milliseconds: still ? 0 : 220),
        pageBuilder: (context, _, _) =>
            _Large(image: widget.image, label: widget.label, flight: _flight),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final picture = Image(
      key: ValueKey(_tries),
      // Small tiles need not keep the full picture in memory.
      image: ResizeImage(
        widget.image,
        width: (widget.width * ratio * 1.5).round(),
        height: (widget.height * ratio * 1.5).round(),
        policy: ResizeImagePolicy.fit,
      ),
      width: widget.width,
      height: widget.height,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      frameBuilder: (context, child, frame, immediate) => immediate
          ? child
          : AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              child: child,
            ),
      errorBuilder: (context, _, _) {
        if (!_failed) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _failed = true);
          });
        }
        return Center(
          child: Icon(
            Icons.broken_image_outlined,
            size: 24,
            color: study.secondary,
          ),
        );
      },
    );
    final frame = _Frame(
      size: widget.width,
      height: widget.height,
      child: picture,
    );
    if (!widget.opens) {
      return Semantics(image: true, label: widget.label, child: frame);
    }
    final action = _failed ? _retry : _open;
    final label = _failed ? 'Reload picture' : widget.label;
    return Semantics(
      image: !_failed,
      button: true,
      label: label,
      onTap: action,
      excludeSemantics: true,
      child: Hero(
        tag: _flight,
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              frame,
              Positioned.fill(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: action,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.size, required this.child, this.height});
  final double size;
  final double? height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    return Container(
      width: size,
      height: height ?? size,
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: study.rim),
      ),
      decoration: BoxDecoration(
        color: Color.lerp(study.panel, study.lavender, .12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

/// The whole picture over everything else. Pinch or scroll to look closer.
class _Large extends StatefulWidget {
  const _Large({
    required this.image,
    required this.label,
    required this.flight,
  });
  final ImageProvider image;
  final String label;
  final Object flight;

  @override
  State<_Large> createState() => _LargeState();
}

class _LargeState extends State<_Large> {
  int _tries = 0;

  Future<void> _reload() async {
    await widget.image.evict();
    if (mounted) setState(() => _tries++);
  }

  @override
  Widget build(BuildContext context) {
    void close() => Navigator.of(context).pop();
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: widget.label,
      explicitChildNodes: true,
      child: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: close,
              child: InteractiveViewer(
                maxScale: 6,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Hero(
                      tag: widget.flight,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image(
                          key: ValueKey(_tries),
                          image: widget.image,
                          semanticLabel: widget.label,
                          errorBuilder: (context, _, _) => Material(
                            type: MaterialType.transparency,
                            child: TextButton.icon(
                              onPressed: _reload,
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                minimumSize: const Size(48, 48),
                              ),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Reload picture'),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: 10,
              end: 10,
              child: IconButton.filled(
                autofocus: true,
                tooltip: 'Close picture',
                onPressed: close,
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(48),
                  backgroundColor: const Color(0xff2e284e),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
