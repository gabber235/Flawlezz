import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

import 'connection.dart';
import 'form_slide.dart';
import 'observatory.dart';
import 'sample.dart';
import 'sign_in_reveal.dart';
import 'study.dart';

ThemeData learnerTheme(StagePalette palette) => Study(palette.isNight).theme;

/// The form occupies the open sky. The shore stays below it on a phone,
/// including when the keyboard reduces the available height.
class EntryStage extends StatelessWidget {
  const EntryStage({
    required this.children,
    this.illustrated = false,
    this.sent = false,
    this.animate = false,
    super.key,
  });
  final List<Widget> children;
  final bool illustrated, sent, animate;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final flight = EntryFlight.of(context);
    final depart =
        (flight?.returning == true
                ? const Interval(0, .28, curve: Curves.easeInOut)
                : const Interval(0, .22, curve: Curves.easeIn))
            .transform(flight?.time ?? 0);
    return Scaffold(
      backgroundColor: illustrated ? Colors.transparent : s.paper,
      body: LayoutBuilder(
        builder: (context, bounds) {
          final wide = illustrated && bounds.maxWidth >= SkyLayout.breakpoint;
          final padding = MediaQuery.paddingOf(context);
          final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
          final shore = !illustrated
              ? 24.0
              : wide
              ? math.min(112.0, bounds.maxHeight * .13)
              : math.min(305.0, bounds.maxWidth * .66);
          final content = Padding(
            padding: EdgeInsets.fromLTRB(
              padding.left + (wide ? bounds.maxWidth * .535 : 24),
              padding.top + (wide ? 40 : 28),
              padding.right + (wide ? bounds.maxWidth * .055 : 24),
              padding.bottom + shore,
            ),
            child: Align(
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: DefaultTextStyle(
                  style: TextStyle(
                    color: s.ink,
                    fontSize: 17,
                    height: 1.4,
                    fontFamily: Study.reading,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (illustrated) ...[
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Wordmark(),
                        ),
                        SizedBox(
                          height: wide
                              ? 38
                              : keyboard
                              ? 16
                              : 26,
                        ),
                      ],
                      ...children,
                    ],
                  ),
                ),
              ),
            ),
          );
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: bounds.maxHeight),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (illustrated)
                    Positioned.fill(
                      child: ObservatorySky(sent: sent, animate: animate),
                    ),
                  Opacity(
                    opacity: 1 - depart,
                    child: Transform.translate(
                      offset: flight?.returning == true
                          ? Offset(0, 22 * depart)
                          : Offset(wide ? 45 * depart : 0, -12 * depart),
                      child: content,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class SignIn extends StatelessWidget {
  const SignIn({
    required this.email,
    required this.code,
    required this.submit,
    required this.resend,
    required this.changeEmail,
    this.sent = false,
    this.resending = false,
    this.busy = false,
    this.error,
    super.key,
  });
  final TextEditingController email, code;
  final VoidCallback submit, resend, changeEmail;
  final bool sent, busy, resending;
  final String? error;

  static bool validEmail(String value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim());

  bool get ready =>
      !busy && (sent ? code.text.length == 6 : validEmail(email.text));

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final input = sent ? code : email;
    final wide = MediaQuery.sizeOf(context).width >= SkyLayout.breakpoint;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: s.muted.withValues(alpha: .55)),
    );
    return EntryStage(
      illustrated: true,
      sent: sent,
      animate: true,
      children: [
        FormSlide(
          second: sent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  sent ? 'Check your email' : 'Sign in to learn',
                  style: s.title(
                    wide
                        ? (MediaQuery.sizeOf(context).width * .043).clamp(
                            35.0,
                            48.0,
                          )
                        : 36,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                sent
                    ? 'Enter the six-digit code we sent to ${email.text}.'
                    : 'We’ll email you a six-digit code. If you’re new, signing in creates your account.',
                style: TextStyle(
                  color: Color.lerp(s.ink, s.muted, .48),
                  fontSize: wide ? 18 : 17,
                ),
              ),
              const SizedBox(height: 26),
              TextField(
                key: ValueKey(sent),
                controller: input,
                enabled: !busy,
                autofocus: sent,
                keyboardType: sent
                    ? TextInputType.number
                    : TextInputType.emailAddress,
                autofillHints: [
                  sent ? AutofillHints.oneTimeCode : AutofillHints.email,
                ],
                autocorrect: false,
                enableSuggestions: false,
                inputFormatters: sent
                    ? [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ]
                    : null,
                // A complete code needs no extra press.
                onChanged: !sent
                    ? null
                    : (value) {
                        if (value.length == 6 && !busy) submit();
                      },
                onSubmitted: (_) {
                  if (ready) submit();
                },
                textInputAction: TextInputAction.done,
                style: TextStyle(
                  color: s.ink,
                  fontSize: sent ? 21 : 18,
                  letterSpacing: sent ? 7 : 0,
                ),
                decoration: InputDecoration(
                  labelText: sent ? 'Sign-in code' : 'Email address',
                  prefixIcon: Icon(
                    sent ? Icons.password_rounded : Icons.mail_outline_rounded,
                  ),
                  filled: true,
                  fillColor: s.sheet.withValues(alpha: .94),
                  border: border,
                  enabledBorder: border,
                  focusedBorder: border.copyWith(
                    borderSide: BorderSide(color: s.accent, width: 2),
                  ),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: s.dark
                          ? const Color(0xffffc4bf)
                          : const Color(0xff92283c),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              ValueListenableBuilder(
                valueListenable: input,
                builder: (context, _, _) => FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    disabledBackgroundColor: s.dark
                        ? const Color(0xff494160)
                        : const Color(0xffecd4c4),
                    disabledForegroundColor: s.dark
                        ? const Color(0xffd5c9e2)
                        : const Color(0xff715859),
                  ),
                  onPressed: ready ? submit : null,
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    child: busy
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Text(
                                  sent && !resending
                                      ? 'Checking code…'
                                      : 'Sending code…',
                                ),
                              ),
                            ],
                          )
                        : Text(sent ? 'Sign in' : 'Send code'),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (sent)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: busy ? null : changeEmail,
                      child: const Text('Change email'),
                    ),
                    TextButton(
                      onPressed: busy ? null : resend,
                      child: const Text('Send a new code'),
                    ),
                  ],
                )
              else
                SampleButton(enabled: !busy),
            ],
          ),
        ),
      ],
    );
  }
}

