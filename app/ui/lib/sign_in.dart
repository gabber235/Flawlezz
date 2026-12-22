import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

import 'observatory.dart';
import 'sample.dart';
import 'study.dart';

ThemeData learnerTheme(StagePalette palette) => Study(palette.isNight).theme;

class EntryStage extends StatelessWidget {
  const EntryStage({
    required this.children,
    this.illustrated = false,
    super.key,
  });
  final List<Widget> children;
  final bool illustrated;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final wide = illustrated && bounds.maxWidth >= 880;
            final landscape = ClipRRect(
              borderRadius: BorderRadius.circular(wide ? 40 : 24),
              child: const Observatory(),
            );
            final form = ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 414),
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
                      if (!wide &&
                          bounds.maxHeight > 550 &&
                          MediaQuery.viewInsetsOf(context).bottom == 0) ...[
                        const SizedBox(height: 22),
                        landscape,
                      ],
                      SizedBox(height: wide ? 44 : 26),
                    ],
                    ...children,
                  ],
                ),
              ),
            );
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: bounds.maxHeight),
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 1190),
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 48 : 24,
                      vertical: 24,
                    ),
                    child: wide
                        ? Row(
                            children: [
                              Expanded(flex: 5, child: landscape),
                              SizedBox(
                                width: bounds.maxWidth.clamp(880, 1200) * .065,
                              ),
                              Flexible(flex: 4, child: form),
                            ],
                          )
                        : form,
                  ),
                ),
              ),
            );
          },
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
    final s = Study.of(context);
    return EntryStage(
      illustrated: true,
      children: [
        Text(
          sent ? 'Check your email' : 'Sign in to learn',
          style: s.title(36),
        ),
        const SizedBox(height: 10),
        Text(
          sent
              ? 'Enter the six-digit code we sent to ${email.text}.'
              : 'We’ll email you a six-digit code. New here? We’ll create your account when you sign in.',
          style: TextStyle(color: s.muted),
        ),
        const SizedBox(height: 26),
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
            fillColor: s.sheet,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: s.muted.withValues(alpha: .5)),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: busy ? null : submit,
          child: busy
              ? const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Working',
                    strokeWidth: 2,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(child: Text(sent ? 'Sign in' : 'Send code')),
                    const SizedBox(width: 10),
                    const Icon(Icons.arrow_forward_rounded, size: 20),
                  ],
                ),
        ),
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
        else ...[
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(Icons.shield_outlined, size: 18, color: s.muted),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'We log lesson details to improve the tutor. You can turn this off in Connections. Audio needs separate permission.',
                  style: TextStyle(fontSize: 14.5, color: s.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SampleButton(enabled: !busy),
        ],
      ],
    );
  }
}
