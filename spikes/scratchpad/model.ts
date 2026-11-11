// Throwaway spike. The model port: the only way the app talks to an AI.
export type GenerateInput = { system: string; prompt: string; schema: object };
export type GenerateResult = { json: any; ms: number };
export interface Model {
  name: string;
  generate(input: GenerateInput): Promise<GenerateResult>;
}

// Adapter: any OpenRouter model (API key, pay per use).
export function openRouter(model: string): Model {
  return {
    name: `openrouter:${model}`,
    async generate({ system, prompt, schema }) {
      const t0 = performance.now();
      const res = await fetch("https://openrouter.ai/api/v1/chat/completions", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${process.env.OPENROUTER_API_KEY}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          model,
          messages: [
            { role: "system", content: system },
            { role: "user", content: prompt },
          ],
          response_format: { type: "json_schema", json_schema: { name: "pad", strict: true, schema } },
          temperature: 0,
        }),
      });
      if (!res.ok) throw new Error(`openrouter ${res.status}: ${await res.text()}`);
      const body: any = await res.json();
      return { json: parseJson(body.choices[0].message.content), ms: performance.now() - t0 };
    },
  };
}

// Adapter: Claude subscription through the local claude CLI.
export function claudeCli(model = "haiku"): Model {
  return {
    name: `claude-cli:${model}`,
    async generate({ system, prompt, schema }) {
      const t0 = performance.now();
      const proc = Bun.spawn(
        [
          "claude", "-p", `${prompt}\n\nAnswer with only JSON matching this schema:\n${JSON.stringify(schema)}`,
          "--model", model, "--output-format", "json", "--system-prompt", system, "--tools", "",
        ],
        { stdout: "pipe", stderr: "pipe" },
      );
      const out = await new Response(proc.stdout).text();
      await proc.exited;
      if (proc.exitCode !== 0) throw new Error(`claude cli: ${await new Response(proc.stderr).text()}`);
      return { json: parseJson(JSON.parse(out).result), ms: performance.now() - t0 };
    },
  };
}

// Adapter: local model through Ollama, output constrained to the JSON schema.
export function ollama(model: string): Model {
  return {
    name: `ollama:${model}`,
    async generate({ system, prompt, schema }) {
      const t0 = performance.now();
      const res = await fetch("http://localhost:11434/api/chat", {
        method: "POST",
        body: JSON.stringify({
          model,
          stream: false,
          think: false,
          format: schema,
          options: { temperature: 0 },
          keep_alive: "30m",
          messages: [
            { role: "system", content: system },
            { role: "user", content: prompt },
          ],
        }),
      });
      if (!res.ok) throw new Error(`ollama ${res.status}: ${await res.text()}`);
      const body: any = await res.json();
      return { json: parseJson(body.message.content), ms: performance.now() - t0 };
    },
  };
}

function parseJson(text: string) {
  const start = text.indexOf("{");
  const end = text.lastIndexOf("}");
  return JSON.parse(text.slice(start, end + 1));
}
