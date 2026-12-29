/// Checks a description from a model without holding up the lesson.
///
/// Only recipes are accepted here. The Dart runner in `visual_script` stays
/// out: it executes on the calling isolate, and its guard counts loop turns
/// and calls but not memory. On 24 December 2026 a 24 turn loop that doubled
/// a string took 26 of its 200,000 ticks and about 500 MB.
library;

import 'recipe.dart';
import 'supervisor.dart';

/// One description being checked in an isolate of its own.
///
/// It cannot touch a scene. The host decides what to do with the recipe.
final class Vetting {
  Vetting.start(String source, {Duration limit = const Duration(seconds: 2)})
    : _worker = Supervisor(_vet, limit: limit) {
    // Sending text copies it, so refuse before that.
    verdict = source.length > Recipe.maxCharacters
        ? Future.value(
            const Refused(
              Refusal.invalid,
              'A recipe can be at most ${Recipe.maxCharacters} characters',
            ),
          )
        : _check(source);
  }

  final Supervisor _worker;

  /// Always completes, and never with an error. For [Refusal.invalid] the
  /// message is something the author can act on.
  late final Future<Result<Recipe>> verdict;

  /// Stops the work. Does nothing once there is a verdict.
  void cancel() => _worker.close();

  Future<Result<Recipe>> _check(String source) async {
    final result = await _worker.run(source).result;
    _worker.close();
    return switch (result) {
      Done(value: final Recipe recipe) => Done(recipe),
      Done(:final value) => Refused(Refusal.invalid, '$value'),
      final Refused refused => refused,
    };
  }
}

/// A [Recipe], or why there is none.
Object? _vet(Object? source) {
  try {
    return Recipe.parse(source as String);
  } on RecipeRejected catch (error) {
    return error.message;
  }
}
