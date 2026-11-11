// Throwaway spike. Model adapters. OpenRouter reads its key from OPENROUTER_API_KEY (never a file).
import type { Model } from "./sums";

// "<model>@<provider>" pins one provider (no fallbacks), e.g. openai/gpt-oss-120b@cerebras.
export function openRouter(spec: string): Model {
  const [model, pin] = spec.split("@");
  // Only send a reasoning setting to models that reason; others reject the parameter.
  const reasoning = (spec.split("@")[0]).includes("gpt-oss") ? { effort: "low" }
    : model.includes("gpt-5") ? { effort: "minimal" }
    : /anthropic|deepseek|gemini/.test(model) ? { enabled: false } : undefined;
  return {
    name: `openrouter:${spec}`,
    async generate({ system, prompt, schema }) {
      const t0 = performance.now();
      const res = await fetch("https://openrouter.ai/api/v1/chat/completions", {
        method: "POST",
        headers: { Authorization: `Bearer ${process.env.OPENROUTER_API_KEY}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          // Haiku 5.5 and gpt-5 reject temperature.
          model, reasoning, ...(/^(anthropic\/|openai\/gpt-5)/.test(model) ? {} : { temperature: 0 }), usage: { include: true },
          provider: pin ? { require_parameters: true, order: [pin], allow_fallbacks: false } : { require_parameters: true, sort: "latency" },
          messages: [{ role: "system", content: system }, { role: "user", content: prompt }],
          response_format: { type: "json_schema", json_schema: { name: "sums", strict: true, schema } },
        }),
      });
      if (!res.ok) throw new Error(`openrouter ${res.status}: ${(await res.text()).slice(0, 200)}`);
      const b: any = await res.json();
      return {
        json: parseJson(b.choices[0].message.content), ms: performance.now() - t0,
        usage: { in: b.usage?.prompt_tokens, out: b.usage?.completion_tokens, cost: b.usage?.cost || b.usage?.cost_details?.upstream_inference_cost, provider: b.provider },
      };
    },
  };
}

export function ollama(model: string): Model {
  return {
    name: `ollama:${model}`,
    async generate({ system, prompt, schema }) {
      const t0 = performance.now();
      const res = await fetch("http://localhost:11434/api/chat", {
        method: "POST",
        body: JSON.stringify({
          model, stream: false, think: false, format: schema, keep_alive: "30m",
          options: { temperature: 0 },
          messages: [{ role: "system", content: system }, { role: "user", content: prompt }],
        }),
      });
      if (!res.ok) throw new Error(`ollama ${res.status}: ${await res.text()}`);
      const b: any = await res.json();
      return { json: parseJson(b.message.content), ms: performance.now() - t0, usage: { in: b.prompt_eval_count, out: b.eval_count } };
    },
  };
}

export function pick(arg: string): Model {
  const [kind, ...rest] = arg.split(":");
  const id = rest.join(":");
  if (kind === "openrouter") return openRouter(id);
  if (kind === "ollama") return ollama(id);
  throw new Error(`unknown model ${arg}`);
}

function parseJson(text: string) {
  return JSON.parse(text.slice(text.indexOf("{"), text.lastIndexOf("}") + 1));
}
