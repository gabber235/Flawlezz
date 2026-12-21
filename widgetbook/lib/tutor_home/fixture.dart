// Scripted examples only. Reopening the Widgetbook use case resets the learner.
enum HomeFixture {
  returning('Welcome back'),
  short('Only five minutes'),
  newLearner('First conversation');

  const HomeFixture(this.label);
  final String label;
}

enum Topic {
  averages(
    'Where averages land',
    'See how much the average varies from sample to sample.',
    20,
  ),
  error(
    'Standard error',
    'Compare the spread of averages for two sample sizes.',
    10,
  ),
  interval(
    'Confidence intervals',
    'Read an interval from a practice exam.',
    15,
  );

  const Topic(this.title, this.task, this.minutes);
  final String title, task;
  final int minutes;
}

class Conversation {
  Conversation(HomeFixture fixture)
    : returning = fixture != HomeFixture.newLearner {
    freshChat();
    if (fixture == HomeFixture.short) reply('Only five minutes today.');
  }

  final bool returning;
  final turns = <({String words, String answer})>[];
  Topic? topic;
  bool short = false;
  bool? picturesFirst;
  bool probing = false;
  String? preference;

  void freshChat() {
    turns.clear();
    topic = returning ? Topic.averages : null;
    short = probing = false;
  }

  bool get pending => returning && picturesFirst == null;
  int get minutes => short ? 5 : topic!.minutes;
  String get task => short
      ? switch (topic!) {
          Topic.averages =>
            'Compare just two sample averages. We’ll leave the formula for later.',
          Topic.error => 'Compare two plots and pick the tighter spread.',
          Topic.interval => 'Interpret one interval in your own words.',
        }
      : topic!.task;

  void decide(bool accept) {
    picturesFirst = accept;
    turns.add((
      words: accept ? 'Pictures first, please.' : 'Keep it as it is.',
      answer: accept
          ? 'I’ll start with a picture before we get to the formula.'
          : 'We’ll keep the current approach.',
    ));
  }

  void reply(String words) {
    turns.add((words: words, answer: _answer(words.toLowerCase())));
  }

  String _answer(String text) {
    if (text.contains('picture') || text.contains('diagram')) {
      picturesFirst = !RegExp("no |don’t|don't|formula first").hasMatch(text);
      return picturesFirst!
          ? 'I’ll show the picture before the formula.'
          : 'I’ll start with the formula.';
    }
    if (text.contains('slow') || text.contains('one question')) {
      preference = 'One question at a time';
      return 'I’ll slow down and wait for your answer after each question.';
    }
    if (topic == null) {
      if (!probing) {
        if (!text.contains('statistic')) {
          return 'This fixture covers statistics. Try “Statistics”.';
        }
        probing = true;
        return 'If two groups each survey 30 people, do you expect the same average age?';
      }
      topic = Topic.averages;
      return 'Let’s compare the two groups and see how far apart their averages fall.';
    }
    if (RegExp(r'\b(5|five)\s*(min|minute)').hasMatch(text)) {
      short = true;
      return 'Five minutes works. Let’s do one example and stop there.';
    }
    for (final choice in Topic.values) {
      if (text.contains(choice.title.toLowerCase())) {
        topic = choice;
        return 'Let’s switch to that.';
      }
    }
    return 'This fixture understands “only five minutes today”, “slow down” or a topic below.';
  }
}
