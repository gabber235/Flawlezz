/**
 * Incremental parser for a `text/event-stream` body. Chunks may split events anywhere;
 * `onData` gets each complete event's data, with multi line data joined by newlines.
 * Comments (keepalives) are skipped.
 */
export function eventStreamParser(onData: (data: string) => void): { push(chunk: string): void } {
  let buffer = "";
  return {
    push(chunk) {
      buffer += chunk.replaceAll("\r\n", "\n");
      let end: number;
      while ((end = buffer.indexOf("\n\n")) >= 0) {
        const block = buffer.slice(0, end);
        buffer = buffer.slice(end + 2);
        const data = block
          .split("\n")
          .filter((line) => line.startsWith("data:"))
          .map((line) => line.slice(line.startsWith("data: ") ? 6 : 5));
        if (data.length > 0) onData(data.join("\n"));
      }
    },
  };
}
