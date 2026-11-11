// Throwaway spike. Thinking-aloud sequences built from the Starlink paper's numbers.
// expect: results that should appear on the pad. none: the pad must stay empty.
// wrongSpoken: the learner says a wrong result; the pad must flag it.
export type Case = { id: string; say: string[]; expect: string[]; none?: boolean; wrongSpoken?: boolean };

export const cases: Case[] = [
  {
    id: "downlink-queue-delay",
    say: [
      "ok so the downlink queue is about 1500 packets",
      "and each packet is like 1500 bytes",
      "so the whole queue is 1500 times 1500 bytes",
      "and it drains at 100 megabit per second, so how long does a full queue take",
    ],
    expect: ["2.25 MB", "180 ms"],
  },
  {
    id: "after-ramp",
    say: [
      "the downlink queue holds 1500 packets of 1500 bytes",
      "but the bandwidth ramps up by 3.4 times from the 100 megabit baseline",
      "so that's what, 340 megabit",
      "then the same full queue drains in how long",
    ],
    expect: ["340 Mb/s", "52.94 ms"],
  },
  {
    id: "uplink-queue-delay",
    say: ["uplink queue is 4000 packets", "uplink baseline is 30 megabits", "so a full uplink queue is how many seconds of delay, with 1500 byte packets"],
    expect: ["1.6 s"],
  },
  {
    id: "bdp",
    say: [
      "the RTT is around 40 milliseconds",
      "bandwidth delay product at 100 megabit",
      "and how many 1500 byte packets is that",
    ],
    expect: ["500 kB", "333.3"],
  },
  {
    id: "reconfig-per-hour",
    say: ["the reconfiguration interval is every 15 seconds", "how many is that per hour"],
    expect: ["240"],
  },
  {
    id: "propagation",
    say: [
      "satellites are at about 550 kilometers up",
      "light goes about 300,000 kilometers per second",
      "so one way straight up is",
      "and then up and back down to the ground station",
    ],
    expect: ["1.833 ms", "3.667 ms"],
  },
  {
    id: "ramp-extra-bytes",
    say: [
      "it ramps from 100 to 340 megabit over 400 milliseconds",
      "if that's linear, the extra above baseline is a triangle",
      "so half of 240 megabit times 0.4 seconds, in megabytes",
    ],
    expect: ["6 MB"],
  },
  {
    id: "spoken-words",
    say: ["fifteen hundred packets, each takes twelve microseconds to send", "so the whole thing is"],
    expect: ["18 ms"],
  },
  {
    id: "refer-back",
    say: [
      "a full downlink queue, 1500 packets of 1500 bytes at 100 megabit",
      "call that the queuing delay",
      "now add the 40 millisecond base RTT to the queuing delay",
    ],
    expect: ["180 ms", "220 ms"],
  },
  {
    id: "musing-no-math",
    say: [
      "I wonder why they chose head drop instead of tail drop",
      "it probably helps BBR because it notices loss sooner",
      "yeah that makes sense, the paper also says CUBIC does worse",
    ],
    expect: [],
    none: true,
  },
  {
    id: "self-correction",
    say: ["uh what was it, 4000 packets for downlink, no wait, 1500 for downlink", "so 1500 packets of 1500 bytes at 340 megabit"],
    expect: ["52.94 ms"],
  },
  {
    id: "wrong-spoken-result",
    say: ["2.25 megabytes over 100 megabit per second, that's 22.5 milliseconds"],
    expect: ["180 ms"],
    wrongSpoken: true,
  },
];
