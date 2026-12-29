import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'study.dart';

/// Why a picture could not be shown to the tutor. Nothing was sent.
enum PictureFailure implements Exception {
  unreadable('Can’t open this picture. Try a JPEG or PNG.'),
  blocked('Allow camera access in Settings to take a photo.'),
  offline('Couldn’t send your picture. Check your connection and try again.'),
  blank('There’s nothing on this canvas yet.'),
  tooMany('Too many unsent pictures. Try again later.'),
  gone('Send your picture again.');

  const PictureFailure(this.message);
  final String message;
}

/// One place a picture can come from. [take] gives a JPEG that is ready to
/// send, null when the learner changed their mind, or a [PictureFailure].
typedef PictureSource = ({
  String label,
  IconData icon,
  Future<Uint8List?> Function() take,
});

/// How the server knows an upload: the name to send it by, and the address the
/// message will show it at.
typedef Upload = ({String name, String url});

/// A picture waiting to be sent. An [upload] belongs to the [text] it was last
/// sent with, because the server saves one message for each.
typedef HeldPicture = ({Uint8List bytes, Upload? upload, String text});

/// The picture that goes with the next answer. It holds one at a time.
class PictureDraft extends ChangeNotifier {
  PictureDraft({required this.sources, this.pasted, HeldPicture? held})
    : _held = held;

  final List<PictureSource> sources;

  /// The picture on the clipboard, or null when there is none.
  final Future<Uint8List?> Function()? pasted;

  HeldPicture? _held;
  HeldPicture? get picture => _held;
  Uint8List? get bytes => _held?.bytes;
  bool get held => _held != null;

  bool _reading = false;

  /// A picture is being chosen or prepared.
  bool get reading => _reading;

  String? _error;
  String? get error => _error;

  /// Counts up when the draft moves on, so a late choice is left out.
  int _round = 0;
  bool _gone = false;

  Future<void> take(PictureSource source) => _take(source.take);

  Future<void> _take(Future<Uint8List?> Function() from) async {
    if (_reading) return;
    final round = _round;
    _reading = true;
    _error = null;
    notifyListeners();
    Uint8List? chosen;
    String? error;
    try {
      chosen = await from();
    } on PictureFailure catch (reason) {
      error = reason.message;
    }
    if (_gone || round != _round) return;
    _reading = false;
    _error = error;
    if (chosen != null) _held = (bytes: chosen, upload: null, text: '');
    notifyListeners();
  }

  /// Hands the picture over to send it with [text], or gives null without one.
  /// Trying the same message again uploads nothing.
  Future<Upload?> upload(
    String text,
    Future<Upload> Function(Uint8List) send,
  ) async {
    final picture = _held;
    if (picture == null) return null;
    if (picture.upload case final upload? when picture.text == text) {
      return upload;
    }
    final upload = await send(picture.bytes);
    if (identical(picture.bytes, bytes)) {
      _held = (bytes: picture.bytes, upload: upload, text: text);
    }
    return upload;
  }

  /// The server no longer has it. The next [upload] starts over.
  void forget() {
    if (bytes case final picture?) {
      _held = (bytes: picture, upload: null, text: '');
    }
  }

  /// Clears a picture that turns out to be sent, one of [shown], and returns
  /// the words it went with.
  String? settle(Iterable<String?> shown) {
    final held = _held;
    if (held?.upload == null || !shown.contains(held!.upload!.url)) return null;
    clear();
    return held.text;
  }

