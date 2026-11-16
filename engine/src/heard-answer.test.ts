import { describe, expect, test } from "bun:test";
import { saysLock } from "./heard-answer.ts";

describe("saysLock", () => {
  test.each(["it's two, lock it in", "two. That's my answer.", "two. Go.", "twee, zet hem maar vast", "ok, lock that", "final answer!"])("locks: %s", (words) => {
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
    "nee, nog niet vastzetten",
    "I'll go",
  ])("does not lock: %s", (words) => {
    expect(saysLock(words)).toBe(false);
  });
});
