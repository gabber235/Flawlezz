/**
 * The tutor's model right after signing in, per pi-ai provider: a strong model at a middle
 * price, so replies are good and quick. The learner can switch any time. Providers missing
 * here ask the learner to pick. A test checks every entry exists in pi-ai's catalog.
 */
export const tutorModelDefaults: Readonly<Record<string, string>> = {
  "amazon-bedrock": "global.anthropic.claude-sonnet-5-5",
  "ant-ling": "Ling-2.6-1T",
  anthropic: "claude-sonnet-5-5",
  azure: "gpt-5.6-terra",
  baseten: "zai-org/GLM-5.3",
  cerebras: "gpt-oss-120b",
  "cloudflare-ai-gateway": "claude-sonnet-5-5",
  "cloudflare-workers-ai": "@cf/zai-org/glm-5.3",
  deepseek: "deepseek-v4-pro",
  fireworks: "accounts/fireworks/models/glm-5p3",
  "github-copilot": "claude-sonnet-5.5",
  google: "gemini-3.8-flash",
  "google-vertex": "gemini-3.8-flash",
  groq: "openai/gpt-oss-120b",
  huggingface: "zai-org/GLM-5.3",
  "kimi-coding": "k3.1-pro",
  meta: "muse-spark-1.3",
  minimax: "MiniMax-M3",
  "minimax-cn": "MiniMax-M3",
  mistral: "mistral-large-4",
  moonshotai: "kimi-k2.6",
  "moonshotai-cn": "kimi-k2.6",
  nvidia: "nvidia/nemotron-3-ultra-550b-a55b",
  openai: "gpt-5.6-terra",
  "openai-codex": "gpt-5.6-terra",
  opencode: "claude-sonnet-5-5",
  "opencode-go": "glm-5.3",
  openrouter: "anthropic/claude-sonnet-5.5",
  "qwen-token-plan": "glm-5.3",
  "qwen-token-plan-cn": "glm-5.3",
  "qwen-token-plan-individual": "qwen3.8-max",
  "qwen-token-plan-individual-cn": "qwen3.8-max",
  radius: "claude-sonnet-5-5",
  together: "zai-org/GLM-5.3",
  "vercel-ai-gateway": "anthropic/claude-sonnet-5.5",
  xai: "grok-4.7",
  xiaomi: "mimo-v2.6-pro",
  "xiaomi-token-plan-ams": "mimo-v2.6-pro",
  "xiaomi-token-plan-cn": "mimo-v2.6-pro",
  "xiaomi-token-plan-sgp": "mimo-v2.6-pro",
  zai: "glm-5.3",
  "zai-coding-cn": "glm-5.3",
};

/**
 * Models for background work while the learner talks (sums, card drafts, tidied words), per
 * provider, best first: cheap, fast
 * and good at writing expressions from spoken maths (measured in the voice sums evaluation:
 * DeepSeek V4.1 Flash and Gemini 3.1 Flash Lite were best, Haiku 5.5 close). A failing or slow
 * one hands over to the next; after the last comes the tutor's own model. Providers missing
 * here use the tutor's model. A test checks every entry exists in pi-ai's catalog.
 */
export const backgroundModelDefaults: Readonly<Record<string, readonly string[]>> = {
  "amazon-bedrock": ["global.anthropic.claude-haiku-5-5"],
  anthropic: ["claude-haiku-5-5"],
  azure: ["gpt-5.4-mini"],
  baseten: ["deepseek-ai/DeepSeek-V4.1-Flash"],
  "cloudflare-ai-gateway": ["claude-haiku-5-5"],
  deepseek: ["deepseek-flash"],
  fireworks: ["accounts/fireworks/models/deepseek-v4p1-flash"],
  "github-copilot": ["claude-haiku-5.5"],
  google: ["gemini-3.1-flash-lite"],
  "google-vertex": ["gemini-3.1-flash-lite"],
  groq: ["openai/gpt-oss-20b"],
  huggingface: ["deepseek-ai/DeepSeek-V4.1-Flash"],
  mistral: ["mistral-small-latest"],
  nvidia: ["deepseek-ai/deepseek-v4.1-flash"],
  openai: ["gpt-5.4-mini"],
  opencode: ["deepseek-v4.1-flash", "claude-haiku-5-5"],
  "opencode-go": ["deepseek-v4.1-flash"],
  openrouter: ["deepseek/deepseek-v4.1-flash", "google/gemini-3.1-flash-lite"],
  "qwen-token-plan": ["deepseek-v4.1-flash"],
  "qwen-token-plan-cn": ["deepseek-v4.1-flash"],
  radius: ["deepseek-v4.1-flash", "claude-haiku-5-5"],
  together: ["deepseek-ai/DeepSeek-V4.1-Flash"],
  "vercel-ai-gateway": ["deepseek/deepseek-v4.1-flash", "google/gemini-3.1-flash-lite"],
};
