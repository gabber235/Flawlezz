import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../study.dart';
import 'art.dart';
import 'take.dart';

/// The surface that shows the note and applies its edits.
abstract interface class DeskEditHost {
  NetworkTake get take;
  void commit(VoidCallback action, String? words);
}

/// Owns the one note being written on the desk. Nothing reaches the take until
/// [finish], so typing and moving a note together are a single undo.
class DeskEditor extends ChangeNotifier {
  static const limit = 160;

  final text = TextEditingController();
  final focus = FocusNode(debugLabel: 'desk note');
  DeskEditHost? _host;
  ({Offset at, DeskNote? note})? _draft;

  bool get editing => _draft != null;
  Offset? get at => _draft?.at;

  /// The existing note under the pen. Null for a new note.
  DeskNote? get note => _draft?.note;

  /// The newest surface takes over while the previous one slides away.
  void attach(DeskEditHost host) {
    _host = host;
    _draft = null;
  }

  void detach(DeskEditHost host) {
    if (_host != host) return;
    _host = null;
    _draft = null;
  }

  bool showsOn(DeskEditHost host) => editing && _host == host;

  /// Opens a blank note at [at], or [note] in place, ready for typing. Keeps
  /// any other note first. [at] is in desk coordinates.
  void start(Offset at, {DeskNote? note}) {
    if (_host == null || !finish()) return;
    _draft = (at: at, note: note);
    final words = note?.text ?? '';
    text.value = TextEditingValue(
      text: words,
      selection: TextSelection.collapsed(offset: words.length),
    );
    focus.requestFocus();
    notifyListeners();
  }

  void move(Offset at) {
    if (!editing) return;
    _draft = (at: at, note: note);
    notifyListeners();
  }

  /// Keeps the writing. An emptied note is removed and an unchanged one leaves
  /// no undo step. Returns false, with the note still open, if the take has no
  /// room for it.
  bool finish() {
    final draft = _draft, host = _host;
    if (draft == null || host == null) return true;
    final words = text.text.trim(), old = draft.note;
    if (words.isEmpty) {
      old == null ? cancel() : delete();
      return true;
    }
    _draft = null;
    if (old == null || old.text != words || old.at != draft.at) {
      var kept = false;
      host.commit(() {
        host.take.note(draft.at, words, id: old?.id);
        kept = true;
      }, null);
      if (!kept) _draft = draft;
    }
    notifyListeners();
    return !editing;
  }

  void cancel() {
    if (!editing) return;
    _draft = null;
    notifyListeners();
  }

  void delete() {
    final old = note, host = _host;
    cancel();
    if (old == null || host == null) return;
    host.commit(
      () => host.take.remove(old.id),
      'Note removed. Undo puts it back.',
    );
  }

  void breakLine() {
    final value = text.value, range = value.selection;
    if (!range.isValid) return;
    if (value.text.length - (range.end - range.start) >= limit) return;
    text.value = value.replaced(range, '\n');
  }

  @override
  void dispose() {
    text.dispose();
    focus.dispose();
    super.dispose();
  }
}

/// The sticky note while it is being written, at a readable size at any zoom.
class StickyEditor extends StatelessWidget {
  const StickyEditor({
    super.key,
    required this.editor,
    required this.scale,
    required this.origin,
    required this.room,
    this.addToReply,
  });
  final ValueChanged<String>? addToReply;
  final DeskEditor editor;
  final double scale;
  final Offset origin;

  /// The part of the desk that tools and the keyboard leave free.
  final Rect room;