/// Keep the same sky ticking until authentication actually succeeds. The
/// destination can be Connections, Home or an interrupted lesson. Only that
/// destination owns focus and semantics during the reveal.
class SignInReveal extends StatefulWidget {
  const SignInReveal({
    required this.child,
    required this.destination,
    super.key,
  });
  final Widget child;
  final EntryDestination? destination;
  @override
  State<SignInReveal> createState() => _SignInRevealState();
}

class _SignInRevealState extends State<SignInReveal>
    with SingleTickerProviderStateMixin {
  late final progress = AnimationController(
    vsync: this,
    duration: EntryDestination.setup.duration,
    value: 1,
  )..addListener(_measure);
  Widget? sky;
  ConnectionFarewell? room;
  final target = GlobalKey();
  Rect? bounds;
  EntryDestination destination = EntryDestination.setup;

  // The desk is stationary in room coordinates. The tutor can still move
  // as its first message arrives, so follow its layout up to touchdown.
  void _measure() {
    if (sky == null ||
        !destination.continuous ||
        (destination == EntryDestination.setup && bounds != null)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || sky == null) return;
      bounds = _targetRect();
    });
  }

  Rect? _targetRect() {
    final box = target.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.isEmpty) return null;
    return box.localToGlobal(
          Offset.zero,
          ancestor: context.findRenderObject(),
        ) &
        box.size;
  }

  void _fly(Duration duration) {
    progress.duration = duration;
    progress.forward(from: 0).whenComplete(() {
      if (mounted) {
        setState(() {
          sky = null;
          room = null;
          bounds = null;
        });
      }
    });
  }

  @override
  void didUpdateWidget(SignInReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.child;
    final motion = !MediaQuery.disableAnimationsOf(context);
    if (widget.destination == null) {
      if (motion &&
          widget.child is SignIn &&
          old is ConnectionScreen &&
          old.signingOut) {
        final desk = _targetRect();
        if (desk != null) {
          destination = EntryDestination.setup;
          sky = null;
          bounds = desk;
          // Release the signed-in subtree immediately. Only the illustration
          // and its position carry over to the empty email form.
          room = ConnectionFarewell(
            desk: desk,
            lit: old.connections?.providers.isNotEmpty ?? false,
          );
          _fly(const Duration(milliseconds: 2350));
          return;
        }
      }
      if (room == null || !motion || widget.child is! SignIn) {
        progress.value = 1;
        sky = null;
        room = null;
      }
    } else if (old is SignIn && motion) {
      sky = old;
      room = null;
      destination = widget.destination!;
      bounds = null;
      _fly(destination.duration);
    }
  }

  @override
  void dispose() {
    progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final login = widget.child is SignIn;
    final returning = room != null;
    final locked = !login || returning;
    final page = Arrival(
      destination: destination,
      key: const ValueKey('destination'),
      progress: progress,
      child: room ?? widget.child,
    );
    final behind = destination.continuous;
    return AnimatedBuilder(
      animation: progress,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (locked && behind) page,
          if (login || sky != null)
            ExcludeSemantics(
              key: const ValueKey('landscape'),
              excluding: locked,
              child: ExcludeFocus(
                excluding: locked,
                child: IgnorePointer(
                  ignoring: locked,
                  child: login ? widget.child : sky,
                ),
              ),
            ),
          if (!login && !behind) page,
        ],
      ),
      builder: (context, child) => EntryFlight(
        target: target,
        returning: returning,
        time: returning
            ? 1 - progress.value
            : behind && sky != null
            ? progress.value
            : 1,
        destination: destination,
        bounds: behind && (sky != null || returning) ? bounds : null,
        child: child!,
      ),
    );
  }
}
