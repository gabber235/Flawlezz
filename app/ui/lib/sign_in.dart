import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

ThemeData learnerTheme(StagePalette palette) => ThemeData(
  brightness: palette.isNight ? Brightness.dark : Brightness.light,
  colorSchemeSeed: palette.indigo,
  fontFamily: 'packages/visual_kit/Lexend',
);

class EntryStage extends StatelessWidget {
  const EntryStage({required this.children, super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = StagePalette.of(context);
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.skyTop, palette.skyBottom],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, bounds) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: bounds.maxHeight),
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 430),
                    padding: const EdgeInsets.all(24),
                    child: DefaultTextStyle(
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 16,
                        height: 1.5,
                        fontFamily: 'packages/visual_kit/Lexend',
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: children,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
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
    this.busy = false,
    this.error,
    super.key,
  });
  final TextEditingController email, code;
  final VoidCallback submit, resend, changeEmail;
  final bool sent, busy;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final palette = StagePalette.of(context);
    return EntryStage(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: CustomPaint(size: const Size(88, 52), painter: _Mail(palette)),
        ),
        const SizedBox(height: 18),
        Text(
          sent ? 'Check your email' : 'Sign in to Flawlezz',
          style: const TextStyle(
            fontFamily: 'packages/visual_kit/Fredoka',
            fontSize: 36,
            height: 1.1,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          sent
              ? 'Enter the six-digit code we sent to ${email.text}.'
              : 'We’ll email you a six-digit code. If you’re new, signing in creates your account.',
        ),
        const SizedBox(height: 24),
        TextField(
          key: ValueKey(sent),
          controller: sent ? code : email,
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
          onSubmitted: (_) => submit(),
          textInputAction: TextInputAction.done,
          style: TextStyle(color: palette.ink, letterSpacing: sent ? 6 : 0),
          decoration: InputDecoration(
            labelText: sent ? 'Sign-in code' : 'Email address',
            filled: true,
            fillColor: palette.isNight ? palette.skyBottom : Colors.white,
            border: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              error!,
              style: TextStyle(color: palette.ink, fontWeight: FontWeight.w500),
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: palette.gold,
            foregroundColor: palette.onGold,
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: busy ? null : submit,
          child: busy
              ? CircularProgressIndicator.adaptive(
                  semanticsLabel: 'Working',
                  strokeWidth: 2,
                )
              : Text(sent ? 'Sign in' : 'Send code'),
        ),
        if (sent)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: busy ? null : changeEmail,
                style: TextButton.styleFrom(foregroundColor: palette.ink),
                child: const Text('Change email'),
              ),
              TextButton(
                onPressed: busy ? null : resend,
                style: TextButton.styleFrom(foregroundColor: palette.ink),
                child: const Text('Send a new code'),
              ),
            ],
          )
        else ...[
          const SizedBox(height: 20),
          const Text(
            'Flawlezz logs lesson details to improve the tutor. You can opt out. We only save audio if you choose to.',
            style: TextStyle(fontSize: 14),
          ),
        ],
      ],
    );
  }
}

class _Mail extends CustomPainter {
  const _Mail(this.palette);
  final StagePalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final thread = Paint()
      ..color = palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(3, 37)
        ..cubicTo(38, 38, 13, 1, 10, 22)
        ..quadraticBezierTo(10, 36, 57, 21),
      thread,
    );
    canvas.translate(33, 15);
    canvas.rotate(-0.2);
    canvas.drawRRect(
      RRect.fromLTRBR(0, 0, 48, 34, const Radius.circular(6)),
      Paint()..color = palette.gold,
    );
    canvas.drawPath(
      Path()
        ..moveTo(4, 5)
        ..lineTo(24, 20)
        ..lineTo(44, 5),
      thread..color = palette.onGold,
    );
  }

  @override
  bool shouldRepaint(_Mail oldDelegate) => oldDelegate.palette != palette;
}
