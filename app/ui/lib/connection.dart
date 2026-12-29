import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'escape_back.dart';
import 'form_slide.dart';
import 'home_palette.dart';
import 'observatory.dart';
import 'sign_in_reveal.dart';
import 'study.dart';

part 'connection_desk.dart';
part 'connection_method.dart';
part 'connection_settings.dart';
part 'connection_welcome.dart';

enum Provider {
  anthropic('Anthropic', 'platform.claude.com/settings/keys'),
  openai('OpenAI', 'platform.openai.com/api-keys'),
  google('Google', 'aistudio.google.com/apikey'),
  openrouter('OpenRouter', 'openrouter.ai/settings/keys');

  const Provider(this.label, this.keyPage);
  final String label;

  /// Where the provider lets a learner create a key, without the scheme.
  final String keyPage;
}

// Saved conversations know who paid, but not which invite funded them.
String paymentLabel(String provider) => provider == 'trial'
    ? 'Study credit'
    : 'My ${Provider.values.byName(provider).label} key';

class Trial {
  const Trial({
    required this.active,
    required this.budget,
    required this.spent,
    required this.endsAt,
    this.weekly = false,
    this.ended = false,
  });

  final bool active, weekly, ended;
  final num budget, spent;
  final DateTime endsAt;

  bool get renews => weekly && !ended;
  String get label => weekly ? 'Weekly credit' : 'Trial';

  String refill(BuildContext context) {
    final date = MaterialLocalizations.of(context).formatMediumDate(endsAt);
    final time = TimeOfDay.fromDateTime(endsAt).format(context);
    return 'Refills on $date at $time';
  }
}

class Connections {
  const Connections({required this.logging, this.keys = const {}, this.trial});
  final bool logging;
  final Map<Provider, String> keys;
  final Trial? trial;
  bool get canRedeem => trial?.active != true && trial?.renews != true;

  // Only usable connections count when deciding whether there is a choice.
  Iterable<String> get providers sync* {
    if (trial?.active == true) yield 'trial';
    for (final provider in keys.keys) {
      yield provider.name;
    }
  }
}

/// Why the learner is looking at their connections.
enum ConnectionPurpose {
  /// Nothing could open the tutor yet. The desk welcomes a new learner.
  setup,

  /// Settings beside an open chat or the choice of a connection.
  manage,

  /// A rejected request needs a connection before it can be sent.
  choose,
}

/// First run setup and the account's connection settings. Both share the key
/// form and the rule that a typed secret never outlives its submission.
class ConnectionScreen extends StatefulWidget {
  static const exitTime = Duration(milliseconds: 220);

  const ConnectionScreen({
    required this.account,
    this.purpose = ConnectionPurpose.setup,
    this.current,
    this.back,
    required this.connections,
    required this.save,
    required this.redeem,
    required this.keep,
    required this.retry,
    required this.signOut,
    required this.chooseProvider,
    this.remove,
    this.busy = false,
    this.error,
    this.startWithInvite = false,
    this.signingOut = false,
    super.key,
  });

  final ConnectionPurpose purpose;

  /// What pays for the chat that is still open behind these settings.
  final String? current;

  /// Leaves settings. Unused during setup, which has nowhere to return to.
  final VoidCallback? back;
  final String account;
  final Connections? connections;
  final void Function(Provider, String) save;

  /// Deletes a saved key, after the learner confirmed it here. Without it the
  /// screen offers no removal.
  final ValueChanged<Provider>? remove;
  final ValueChanged<String> redeem;
  final ValueChanged<bool> keep;
  final VoidCallback retry, signOut;

  /// Null where the choice is already made, as in an open lesson.
  final ValueChanged<String>? chooseProvider;
  final bool busy, startWithInvite, signingOut;
  final String? error;

  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  final scroll = ScrollController();
  final keyInput = TextEditingController();
  final inviteInput = TextEditingController();
  TextEditingController get input => useInvite ? inviteInput : keyInput;
  late bool invite = widget.startWithInvite;
  Provider provider = Provider.anthropic;
  bool editing = false;
  Provider? _replacing;
  // In settings a replacement is about one key, so its form offers no other.
  Provider? get replacing =>
      editing && widget.purpose != ConnectionPurpose.setup ? _replacing : null;
  String? submitted;
  // Only a confirmed submission sets this. Setup opens the welcome for it and
  // settings confirm it above the list.
  String? welcome;
  bool revealed = false;
  bool copied = false;
  bool get useInvite => invite && widget.connections?.canRedeem == true;
  Timer? refill;

