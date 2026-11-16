import { describe, expect, test } from "bun:test";
import { saysLock, withoutLock } from "./heard-answer.ts";

describe("saysLock", () => {
  test.each(["it's two, lock it in", "two. That's my answer.", "two. Go.", "twee, zet hem maar vast", "ok, lock that", "final answer!", "a queue. Lock in.", "a queue. Look it in.", "two. Final answer."])("locks: %s", (words) => {
    expect(saysLock(words)).toBe(true);
  });

  test.each([
    "it's two, lock",
    "I'm not ready to go yet",
    "the lock-in time of the beam",
    "I do not want to lock it in yet",
    "wait, don't lock it",
    "is that the final answer or not",
    "should I submit it",
    "should I lock it in?",
    "not my final answer",
    "200, but my final answer",
    "nee, nog niet vastzetten",
    "I'll go",
    "let me take a look in",
  ])("does not lock: %s", (words) => {
    expect(saysLock(words)).toBe(false);
  });
});

describe("withoutLock", () => {
  test.each([
    ["it's two, lock it in", "it's two"],
    ["instead of still at 300. Lock it in. Lock it in. Lock it in.", "instead of still at 300."],
    ["lock it in", ""],
    ["don't lock it in", "don't lock it in"],
    ["it's two", "it's two"],
    ["without a queue. Lock in. Look it in.", "without a queue."],
  ])("%s", (words, left) => {
    expect(withoutLock(words)).toBe(left);
  });
});
