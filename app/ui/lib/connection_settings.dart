part of 'connection.dart';

/// Home's colors for the shared connection controls, so settings read as part
/// of the tutor rather than a second setup.
class _SkyStudy extends Study {
  const _SkyStudy(super.dark);
  @override
  Color get sheet => panel;
  @override
  Color get muted => secondary;
  @override
  Color get line => rim;
  @override
  Color get accent => action;
  @override
  Color get onAccent => onAction;
}

extension on _ConnectionScreenState {
  /// One column on the tutor's own sky. The way back stays in the same place
  /// through loading, editing and errors.
  Widget _settings(Study study) {
    final data = widget.connections;
    final choosing = widget.purpose == ConnectionPurpose.choose;
    final usable = data != null && data.providers.isNotEmpty;
    final listed = usable || data?.trial?.renews == true;
    final form = data != null && (editing || !listed);
    final title = replacing != null
        ? 'Replace your ${replacing!.label} key'
        : form
        ? (listed ? 'Add a connection' : 'Set up your tutor')
        : choosing
        ? 'Choose a connection'
        : 'Connections';
    final lead = form
        ? (useInvite
              ? 'Redeem an invite to study without an API key.'
              : 'We encrypt your key on our server. ${provider.label} bills you for what you use.')
        : choosing
        ? 'Your request is still here. Choose a connection, then review it before you send it.'
        : widget.current != null
        ? 'Your chat and draft stay open while you make changes.'
        : null;
    final theme = Theme.of(context);

    return PopScope(
      // While a change is saving there is no way back yet. The system's back
      // gesture must wait too instead of closing the app.
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) widget.back?.call();
      },
      child: Theme(
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(
            primary: study.accent,
            onPrimary: study.onAccent,
          ),
        ),
        child: EscapeBack(
          back: widget.back,
          child: Scaffold(
            backgroundColor: study.paper,
            body: TutorSky(
              reading: true,
              drift: true,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: study.ink, fontSize: 16, height: 1.45),
                child: AnimatedOpacity(
                  opacity: widget.signingOut ? 0 : 1,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : ConnectionScreen.exitTime,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.back != null || !choosing)
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: MediaQuery.sizeOf(context).width >= 600
                                ? 30
                                : 8,
                            vertical: 6,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: study.ink,
                                disabledForegroundColor: study.muted,
                                overlayColor: study.accent,
                                minimumSize: const Size(44, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              ),
                              onPressed: widget.back,
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                size: 20,
                              ),
                              label: const Text('Back to tutor'),
                            ),
                          ),
                        ),
                      Expanded(
                        child: SingleChildScrollView(
                          controller: scroll,
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 560),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Semantics(
                                    header: true,
                                    liveRegion: true,
                                    child: Text(title, style: study.title(36)),
                                  ),
                                  if (lead != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      lead,
                                      style: TextStyle(
                                        color: study.muted,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 14),
                                  if (data == null)
                                    ..._unavailable(study)
                                  else ...[
                                    ..._endedTrial(study, data.trial),
                                    if (form)
                                      ..._form(study, data, connected: listed)
                                    else if (choosing)
                                      ..._connected(study, data)
                                    else
                                      ..._saved(study, data),
                                  ],
                                  // One task at a time: a key being typed in
                                  // leaves the account settings out of the way.
                                  if (!editing) ...[
                                    const SizedBox(height: 30),
                                    _panel(study, [
                                      for (final section in [
                                        if (data != null) _logs(study, data),
                                        _account(study),
                                      ])
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            18,
                                            0,
                                            18,
                                            12,
                                          ),
                                          child: section,
                                        ),
                                    ]),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(Study study, List<Widget> rows) => Material(
    color: study.sheet,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: BorderSide(color: study.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) Divider(height: 1, color: study.line),
          row,
        ],
      ],
    ),
  );

  List<Widget> _saved(Study study, Connections data) {
    final current = widget.current;
    final trial = data.trial;
    final small = TextStyle(color: study.muted, fontSize: 15);
    final gone =
        current != null &&
        (current == 'trial'
            ? trial == null
            : !data.providers.contains(current));

    Widget row(
      String name,
      String title,
      List<Widget> details,
      List<Widget> actions,
    ) => _SavedConnection(
      study: study,
      title: title,
      inUse: name == current,
      details: details,
      actions: [
        if (widget.chooseProvider case final choose?
            when name != current && data.providers.contains(name))
          TextButton(
            style: _quiet(study),
            onPressed: widget.busy ? null : () => choose(name),
            child: Text(
              current == null ? 'Use this connection' : 'Use in a new chat',
              semanticsLabel: current == null
                  ? 'Use $title'
                  : 'Use $title in a new chat',
            ),
          ),
        ...actions,
      ],
    );

    final rows = [
      if (trial != null && (trial.active || trial.renews))
        row(
          'trial',
          trial.label,
          _credit(study, trial),
          _creditActions(study, trial),
        ),
      for (final MapEntry(key: saved, value: hint) in data.keys.entries)
        row(saved.name, paymentLabel(saved.name), [
          Text('${saved.label} key saved •••• $hint', style: small),
        ], _keyActions(study, saved)),
    ];
    return [
      if (widget.error case final message?) ...[
        _Notice(study, message, live: true),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: _quiet(study),
            onPressed: widget.busy ? null : widget.retry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Refresh connections'),
          ),
        ),
      ] else if (welcome case final added?) ...[
        _Notice(
          study,
          added == 'trial'
              ? 'Your ${trial!.label.toLowerCase()} is ready.'
              : 'Your ${Provider.values.byName(added).label} key is saved.',
          live: true,
        ),
        const SizedBox(height: 12),
      ],
      if (gone) ...[
        _Notice(
          study,
          'This chat’s connection is gone. You can still read the chat, or start a new one with another connection.',
        ),
        const SizedBox(height: 12),
      ],
      SizedBox(
        height: 12,
        child: widget.busy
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
      _panel(study, rows),
      if (data.keys.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text('Your provider checks the key when you use it.', style: small),
      ],
      const SizedBox(height: 14),
      _addButton(study, data),
    ];
  }
}

/// Unlike [_Payer], tapping the row does nothing. In settings, leaving for a
/// new chat is one named action among the others.
class _SavedConnection extends StatelessWidget {
  const _SavedConnection({
    required this.study,
    required this.title,
    required this.inUse,
    required this.details,
    required this.actions,
  });
  final Study study;
  final String title;
  final bool inUse;
  final List<Widget> details, actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(6, 14, 6, actions.isEmpty ? 16 : 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          // The buttons below have their own inset of 12.
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: study.ink,
                      fontSize: 18,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (inUse)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: study.accent,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'In this chat',
                            style: TextStyle(
                              color: study.accent,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 2),
              ...details,
            ],
          ),
        ),
        if (actions.isNotEmpty) Wrap(children: actions),
      ],
    ),
  );
}
