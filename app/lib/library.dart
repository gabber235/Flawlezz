import 'package:learner_ui/connection.dart' show paymentLabel;
import 'package:learner_ui/library.dart';
import 'package:material_ui/material_ui.dart';

import 'auth.dart';
import 'documents.dart';
import 'file_drop.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.auth,
    required this.provider,
    required this.back,
    this.enter,
    this.add,
    required this.onExpired,
    this.launchKeys,
  }) : assert((enter == null) != (add == null));
  final Auth auth;
  final String provider;
  final VoidCallback back, onExpired;

  /// Keys of lessons that were asked for, by source and question.
  final Map<(String, String), String>? launchKeys;

  /// Opens a lesson that was started here.
  final Future<void> Function(ActiveLesson)? enter;

  /// Gives what was chosen to the message this was opened from instead.
  final ValueChanged<List<SavedSource>>? add;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<SavedSource>? sources;
  SourceLimits limits = (title: 120, text: 40000, sources: 100, total: 1000000);
  String? error;
  bool expired = false;
  List<ReadSource> dropped = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<T> _call<T>(Future<T> Function(Convex) action) async {
    try {
      final token = await widget.auth.jwt();
      if (!mounted || expired) throw AuthFailure.expired;
      return await action(Convex(widget.auth, token));
    } on AuthFailure catch (failure) {
      if (mounted && !expired && failure == AuthFailure.expired) {
        expired = true;
        setState(() => sources = null);
        widget.onExpired();
      }
      throw LibraryFailure(failure.message);
    } on LessonRejection catch (reason) {
      throw LibraryFailure(reason.message);
    } on MaterialFailure catch (reason) {
      throw LibraryFailure(reason.message);
    }
  }

  Future<void> _load() async {
    setState(() => error = null);
    try {
      final result = await _call((client) => client.query('materials:list'));
      if (!mounted || expired) return;
      if (result
          case {
            'materials': List rows,
            'limits': {
              'titleChars': num title,
              'textChars': num text,
              'count': num count,
              'totalChars': num total,
            },
          }
          when title.isFinite &&
              title > 0 &&
              text.isFinite &&
              text > 0 &&
              count.isFinite &&
              count > 0 &&
              total.isFinite &&
              total > 0) {
        final loaded = rows.map(savedSource).toList();
        setState(() {
          limits = (
            title: title.toInt(),
            text: text.toInt(),
            sources: count.toInt(),
            total: total.toInt(),
          );
          sources = loaded;
        });
      } else {
        throw AuthFailure.unavailable;
      }
    } on Exception catch (e) {
      if (mounted && !expired) {
        setState(
          () => error = e is LibraryFailure
              ? e.message
              : 'Couldn’t open your Library. Check your connection and try again.',
        );
      }
    }
  }

  Future<String> _read(SavedSource source) => _call((client) async {
    final row = await client.query('materials:get', {'id': source.id});
    if (row == null) throw LibraryFailure(MaterialFailure.removed.message);
    if (row case {'id': String id, 'text': String text} when id == source.id) {
      return text;
    }
    throw AuthFailure.unavailable;
  });

  Future<SavedSource> _save(SourceDraft draft, String key) =>
      _call((client) async {
        final row = savedSource(
          await client.mutation('materials:create', {
            'title': draft.title,
            'text': draft.text,
            'saveKey': key,
          }),
        );
        return _shelve(row);
      });

  Future<SavedSource> _keep(SourceFile file, String key) =>
      _call((_) async => _shelve(await keepDocument(widget.auth, file, key)));

  SavedSource _shelve(SavedSource row) {
    if (mounted && !expired) {
      setState(() => sources = [row, ...sources!.where((s) => s.id != row.id)]);
    }
    return row;
  }

  Future<void> _delete(SavedSource source) => _call((client) async {
    await client.mutation('materials:remove', {'id': source.id});
    if (mounted && !expired) {
      setState(
        () => sources = sources!.where((s) => s.id != source.id).toList(),
      );
    }
  });

  Future<void> _study(SavedSource source, String key, String ask) =>
      _call((client) async {
        final result = await client.mutation('materials:study', {
          'id': source.id,
          'provider': widget.provider,
          'launchKey': key,
          if (ask.isNotEmpty) 'ask': ask,
        });
        if (!mounted || expired) return;
        if (result case {'threadId': String thread} when thread.isNotEmpty) {
          await widget.enter!((
            threadId: thread,
            provider: widget.provider,
            tutorFirst: true,
            title: source.title,
          ));
        } else {
          throw AuthFailure.unavailable;
        }
      });

  @override
  Widget build(BuildContext context) => FileDrop(
    pictures: false,
    onDrop: (files) => setState(
      () => dropped = [for (final file in files) () => readDocument(file)],
    ),
    child: _stage(),
  );

  Widget _stage() => LibraryStage(
    payment: paymentLabel(widget.provider),
    launchKeys: widget.launchKeys,
    sources: sources,
    limits: limits,
    error: error,
    retry: _load,
    back: widget.back,
    read: _read,
    pick: pickDocuments,
    dropped: dropped,
    keep: _keep,
    save: _save,
    delete: _delete,
    study: widget.add == null ? _study : null,
    add: widget.add,
  );
}