  void clear() {
    _round++;
    if (!held && !_reading && _error == null) return;
    _held = _error = null;
    _reading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

/// Offers the ways to add a picture, or goes straight to the only one.
class PictureButton extends StatelessWidget {
  const PictureButton({
    super.key,
    required this.draft,
    required this.color,
    this.enabled = true,
    this.marked = false,
    this.others = const [],
  });
  final PictureDraft draft;
  final Color color;
  final bool enabled;

  /// A dot says that there is something new to add.
  final bool marked;

  /// Other things to add, below the pictures.
  final List<AddChoice> others;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) {
      final on = enabled && !draft.reading;
      Widget button(VoidCallback go) => IconButton(
        tooltip: others.isEmpty
            ? 'Add a picture'
            : 'Add a picture or study material',
        constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
        color: color,
        onPressed: on ? go : null,
        icon: Badge(
          isLabelVisible: marked && on,
          smallSize: 8,
          backgroundColor: color,
          child: Icon(
            others.isEmpty
                ? Icons.add_photo_alternate_outlined
                : Icons.attach_file_rounded,
            size: 23,
          ),
        ),
      );
      if (draft.sources case [final only] when others.isEmpty) {
        return button(() => draft.take(only));
      }
      return PictureMenu(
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
  final PictureDraft? draft;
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
  final PictureDraft draft;

  @override
  void invoke(PasteTextIntent intent) {
    final words = callingAction;
    Clipboard.hasStrings().then(
      (text) => text ? words?.invoke(intent) : draft._take(draft.pasted!),
      onError: (Object _) => words?.invoke(intent),
    );
  }
}

/// Something else than a picture that a message can take along.
typedef AddChoice = ({String label, IconData icon, VoidCallback? go});

/// The ways to add a picture, with [others] below them.
class PictureMenu extends StatelessWidget {
  const PictureMenu({
    super.key,
    required this.draft,
    required this.builder,
    this.others = const [],
  });
  final PictureDraft draft;
  final Widget Function(BuildContext context, VoidCallback open) builder;
  final List<AddChoice> others;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    Widget item(String label, IconData icon, VoidCallback? go) =>
        MenuItemButton(
          onPressed: go,
          leadingIcon: Icon(icon, size: 21),
          style: MenuItemButton.styleFrom(
            foregroundColor: study.ink,
            iconColor: study.secondary,
            minimumSize: const Size(196, 48),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            textStyle: const TextStyle(fontFamily: Study.reading, fontSize: 16),
          ),
          child: Text(label),
        );
    return MenuAnchor(
      alignmentOffset: const Offset(0, 8),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(study.panel),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 6),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: study.rim),
          ),
        ),
      ),
      menuChildren: [
        for (final source in draft.sources)
          item(source.label, source.icon, () => draft.take(source)),
        for (final other in others) item(other.label, other.icon, other.go),
      ],
      builder: (context, menu, _) =>
          builder(context, () => menu.isOpen ? menu.close() : menu.open()),
    );
  }
}

/// The picture on its way into the answer, or why there is none.
class PictureTray extends StatelessWidget {
  const PictureTray({
    super.key,
    required this.draft,
    this.enabled = true,
    this.padding = const EdgeInsets.only(bottom: 8),
    this.size = 72,
  });
  final PictureDraft draft;

  /// Whether the picture can still be taken away.
  final bool enabled;
  final EdgeInsets padding;
  final double size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) {
      final study = Study.of(context);
      final status = switch (draft) {
        PictureDraft(reading: true) => Semantics(
          liveRegion: true,
          label: 'Preparing your picture…',
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: study.lavender,
            ),
          ),
        ),
        // A new choice can fail while the earlier one is still there to send.
        PictureDraft(:final error?) => Semantics(
          liveRegion: true,
          child: Text(
            error,
            style: TextStyle(color: study.ink, fontSize: 15, height: 1.35),
          ),
        ),
        _ => null,
      };
      final shown = draft.held || status != null;
      final content = !shown
          ? const SizedBox(width: double.infinity)
          : Row(
              children: [
                if (draft.bytes case final bytes?)
                  _tile(study, bytes)
                else if (draft.reading)
                  _Frame(
                    size: size,
                    child: Center(child: status),
                  ),
                if (status != null && (draft.held || !draft.reading)) ...[
                  if (draft.held) const SizedBox(width: 12),
                  Flexible(child: status),
                ],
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

  Widget _tile(Study study, Uint8List bytes) => SizedBox(
    key: ObjectKey(bytes),
    // The key to remove it hangs over the corner and must stay tappable.
    width: size + 14,
    height: size + 10,
    child: Stack(
      children: [
        PositionedDirectional(
          start: 0,
          bottom: 0,
          child: PictureTile(
            image: MemoryImage(bytes),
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
              onPressed: draft.clear,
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