  @override
  void initState() {
    super.initState();
    _scheduleRefill();
  }

  // Only the server can restore credit. While this screen stays open, read
  // the balance once at the boundary, even if the learner has no key.
  void _scheduleRefill() {
    refill?.cancel();
    final trial = widget.connections?.trial;
    if (trial == null || !trial.renews) return;
    final wait = trial.endsAt.difference(DateTime.now());
    if (wait <= Duration.zero) return;
    refill = Timer(wait + const Duration(seconds: 1), () {
      if (!widget.busy) widget.retry();
    });
  }

  // The key's format is all keys:save checks. The provider verifies it on use.
  bool get canSubmit {
    final value = input.text.trim();
    if (useInvite) {
      final code = value.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
      return RegExp(
        r'^FLZ[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{12}$',
      ).hasMatch(code);
    }
    return value.length >= 8 &&
        value.length <= 512 &&
        !value.contains(RegExp(r'\s'));
  }

  @override
  void dispose() {
    refill?.cancel();
    scroll.dispose();
    keyInput.dispose();
    inviteInput.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ConnectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signingOut && !oldWidget.signingOut && scroll.hasClients) {
      // Bring the window back into view on a scrolled phone.
      scroll.animateTo(
        0,
        duration: ConnectionScreen.exitTime,
        curve: Curves.easeOut,
      );
    }
    final data = widget.connections;
    if (data?.trial != oldWidget.connections?.trial) _scheduleRefill();
    if (data == null || !data.providers.contains(welcome)) welcome = null;
    if (data == null || (submitted != null && data != oldWidget.connections)) {
      if (data != null &&
          widget.error == null &&
          data.providers.contains(submitted)) {
        welcome = submitted;
      }
      keyInput.clear();
      inviteInput.clear();
      revealed = editing = false;
    }
    if (!widget.busy) submitted = null;
  }

  void _change(VoidCallback update) => setState(() {
    input.clear();
    revealed = copied = false;
    welcome = null;
    update();
  });

  // Start on something the learner does not have yet.
  void _add(Connections data) => _change(() {
    final missing = Provider.values.where((p) => !data.keys.containsKey(p));
    invite = missing.isEmpty;
    provider = missing.firstOrNull ?? provider;
    _replacing = null;
    editing = true;
  });

  void _replace(Provider saved) => _change(() {
    invite = false;
    provider = _replacing = saved;
    editing = true;
  });

  Study _palette(BuildContext context) {
    final study = Study.of(context);
    return widget.purpose == ConnectionPurpose.setup
        ? study
        : _SkyStudy(study.dark);
  }

  void _submit() {
    if (widget.busy || !canSubmit) return;
    final value = input.text.trim();
    input.clear();
    submitted = useInvite ? 'trial' : provider.name;
    setState(() => revealed = false);
    if (useInvite) {
      widget.redeem(value);
    } else {
      widget.save(provider, value);
    }
  }

  /// Without a browser to open, the address is on the clipboard instead.
  Future<void> _openKeyPage() async {
    final page = Uri.parse('https://${provider.keyPage}');
    try {
      if (await launchUrl(page, mode: LaunchMode.externalApplication)) return;
    } on Exception {
      // As above.
    }
    if (mounted) await _copyKeyPage();
  }

  Future<void> _copyKeyPage() async {
    final page = provider.keyPage;
    try {
      await Clipboard.setData(ClipboardData(text: 'https://$page'));
    } on PlatformException {
      return; // The address stays on screen to type over.
    }
    if (mounted && provider.keyPage == page) setState(() => copied = true);
  }

  Future<void> _remove(Provider target) async {
    final study = _palette(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: study.sheet,
        surfaceTintColor: Colors.transparent,
        title: Text('Remove your ${target.label} key?', style: study.title(24)),
        content: Text(
          'Lessons that use it stop until you save your ${target.label} key again.',
          style: TextStyle(color: study.ink, fontSize: 16, height: 1.45),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: study.ink),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep key'),
          ),
          FilledButton(
            style: _primary(study, height: 44),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove key'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted && !widget.busy) {
      widget.remove?.call(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final study = _palette(context);
    if (widget.purpose != ConnectionPurpose.setup) return _settings(study);
    final data = widget.connections;
    final connected = data != null && data.providers.isNotEmpty;
    final waiting = !connected && data?.trial?.renews == true;
    final form = (!connected && !waiting) || editing;
    // Keep the departing setup copy in place while the desk opens.
    final setupHeading = form || welcome != null;
    final title = data == null
        ? 'Connections'
        : setupHeading
        ? 'Set up your tutor'
        : waiting
        ? 'Waiting for a refill'
        : 'Tutor connected';
    final lead = data == null
        ? null
        : setupHeading
        ? useInvite || welcome == 'trial'
              ? 'Use an invite code for a trial or weekly credit.'
              : 'Paste your ${provider.label} API key. We encrypt it on our server. ${provider.label} charges you for what you use.'
        : waiting
        ? 'You’ve used this week’s credit. It refills automatically. To keep studying now, connect your own API key.'
        : data.providers.length == 1
        ? 'Your tutor will use this connection for chats and lessons.'
        : 'Choose a connection for chats and lessons. We’ll remember your choice.';

    Widget transition(Widget child) {
      final duration = formSlideTime(context);
      if (duration == Duration.zero) return child;
      return AnimatedSize(
        duration: duration,
        curve: Curves.easeInOutCubic,
        alignment: Alignment.topLeft,
        child: AnimatedSwitcher(
          duration: duration,
          switchInCurve: const Interval(.4, 1, curve: Curves.easeOut),
          switchOutCurve: const Interval(.6, 1),
          layoutBuilder: formOverlay,
          child: child,
        ),
      );
    }

    Widget heading(double size) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          liveRegion: true,
          child: transition(
            Text(title, key: ValueKey(title), style: study.title(size)),
          ),
        ),
        if (lead != null) ...[
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
            child: transition(
              Text(
                lead,
                key: ValueKey(lead),
                style: TextStyle(
                  color: study.ink,
                  fontSize: size >= 44 ? 20 : 17,
                  height: 1.45,
                ),
              ),
            ),
          ),
        ],
      ],
    );

    List<Widget> content() => [
      if (data == null)
        ..._unavailable(study)
      else ...[
        ..._endedTrial(study, data.trial),
        if (form)
          ..._form(study, data, connected: connected || waiting)
        else
          ..._connected(study, data),
        const SizedBox(height: 28),
        _ruled(study, _logs(study, data)),
      ],
      const SizedBox(height: 20),
      _ruled(study, _account(study)),
    ];

    final selected = welcome;
    final ready = selected != null && data != null;
    final still = MediaQuery.disableAnimationsOf(context);
    final flight = EntryFlight.of(context);
    final controls = const Interval(
      .65,
      .94,
      curve: Curves.easeOut,
    ).transform(flight?.time ?? 1);
    Widget departing(Widget child) => AnimatedOpacity(
      opacity: widget.signingOut ? 0 : 1,
      duration: still ? Duration.zero : ConnectionScreen.exitTime,
      curve: Curves.easeInOut,
      child: child,
    );
    final welcomePage = ready
        ? _Welcome(
            provider: selected,
            data: data,
            busy: widget.busy,
            error: widget.error,
            open: () => widget.chooseProvider?.call(selected),
            settings: () => setState(() => welcome = null),
          )
        : null;

    Widget column(List<Widget> children) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );

    return Scaffold(
      backgroundColor: study.paper,
      body: DefaultTextStyle.merge(
        style: TextStyle(color: study.ink, fontSize: 16, height: 1.45),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, bounds) {
              final wide = bounds.maxWidth >= 900;
              final split = bounds.maxWidth * 5 / 11;
              final scene = _Desk(
                study: study,
                connected: connected,
                trial: data?.trial?.active == true,
                invite: form && useInvite,
                provider: provider,
                frameWidth: wide ? split - 24 : null,
              );
              if (!wide) {
                return SingleChildScrollView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  child: column([
                    SizedBox(
                      height: (MediaQuery.sizeOf(context).height * .22).clamp(
                        110.0,
                        210.0,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: scene,
                      ),
                    ),
                    const SizedBox(height: 22),
                    departing(
                      Opacity(
                        opacity: controls,
                        child: transition(
                          welcomePage ??
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  heading(36),
                                  const SizedBox(height: 18),
                                  ...content(),
                                ],
                              ),
                        ),
                      ),
                    ),
                  ]),
                );
              }
              final setup = ready
                  ? null
                  : SingleChildScrollView(
                      // Keep the method switch under the pointer on both forms.
                      padding: EdgeInsets.fromLTRB(
                        44,
                        math.max(32, (bounds.maxHeight - 680) / 2),
                        44,
                        32,
                      ),
                      child: Opacity(
                        opacity: controls,
                        child: departing(column(content())),
                      ),
                    );
              final intro = ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: math.max(0, bounds.maxHeight - 48) * .54,
                ),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    bounds.maxWidth < 1150 ? 28 : 44,
                    38,
                    32,
                    12,
                  ),
                  child: heading(bounds.maxWidth < 1150 ? 40 : 52),
                ),
              );
              return Stack(
                children: [
                  Positioned(
                    top: 24,
                    bottom: 24,
                    left: 24,
                    right: 24,
                    child: TweenAnimationBuilder<double>(
                      duration: still
                          ? Duration.zero
                          : const Duration(milliseconds: 820),
                      curve: Curves.easeInOutCubic,
                      tween: Tween(end: ready ? 1 : 0),
                      child: scene,
                      builder: (context, reveal, desk) => Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: lerpDouble(
                            split - 24,
                            bounds.maxWidth - 48,
                            reveal,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(36),
                            child: ColoredBox(
                              color: _wall(study),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  ClipRect(
                                    child: Align(
                                      heightFactor: 1 - reveal,
                                      alignment: Alignment.bottomLeft,
                                      child: SizedBox(
                                        width: split - 24,
                                        child: ExcludeSemantics(
                                          excluding: ready,
                                          child: Opacity(
                                            opacity:
                                                controls *
                                                (1 - 4 * reveal).clamp(0, 1),
                                            child: departing(intro),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(child: desk!),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    left: split,
                    child: AnimatedSwitcher(
                      duration: still
                          ? Duration.zero
                          : const Duration(milliseconds: 280),
                      transitionBuilder: _panelTransition,
                      layoutBuilder: (current, previous) => Stack(
                        fit: StackFit.expand,
                        children: [
                          for (final old in previous)
                            ExcludeSemantics(
                              child: ExcludeFocus(
                                child: IgnorePointer(child: old),
                              ),
                            ),
                          ?current,
                        ],
                      ),
                      child: SizedBox.expand(
                        key: ValueKey(ready),
                        child: welcomePage == null
                            ? setup
                            : SingleChildScrollView(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 56,
                                ),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: bounds.maxHeight,
                                  ),
                                  child: Center(child: welcomePage),
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static Widget _panelTransition(Widget child, Animation<double> animation) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(.12, 0),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeOut)).animate(animation),
        child: child,
      ),
    );
  }

  List<Widget> _endedTrial(Study study, Trial? trial) =>
      trial == null || trial.active || trial.renews
      ? const []
      : [
          _Notice(
            study,
            trial.weekly
                ? 'Your weekly credit has ended.'
                : trial.spent >= trial.budget
                ? 'You’ve used all your trial credit.'
                : 'Your trial has ended.',
          ),
          const SizedBox(height: 16),
        ];

  List<Widget> _unavailable(Study study) => [
    if (widget.error case final message?) ...[
      _Notice(study, message, live: true),
      const SizedBox(height: 16),
    ],
    if (widget.busy)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: CircularProgressIndicator(
            color: study.accent,
            semanticsLabel: 'Working',
          ),
        ),
      )
    else
      FilledButton(
        style: _primary(study),
        onPressed: widget.retry,
        child: const Text('Try again'),
      ),
  ];

  List<Widget> _form(Study study, Connections data, {required bool connected}) {
    final busy = widget.busy;
    final small = TextStyle(color: study.muted, fontSize: 15);
    final edge = study.muted.withValues(alpha: .5);
    return [
      if (data.canRedeem && replacing == null) ...[
        _MethodBar(
          study: study,
          invite: useInvite,
          onChanged: busy ? null : (value) => _change(() => invite = value),
        ),
        const SizedBox(height: 10),
      ],
      FormSlide(
        second: useInvite,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Room for the floating invite label inside the slide clip.
            const SizedBox(height: 10),
            if (!useInvite && replacing == null) ...[
              _ProviderPicker(
                study: study,
                selected: provider,
                saved: data.keys,
                onChanged: busy
                    ? null
                    : (value) {
                        if (value != provider) _change(() => provider = value);
                      },
              ),
              const SizedBox(height: 16),
            ],
            TextField(
              key: ValueKey((useInvite, provider)),
              controller: input,
              enabled: !busy,
              obscureText: !revealed,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              autofillHints: null,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
              style: TextStyle(color: study.ink, fontSize: 17),
              decoration: InputDecoration(
                labelText: useInvite
                    ? 'Invite code'
                    : '${provider.label} API key',
                hintText: useInvite
                    ? 'FLZ-XXXX-XXXX-XXXX'
                    : 'Paste your key here',
                labelStyle: TextStyle(color: study.muted),
                floatingLabelStyle: TextStyle(color: study.accent),
                errorText: input.text.isEmpty || canSubmit
                    ? null
                    : useInvite
                    ? 'Use the full code, starting with FLZ followed by 12 letters or numbers.'
                    : 'Use the full key, 8 to 512 characters with no spaces.',
                errorMaxLines: 3,
                filled: true,
                fillColor: study.sheet,
                suffixIcon: IconButton(
                  tooltip: revealed
                      ? (useInvite ? 'Hide code' : 'Hide key')
                      : (useInvite ? 'Show code' : 'Show key'),
                  color: study.muted,
                  onPressed: busy
                      ? null
                      : () => setState(() => revealed = !revealed),
                  icon: Icon(
                    revealed
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
                enabledBorder: _fieldBorder(edge, 1.5),
                disabledBorder: _fieldBorder(edge, 1.5),
                focusedBorder: _fieldBorder(study.accent, 2),
                border: _fieldBorder(edge, 1.5),
              ),
            ),
            if (!useInvite) ...[
              const SizedBox(height: 6),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  TextButton.icon(
                    style: _quiet(study, inset: 0),
                    onPressed: busy ? null : _openKeyPage,
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text.rich(
                      TextSpan(
                        text: 'Create a key at ',
                        style: small,
                        children: [
                          TextSpan(
                            text: provider.keyPage,
                            style: TextStyle(
                              color: study.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    style: _quiet(study, inset: 0),
                    onPressed: busy ? null : _copyKeyPage,
                    child: Semantics(
                      liveRegion: copied,
                      child: Text(copied ? 'Link copied' : 'Copy link'),
                    ),
                  ),
                ],
              ),
            ],
            if (widget.error case final message?) ...[
              const SizedBox(height: 12),
              _Notice(study, message, live: true),
            ],
            const SizedBox(height: 14),
            FilledButton(
              style: _primary(study),
              onPressed: busy || !canSubmit ? null : _submit,
              child: busy
                  ? SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        color: study.accent,
                        strokeWidth: 2.5,
                        semanticsLabel: 'Working',
                      ),
                    )
                  : Text(
                      useInvite
                          ? 'Redeem invite'
                          : data.keys.containsKey(provider)
                          ? 'Replace ${provider.label} key'
                          : 'Save key',
                    ),
            ),
            if (connected) ...[
              const SizedBox(height: 4),
              TextButton(
                style: _quiet(study),
                onPressed: busy ? null : () => _change(() => editing = false),
                child: const Text('Cancel'),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'Your tutor uses ${useInvite ? 'OpenRouter' : provider.label} to process your messages and the material you choose to study.',
              style: small,
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _connected(Study study, Connections data) {
    final busy = widget.busy;
    final small = TextStyle(color: study.muted, fontSize: 15);
    final trial = data.trial;
    final only = data.providers.length == 1;
    return [
      SizedBox(
        height: 12,
        child: busy
            ? Align(
                alignment: Alignment.topCenter,
                child: LinearProgressIndicator(
                  color: study.accent,
                  backgroundColor: study.line,
                  semanticsLabel: 'Working',
                ),
              )
            : null,
      ),
      if (widget.error case final message?) ...[
        _Notice(study, message, live: true),
        const SizedBox(height: 12),
      ],
      if (trial != null && (trial.active || trial.renews)) ...[
        _Payer(
          study: study,
          title: trial.label,
          only: only && trial.active,
          waitingForRefill: !trial.active,
          onChoose: busy || !trial.active
              ? null
              : () => widget.chooseProvider?.call('trial'),
          details: _credit(study, trial),
          actions: _creditActions(study, trial),
        ),
        const SizedBox(height: 12),
      ],
      for (final MapEntry(key: saved, value: hint) in data.keys.entries) ...[
        _Payer(
          study: study,
          title: paymentLabel(saved.name),
          only: only,
          onChoose: busy ? null : () => widget.chooseProvider?.call(saved.name),
          details: [Text('${saved.label} key ending in $hint', style: small)],
          actions: _keyActions(study, saved),
        ),
        const SizedBox(height: 12),
      ],
      if (data.providers.isNotEmpty)
        Text(
          data.keys.isEmpty
              ? 'When you open your tutor, the greeting uses credit.'
              : trial?.active == true
              ? 'When you open your tutor, the greeting uses credit or is billed to your API key.'
              : 'When you open your tutor, you’ll be charged for the greeting.',
          style: small,
        ),
      if (data.keys.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text('The key is checked when you use it.', style: small),
      ],
      const SizedBox(height: 14),
      _addButton(study, data),
    ];
  }

  List<Widget> _credit(Study study, Trial trial) {
    final small = TextStyle(color: study.muted, fontSize: 15);
    return [
      Text(
        '\$${math.max(0, trial.budget - trial.spent).toStringAsFixed(2)} left of \$${trial.budget.toStringAsFixed(2)}',
        style: small,
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ExcludeSemantics(
          child: LinearProgressIndicator(
            value: trial.budget == 0
                ? 0
                : ((trial.budget - trial.spent) / trial.budget)
                      .clamp(0, 1)
                      .toDouble(),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            color: study.gold,
            backgroundColor: study.line,
          ),
        ),
      ),
      Text(
        trial.renews
            ? '${trial.refill(context)}.${trial.active ? ' Unused credit expires.' : ''}'
            : 'Trial ends ${MaterialLocalizations.of(context).formatMediumDate(trial.endsAt)}',
        style: small,
      ),
    ];
  }

  List<Widget> _creditActions(Study study, Trial trial) => [
    if (trial.renews)
      TextButton.icon(
        style: _quiet(study),
        onPressed: widget.busy ? null : widget.retry,
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Refresh balance'),
      ),
  ];

  List<Widget> _keyActions(Study study, Provider saved) => [
    TextButton(
      style: _quiet(study),
      onPressed: widget.busy ? null : () => _replace(saved),
      child: Text('Replace', semanticsLabel: 'Replace ${saved.label} key'),
    ),
    if (widget.remove != null)
      TextButton(
        style: _quiet(study),
        onPressed: widget.busy ? null : () => _remove(saved),
        child: Text('Remove', semanticsLabel: 'Remove ${saved.label} key'),
      ),
  ];

  Widget _addButton(Study study, Connections data) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      foregroundColor: study.ink,
      side: BorderSide(color: study.line, width: 1.5),
      minimumSize: const Size.fromHeight(48),
      textStyle: const TextStyle(
        fontFamily: Study.reading,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    ),
    onPressed: widget.busy ? null : () => _add(data),
    child: Text(data.providers.isEmpty ? 'Use my own key' : 'Add a connection'),
  );

  Widget _ruled(Study study, Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: study.line, width: 1.5)),
    ),
    child: child,
  );

  Widget _logs(Study study, Connections data) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: study.onAccent,
          activeTrackColor: study.accent,
          title: Text(
            'Keep lesson logs',
            style: TextStyle(
              color: study.ink,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          value: data.logging,
          onChanged: widget.busy ? null : widget.keep,
        ),
        Text(
          data.logging
              ? 'We save full AI requests and replies to improve the tutor. Turn this off to stop new logs. Past logs stay until you delete your account. We don’t save audio.'
              : 'We won’t log new AI requests or replies. You can still revisit your lessons. Past logs stay until you delete your account. We don’t save audio.',
          style: TextStyle(color: study.muted, fontSize: 15),
        ),
      ],
    ),
  );

  Widget _account(Study study) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        Text(
          'Signed in as ${widget.account}',
          style: TextStyle(color: study.muted, fontSize: 15),
        ),
        Wrap(
          spacing: 20,
          children: [
            TextButton(
              style: _quiet(study, inset: 0),
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'Flawlezz',
              ),
              child: const Text('Licenses'),
            ),
            TextButton(
              style: _quiet(study, inset: 0),
              onPressed: widget.busy
                  ? null
                  : () {
                      FocusScope.of(context).unfocus();
                      widget.signOut();
                    },
              child: const Text('Sign out'),
            ),
          ],
        ),
      ],
    ),
  );

  ButtonStyle _primary(Study study, {double height = 54}) =>
      FilledButton.styleFrom(
        backgroundColor: study.accent,
        foregroundColor: study.onAccent,
        disabledBackgroundColor: study.line,
        disabledForegroundColor: study.muted,
        minimumSize: Size(64, height),
      );

  ButtonStyle _quiet(Study study, {double inset = 12}) => TextButton.styleFrom(
    foregroundColor: study.accent,
    disabledForegroundColor: study.muted,
    minimumSize: const Size(48, 48),
    padding: EdgeInsets.symmetric(horizontal: inset),
  );

  OutlineInputBorder _fieldBorder(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: color, width: width),
      );
}

/// Something that needs the learner's attention. [live] announces it.
class _Notice extends StatelessWidget {
  const _Notice(this.study, this.text, {this.live = false});
  final Study study;
  final String text;
  final bool live;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: live,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: study.blush,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(
          text,
          style: TextStyle(color: study.ink, fontWeight: FontWeight.w600),
        ),
      ),
    ),
  );
}