  @override
  Widget build(BuildContext context) {
    final center = origin + editor.at! * scale;
    return CustomSingleChildLayout(
      delegate: _PaperLayout(center, room, noteRect(Offset.zero).size * scale),
      child: TextFieldTapRegion(
        onTapOutside: (_) => editor.finish(),
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): editor.cancel,
            for (final meta in [false, true])
              SingleActivator(
                LogicalKeyboardKey.enter,
                meta: meta,
                control: !meta,
              ): editor.finish,
          },
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onFocusChange: (inside) {
              if (!inside) editor.finish();
            },
            child: _appear(context, _paper(context)),
          ),
        ),
      ),
    );
  }

  Widget _appear(BuildContext context, Widget child) => TweenAnimationBuilder(
    tween: Tween(begin: .94, end: 1.0),
    duration: Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160,
    ),
    curve: Curves.easeOutCubic,
    builder: (context, size, child) =>
        Transform.scale(scale: size, child: child),
    child: child,
  );

  Widget _paper(BuildContext context) => Material(
    color: const Color(0xffffe7a9),
    elevation: 9,
    shadowColor: const Color(0xff081c2a),
    borderRadius: BorderRadius.circular(9),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _tape(),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: _field(),
          ),
        ),
        _actions(),
      ],
    ),
  );

  Widget _tape() => MouseRegion(
    cursor: SystemMouseCursors.move,
    child: GestureDetector(
      key: const Key('note grip'),
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onPanUpdate: (e) {
        final p = origin + editor.at! * scale + e.delta;
        final kept = Offset(
          p.dx.clamp(room.left, room.right),
          p.dy.clamp(room.top, room.bottom),
        );
        editor.move((kept - origin) / scale);
      },
      child: SizedBox(
        height: 24,
        width: double.infinity,
        child: Center(
          child: Container(
            width: 58,
            height: 12,
            decoration: BoxDecoration(
              color: lilac,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    ),
  );

  // Desk shortcuts such as 0 and minus are also letters. Editing keys are
  // resolved here, then everything except Tab stops before the desk sees it.
  // skipRemainingHandlers still lets the platform type the character.
  Widget _field() => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: (_, event) {
      final keys = HardwareKeyboard.instance;
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.tab ||
          key == LogicalKeyboardKey.escape ||
          key == LogicalKeyboardKey.enter &&
              (keys.isMetaPressed || keys.isControlPressed)) {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.skipRemainingHandlers;
    },
    child: DefaultTextEditingShortcuts(
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter, shift: true):
              editor.breakLine,
        },
        child: TextField(
          key: const Key('note text'),
          controller: editor.text,
          focusNode: editor.focus,
          minLines: 2,
          maxLines: null,
          maxLength: DeskEditor.limit,
          buildCounter:
              (_, {required currentLength, required isFocused, maxLength}) =>
                  null,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
          onEditingComplete: editor.finish,
          textAlign: TextAlign.center,
          cursorColor: plum,
          style: TextStyle(
            fontFamily: Study.hand,
            fontSize: 17 * scale.clamp(1.0, 1.6),
            fontWeight: FontWeight.w700,
            height: 1.23,
            color: plum,
          ),
          decoration: const InputDecoration(
            isCollapsed: true,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            hintText: 'Write a note',
            hintStyle: TextStyle(color: Color(0xff73604f)),
          ),
        ),
      ),
    ),
  );

  Widget _actions() => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 8, 2),
    child: Row(
      children: [
        if (editor.note != null)
          IconButton(
            tooltip: 'Delete note',
            onPressed: editor.delete,
            color: plum,
            icon: const Icon(Icons.delete_outline_rounded, size: 21),
          ),
        IconButton(
          tooltip: 'Cancel',
          onPressed: editor.cancel,
          color: plum,
          icon: const Icon(Icons.close_rounded, size: 21),
        ),
        if (addToReply case final add?)
          ValueListenableBuilder(
            valueListenable: editor.text,
            builder: (context, value, _) => IconButton(
              tooltip: 'Add note to reply',
              onPressed: value.text.trim().isEmpty
                  ? null
                  : () {
                      if (editor.finish()) add(value.text.trim());
                    },
              color: plum,
              icon: const Icon(Icons.add_comment_outlined, size: 21),
            ),
          ),
        const Spacer(),
        TextButton(
          onPressed: editor.finish,
          style: TextButton.styleFrom(
            backgroundColor: plum,
            foregroundColor: cream,
            minimumSize: const Size(64, 48),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

class _PaperLayout extends SingleChildLayoutDelegate {
  const _PaperLayout(this.center, this.room, this.note);
  final Offset center;
  final Rect room;
  final Size note;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = math.min(
      math.max(0.0, room.width - 16),
      note.width.clamp(236.0, 320.0),
    );
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.max(0, room.height - 8),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
    _within(center.dx - child.width / 2, room.left, room.right, child.width),
    _within(center.dy - child.height / 2, room.top, room.bottom, child.height),
  );

  @override
  bool shouldRelayout(_PaperLayout old) =>
      old.center != center || old.room != room || old.note != note;
}

double _within(double at, double low, double high, double size) =>
    at.clamp(low + 4, math.max(low + 4, high - size - 4));
