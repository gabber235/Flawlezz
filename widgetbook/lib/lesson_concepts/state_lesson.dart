// A real lesson, condensed: "Hard state and soft state", a networking design
// principle. Seventeen turns with a right answer, a half answer, a question
// the learner could not follow and a reworded one. Tape and Notebook are both
// storyboarded over five moments of it, to see how they hold an abstract
// topic, a cold start and a long back and forth.
import 'package:flutter/widgets.dart';

import 'moment.dart' show Said;
import 'state_scene.dart';

/// The moments of the storyboard, in order.
enum Turn { open, predict, half, reframe, lookBack }

const turnNames = {
  Turn.open: 'a Opens, the scene is not ready',
  Turn.predict: 'b Predicts by voice',
  Turn.half: 'c Half an answer',
  Turn.reframe: 'd Confused, then reworded',
  Turn.lookBack: 'e Looks back over the lesson',
};

/// The entry of [past] the stage shows when looking back.
const chosen = 4;

Net netFor(Turn turn) => switch (turn) {
  Turn.open => const Net(NetView.terms),
  Turn.predict => const Net(NetView.crash, guess: 44),
  Turn.half => const Net(NetView.crowd),
  Turn.reframe => const Net(NetView.reboot),
  Turn.lookBack => past[chosen].net,
};

/// The tutor's line at each moment: plain, real numbers, no praise.
const tutor = {
  Turn.open:
      'Today: what a router remembers about a connection, and how it forgets.',
  Turn.predict:
      'A sender crashes. When is its state gone from the router: hard, and '
      'soft with a 15 s refresh?',
  Turn.half:
      'Close. Bookkeeping is the small cost. Messages are the big one: '
      '40,000 a minute for soft, 0 for hard.',
  Turn.reframe:
      'My question was unclear. The timeout runs on the router, so the '
      'senders never stopped refreshing.',
  Turn.lookBack:
      'A hard state router reboots: 10,000 connections are set up again at '
      'the same moment.',
};

/// The sentence after it.
const tutorNext = {
  Turn.open:
      'Last time: how a router forwards a packet. The scene is being drawn; '
      'you can already talk.',
  Turn.half: 'You answered the first half.',
  Turn.reframe:
      'The first refresh after the reboot puts the state back. Why do '
      '10,000 of them not cause a storm?',
};

/// Where the tutor points on the stage, and with what words.
const pointer = {
  Turn.half: 'Still open: what if you shorten the refresh?',
  Turn.reframe: 'New view: one sender while the router is down',
};

Offset? pointAt(Turn turn, NetGeo g) => switch (turn) {
  Turn.half => g.knob + Offset(0, -16 * g.k),
  Turn.reframe => g.outage,
  _ => null,
};

/// What the learner said. Keyed pieces are the ones the tutor picked up.
const Map<Turn, Said> said = {
  Turn.predict: [
    ('Hard just ', null),
    ('stays, forever', 2),
    ('. Soft with 15 seconds ', null),
    ('goes after 3 missed refreshes, about 44 seconds', 1),
    ('.', null),
  ],
  Turn.half: [
    ('With no crashes ', null),
    ('hard is cheaper, less bookkeeping', 3),
    ('.', null),
  ],
  Turn.reframe: [('I don’t get your question.', null)],
};

/// Where a picked up piece points on the stage.
Offset? heardAt(int key, NetGeo g) => switch (key) {
  1 => g.stake + Offset(-12 * g.k, 7 * g.k),
  2 => g.hardEnd,
  3 => g.hardCost + Offset(8, -22 * g.k),
  _ => null,
};

/// What happened in the lesson, oldest first: seven scene states over
/// seventeen turns. Nothing lists what comes next.
typedef PastState = ({Net net, String title, String how, String ago});

const List<PastState> past = [
  (
    net: Net(NetView.terms),
    title: 'Hard state and soft state',
    how: 'Where the lesson began',
    ago: '14 min ago',
  ),
  (
    net: Net(NetView.crash, guess: 44, result: true),
    title: 'Soft state is gone 45 s after a crash',
    how: 'You said about 44 s',
    ago: '12 min ago',
  ),
  (
    net: Net(NetView.crowd),
    title: '10,000 soft senders: 40,000 messages a minute',
    how: 'You said bookkeeping; it is messages',
    ago: '10 min ago',
  ),
  (
    net: Net(NetView.crowd, interval: 5),
    title: 'Refresh every 5 s: 120,000 a minute, gone in 15 s',
    how: 'You called it a balance',
    ago: '8 min ago',
  ),
  (
    net: Net(NetView.storm),
    title: 'Hard reboot: 10,000 setups at once',
    how: 'You said queues fill and RTT rises',
    ago: '7 min ago',
  ),
  (
    net: Net(NetView.reboot),
    title: 'Soft reboot: the next refresh rebuilds it',
    how: 'The question was unclear; reworded',
    ago: '3 min ago',
  ),
  (
    net: Net(NetView.reboot, rows: 3),
    title: 'No storm: the senders are not in step',
    how: 'You said their clocks differ',
    ago: 'now',
  ),
];