class _ProviderPicker extends StatelessWidget {
  const _ProviderPicker({
    required this.study,
    required this.selected,
    required this.saved,
    required this.onChanged,
  });
  final Study study;
  final Provider selected;
  final Map<Provider, String> saved;
  final ValueChanged<Provider>? onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Provider',
    explicitChildNodes: true,
    child: LayoutBuilder(
      builder: (context, bounds) {
        const gap = 10.0;
        // Large text needs the full width for the longest name.
        final columns =
            bounds.maxWidth >= MediaQuery.textScalerOf(context).scale(280)
            ? 2
            : 1;
        final width = (bounds.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final option in Provider.values)
              SizedBox(width: width, child: _option(context, option)),
          ],
        );
      },
    ),
  );

  Widget _option(BuildContext context, Provider option) {
    final chosen = option == selected;
    final hint = saved[option];
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: chosen,
        enabled: onChanged != null,
        child: Material(
          color: chosen
              ? Color.lerp(study.sheet, study.accent, study.dark ? .16 : .1)
              : study.sheet,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: chosen ? study.accent : study.line,
              width: chosen ? 2 : 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onChanged == null ? null : () => onChanged!(option),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            option.label,
                            style: TextStyle(
                              color: study.ink,
                              fontSize: 16,
                              height: 1.25,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (hint != null)
                            Text(
                              'Key ending in $hint',
                              style: TextStyle(
                                color: study.muted,
                                fontSize: 14,
                                height: 1.25,
                              ),
                            ),
                        ],
                      ),
                    ),
                    AnimatedScale(
                      scale: chosen ? 1 : 0,
                      curve: Curves.easeOutBack,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 210),
                      child: Icon(
                        Icons.check_rounded,
                        color: study.accent,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One way to pay. The upper part opens the tutor with it; [actions] manage it.
class _Payer extends StatelessWidget {
  const _Payer({
    required this.study,
    required this.title,
    required this.details,
    required this.onChoose,
    this.only = false,
    this.waitingForRefill = false,
    this.actions = const [],
  });
  final Study study;
  final String title;
  final List<Widget> details, actions;
  final VoidCallback? onChoose;

  /// There is nothing to choose between, so a named button opens the tutor.
  final bool only;
  final bool waitingForRefill;

  @override
  Widget build(BuildContext context) {
    final about = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: study.ink,
            fontSize: 19,
            height: 1.3,
            fontWeight: FontWeight.w700,
          ),
        ),
        ...details,
      ],
    );
    return Material(
      color: study.sheet,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: study.line, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (only)
            Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                16,
                18,
                actions.isEmpty ? 18 : 8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  about,
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: onChoose,
                    style: FilledButton.styleFrom(
                      backgroundColor: study.accent,
                      foregroundColor: study.onAccent,
                      minimumSize: const Size(64, 52),
                    ),
                    child: const Text('Open tutor'),
                  ),
                ],
              ),
            )
          else
            MergeSemantics(
              child: Semantics(
                button: true,
                enabled: onChoose != null,
                child: InkWell(
                  onTap: onChoose,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      16,
                      16,
                      actions.isEmpty ? 16 : 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(child: about),
                        const SizedBox(width: 16),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: onChoose == null ? study.line : study.accent,
                            shape: BoxShape.circle,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Icon(
                              waitingForRefill
                                  ? Icons.schedule_rounded
                                  : Icons.arrow_forward_rounded,
                              color: onChoose == null
                                  ? study.muted
                                  : study.onAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
              child: Wrap(children: actions),
            ),
        ],
      ),
    );
  }
}
