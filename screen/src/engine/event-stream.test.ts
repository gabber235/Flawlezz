import { describe, expect, test } from "bun:test";
import { eventStreamParser } from "./event-stream.ts";

function parse(chunks: string[]): string[] {
  const out: string[] = [];
  const parser = eventStreamParser((data) => out.push(data));
  for (const chunk of chunks) parser.push(chunk);
  return out;
}

describe("eventStreamParser", () => {
  test("yields each event's data", () => {
    expect(parse(['data: {"a":1}\n\ndata: {"b":2}\n\n'])).toEqual(['{"a":1}', '{"b":2}']);
  });

  test("handles events split across chunks at any point", () => {
    expect(parse(["da", 'ta: {"a"', ":1}\n", "\n"])).toEqual(['{"a":1}']);
  });

  test("ignores keepalive comments", () => {
    expect(parse([": keepalive\n\n", "data: x\n\n"])).toEqual(["x"]);
  });

  test("joins multi line data with newlines and accepts CRLF", () => {
    expect(parse(["data: one\r\ndata: two\r\n\r\n"])).toEqual(["one\ntwo"]);
  });

  test("keeps an unfinished event until it ends", () => {
    expect(parse(["data: half"])).toEqual([]);
  });
});
